def style(dark=False):
    p=('#201b2b','#282134','#eae0ff','#b9a8dd','#3e2e57','#3e3551','#332748') if dark else ('#fcfafe','#f6f1fe','#251d37','#716384','#eee4ff','#e8dcef','#fff')
    bg,side,fg,muted,mark,line,pane=p
    voice='#39333f' if dark else '#efedf0'
    thumb='#776593' if dark else '#c8b9d9'
    thumb_hover='#a794c8' if dark else '#a38bc0'
    danger='#ff829b' if dark else '#ac2446'
    return f"""
QWidget {{color:{fg};font-family:'Microsoft YaHei UI','Noto Sans CJK SC';font-size:14px;}}
QMainWindow,#Root,QDialog,QMenu {{background:{bg};}}
#WindowBar {{background:{side};border-bottom:1px solid {line};}}
#WindowName {{font-size:13px;font-weight:650;}}
#ProfileBalance {{background:transparent;border:0;}}
QPushButton#WindowClose {{background:transparent;border:0;padding:0;font-size:16px;}}
QPushButton#WindowClose:hover {{background:#cf3155;color:white;}}
#Rail,#Listing {{background:{side};border-right:1px solid {line};}}
#RightSide,#Chrome {{background:{bg};}}
#WindowControls {{background:{bg};border-bottom-left-radius:8px;}}
QDialog#TongDialog {{background:transparent;}}
#DialogFrame {{background:{pane};border:1px solid {line};border-radius:14px;}}
#DialogHeader {{background:{side};border-top-left-radius:13px;border-top-right-radius:13px;border-bottom:1px solid {line};}}
#DialogTitle {{font-size:16px;font-weight:700;}}
#DialogMark {{color:#7956bb;font-size:17px;}}
#DialogText {{color:{fg};font-size:14px;}}
QPushButton#DialogClose {{border:0;background:transparent;padding:0;font-size:20px;}}
QPushButton#DialogClose:hover {{background:{mark};}}
QPushButton#DialogClose:disabled {{color:{muted};}}
QPushButton#DialogDanger {{font-weight:650;color:{danger};background:{mark};}}
QPushButton#DialogDanger:hover {{border-color:{danger};}}
QProgressBar {{background:{side};border:0;border-radius:5px;min-height:10px;text-align:center;}}
QProgressBar::chunk {{background:{thumb_hover};border-radius:5px;}}
QPlainTextEdit {{background:{pane};border:1px solid {line};border-radius:9px;padding:7px;}}
QScrollBar:vertical {{background:transparent;width:11px;margin:4px 2px;}}
QScrollBar:horizontal {{background:transparent;height:11px;margin:2px 4px;}}
QScrollBar::handle:vertical {{background:{thumb};min-height:30px;border-radius:3px;}}
QScrollBar::handle:horizontal {{background:{thumb};min-width:30px;border-radius:3px;}}
QScrollBar::handle:hover,QScrollBar::handle:pressed {{background:{thumb_hover};}}
QScrollBar::add-line,QScrollBar::sub-line {{width:0;height:0;border:0;background:none;}}
QScrollBar::add-page,QScrollBar::sub-page,QAbstractScrollArea::corner {{background:transparent;}}
#ComposerPanel {{background:{pane};border:1px solid {line};border-radius:10px;}}
#ComposerInput {{border:0;background:{pane};}}
QSplitter::handle:vertical {{background:{line};}}
#ComposerTool {{border:0;background:transparent;padding:1px;}}
#ComposerTool:hover {{background:{mark};}}
#FailedMessage {{background:#d62849;color:white;border:0;border-radius:13px;padding:0;font-weight:800;}}
#PageHeader {{border-bottom:1px solid {line};}}
QPushButton {{background:{bg};border:1px solid {line};border-radius:9px;padding:7px 11px;}}
QPushButton:hover {{background:{mark};}}
QPushButton:disabled {{color:{muted};}}
QPushButton#RailIcon,QPushButton#ChromeButton {{border:0;background:transparent;padding:0;}}
QPushButton#RailIcon:hover,QPushButton#ChromeButton:hover,QPushButton#RailIcon:checked {{background:{mark};}}
QPushButton#Primary {{background:#ffe58c;color:#332540;border:1px solid #e6cc73;font-weight:600;}}
QPushButton#Avatar {{background:{mark};border:0;border-radius:10px;padding:0;font-weight:650;font-size:18px;}}
QPushButton#Row {{background:transparent;border:0;text-align:left;padding:0;}}
QPushButton#Row:hover,QPushButton#Row:checked {{background:{mark};}}
QLineEdit,QTextEdit,QSpinBox,QComboBox {{background:{pane};border:1px solid {line};border-radius:9px;padding:7px;color:{fg};}}
QScrollArea {{border:0;background:transparent;}}
#Canvas {{background:transparent;}}
#Title {{font-size:24px;font-weight:700;}}
#PaneTitle {{font-size:18px;font-weight:650;}}
#Muted {{color:{muted};font-size:12px;}}
QLabel#SiteOwnerBadge {{background:#d60b39;color:#ffffff;border-radius:8px;padding:3px 9px;font-size:13px;font-weight:800;}}
QLabel#MembershipBadge {{background:transparent;color:{muted};border:1px solid {line};border-radius:8px;padding:2px 6px;font-size:11px;font-weight:600;}}
#BubbleIn,#BubbleOut,#Card {{border-radius:12px;}}
#BubbleIn,#Card {{background:{pane};border:1px solid {line};}}
#BubbleOut {{background:{mark};}}
QPushButton#AvatarVoicePlay,QWidget#AvatarVoiceTranscript {{background:{voice};border:0;border-radius:8px;}}
QPushButton#AvatarVoicePlay {{padding:3px 11px;}}
QPushButton#AvatarVoicePlay:hover {{background:{mark};}}
QPushButton#AvatarVoiceToggle {{background:{voice};border:1px solid transparent;border-radius:12px;padding:0;font-size:12px;}}
QPushButton#AvatarVoiceToggle:hover,QPushButton#AvatarVoiceToggle:checked {{background:{voice};border-color:{line};}}
#Badge {{background:#ed4264;color:white;font-size:12px;font-weight:700;border-radius:9px;padding:0px 4px;}}
#Coin {{background:#ffedac;border:1px solid #dec277;border-radius:12px;}}
#Coin QLabel {{color:#503a19;}}
"""
