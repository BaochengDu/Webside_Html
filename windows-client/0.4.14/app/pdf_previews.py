"""Side-by-side, native Qt PDF previews. All rendering stays on the device."""

from __future__ import annotations

from collections import OrderedDict
from dataclasses import dataclass
from io import BytesIO
from pathlib import Path

from PySide6.QtCore import QObject, QRectF, QRunnable, QSize, Qt, QThreadPool, QTimer, Signal, Slot
from PySide6.QtGui import QColor, QImage, QPainter
from PySide6.QtWidgets import (
    QAbstractItemView, QFileDialog, QFormLayout, QHBoxLayout, QLabel, QLineEdit, QListWidget,
    QListWidgetItem, QMenu, QSplitter, QStyle, QStyledItemDelegate, QStyleOptionViewItem,
    QVBoxLayout, QWidget,
)
from pypdf import PdfReader, PdfWriter

# PDFium is not thread-safe even across different documents. Use a single worker.
_threads = None
_CARD_HEIGHT = 236
_THUMB_CAP = 410
_ROLE = int(Qt.ItemDataRole.UserRole)
_CAP = 1000


@dataclass(frozen=True)
class Page:
    path: str
    index: int
    fingerprint: tuple[int, int, int, int]
    # pdf, image, or paper (an image as it will appear on the output PDF sheet).
    mode: str = 'pdf'
    proportional: bool = False

    @property
    def label(self):
        tail = f' · 第 {self.index + 1} 页' if self.mode == 'pdf' else ''
        return Path(self.path).name + tail


def fingerprint(path):
    s = Path(path).stat()
    return s.st_dev, s.st_ino, s.st_size, s.st_mtime_ns


def require_current(page):
    if fingerprint(page.path) != page.fingerprint:
        raise ValueError('原文件已在外部修改，请重新选择文件确认预览。')


def render_page(spec):
    from media_tools import open_image, qimage, rgb, image_page_layout
    require_current(spec)
    if spec.mode == 'pdf':
        import pypdfium2 as pdfium
        # The Python open() call handles non-ASCII Windows paths before passing the stream to PDFium.
        from contextlib import closing
        with open(spec.path, 'rb') as stream, closing(pdfium.PdfDocument(stream)) as doc:
            with closing(doc[spec.index]) as p:
                width, height = p.get_size()
                if min(width, height) <= 0:
                    raise ValueError('该页的尺寸无效。')
                with closing(p.render(scale=min(2.5, _THUMB_CAP / max(width, height)))) as preview:
                    im = qimage(preview.to_pil())
    else:
        picture = open_image(spec.path, cap=_THUMB_CAP)
        if spec.mode == 'image':
            im = qimage(picture)
        else:
            mm, area = image_page_layout(picture.width, picture.height, spec.proportional)
            scale = _THUMB_CAP / max(mm)
            im = QImage(max(1, round(mm[0] * scale)), max(1, round(mm[1] * scale)), QImage.Format.Format_RGB32)
            im.fill(Qt.GlobalColor.white)
            p = QPainter(im)
            p.scale(scale, scale)
            p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
            p.drawImage(area, qimage(rgb(picture)))
            p.end()
    require_current(spec)
    return im


class _Finished(QObject):
    signal = Signal(object, object, str)


class _Render(QRunnable):
    def __init__(self, page):
        super().__init__()
        self.page = page
        self.done = _Finished()

    def run(self):
        try:
            image = render_page(self.page)
            error = '' if not image.isNull() else '该页无法显示'
        except ImportError:
            image, error = QImage(), '安装包缺少 PDF 预览组件'
        except Exception:
            image, error = QImage(), '无法预览；检查文件是否已移动、修改或损坏'
        self.done.signal.emit(self.page, image, error)


