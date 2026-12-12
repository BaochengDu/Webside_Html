"""Native Windows Moments composer. Mentions use the site's @username convention."""
import base64
import re

from PySide6.QtCore import QSize, Qt
from PySide6.QtWidgets import (
    QFileDialog, QFrame, QHBoxLayout, QLineEdit, QListWidget, QListWidgetItem,
    QPlainTextEdit, QVBoxLayout,
)

from dialog_chrome import Dialog
from native_ui import button, cropped, jpg, name, preview, uid, wrap
from service import MOMENTS

PHOTO_LIMIT = 2
MENTION_LIMIT = 10
MENTION = re.compile(r'(?<![A-Za-z0-9_@.+%-])@([A-Za-z0-9_]{3,32})(?![A-Za-z0-9_])')
USERNAME = re.compile(r'[a-z0-9_]{3,32}')


def mention_candidates(app):
    own = str((app.owner or {}).get('username') or '').lower()
    result = {}
    for friend in app.friends:
        if not isinstance(friend, dict):
            continue
        username = str(friend.get('username') or '').lower()
        if username != own and USERNAME.fullmatch(username):
            result[username] = name(friend) or username
    return sorted(result.items(), key=lambda row: (row[1].casefold(), row[0]))


class MentionPicker(Dialog):
    def __init__(self, parent, candidates, selected, limit):
        super().__init__(parent)
        self.setWindowTitle('提醒谁看')
        self.setFixedWidth(390)
        self.selected = set(selected)
        self.limit = limit
        layout = QVBoxLayout(self)
        search = QLineEdit()
        search.setPlaceholderText('搜索好友昵称或账号')
        search.setAccessibleName('搜索好友')
        search.setClearButtonEnabled(True)
        layout.addWidget(search)
        self.users = QListWidget()
        self.users.setMinimumHeight(190)
        self.users.setMaximumHeight(250)
        self.users.setAccessibleName('可提醒的好友')
        self.users.setSelectionMode(QListWidget.SelectionMode.NoSelection)
        layout.addWidget(self.users)
        self.caption = wrap('', 'Muted')
        layout.addWidget(self.caption)
        self.count = wrap('', 'Muted')
        controls = QHBoxLayout()
        layout.addLayout(controls)
        controls.addWidget(self.count)
        controls.addStretch()
        controls.addWidget(button('取消', self.reject))
        controls.addWidget(button('确定', self.accept, 'Primary'))
        for username, label in candidates:
            item = QListWidgetItem(f'{label}  ·  @{username}')
            item.setData(Qt.ItemDataRole.UserRole, (username, label))
            item.setFlags(item.flags() | Qt.ItemFlag.ItemIsUserCheckable)
            item.setCheckState(Qt.CheckState.Checked if username in self.selected else Qt.CheckState.Unchecked)
            item.setSizeHint(QSize(0, 32))
            self.users.addItem(item)
        self.users.itemChanged.connect(self.on_change)
        search.textChanged.connect(self.filter_users)
        self.filter_users('')
        self.update_count()
        search.setFocus()

    def update_count(self):
        self.count.setText(f'已选 {len(self.selected)} / {self.limit}')

    def filter_users(self, text):
        text = text.strip().casefold().lstrip('@')
        matches = 0
        for i in range(self.users.count()):
            item = self.users.item(i)
            user, label = item.data(Qt.ItemDataRole.UserRole)
            shown = text in user or text in label.casefold()
            item.setHidden(not shown)
            matches += shown
        self.caption.setText('没有匹配的好友。' if self.users.count() else '暂无可选好友。')
        self.caption.setVisible(not matches)

    def on_change(self, item):
        user, _ = item.data(Qt.ItemDataRole.UserRole)
        if item.checkState() == Qt.CheckState.Checked:
            if user not in self.selected and len(self.selected) >= self.limit:
                self.users.blockSignals(True)
                item.setCheckState(Qt.CheckState.Unchecked)
                self.users.blockSignals(False)
                self.count.setText(f'最多可再选 {self.limit} 位')
                return
            self.selected.add(user)
        else:
            self.selected.discard(user)
        self.update_count()


