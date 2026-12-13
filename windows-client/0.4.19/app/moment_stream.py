"""Demand-driven native Moments feed; permissions and TTL use the existing Service."""
from datetime import datetime, timezone

from PySide6.QtCore import QEvent, QObject, QTimer, Qt
from PySide6.QtWidgets import QAbstractSlider


def _order(item):
    try:
        when = datetime.fromisoformat(item['created_at'].replace('Z', '+00:00'))
        if when.tzinfo is None:
            when = when.replace(tzinfo=timezone.utc)
        return when, item['id']
    except (KeyError, ValueError, TypeError, AttributeError):
        return None


def _page(data, cursor):
    """Read one entry from new or old deployments, never keep the surplus."""
    if not isinstance(data, dict) or not isinstance(data.get('items'), list):
        raise ValueError('朋友圈数据暂时不可用。')
    items = data['items']
    if not items:
        return None, False
    row = items[0]
    ordval = _order(row)
    prior = _order(cursor) if cursor is not None else None
    if not isinstance(row, dict) or not ordval or not isinstance(row['id'], str) or not row['id'] \
            or not isinstance(row.get('username'), str) or (prior is not None and not ordval < prior):
        raise ValueError('朋友圈翻页位置暂时不可用。')
    return row, bool(data.get('has_more') or len(items) > 1)