class _Thumbs:
    def __init__(self, view):
        self.view = view
        self.pending = {}
        self.recent = OrderedDict()
        self.wait = QTimer(view)
        self.wait.setSingleShot(True)
        self.wait.setInterval(30)
        self.wait.timeout.connect(view.viewport().update)

    def get(self, page):
        if page in self.recent:
            self.recent.move_to_end(page)
            return self.recent[page]
        if page not in self.pending and len(self.pending) < 3:
            global _threads
            if _threads is None:
                _threads = QThreadPool()
                _threads.setMaxThreadCount(1)
            job = _Render(page)
            # The QObject receiver runs this callback in the GUI thread.
            job.done.signal.connect(self.view.ready, Qt.ConnectionType.QueuedConnection)
            self.pending[page] = job
            _threads.start(job)
        return None

    def finished(self, page, image, error):
        self.pending.pop(page, None)
        self.recent[page] = image, error
        self.recent.move_to_end(page)
        while len(self.recent) > 42:
            self.recent.popitem(last=False)
        if not self.wait.isActive():
            self.wait.start()


from discover_chrome import card, empty_preview, is_dark


class _Delegate(QStyledItemDelegate):
    def sizeHint(self, option, index):
        return QSize(180, _CARD_HEIGHT)

    def paint(self, painter, opt, index):
        data = index.data(_ROLE)
        if not isinstance(data, Page):
            return super().paint(painter, opt, index)
        selected = bool(opt.state & QStyle.StateFlag.State_Selected)
        rect = QRectF(opt.rect).adjusted(5, 4, -5, -4)
        painter.save()
        painter.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
        painter.setRenderHint(QPainter.RenderHint.Antialiasing)
        dark = is_dark(self.parent())
        surface = ('#48355e' if selected else '#30263f') if dark else ('#eee3fb' if selected else '#f7f2fc')
        edge = ('#ae8de0' if selected else '#463955') if dark else ('#9b74cb' if selected else '#e5daef')
        painter.setBrush(QColor(surface))
        painter.setPen(QColor(edge))
        painter.drawRoundedRect(rect, 10, 10)
        painter.setPen(QColor('#eee4fb' if dark else '#2a203b'))
        area = rect.adjusted(10, 10, -10, -34)
        got = self.parent().thumbs.get(data)
        if got and not got[0].isNull():
            img = got[0]
            scale = min(area.width() / img.width(), area.height() / img.height())
            w, h = img.width() * scale, img.height() * scale
            final = QRectF(area.center().x() - w / 2, area.center().y() - h / 2, w, h)
            painter.fillRect(final.adjusted(-1, -1, 1, 1), QColor('#b7aaca'))
            painter.drawImage(final, img)
        else:
            painter.drawText(area, Qt.AlignmentFlag.AlignCenter | Qt.TextFlag.TextWordWrap, got[1] if got else '预览中…')
        label = (f'{index.row()+1}  ·  ' if self.parent().output else '') + index.data()
        label = opt.fontMetrics.elidedText(label, Qt.TextElideMode.ElideMiddle, max(1, int(rect.width() - 20)))
        painter.drawText(QRectF(rect.left() + 10, rect.bottom() - 26, rect.width() - 20, 22),
                         Qt.AlignmentFlag.AlignVCenter | Qt.AlignmentFlag.AlignLeft, label)
        painter.restore()