class MomentComposer(Dialog):
    def __init__(self, app, post, refresh, with_photos=False):
        super().__init__(app)
        self.app, self.post, self.refresh = app, post, refresh
        self.with_photos = bool(with_photos and not post)
        self.photos = []
        self.selected = {}
        self.busy = False
        self.setWindowTitle('发表回复' if post else '发表照片' if self.with_photos else '发表文字')
        self.setFixedWidth(420)
        self.setStyleSheet("""
            QPlainTextEdit#MomentBody {
                background:transparent;border:1px solid transparent;border-radius:10px;padding:10px;
            }
            QPlainTextEdit#MomentBody:focus {border-color:palette(mid);}
            QFrame#MomentDivider {background:palette(mid);max-height:1px;}
            QPushButton#MomentMention {
                border:0;background:transparent;text-align:left;padding:10px 8px;
            }
            QPushButton#MomentMention:hover {background:palette(alternate-base);}
            QPushButton#MomentEmoji {border:0;background:transparent;padding:2px;}
            QPushButton#MomentEmoji:hover {background:palette(alternate-base);}
            QPushButton#MomentPhoto {padding:0;}
            QPushButton#MomentRemove {background:#392d4c;color:white;border:0;border-radius:9px;padding:0;}
            QPushButton#MomentRemove:hover {background:#9e2444;}
            QPushButton#MomentAdd {font-size:27px;padding:0;border:1px dashed palette(mid);}
        """)
        layout = QVBoxLayout(self)
        self.text = QPlainTextEdit()
        self.text.setObjectName('MomentBody')
        self.text.setPlaceholderText('写下你的回复…' if post else '这一刻的想法…')
        self.text.setAccessibleName('动态内容' if not post else '回复内容')
        self.text.setFixedHeight(116 if self.with_photos else 151)
        layout.addWidget(self.text)
        self.counter = wrap('', 'Muted')
        tools = QHBoxLayout()
        self.emoji = button('☺', self.pick_emoji, 'MomentEmoji')
        self.emoji.setFixedSize(25, 25)
        self.emoji.setToolTip('插入表情')
        self.emoji.setAccessibleName('插入表情')
        tools.addWidget(self.emoji)
        tools.addStretch()
        tools.addWidget(self.counter)
        layout.addLayout(tools)

        if self.with_photos:
            self.photo_row = QHBoxLayout()
            self.photo_row.setSpacing(9)
            layout.addLayout(self.photo_row)
            layout.addSpacing(7)
            self.draw_photos()

        if not post:
            spacer = QFrame()
            spacer.setObjectName('MomentDivider')
            spacer.setFixedHeight(1)
            layout.addWidget(spacer)
            self.mention = button('@  提醒谁看', self.pick_mentions, 'MomentMention')
            self.mention.setToolTip('选中的好友会在发布后收到提及提醒')
            layout.addWidget(self.mention)
            self.names = wrap('', 'Muted')
            self.names.hide()
            layout.addWidget(self.names)
        self.error = wrap('', 'Muted')
        self.error.hide()
        layout.addWidget(self.error)
        controls = QHBoxLayout()
        controls.addStretch()
        self.publish = button('发表', self.submit, 'Primary')
        self.publish.setMinimumWidth(104)
        controls.addWidget(self.publish)
        self.cancel = button('取消', self.reject)
        self.cancel.setMinimumWidth(90)
        controls.addWidget(self.cancel)
        controls.addStretch()
        layout.addLayout(controls)
        self.text.textChanged.connect(self.update_ready)
        self.update_ready()
        self.text.setFocus()

    def body(self):
        text = self.text.toPlainText().strip()
        seen = {x.lower() for x in MENTION.findall(text)}
        extras = ' '.join('@' + x for x in self.selected if x not in seen)
        return '\n'.join(x for x in (text, extras) if x)

    def update_ready(self):
        body = self.body()
        too_many = bool(self.selected) and len({x.lower() for x in MENTION.findall(body)}) > MENTION_LIMIT
        self.counter.setText('最多提醒 10 位好友' if too_many else f'{len(body)} / 1000')
        valid = bool(self.photos) if self.with_photos else bool(self.text.toPlainText().strip())
        self.publish.setEnabled(not self.busy and valid and len(body) <= 1000 and not too_many)

    def set_error(self, text=''):
        self.error.setText(text)
        self.error.setVisible(bool(text))

    def pick_emoji(self):
        from chat_actions import context_menu
        menu = context_menu(self.app)
        for glyph, label in (('😊', '微笑'), ('😂', '笑哭'), ('👍', '点赞'),
                             ('❤️', '喜欢'), ('🎉', '庆祝'), ('✨', '闪亮')):
            menu.addAction(f'{glyph}  {label}').setData(glyph)
        action = menu.exec(self.emoji.mapToGlobal(self.emoji.rect().bottomLeft()))
        if action:
            self.text.insertPlainText(action.data())
            self.text.setFocus()
        menu.deleteLater()

    def pick_mentions(self):
        typed = set(x.lower() for x in MENTION.findall(self.text.toPlainText()))
        candidates = [(u, n) for u, n in mention_candidates(self.app) if u not in typed]
        picker = MentionPicker(self, candidates, self.selected.keys() - typed, max(0, MENTION_LIMIT - len(typed)))
        accepted = picker.exec() == Dialog.DialogCode.Accepted
        selected = picker.selected
        picker.deleteLater()
        if not accepted:
            return
        self.selected = {u: n for u, n in candidates if u in selected}
        text = '、'.join(self.selected.values())
        self.names.setText(text)
        self.names.setVisible(bool(text))
        self.update_ready()

    def draw_photos(self):
        while self.photo_row.count():
            widget = self.photo_row.takeAt(0).widget()
            if widget:
                widget.hide()
                widget.deleteLater()
        for index, (path, raw) in enumerate(self.photos):
            tile = button('', lambda i=index: self.preview(i), 'MomentPhoto')
            tile.setToolTip(path)
            tile.setAccessibleName(f'预览第 {index + 1} 张照片')
            tile.setIcon(cropped(raw, 78))
            tile.setIconSize(QSize(78, 78))
            tile.setFixedSize(80, 80)
            remove = button('×', lambda i=index: self.remove_photo(i), 'MomentRemove')
            remove.setAccessibleName(f'移除第 {index + 1} 张照片')
            remove.setToolTip('移除照片')
            remove.setParent(tile)
            remove.setFixedSize(19, 19)
            remove.move(58, 3)
            remove.show()
            self.photo_row.addWidget(tile)
        if len(self.photos) < PHOTO_LIMIT:
            new = button('＋', self.add_photos, 'MomentAdd')
            new.setFixedSize(80, 80)
            new.setAccessibleName('添加照片')
            new.setToolTip(f'最多 {PHOTO_LIMIT} 张照片')
            self.photo_row.addWidget(new)
        self.photo_row.addStretch()

    def add_photos(self):
        files, _ = QFileDialog.getOpenFileNames(
            self, '选择照片', '', '照片 (*.jpg *.jpeg *.png *.webp)')
        errors = []
        for path in files:
            if any(p == path for p, _ in self.photos):
                continue
            if len(self.photos) == PHOTO_LIMIT:
                errors.append(f'最多可添加 {PHOTO_LIMIT} 张照片。')
                break
            try:
                raw = jpg(path)
            except (OSError, ValueError) as error:
                errors.append(str(error))
                continue
            self.photos.append((path, raw))
        self.set_error(' '.join(dict.fromkeys(errors)))
        self.draw_photos()
        self.update_ready()

    def remove_photo(self, index):
        del self.photos[index]
        self.set_error()
        self.draw_photos()
        self.update_ready()

    def preview(self, index):
        # Use the existing local preview with no upload.
        preview(self, self.photos[index][1])

    def reject(self):
        if not self.busy:
            super().reject()

    def submit(self):
        if not self.publish.isEnabled():
            return
        body = self.body()
        data = {'action': 'post', 'id': uid(), 'body': body}
        if self.photos:
            path = '/api/friend-media'
            data['photos'] = [base64.b64encode(raw).decode('ascii') for _, raw in self.photos]
        else:
            path = MOMENTS
            data['parent'] = self.post
        self.busy = True
        self.set_caption_close(False)
        self.set_error('正在发表…')
        self.cancel.setEnabled(False)
        self.emoji.setEnabled(False)
        self.text.setReadOnly(True)
        if self.with_photos:
            for i in range(self.photo_row.count()):
                w = self.photo_row.itemAt(i).widget()
                if w:
                    w.setEnabled(False)
        if not self.post:
            self.mention.setEnabled(False)
        self.publish.setText('发表中…')
        self.update_ready()

        def done(result, error):
            self.busy = False
            if not error:
                self.accept()
                self.refresh()
                if isinstance(result, dict) and result.get('status') == 'pending':
                    self.app.status.setText('照片已提交审核。')
                return
            self.set_error(str(error))
            self.set_caption_close(True)
            self.cancel.setEnabled(True)
            self.emoji.setEnabled(True)
            self.text.setReadOnly(False)
            if self.with_photos:
                for i in range(self.photo_row.count()):
                    w = self.photo_row.itemAt(i).widget()
                    if w:
                        w.setEnabled(True)
            if not self.post:
                self.mention.setEnabled(True)
            self.publish.setText('发表')
            self.update_ready()

        self.app.job(lambda: self.app.api.call(path, body=data), done, 'view')


def compose_moment(app, post, refresh):
    with_photos = False
    if not post:
        # Menu stays beside the toolbar button when invoked via mouse or keyboard.
        source = app.sender()
        from chat_actions import context_menu
        menu = context_menu(app)
        text_action = menu.addAction('发表文字')
        photo_action = menu.addAction('发表照片')
        if source is not None and hasattr(source, 'mapToGlobal'):
            position = source.mapToGlobal(source.rect().bottomLeft())
        else:
            from PySide6.QtGui import QCursor
            position = QCursor.pos()
        choice = menu.exec(position)
        menu.deleteLater()
        if choice is not text_action and choice is not photo_action:
            return
        with_photos = choice is photo_action
    composer = MomentComposer(app, post, refresh, with_photos)
    composer.exec()
    composer.deleteLater()
