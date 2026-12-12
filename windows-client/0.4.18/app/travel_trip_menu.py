"""List-level management for trips owned by the current account."""
from PySide6.QtCore import QEvent, QObject, QPoint, Qt
from PySide6.QtGui import QColor, QIcon, QPainter, QPen, QPixmap
from PySide6.QtWidgets import QMenu
from assets import icon

class _TripMenuKeys(QObject):
    def __init__(self,card,open_at):
        super().__init__(card)
        self.card=card;self.open_at=open_at
    def eventFilter(self,target,event):
        if event.type()==QEvent.Type.KeyPress:
            if event.key()==Qt.Key.Key_Menu or (event.key()==Qt.Key.Key_F10 and
                    event.modifiers()==Qt.KeyboardModifier.ShiftModifier):
                self.open_at(self.card.mapToGlobal(QPoint(18,self.card.height()//2)))
                return True
        return super().eventFilter(target,event)

def install_trip_context(card,targets,open_at,title):
    card.setStyleSheet("QWidget#DiscoverCard:focus{border-color:#8a67c7;}")
    card.setFocusPolicy(Qt.FocusPolicy.StrongFocus)
    card.setAccessibleName(title)
    card.setAccessibleDescription('右键或按 Shift+F10 管理行程')
    card.setToolTip('右键管理行程')
    card.menu_keys=_TripMenuKeys(card,open_at)
    for w in [card,*targets]:
        w.setContextMenuPolicy(Qt.ContextMenuPolicy.CustomContextMenu)
        w.customContextMenuRequested.connect(lambda point, item=w:open_at(item.mapToGlobal(point)))
        w.installEventFilter(card.menu_keys)

def _trash(color):
    pic=QPixmap(40,40);pic.setDevicePixelRatio(2);pic.fill(Qt.GlobalColor.transparent)
    p=QPainter(pic);p.setRenderHint(QPainter.RenderHint.Antialiasing)
    p.scale(2,2);p.setPen(QPen(QColor(color),1.45,Qt.PenStyle.SolidLine,Qt.PenCapStyle.RoundCap,Qt.PenJoinStyle.RoundJoin))
    p.drawLine(4,5,16,5);p.drawLine(8,3,12,3)
    p.drawRoundedRect(6,6,8,11,1.5,1.5)
    p.drawLine(9,9,9,14);p.drawLine(11,9,11,14);p.end()
    return QIcon(pic)

def show_trip_context(owner,point,*,on_view,on_share,on_remove,verified,can_share):
    old=getattr(owner,'active_trip_menu',None)
    if old is not None:old.close()
    menu=QMenu(owner);owner.active_trip_menu=menu
    menu.setObjectName('TravelTripMenu');menu.setAccessibleName('行程操作')
    dark=bool(owner.window().property('tongDark'))
    surface,edge,ink,hover,muted=('#271f35','#544168','#f1e9ff','#493469','#a090b6') if dark else (
        '#fffaff','#dfd0f0','#342447','#eee3fa','#8d809d')
    menu.setStyleSheet(f"""QMenu#TravelTripMenu{{background:{surface};border:1px solid {edge};border-radius:10px;padding:5px;}}
    QMenu#TravelTripMenu::item{{background:transparent;color:{ink};padding:8px 20px 8px 31px;border-radius:6px;}}
    QMenu#TravelTripMenu::item:selected{{background:{hover};}}
    QMenu#TravelTripMenu::item:disabled{{color:{muted};}}
    QMenu#TravelTripMenu::separator{{height:1px;background:{edge};margin:4px 5px;}}
    QMenu#TravelTripMenu::icon{{margin-left:7px;}}""")
    color='#dac0ff' if dark else '#6244a7'
    menu.addAction(icon('discover',20,color),'查看行程',on_view)
    share=menu.addAction(icon('travel_share',20,color),'分享行程',on_share);share.setEnabled(verified and can_share)
    menu.addSeparator()
    remove=menu.addAction(_trash('#ff9eb4' if dark else '#b12c49'),'删除整个行程…',on_remove)
    remove.setEnabled(verified)
    def clear():
        if owner.active_trip_menu is menu:owner.active_trip_menu=None
        menu.deleteLater()
    menu.aboutToHide.connect(clear)
    menu.popup(point)