class PreviewList(QListWidget):
    changed = Signal()
    acted = Signal(str)

    def __init__(self, output=False):
        super().__init__()
        self.output = output
        self.editable = False
        self.thumbs = _Thumbs(self)
        self.setObjectName('pdf-output' if output else 'pdf-input')
        self.setAccessibleName('操作后 PDF 预览' if output else '操作前预览')
        self.setMinimumHeight(_CARD_HEIGHT)
        self.setUniformItemSizes(True)
        self.setItemDelegate(_Delegate(self))
        self.setVerticalScrollMode(QAbstractItemView.ScrollMode.ScrollPerPixel)
        self.setHorizontalScrollBarPolicy(Qt.ScrollBarPolicy.ScrollBarAlwaysOff)
        self.setSelectionMode(QAbstractItemView.SelectionMode.SingleSelection)
        self.setAutoScroll(True)
        self.setDropIndicatorShown(True)
        self.setDefaultDropAction(Qt.DropAction.MoveAction)
        self.model().rowsMoved.connect(lambda *_: self.changed.emit())

    def paintEvent(self, event):
        super().paintEvent(event)
        if self.count():
            return
        p = QPainter(self.viewport())
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        if self.output:
            empty_preview(p, self.viewport(), '还没有输出页', '处理结果会显示在这里', 'document')
        else:
            empty_preview(p, self.viewport(), '等待导入文件', '选择文件后可逐页查看', 'document')
        p.end()

    @Slot(object, object, str)
    def ready(self, page, image, error):
        self.thumbs.finished(page, image, error)

    def set_editable(self, enabled):
        self.editable = enabled
        self.setDragDropMode(QAbstractItemView.DragDropMode.InternalMove if enabled
                             else QAbstractItemView.DragDropMode.NoDragDrop)

    def set_pages(self, specs):
        self.clear()
        for p in specs:
            self.add_page(p)
        if self.count():
            self.setCurrentRow(0)
        self.changed.emit()

    def add_page(self, page):
        item = QListWidgetItem(page.label)
        item.setData(_ROLE, page)
        item.setFlags(Qt.ItemFlag.ItemIsSelectable | Qt.ItemFlag.ItemIsEnabled | Qt.ItemFlag.ItemIsDragEnabled)
        self.addItem(item)
        self.changed.emit()

    def pages(self):
        return [self.item(i).data(_ROLE) for i in range(self.count())]

    def move_current(self, delta):
        i = self.currentRow()
        if not self.editable or i < 0 or not 0 <= i + delta < self.count():
            return
        item = self.takeItem(i)
        self.insertItem(i + delta, item)
        self.setCurrentItem(item)
        self.changed.emit()

    def remove_current(self):
        i = self.currentRow()
        if not self.editable or i < 0:
            return
        self.takeItem(i)
        self.setCurrentRow(min(i, self.count() - 1))
        self.changed.emit()
        self.acted.emit('已删除这一页，仅影响结果，不修改原文件。')

    def keyPressEvent(self, event):
        if self.editable and event.key() == Qt.Key.Key_Delete:
            self.remove_current()
        elif self.editable and event.modifiers() & Qt.KeyboardModifier.AltModifier and event.key() in (Qt.Key.Key_Up, Qt.Key.Key_Down):
            self.move_current(-1 if event.key() == Qt.Key.Key_Up else 1)
        else:
            super().keyPressEvent(event)

    def dropEvent(self, event):
        # Only move existing items in this view. External drags and drops as children are disabled.
        if self.editable and event.source() is self:
            super().dropEvent(event)
            self.changed.emit()
        else:
            event.ignore()

    def contextMenuEvent(self, event):
        item = self.itemAt(event.pos())
        if not self.editable or item is None:
            return
        self.setCurrentItem(item)
        menu = QMenu(self)
        up, down, delete = (menu.addAction(x) for x in ('上移一页', '下移一页', '删除此页'))
        up.setEnabled(self.currentRow() > 0)
        down.setEnabled(self.currentRow() + 1 < self.count())
        clicked = menu.exec(event.globalPos())
        if clicked is delete: self.remove_current()
        elif clicked is up: self.move_current(-1)
        elif clicked is down: self.move_current(1)


def source_pages(files, mode):
    all_pages = []
    for file in files:
        origin = fingerprint(file)
        if mode == 3:
            from media_tools import open_image
            open_image(file, cap=64)  # Confirm readable, supported and bounded before changing the list.
            all_pages.append(Page(file, 0, origin, 'image'))
        else:
            with open(file, 'rb') as handle:
                reader = PdfReader(handle)
                if reader.is_encrypted:
                    raise ValueError('文件受密码保护，请先解锁：' + Path(file).name)
                count = len(reader.pages)
                if count <= 0:
                    raise ValueError('PDF 里没有可预览的页面。')
                if len(all_pages) + count > _CAP:
                    raise ValueError(f'一次最多处理 {_CAP} 页，请分批选择。')
                all_pages.extend(Page(file, k, origin) for k in range(count))
    return all_pages


