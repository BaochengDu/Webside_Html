"""Shared native chrome for TongChat-owned secondary windows (no WebView)."""
from PySide6.QtCore import Qt, QSettings
from PySide6.QtWidgets import (QApplication, QDialog, QFrame, QHBoxLayout, QLabel,
    QLineEdit, QMessageBox as _QtMessageBox, QPlainTextEdit, QPushButton, QScrollArea,
    QVBoxLayout, QWidget)
from theme import style

class _Caption(QLabel):
    def mousePressEvent(self,event):
        if event.button()==Qt.MouseButton.LeftButton:
            wh=self.window().windowHandle()
            if wh is not None and wh.startSystemMove():
                event.accept()
                return
        super().mousePressEvent(event)

class Dialog(QDialog):
    def __init__(self,parent=None,*args,**kw):
        super().__init__(parent,*args,**kw)
        self.setObjectName('TongDialog')
        self.setWindowFlag(Qt.WindowType.FramelessWindowHint,True)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground)
        self._chrome=False
        self._allow_caption_close=True
        if parent is None:
            mode=QSettings('TongChat','TongChatNative').value('theme','system')
            dark=mode=='dark' or (mode=='system' and QApplication.styleHints().colorScheme()==Qt.ColorScheme.Dark)
            self.setStyleSheet(style(dark))

    def set_caption_close(self,allowed):
        self._allow_caption_close=bool(allowed)
        if self._chrome:self._close_caption.setEnabled(self._allow_caption_close)

    def _wrap(self):
        if self._chrome:return
        self._chrome=True
        content=QWidget(self)
        content.setObjectName('DialogContent')
        previous=self.layout()
        if previous is not None:
            content.setLayout(previous)
            # Existing form layouts now get comfortable, consistent card margins.
            previous.setContentsMargins(15,10,15,15)
            previous.setSpacing(max(7,previous.spacing()))
        outside=QVBoxLayout(self)
        outside.setContentsMargins(1,1,1,1)
        outside.setSpacing(0)
        frame=QFrame(self)
        frame.setObjectName('DialogFrame')
        outer=QVBoxLayout(frame)
        outer.setContentsMargins(1,1,1,1)
        outer.setSpacing(0)
        head=QWidget(frame)
        head.setObjectName('DialogHeader')
        row=QHBoxLayout(head)
        row.setContentsMargins(15,5,7,5)
        row.setSpacing(8)
        mark=_Caption('✦',head);mark.setObjectName('DialogMark');row.addWidget(mark)
        caption=_Caption(head)
        caption.setObjectName('DialogTitle')
        caption.setTextFormat(Qt.TextFormat.PlainText)
        caption.setText(self.windowTitle())
        self.windowTitleChanged.connect(caption.setText)
        row.addWidget(caption,1)
        x=QPushButton('×',head)
        x.setObjectName('DialogClose')
        x.setAccessibleName('关闭窗口')
        x.setToolTip('关闭')
        x.setFixedSize(31,29)
        x.setAutoDefault(False)
        x.setDefault(False)
        x.setEnabled(self._allow_caption_close)
        x.setCursor(Qt.CursorShape.PointingHandCursor)
        x.clicked.connect(self.reject)
        self._close_caption=x
        row.addWidget(x)
        outer.addWidget(head)
        outer.addWidget(content,1)
        outside.addWidget(frame)

    def showEvent(self,event):
        self._wrap()
        super().showEvent(event)

def _control(text,dialog,role='',*,default=False):
    b=QPushButton(text,dialog)
    if role:b.setObjectName(role)
    b.setAutoDefault(default)
    b.setDefault(default)
    b.setMinimumWidth(82)
    b.setCursor(Qt.CursorShape.PointingHandCursor)
    return b

def _paragraph(text,layout):
    label=QLabel()
    label.setTextFormat(Qt.TextFormat.PlainText)
    label.setText(text)
    label.setWordWrap(True)
    label.setTextInteractionFlags(Qt.TextInteractionFlag.TextSelectableByMouse)
    label.setObjectName('DialogText')
    if len(text)>1100:
        area=QScrollArea()
        area.setWidgetResizable(True)
        area.setWidget(label)
        area.setMinimumHeight(180)
        area.setMaximumHeight(340)
        layout.addWidget(area)
        return None
    layout.addWidget(label)
    return label