class MomentStream(QObject):
    INITIAL = 5

    def __init__(self, scroll, scope, *, request, read, write, forget, render, gap):
        super().__init__(scroll)
        self.scroll = scroll
        self.bar = scroll.verticalScrollBar()
        self.scope = scope
        self.request = request
        self.read = read
        self.write = write
        self.forget = forget
        self.render = render
        self.gap = gap
        self.rows = []
        self.generation = 0
        self.initializing = False
        self.busy = False
        self.more = False
        self.more_initialized = False
        self.error = ''
        self.distance = 0
        self.motion = None
        self.legacy = {}
        self.keys_read = set()
        self.last_drag = 0
        self.timer = QTimer(self)
        self.timer.setSingleShot(True)
        self.timer.timeout.connect(self.apply_motion)
        for widget in (scroll, scroll.viewport(), self.bar):
            widget.installEventFilter(self)
        self.bar.sliderPressed.connect(lambda: setattr(self, 'last_drag', self.bar.value()))
        self.bar.sliderMoved.connect(self.dragged)
        self.bar.actionTriggered.connect(self.action_triggered)

    def key(self, cursor, legacy=False):
        prefix = ('read:moments:' if legacy else 'read:moments:stream:') + self.scope
        return prefix + (':' + cursor['id'] if cursor is not None else '')

    def cached(self, cursor):
        key = self.key(cursor)
        self.keys_read.add(key)
        record = self.read(key)
        if record is not None:
            try:
                return _page(record, cursor)
            except ValueError:
                self.forget(key)
        prev = first = cursor['id'] if cursor is not None else None
        if prev in self.legacy:
            return self.legacy[prev]
        old_key = self.key(cursor, legacy=True)
        self.keys_read.add(old_key)
        old = self.read(old_key)
        if not isinstance(old, dict) or not isinstance(old.get('items'), list):
            return None
        # Borrow still-valid old cache entries only in memory, without advancing
        # the inherited 48-hour TTL or persisting an old batch a second time.
        oldrows = old['items']
        for j, entry in enumerate(oldrows):
            try:
                row, more = _page({'items': [entry], 'has_more': j + 1 < len(oldrows) or old.get('has_more')}, cursor)
            except (ValueError, TypeError):
                break
            self.legacy[prev] = (row, more)
            prev, cursor = row['id'], row
        if not oldrows:
            self.legacy[prev] = (None, False)
        return self.legacy.get(first)

    def notify(self):
        self.render(self.rows, self.more, self.initializing or self.busy, self.error)

    def start(self, reuse_cache=True):
        self.generation += 1
        epoch = self.generation
        self.timer.stop()
        self.motion = None
        self.distance = 0
        self.rows = []
        self.legacy = {}
        self.keys_read.clear()
        self.error = ''
        self.more = False
        self.more_initialized = False
        self.initializing = True
        self.busy = False
        self.notify()

        def warm():
            if epoch != self.generation:
                return
            if reuse_cache and len(self.rows) < self.INITIAL and (not self.rows or self.more):
                cur = self.rows[-1] if self.rows else None
                found = self.cached(cur)
                if found is not None:
                    row, self.more = found
                    self.more_initialized = True
                    if row is not None:
                        self.rows.append(row)
                        self.notify()
                        QTimer.singleShot(0, self, warm)
                        return
            self.initial_page(epoch, 0, None)
        warm()

    def initial_page(self, epoch, position, cursor):
        if epoch != self.generation:
            return
        self.busy = True

        def next_page(row, more):
            if row is None:
                self.rows = self.rows[:position]
            else:
                following = self.rows[position:]
                # The server is authoritative for this position. Remove cached
                # entries ahead of it, including rows deleted while offline.
                order = _order(row)
                following = [r for r in following if (_order(r) or order) < order]
                self.rows = (self.rows[:position] + [row] + following)[:self.INITIAL]
                # The cursor after the still-cached tail is only trustworthy if
                # this fresh response agrees that more entries exist.
                if not more:
                    self.rows = self.rows[:position + 1]
            self.more = more
            self.more_initialized = True
            if row is not None and more and position + 1 < self.INITIAL:
                self.notify()
                QTimer.singleShot(0, self, lambda: self.initial_page(epoch, position + 1, row))
            else:
                self.initializing = self.busy = False
                self.notify()
        self.fetch(epoch, cursor, next_page, initial=True)

    def fetch(self, epoch, cursor, accept, *, initial=False, cached_shown=False):
        key = self.key(cursor)
        self.keys_read.add(key)

        def done(data, error):
            if epoch != self.generation:
                return
            if error is not None:
                self.failed(error, initial=initial, cached_shown=cached_shown)
                return
            try:
                row, more = _page(data, cursor)
            except (ValueError, TypeError) as exc:
                self.failed(exc, initial=initial, cached_shown=cached_shown)
                return
            self.write(key, {'items': [row] if row else [], 'has_more': more})
            self.error = ''
            accept(row, more)

        self.request(cursor, done)

    def failed(self, error, *, initial, cached_shown):
        self.busy = self.initializing = False
        if getattr(error, 'status', 0) in (401, 403, 404):
            for key in self.keys_read:
                self.forget(key)
            self.legacy.clear()
            self.rows.clear()
            self.more = False
        elif not self.more_initialized and initial:
            self.more = bool(self.rows)
        elif not initial and not cached_shown:
            self.more = True
        if not self.rows or (not initial and not cached_shown):
            self.error = str(error)
        self.notify()

    def append(self):
        if self.busy or self.initializing or not self.more or not self.rows:
            return
        self.busy = True
        self.distance = 0
        self.error = ''
        epoch, cursor = self.generation, self.rows[-1]
        position = len(self.rows)
        cached = self.cached(cursor)
        cached_shown = bool(cached and cached[0])
        if cached_shown:
            row, self.more = cached
            self.rows.append(row)
        self.notify()

        def loaded(row, more):
            self.rows = self.rows[:position] + ([row] if row else [])
            self.more = more
            self.busy = False
            self.notify()
        self.fetch(epoch, cursor, loaded, cached_shown=cached_shown)

    def arm(self, motion_at_bottom=True):
        if self.busy or self.initializing or not self.more or self.motion is not None:
            return
        self.motion = self.bar.value(), self.bar.maximum(), motion_at_bottom
        self.timer.start(0)

    def apply_motion(self):
        if self.motion is None:
            return
        before, limit, allow_edge = self.motion
        self.motion = None
        after = self.bar.value()
        if after > before:
            self.advance(after - before, after)
        elif allow_edge and before >= limit and after >= self.bar.maximum():
            # A scroll gesture at the end still supplies intent even when
            # five short cards fit in the viewport. No idle prefetch.
            self.append()

    def dragged(self, position):
        old, self.last_drag = self.last_drag, position
        if position > old:
            self.advance(position - old, position)
        elif position < old:
            self.distance = 0

    def action_triggered(self, action):
        # QAbstractSlider emits this before updating value. Non-gesture
        # setValue()/layout restoration do not emit a slider action.
        if action in (QAbstractSlider.SliderAction.SliderSingleStepAdd.value,
                      QAbstractSlider.SliderAction.SliderPageStepAdd.value,
                      QAbstractSlider.SliderAction.SliderToMaximum.value):
            self.arm()

    def advance(self, amount, position):
        if self.busy or self.initializing or not self.more or amount <= 0:
            return
        self.distance += amount
        if self.distance >= self.gap(position):
            self.append()

    def eventFilter(self, obj, event):
        if event.type() == QEvent.Type.Wheel:
            delta = event.pixelDelta().y() or event.angleDelta().y()
            if delta < 0:
                self.arm()
            elif delta > 0:
                self.distance = 0
        elif event.type() == QEvent.Type.KeyPress:
            key = event.key()
            if key in (Qt.Key.Key_Down, Qt.Key.Key_PageDown, Qt.Key.Key_End) or (
                    key == Qt.Key.Key_Space and not event.modifiers() & Qt.KeyboardModifier.ShiftModifier):
                self.arm()
            elif key in (Qt.Key.Key_Up, Qt.Key.Key_PageUp, Qt.Key.Key_Home):
                self.distance = 0
        return super().eventFilter(obj, event)