def export_pdf_pages(specs, target):
    from contextlib import ExitStack
    from media_tools import atomic_file
    with ExitStack() as stack:
        writer = PdfWriter()
        readers = {}
        for spec in specs:
            require_current(spec)
            if spec.path not in readers:
                readers[spec.path] = PdfReader(stack.enter_context(open(spec.path, 'rb')))
            writer.add_page(readers[spec.path].pages[spec.index])
        buffer = BytesIO()
        writer.write(buffer)
        for spec in specs:
            require_current(spec)
        atomic_file(target, buffer.getvalue())


def install_pdf_previews(app, layout):
    from media_tools import combo, FORMATS, guarded, image_pdf, indices, limited, open_image, safe_save, select
    from native_ui import button, wrap
    panel = QWidget()
    panel.setObjectName('pdf-preview-panel')
    layout.addWidget(panel, 1)
    l = QVBoxLayout(panel)
    l.setContentsMargins(0, 0, 0, 0)
    controls = card(l, '准备文件', '原文件在本机读取，不会被覆盖。', '01  /  操作')
    form = QFormLayout()
    controls.addLayout(form)
    commands = QHBoxLayout()
    controls.addLayout(commands)
    mode = combo(form, '操作', ['合并多份 PDF', '提取与重排页', '拆分为单页', '图片转 PDF'])
    mode.setObjectName('pdf-mode')
    page_numbers = QLineEdit()
    page_numbers.setObjectName('pdf-page-spec')
    page_numbers.setPlaceholderText('例如 1,3,2,4-10')
    spec_row = QWidget()
    sr = QHBoxLayout(spec_row)
    sr.setContentsMargins(0, 0, 0, 0)
    sr.addWidget(page_numbers, 1)
    form.addRow('按页码挑选', spec_row)
    paper = combo(form, '纸张', ['A4 · 自动横竖向', '按图片比例'])
    quality = combo(form, '清晰度', ['较小', '标准', '高清'])
    quality.setCurrentIndex(1)

    split = QSplitter(Qt.Orientation.Horizontal)
    l.addWidget(split, 1)
    before, after = PreviewList(), PreviewList(True)
    before_count, after_count = QLabel(), QLabel()
    for title, view, count in [('操作前 · 原文件', before, before_count), ('操作后 · PDF', after, after_count)]:
        pane = QWidget()
        holder = QVBoxLayout(pane);holder.setContentsMargins(0,0,0,0)
        col = card(holder)
        heading = QHBoxLayout()
        caption = wrap(title, 'ToolTitle')
        count.setObjectName('ToolEyebrow')
        heading.addWidget(caption, 1)
        heading.addWidget(count)
        col.addLayout(heading)
        col.addWidget(view, 1)
        split.addWidget(pane)
    split.setChildrenCollapsible(False)
    split.setSizes([320, 320])
    status = wrap('', 'ToolStatus')
    l.addWidget(status)
    footer = QHBoxLayout();l.addLayout(footer);footer.addStretch()
    files = []

    def counts():
        before_count.setText(f'{before.count()} 页 / 张')
        after_count.setText(f'{after.count()} 页')
        export_button.setEnabled(after.count() > 0 and (mode.currentIndex() != 0 or len(files) >= 2))

    def updating(specs):
        after.blockSignals(True)
        after.set_pages(specs)
        after.blockSignals(False)
        counts()

    def change():
        m = mode.currentIndex()
        for w, visible in [(spec_row, m == 1), (paper, m == 3), (quality, m == 3)]:
            w.setVisible(visible)
            form.labelForField(w).setVisible(visible)
        files.clear()
        before.set_pages([])
        updating([])
        page_numbers.clear()
        after.set_editable(m != 2)
        status.setText('先选择文件。原文件只在本机读取，不会被覆盖。')

    def pick():
        from dataclasses import replace
        m = mode.currentIndex()
        chosen = select(app, '选择文件', multiple=m in (0, 3), pattern=FORMATS if m == 3 else 'PDF (*.pdf)')
        if not chosen:
            return
        chosen = limited(chosen, 30, 125_000_000)
        shown = source_pages(chosen, m)
        files[:] = chosen
        before.set_pages(shown)
        page_numbers.clear()
        props = paper.currentIndex() == 1
        updating([replace(x, mode='paper', proportional=props) for x in shown] if m == 3 else shown)
        if m == 0 and len(files) < 2:
            status.setText('合并时请一次选择至少两份 PDF。')
        elif m == 1:
            status.setText('拖动右侧页面重新排序，右键可删除；双击左侧页面可加入结果。')
        elif m == 2:
            status.setText('右侧每页对应一个单页 PDF 文件。')
        else:
            status.setText('可拖动右侧页面重新排序；导出顺序与右侧一致。')

    def set_numbers():
        if mode.currentIndex() != 1 or not before.count():
            return
        raw = page_numbers.text().strip()
        positions = indices(raw, before.count()) if raw else range(before.count())
        all_sources = before.pages()
        updating([all_sources[i] for i in positions])
        status.setText('已按页码排列。可继续拖动或右键删除。')

    def add_page(item):
        if mode.currentIndex() != 1:
            return
        if after.count() >= _CAP:
            raise ValueError('一次最多导出 1000 页。')
        after.add_page(item.data(_ROLE))
        after.setCurrentRow(after.count() - 1)
        after.scrollToBottom()

    def change_paper():
        from dataclasses import replace
        if mode.currentIndex() == 3 and after.count():
            updating([replace(x, proportional=paper.currentIndex() == 1) for x in after.pages()])

    def export():
        specs = after.pages()
        if not specs:
            raise ValueError('请先在右侧准备要导出的页面。')
        m = mode.currentIndex()
        if m == 2:
            folder = QFileDialog.getExistingDirectory(app, '选择输出文件夹')
            if not folder:
                return
            out = [Path(folder) / f'{Path(spec.path).stem}-第{i+1:03d}页.pdf' for i, spec in enumerate(specs)]
            if any(p.exists() for p in out):
                raise ValueError('输出文件夹中已有同名文件，请选择空目录。')
            for p, spec in zip(out, specs):
                export_pdf_pages([spec], p)
            status.setText(f'已拆分 {len(specs)} 页。')
            return
        target = safe_save(app, '处理结果.pdf', 'PDF (*.pdf)', files)
        if not target:
            return
        if m == 3:
            for p in specs: require_current(p)
            images = [open_image(p.path, 3400) for p in specs]
            for p in specs: require_current(p)
            image_pdf(target, images, paper.currentIndex() == 1, quality.currentIndex())
        else:
            export_pdf_pages(specs, target)
        status.setText(f'已导出 {len(specs)} 页，顺序与右侧预览一致。')

    sr.addWidget(button('应用页码', lambda: guarded(status, set_numbers)))
    page_numbers.returnPressed.connect(lambda: guarded(status, set_numbers))
    pick_button = button('＋ 选择文件', lambda: guarded(status, pick), 'Primary')
    export_button = button('导出结果', lambda: guarded(status, export), 'Primary')
    commands.addWidget(pick_button)
    commands.addStretch(1)
    footer.addWidget(export_button)
    before.itemDoubleClicked.connect(lambda item: guarded(status, lambda: add_page(item)))
    before.changed.connect(counts)
    after.changed.connect(counts)
    after.acted.connect(status.setText)
    mode.currentIndexChanged.connect(change)
    paper.currentIndexChanged.connect(change_paper)
    change()
    return panel