class MessageBox:
    """Small QMessageBox-compatible subset; safe default on destructive prompts."""
    StandardButton=_QtMessageBox.StandardButton
    SB=StandardButton

    @classmethod
    def _open(cls,parent,title,text,buttons,defaultButton=None,kind=''):
        d=Dialog(parent)
        d.setWindowTitle(title)
        # Fix the width before Qt asks the wrapping label for its height.
        screen=parent.screen() if parent is not None else QApplication.primaryScreen()
        usable=screen.availableGeometry().width()-40 if screen is not None else 480
        width=max(280,min(480,usable))
        d.setFixedWidth(width)
        layout=QVBoxLayout(d)
        body=_paragraph(str(text),layout)
        layout.addSpacing(4)
        row=QHBoxLayout()
        row.addStretch()
        layout.addLayout(row)
        label,yes=({
            '更新已就绪':('稍后','重启安装'),
            '发现新版本':('稍后','下载更新'),
            '撤回消息':('取消','确认撤回'),
            '删除会话':('取消','删除'),
            '删除本机会话':('取消','删除本机会话'),
            '确认转账':('取消','确认转账'),
            '退出登录':('取消','退出登录'),
        }).get(title,('取消','确定'))
        safe=next((v for v in (cls.SB.Cancel,cls.SB.No,cls.SB.Ok) if buttons & v),cls.SB.NoButton)
        default=defaultButton if defaultButton and buttons & defaultButton else safe
        result=[safe]
        for which,n in ((cls.SB.No,label),(cls.SB.Cancel,'取消'),(cls.SB.Ok,'知道了'),(cls.SB.Yes,yes)):
            if not buttons & which:continue
            role='Primary' if which in (cls.SB.Ok,cls.SB.Yes) else ''
            if which==cls.SB.Yes and title in ('撤回消息','删除会话','删除本机会话'):role='DialogDanger'
            b=_control(n,d,role,default=(which==default))
            def choose(_checked=False,value=which):
                result[0]=value
                d.accept()
            b.clicked.connect(choose)
            row.addWidget(b)
            if which==default:b.setFocus(Qt.FocusReason.OtherFocusReason)
        d._wrap()
        if body is not None:
            # Include outer, frame and content margins after reparenting.
            margins=d.layout().contentsMargins()
            frame=d.findChild(QFrame,'DialogFrame')
            frame_margins=frame.layout().contentsMargins()
            body_margins=layout.contentsMargins()
            inner=width-sum(m.left()+m.right() for m in (margins,frame_margins,body_margins))
            body.ensurePolished()
            body.setMinimumHeight(max(body.sizeHint().height(),body.heightForWidth(inner-4))+4)
        d.adjustSize()
        d.exec()
        return result[0]

    @classmethod
    def question(cls,parent,title,text,buttons=SB.Yes|SB.No,defaultButton=None):
        return cls._open(parent,title,text,buttons,defaultButton)
    @classmethod
    def information(cls,parent,title,text,buttons=SB.Ok,defaultButton=None):
        return cls._open(parent,title,text,buttons,defaultButton)
    @classmethod
    def warning(cls,parent,title,text,buttons=SB.Ok,defaultButton=None):
        return cls._open(parent,title,text,buttons,defaultButton)
    @classmethod
    def critical(cls,parent,title,text,buttons=SB.Ok,defaultButton=None):
        return cls._open(parent,title,text,buttons,defaultButton)

class InputDialog:
    @staticmethod
    def _read(parent,title,description,text,multiline,echo,flags,hints):
        d=Dialog(parent)
        if flags!=Qt.WindowType.Widget:
            d.setWindowFlags(flags|Qt.WindowType.Dialog|Qt.WindowType.FramelessWindowHint)
        d.setWindowTitle(title)
        d.setMinimumWidth(365)
        d.setMaximumWidth(600)
        l=QVBoxLayout(d)
        _paragraph(description,l)
        if multiline:
            field=QPlainTextEdit(text,d)
            field.setMinimumHeight(105)
            value=field.toPlainText
        else:
            field=QLineEdit(text,d)
            field.setEchoMode(echo)
            field.selectAll()
            value=field.text
        field.setInputMethodHints(hints)
        field.setAccessibleName(description)
        l.addWidget(field)
        row=QHBoxLayout();row.addStretch();l.addLayout(row)
        cancel=_control('取消',d);cancel.clicked.connect(d.reject);row.addWidget(cancel)
        ok=_control('确定',d,'Primary',default=True);ok.clicked.connect(d.accept);row.addWidget(ok)
        field.setFocus(Qt.FocusReason.OtherFocusReason)
        accepted=d.exec()==QDialog.DialogCode.Accepted
        return (value(),True) if accepted else ('',False)

    @classmethod
    def getText(cls,parent,title,label,echo=QLineEdit.EchoMode.Normal,text='',flags=Qt.WindowType.Widget,inputMethodHints=Qt.InputMethodHint.ImhNone):
        return cls._read(parent,title,label,text,False,echo,flags,inputMethodHints)

    @classmethod
    def getMultiLineText(cls,parent,title,label,text='',flags=Qt.WindowType.Widget,inputMethodHints=Qt.InputMethodHint.ImhNone):
        return cls._read(parent,title,label,text,True,QLineEdit.EchoMode.Normal,flags,inputMethodHints)
