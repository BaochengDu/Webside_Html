from pathlib import Path

def style(dark=False):
    p=('#201b2b','#282134','#eae0ff','#b9a8dd','#3e2e57','#3e3551','#332748') if dark else ('#fcfafe','#f6f1fe','#251d37','#716384','#eee4ff','#e8dcef','#fff')
    bg,side,fg,muted,mark,line,pane=p
    voice='#39333f' if dark else '#efedf0'
    thumb='#776593' if dark else '#c8b9d9'
    thumb_hover='#a794c8' if dark else '#a38bc0'
    danger='#ff829b' if dark else '#ac2446'
    accent='#d1bbff' if dark else '#6543a2'
    accent_edge='#ad8ce4' if dark else '#916cc2'
    shallow='#2d253d' if dark else '#f8f4fd'
    paths=(Path(__file__).resolve().parent/'chrome_assets').as_posix()
    variant='dark' if dark else 'light'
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
QToolTip {{background:{pane};color:{fg};border:1px solid {line};padding:5px 7px;}}
QSlider::groove:horizontal {{height:5px;background:{line};border-radius:2px;}}
QSlider::sub-page:horizontal {{background:{accent_edge};border-radius:2px;}}
QSlider::handle:horizontal {{width:12px;margin:-5px 0;background:{pane};border:2px solid {accent_edge};border-radius:7px;}}
QSlider::handle:horizontal:hover {{border-color:{accent};}}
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
QPushButton:focus,QToolButton:focus {{border-color:{accent_edge};}}
QPushButton:pressed {{background:{line};}}
QPushButton#Primary:hover {{background:#ffda69;}}
QPushButton#Primary:pressed {{background:#efc759;}}
QPushButton#Primary:disabled {{background:{shallow};color:{muted};border-color:{line};}}
QPushButton#RailIcon,QPushButton#ChromeButton {{border:0;background:transparent;padding:0;}}
QPushButton#RailIcon:hover,QPushButton#ChromeButton:hover,QPushButton#RailIcon:checked {{background:{mark};}}
QPushButton#Primary {{background:#ffe58c;color:#332540;border:1px solid #e6cc73;font-weight:600;}}
QPushButton#Avatar {{background:{mark};border:0;border-radius:10px;padding:0;font-weight:650;font-size:18px;}}
QPushButton#Row {{background:transparent;border:0;text-align:left;padding:0;}}
QPushButton#Row:hover,QPushButton#Row:checked {{background:{mark};}}
QLineEdit,QTextEdit,QSpinBox,QComboBox {{background:{pane};border:1px solid {line};border-radius:9px;padding:7px;color:{fg};}}
QLineEdit:focus,QTextEdit:focus,QPlainTextEdit:focus,QSpinBox:focus,QDoubleSpinBox:focus,QComboBox:focus {{border-color:{accent_edge};}}
QSpinBox,QDoubleSpinBox,QComboBox {{background:{pane};border:1px solid {line};border-radius:10px;color:{fg};padding:7px 28px 7px 9px;min-height:18px;}}
QComboBox:hover,QSpinBox:hover,QDoubleSpinBox:hover {{border-color:{accent_edge};}}
QComboBox::drop-down {{subcontrol-origin:padding;subcontrol-position:top right;width:27px;border:0;background:transparent;}}
QComboBox::down-arrow,QSpinBox::down-arrow,QDoubleSpinBox::down-arrow {{image:url("{paths}/down-{variant}.svg");width:12px;height:12px;}}
QSpinBox::up-arrow,QDoubleSpinBox::up-arrow {{image:url("{paths}/up-{variant}.svg");width:12px;height:12px;}}
QAbstractSpinBox::up-button,QAbstractSpinBox::down-button {{subcontrol-origin:border;width:24px;border:0;background:transparent;}}
QAbstractSpinBox::up-button:hover {{background:{mark};border-top-right-radius:9px;}}
QAbstractSpinBox::down-button:hover {{background:{mark};border-bottom-right-radius:9px;}}
QComboBox QAbstractItemView {{background:{pane};border:1px solid {line};border-radius:8px;padding:4px;selection-background-color:{mark};selection-color:{fg};outline:0;}}
QComboBox QAbstractItemView::item {{padding:6px 9px;min-height:20px;border-radius:5px;}}
QComboBox QAbstractItemView::item:hover {{background:{mark};}}
QCheckBox,QRadioButton {{spacing:9px;}}
QCheckBox::indicator,QRadioButton::indicator {{width:18px;height:18px;border:1px solid {accent_edge};border-radius:5px;background:{pane};}}
QCheckBox::indicator:checked {{border:1px solid #7851b5;background:#7851b5;image:url("{paths}/check.svg");}}
QCheckBox::indicator:hover,QRadioButton::indicator:hover {{border-color:{accent};}}
QRadioButton::indicator {{border-radius:9px;}}
QRadioButton::indicator:checked {{background:#7851b5;image:url("{paths}/dot.svg");}}
QCheckBox#SettingToggle::indicator {{width:42px;height:23px;border:0;border-radius:0;background:transparent;image:url("{paths}/switch-off-{variant}.svg");}}
QCheckBox#SettingToggle::indicator:checked {{image:url("{paths}/switch-on.svg");}}
QTabWidget::pane {{border:1px solid {line};border-radius:12px;background:{pane};top:4px;}}
QTabBar::tab {{background:{shallow};color:{muted};border:1px solid {line};border-radius:9px;padding:8px 15px;margin-right:7px;}}
QTabBar::tab:selected {{background:{mark};color:{accent};border-color:{accent_edge};font-weight:650;}}
QTabBar::tab:hover:!selected {{background:{mark};color:{fg};}}
QListWidget,QTableWidget,QTreeWidget {{background:{pane};border:1px solid {line};border-radius:10px;outline:0;alternate-background-color:{shallow};selection-background-color:{mark};selection-color:{fg};}}
QListWidget::item,QTreeWidget::item {{min-height:24px;padding:4px 7px;border-radius:6px;}}
QListWidget::item:hover,QTreeWidget::item:hover {{background:{shallow};}}
QListWidget::item:selected,QTreeWidget::item:selected {{background:{mark};color:{fg};}}
QTableView {{gridline-color:{line};}}
QHeaderView {{background:{side};border:0;}}
QHeaderView::section {{background:{side};color:{muted};padding:7px 9px;border:0;border-bottom:1px solid {line};font-weight:650;}}
QScrollArea {{border:0;background:transparent;}}
#Canvas {{background:transparent;}}
#Title {{font-size:24px;font-weight:700;}}
QWidget#ToolCard,QWidget#SettingCard,QWidget#DiscoverCard {{background:{pane};border:1px solid {line};border-radius:15px;}}
QWidget#DiscoverHero {{background:{mark};border:1px solid {line};border-radius:17px;}}
QLabel#DiscoverTitle {{font-size:26px;font-weight:750;}}
QLabel#ToolTitle {{font-size:19px;font-weight:720;}}
QLabel#ToolEyebrow {{color:{accent};font-size:12px;font-weight:700;}}
QLabel#ToolStatus {{color:{muted};background:{shallow};border-radius:8px;padding:6px 9px;}}
QWidget#ToolEmpty {{color:{muted};background:{shallow};border:1px dashed {line};border-radius:13px;}}
QLabel#SettingsTitle {{font-size:16px;font-weight:700;}}
QFrame#SettingsRule {{background:{line};border:0;max-height:1px;}}
QPushButton#SettingsLink {{background:{shallow};border-color:transparent;text-align:left;}}
QPushButton#SettingsLink:hover,QPushButton#SettingsLink:focus {{background:{mark};border-color:{accent_edge};}}
QPushButton#SettingsDanger {{background:{shallow};border-color:transparent;color:{danger};text-align:left;}}
QPushButton#SettingsDanger:hover,QPushButton#SettingsDanger:focus {{border-color:{danger};}}
QPushButton#DiscoverOpen {{background:{mark};color:{accent};border:none;font-weight:650;text-align:left;}}
QPushButton#DiscoverOpen:hover,QPushButton#DiscoverOpen:focus {{background:{line};}}
QWidget#DiscoverRow {{background:{pane};border:1px solid {line};border-radius:12px;}}
QListWidget#NavigationList::item:selected,QListWidget#NavigationList::item:hover {{background:{mark};border-radius:12px;}}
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
