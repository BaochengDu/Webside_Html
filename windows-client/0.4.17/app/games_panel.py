"""Native game lobby, play controls and the shared website leaderboard."""
import json
from PySide6.QtCore import Qt, QSettings, QTimer, QRectF, QPointF, QEvent
from PySide6.QtGui import QKeySequence, QColor, QPainter, QPainterPath, QPolygonF, QPen, QFont
from PySide6.QtWidgets import (
    QFrame, QHBoxLayout, QLabel, QPushButton, QComboBox, QGridLayout, QVBoxLayout,
    QStackedWidget, QScrollArea, QWidget, QCheckBox, QDialog, QDialogButtonBox, QKeySequenceEdit,
)
from games import Board, NAMES as ARCADE_NAMES, ARROWS, WASD
from sudoku_native import SudokuPanel, legal_puzzle, local_puzzle

NAMES = {**ARCADE_NAMES, 'sudoku': '数独'}
from discover_chrome import is_dark
from dialog_chrome import Dialog as QDialog

LABELS = {
 'thunder': ('01 / THUNDER', '✈', '驾驶战机，躲避火力并迎战一波波敌机。', '#7cceff'),
 'snake': ('02 / SNAKE', '●', '吃果子变长，别撞墙或撞到自己。', '#79dcb1'),
 'blocks': ('03 / BLOCKS', '▚', '旋转与堆叠，下落的方块排满一行就能消除。', '#c5a8ff'),
 'bricks': ('04 / BRICKS', '▰', '用挡板接住小球，清空五排彩色砖块。', '#ff94b7'),
 'merge': ('05 / MERGE', '▦', '滑动合并相同数字，试试拼出 2048。', '#ffed96'),
 'sudoku': ('06 / SUDOKU', '▦', '填满九宫格，简单 100、普通 200、困难 300 分。', '#f9d88a'),
}
GAMES_CSS = """
QWidget#ArcadePane {background:#faf6ff;border-radius:12px}
QWidget#ArcadePlay {background:#eadffd;border-radius:18px}
QLabel#ArcPlayTitle {color:#211b35;font-size:21px;font-weight:900}
QLabel#ArcPlayLabel,QCheckBox {color:#423057}
QLabel#ArcEyebrow {color:#5733c6;font-size:12px;font-weight:800}
QLabel#ArcTitle {color:#211b35;font-size:28px;font-weight:900}
QLabel#ArcDescription {color:#554664;font-size:13px}
QLabel#ArcMedal {color:#5733c6;font-size:17px;font-weight:800}
QLabel#ArcRankName {color:#211b35;font-size:14px;font-weight:800}
QLabel#ArcPosition {color:#6e4fab;font-size:17px;font-weight:900}
QLabel#ArcScore {color:#48358c;font-size:21px;font-weight:800}
QLabel#ArcStat {color:#211b35;font-size:18px;font-weight:900}
QFrame#ArcHero {background:qlineargradient(x1:0,y1:0,x2:1,y2:.7,stop:0 #fbefa8,stop:.52 #f6edff,stop:1 #e0d1fe);border:1px solid #d8c7f1;border-radius:18px}
QFrame#ArcEntry {background:#e6d9fd;border:1px solid #d8c7f1;border-radius:14px}
QFrame#ArcChampion {background:#fff1b6;border:1px solid #e3cd85;border-radius:18px}
QPushButton#ArcProfile {color:#211b35;font-weight:800;text-align:left;padding:3px;border:0;background:transparent}
QPushButton#ArcProfile:hover {background:#eee4fd}
QFrame#ArcPodium {background:#f1e8ff;border:1px solid #987cc7;border-radius:18px}
QFrame#ArcRow {background:#fdfbff;border:1px solid #ddd3ee;border-radius:11px}
QPushButton#ArcGo {background:#ffe794;color:#281f3d;border:none;border-radius:9px;padding:7px 13px;font-weight:800}
QPushButton#ArcGo:hover {background:#fff3b9}
QPushButton#ArcBasic {background:#fdfbff;color:#2e2251;border:1px solid #b4a1d1;border-radius:8px;padding:6px 10px;font-weight:700}
QPushButton#ArcBasic:hover {background:#eee4fd}
QPushButton#ArcBasic:disabled {color:#9a8cb5}

"""

_DARK_COLORS = {
    '#faf6ff':'#241d30','#eadffd':'#2c223a','#211b35':'#f0e6ff',
    '#423057':'#dac9f0','#5733c6':'#d4b7fb','#554664':'#c2b0d5',
    '#6e4fab':'#d3aefb','#48358c':'#d6c4fe','#fbefa8':'#453948',
    '#f6edff':'#372b49','#e0d1fe':'#322346','#d8c7f1':'#58446e',
    '#e6d9fd':'#342747','#fff1b6':'#503d33','#e3cd85':'#796044',
    '#f1e8ff':'#362943','#987cc7':'#795c9a','#fdfbff':'#31263f',
    '#ddd3ee':'#554567','#2e2251':'#ebdefe','#b4a1d1':'#725a8d',
    '#eee4fd':'#49365f','#9a8cb5':'#a894bc',
}
_ENTRY = {'thunder':('#e6d9fd','#3b2a54'),'snake':('#def4e5','#233f3b'),
          'blocks':('#ffe2ee','#4b2d45'),'bricks':('#fff1b6','#4c3b30'),
          'merge':('#deedff','#253a53'),'sudoku':('#ffecd9','#4c3636')}


def pane(name=''):
    w=QWidget()
    if name:w.setObjectName(name)
    return w

def frame(name):
    w=QFrame()
    w.setObjectName(name)
    return w

def label(text='', name='ArcDescription'):
    w=QLabel(text);w.setObjectName(name)
    w.setTextFormat(Qt.TextFormat.PlainText)
    return w

def button(text, click, primary=False):
    w=QPushButton(text);w.setCursor(Qt.CursorShape.PointingHandCursor)
    w.setObjectName('ArcGo' if primary else 'ArcBasic')
    w.clicked.connect(click)
    return w

def clear(layout):
    while layout.count():
        child=layout.takeAt(0)
        if child.widget():child.widget().deleteLater()
        elif child.layout():clear(child.layout())


class GameMark(QWidget):
    """Site icon geometry drawn with Qt, never via a web view."""
    def __init__(self,k):
        super().__init__()
        self.key=k;self.setFixedSize(50,50)
        self.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)

    def paintEvent(self,_):
        p=QPainter(self);p.setRenderHint(QPainter.RenderHint.Antialiasing)
        p.setPen(Qt.PenStyle.NoPen);p.setBrush(QColor('#282043'))
        p.drawRoundedRect(QRectF(0,0,50,50),12,12)
        p.translate(5,5);p.scale(.625,.625)
        def box(x,y,w,h,c,r=0):
            p.setPen(Qt.PenStyle.NoPen);p.setBrush(QColor(c));p.drawRoundedRect(QRectF(x,y,w,h),r,r)
        def dot(x,y,r,c):
            p.setPen(Qt.PenStyle.NoPen);p.setBrush(QColor(c));p.drawEllipse(QPointF(x,y),r,r)
        def poly(points,c):
            p.setPen(Qt.PenStyle.NoPen);p.setBrush(QColor(c));p.drawPolygon(QPolygonF([QPointF(x,y) for x,y in points]))
        if self.key=='thunder':
            poly(((32,5),(56,53),(39,46),(32,56),(25,46),(8,53)),'#b397ff')
            poly(((26,52),(32,63),(38,52)),'#ffed96')
        elif self.key=='snake':
            route=QPainterPath(QPointF(12,48));route.lineTo(34,48);route.lineTo(34,18);route.lineTo(45,18)
            p.setPen(QPen(QColor('#79dcb1'),10,Qt.PenStyle.SolidLine,Qt.PenCapStyle.RoundCap,Qt.PenJoinStyle.RoundJoin));p.drawPath(route)
            dot(47,18,8,'#79dcb1');dot(50,16,1.6,'#211b35');dot(50,46,6,'#ff94a8')
        elif self.key=='blocks':
            for x,y in ((10,9),(26,9),(26,25),(42,25),(10,41),(26,41),(42,41)):
                box(x,y,14,14,'#ffadce' if y<41 else '#8f8cf8')
        elif self.key=='bricks':
            for x,y,c in ((8,12,'#ffb77f'),(33,12,'#ffb77f'),(15,24,'#ffe49b')):box(x,y,22,9,c,2)
            dot(40,41,4,'#ffffff');box(16,51,28,6,'#b397ff',3)
        elif self.key=='sudoku':
            for r in range(3):
                for c in range(3):
                    box(9+c*16,9+r*16,13,13,'#ffed96' if (r,c) in ((0,0),(1,2),(2,1)) else '#bda4f4',2)
        else:
            box(8,8,48,48,'#ffed96',8)
            f=QFont();f.setPixelSize(17);f.setBold(True);p.setFont(f)
            p.setPen(QColor('#261b43'));p.drawText(QRectF(8,8,48,48),Qt.AlignmentFlag.AlignCenter,'2048')

class ArcadePanel(QWidget):
    def __init__(self, app):
        super().__init__()
        self.app=app
        self.setObjectName('ArcadePane')
        self.entries={}
        self.settings=QSettings('Bowen','TongChatArcade')
        self.keys=list(NAMES)
        self.game='thunder'
        self.round=None
        self.rank_generation=0
        self.rank_return='lobby'
        self.pages={}
        self.rank_cache={}
        self.boards={}
        outer=QVBoxLayout(self);outer.setContentsMargins(0,0,0,0)
        self.stack=QStackedWidget();outer.addWidget(self.stack)
        self.build_lobby()
        self.build_play()
        self.build_sudoku()
        self.build_ranks()
        self.go('lobby')
        self.apply_visual_theme()
        app.installEventFilter(self)

    def eventFilter(self, watched, event):
        if watched is self.app and event.type()==QEvent.Type.DynamicPropertyChange and event.propertyName()==b'tongDark':
            self.apply_visual_theme()
        elif watched is getattr(self,'lobby_viewport',None) and event.type()==QEvent.Type.Resize:
            self.layout_lobby(event.size().width() >= 550)
        return super().eventFilter(watched,event)

    def apply_visual_theme(self):
        dark=is_dark(self.app)
        css=GAMES_CSS
        if dark:
            import re
            css=re.sub(r'#[0-9a-f]{6}\b',lambda m:_DARK_COLORS.get(m[0],m[0]),css)
        self.setStyleSheet(css)
        if hasattr(self,'sudoku'):self.sudoku.apply_visual_theme(dark)
        for key,entry in self.entries.items():
            entry.setStyleSheet('QFrame#ArcEntry {background:'+_ENTRY[key][int(dark)]+'}')

    def make_page(self, key):
        w=pane('ArcadePane');l=QVBoxLayout(w);l.setContentsMargins(3,3,3,3);l.setSpacing(9)
        self.pages[key]=w;self.stack.addWidget(w)
        return l

    def go(self, key):
        self.stack.setCurrentWidget(self.pages[key])

    def build_lobby(self):
        l=self.make_page('lobby')
        scroll=QScrollArea();scroll.setWidgetResizable(True);scroll.setFrameShape(QFrame.Shape.NoFrame)
        root=pane('ArcadePane');column=QVBoxLayout(root);column.setContentsMargins(0,0,4,0)
        scroll.setWidget(root);l.addWidget(scroll,1)
        hero=frame('ArcHero');h=QVBoxLayout(hero);h.setContentsMargins(20,13,20,14)
        h.addWidget(label('BOWEN / MINI ARCADE','ArcEyebrow'));h.addWidget(label('小游戏试玩','ArcTitle'))
        lead=QHBoxLayout();blurb=label('选一款马上开玩。登录后，最高分同步至站内排行榜。')
        blurb.setWordWrap(True);lead.addWidget(blurb,1)
        lead.addWidget(button('站内排行榜 →',lambda:self.rank('lobby'),True));h.addLayout(lead);column.addWidget(hero)
        grid=QGridLayout();grid.setSpacing(9);self.lobby_grid=grid;self.lobby_wide=None
        for i,(k,title) in enumerate(NAMES.items()):
            tag,icon,hint,accent=LABELS[k]
            card=frame('ArcEntry');row=QHBoxLayout(card);row.setContentsMargins(12,12,12,12)
            self.entries[k]=card
            row.addWidget(GameMark(k))
            copy=QVBoxLayout();copy.addWidget(label(tag,'ArcEyebrow'));copy.addWidget(label(title,'ArcRankName'))
            desc=label(hint);desc.setWordWrap(True);copy.addWidget(desc);row.addLayout(copy,1)
            row.addWidget(button('开玩 ↗',lambda checked=False,k=k:self.select_game(k),True))
        self.layout_lobby(False)
        self.lobby_viewport=scroll.viewport();self.lobby_viewport.installEventFilter(self)
        column.addLayout(grid);column.addStretch(1)

    def layout_lobby(self, wide):
        if wide==self.lobby_wide:return
        self.lobby_wide=wide
        grid=self.lobby_grid
        for i,entry in enumerate(self.entries.values()):
            grid.removeWidget(entry)
            if not wide:grid.addWidget(entry,i,0)
            elif i==0:grid.addWidget(entry,0,0,1,2)
            else:grid.addWidget(entry,1+(i-1)//2,(i-1)%2)
        grid.setColumnStretch(0,1);grid.setColumnStretch(1,int(wide))
        grid.setColumnMinimumWidth(1,0)

    def build_play(self):
        outer=self.make_page('play')
        view=QScrollArea();view.setWidgetResizable(True);view.setFrameShape(QFrame.Shape.NoFrame)
        outer.addWidget(view,1)
        play_body=pane('ArcadePlay');view.setWidget(play_body);l=QVBoxLayout(play_body)
        l.setContentsMargins(12,9,12,9)
        top=QHBoxLayout();top.addWidget(button('‹ 返回',self.leave_game))
        self.title=label('','ArcPlayTitle');self.title.setWordWrap(True);top.addWidget(self.title,1)
        top.addWidget(button('排行榜',lambda:self.rank('play')))
        self.pause=button('暂停',lambda:self.boards[self.game].toggle_pause())
        self.pause.setEnabled(False);top.addWidget(self.pause)
        self.finish_btn=button('结算',lambda:self.boards[self.game].finish('本局已结算。')); 
        self.start=button('开始',self.start_round,True);top.addWidget(self.start);l.addLayout(top)
        ho=QHBoxLayout()
        extra=QHBoxLayout();extra.addWidget(self.finish_btn)
        self.layout=QComboBox();self.layout.addItems(['方向键','WASD','自定义'])
        self.layout.setCurrentIndex(self.settings.value('layout',0,int));self.layout.currentIndexChanged.connect(self.apply_controls)
        ho.addWidget(label('电脑按键','ArcPlayLabel'));ho.addWidget(self.layout)
        self.edit_keys=button('设置按键',self.custom_key_dialog);ho.addWidget(self.edit_keys)
        self.maps=QComboBox();self.maps.addItems(['小地图','中地图','大地图'])
        self.maps.setCurrentIndex(self.settings.value('map',1,int));extra.addWidget(self.maps)
        self.speeds=QComboBox();self.speeds.addItems(['慢','正常','快','疯狂'])
        self.speeds.setCurrentIndex(self.settings.value('speed',1,int));extra.addWidget(self.speeds)
        self.sound=QCheckBox('音效');self.sound.setChecked(self.settings.value('sfx',True,bool));self.sound.toggled.connect(self.apply_controls);extra.addWidget(self.sound)
        self.bgm=QCheckBox('音乐');self.bgm.setChecked(self.settings.value('music',True,bool));self.bgm.toggled.connect(self.apply_controls);extra.addWidget(self.bgm)
        self.motion=QCheckBox('减少动画');self.motion.setChecked(self.settings.value('reduce-motion',False,bool))
        self.motion.toggled.connect(self.apply_controls);extra.addWidget(self.motion)
        ho.addStretch(1);l.addLayout(ho)
        extra.addStretch(1);l.addLayout(extra)
        self.play_stack=QStackedWidget()
        for key in ARCADE_NAMES:
            b=Board(key);self.boards[key]=b;self.play_stack.addWidget(b)
            b.scored.connect(lambda points,k=key:self.scored(k,points))
            b.result.connect(lambda points,k=key:self.submit(k,points))
            b.noted.connect(lambda note,k=key:self.note(k,note))
            b.paused_changed.connect(lambda paused,k=key:self.paused_changed(k,paused))
        l.addWidget(self.play_stack,1)
        self.control_widgets={}
        controls=QHBoxLayout()
        for action,name in [(0,'←'),(2,'↑'),(3,'↓'),(1,'→'),(4,'直落')]:
            b=button(name,lambda checked=False,i=action:self.board_input(i))
            self.control_widgets[action]=b
            controls.addWidget(b,1)
        l.addLayout(controls)
        footer=frame('ArcHero');row=QHBoxLayout(footer);row.setContentsMargins(14,4,14,4)
        self.score=label('0 分','ArcStat');self.best=label('最高 0 分','ArcEyebrow')
        self.note_text=label();self.note_text.setWordWrap(True)
        row.addWidget(self.score);row.addWidget(self.best);row.addWidget(self.note_text,1);l.addWidget(footer)
        self.rank_status=label('','ArcPlayLabel');self.rank_status.setWordWrap(True);l.addWidget(self.rank_status)

    def build_sudoku(self):
        outer=self.make_page('sudoku')
        view=QScrollArea();view.setWidgetResizable(True);view.setFrameShape(QFrame.Shape.NoFrame)
        outer.addWidget(view,1)
        area=pane('ArcadePlay');view.setWidget(area);body=QVBoxLayout(area)
        body.setContentsMargins(10,8,10,10)
        top=QHBoxLayout();top.addWidget(button('‹ 返回',self.leave_game))
        top.addWidget(label('数独','ArcPlayTitle'),1)
        top.addWidget(button('排行榜',lambda:self.rank('sudoku')))
        body.addLayout(top)
        self.sudoku=SudokuPanel(self.settings,is_dark(self.app))
        self.boards['sudoku']=self.sudoku
        self.sudoku.start_requested.connect(self.start_sudoku)
        self.sudoku.completed.connect(self.finish_sudoku)
        body.addWidget(self.sudoku)
        self.sudoku_best=label('最高 0 分','ArcStat')
        self.sudoku_rank_status=label('','ArcPlayLabel');self.sudoku_rank_status.setWordWrap(True)
        body.addWidget(self.sudoku_best)
        body.addWidget(self.sudoku_rank_status)
        body.addStretch(1)

    def start_sudoku(self):
        k='sudoku';owner=self.owner();level=self.sudoku.selected_difficulty()
        self.sudoku.prepare(level)
        self.sudoku_rank_status.clear()
        round={'key':k,'owner':owner,'ticket':None,'waiting':bool(owner),'submitted':False}
        self.round=round
        if not owner:
            self.sudoku.start(local_puzzle(level),False)
            self.sudoku_rank_status.setText('登录后可同步成绩。')
            return
        def ready(d,e):
            if self.round is not round or self.owner()!=owner or not round['waiting']:return
            round['waiting']=False
            puzzle=d.get('puzzle') if isinstance(d,dict) else None
            if e or not isinstance(d,dict) or not d.get('ticket') or not legal_puzzle(puzzle):
                self.sudoku.start(local_puzzle(level),False)
                self.sudoku_rank_status.setText('排行榜暂不可用，本局仅记录到这台电脑。')
                return
            round['ticket']=d['ticket']
            try:best=int(d.get('best') or 0)
            except (TypeError,ValueError):best=0
            self.sudoku_best.setText(f'最高 {max(self.local_best(k),best):,} 分')
            self.sudoku.start(puzzle,True)
        QTimer.singleShot(6500,self,lambda:ready(None,TimeoutError()))
        self.app.job(lambda:self.app.api.call('/api/game-rank',body={'action':'start','game':k,'difficulty':level}),ready,'view')

    def finish_sudoku(self,board,points):
        if self.game!='sudoku' or not self.round:return
        k='sudoku'
        if points>self.local_best(k):
            self.settings.setValue('best/'+(self.owner() or '_guest')+'/'+k,points)
            self.sudoku_best.setText(f'最高 {points:,} 分')
        self.round.update(board=board,points=points)
        self.maybe_submit(self.round)

    def hideEvent(self,e):
        game=self.boards.get(self.game)
        if game and game.running and not game.paused:game.toggle_pause()
        super().hideEvent(e)

    def select_game(self,k):
        if self.round:self.boards[self.game].cancel()
        self.round=None;self.game=k
        board=self.boards[k]
        if k=='sudoku':
            self.sudoku_best.setText(f'最高 {self.local_best(k):,} 分')
            self.go('sudoku')
            self.start_sudoku()
            return
        self.title.setText(NAMES[k])
        self.play_stack.setCurrentWidget(board)
        self.maps.setVisible(k=='thunder');self.speeds.setVisible(k=='thunder')
        self.maps.setEnabled(True);self.speeds.setEnabled(True)
        self.motion.setVisible(k=='merge')
        self.finish_btn.setVisible(k=='merge');self.finish_btn.setEnabled(False)
        self.control_widgets[2].setText('旋转' if k=='blocks' else '↑')
        self.control_widgets[4].setText('发球' if k=='bricks' else '直落')
        for i,b in self.control_widgets.items():
            b.setVisible(k!='thunder' and (i in (0,1,4) if k=='bricks' else i!=4 or k=='blocks'))
            b.setEnabled(False)

        self.sound.setVisible(k=='thunder');self.bgm.setVisible(k=='thunder')
        self.score.setText('0 分');self.best.setText('最高 '+f'{self.local_best(k):,}'+' 分')
        self.note_text.setText('前 2 秒 10 分，此后每满 0.5 秒少 1 分。' if k=='snake' else LABELS[k][2])
        self.rank_status.clear()
        self.pause.setEnabled(False);self.pause.setText('暂停');self.start.setText('开始')
        self.apply_controls();self.go('play')
        if board.audio:board.audio.preload()

    def local_best(self,k):
        owner=self.owner() or '_guest'
        return self.settings.value('best/'+owner+'/'+k,0,int)

    def owner(self):
        return (self.app.owner or {}).get('username')

    def selected_keys(self):
        index=self.layout.currentIndex()
        if index!=2:return WASD if index==1 else ARROWS
        return tuple(self.settings.value('direction/'+str(i),k,int) for i,k in enumerate(WASD))

    def custom_key_dialog(self):
        dlg=QDialog(self);dlg.setWindowTitle('自定义电脑按键')
        lay=QVBoxLayout(dlg)
        grid=QGridLayout();lay.addLayout(grid)
        current=self.selected_keys();fields=[]
        for i,name in enumerate(('左','右','上','下')):
            e=QKeySequenceEdit(QKeySequence(current[i]));e.setMaximumSequenceLength(1)
            fields.append(e);grid.addWidget(QLabel(name),i,0);grid.addWidget(e,i,1)
        hint=QLabel('点击输入框后按键。方向键不能相同，也不能设置为暂停或落下键。');hint.setWordWrap(True);lay.addWidget(hint)
        bb=QDialogButtonBox(QDialogButtonBox.StandardButton.Ok|QDialogButtonBox.StandardButton.Cancel)
        def save():
            values=[]
            for e in fields:
                seq=e.keySequence()
                part=seq[0] if seq.count()==1 else None
                if not part or part.keyboardModifiers()!=Qt.KeyboardModifier.NoModifier:
                    hint.setText('请为每个方向选择一个不带修饰键的键。');return
                values.append(int(part.key()))
            if len(set(values))!=4 or any(v in (int(Qt.Key.Key_Escape),int(Qt.Key.Key_P),int(Qt.Key.Key_Space),int(Qt.Key.Key_unknown)) for v in values):
                hint.setText('四个方向须使用不同按键，且不能使用 Esc、P 或空格。');return
            for i,key in enumerate(values):self.settings.setValue('direction/'+str(i),key)
            self.layout.setCurrentIndex(2)
            self.apply_controls();dlg.accept()
        bb.accepted.connect(save);bb.rejected.connect(dlg.reject);lay.addWidget(bb)
        dlg.exec()

    def apply_controls(self,*_):
        self.settings.setValue('layout',self.layout.currentIndex())
        self.settings.setValue('reduce-motion',self.motion.isChecked())
        self.settings.setValue('sfx',self.sound.isChecked())
        self.settings.setValue('music',self.bgm.isChecked())
        self.edit_keys.setVisible(self.layout.currentIndex()==2)
        for k in ARCADE_NAMES:
            b=self.boards[k]
            b.keys=self.selected_keys()
            if b.audio:
                previous=b.audio.music_enabled
                b.audio.enabled=self.sound.isChecked()
                b.audio.music_enabled=self.bgm.isChecked()
                if previous!=b.audio.music_enabled and b.running and not b.paused:
                    if b.audio.music_enabled:b.audio.play('music')
                    else:b.audio.stop()
            b.held.clear()
            b.reduce_motion=self.motion.isChecked()

    def board_input(self,i):
        b=self.boards[self.game]
        b.input_action(i);b.setFocus()

    def leave_game(self):
        self.boards[self.game].cancel()
        self.round=None
        self.go('lobby')

    def start_round(self):
        k=self.game;b=self.boards[k]
        b.cancel()
        map_id=self.maps.currentIndex();speed_id=self.speeds.currentIndex()
        b.map=[(400,600),(600,800),(800,1000)][max(0,map_id)]
        b.speed=[.7,1,1.5,2][max(0,speed_id)]
        self.settings.setValue('map',map_id);self.settings.setValue('speed',speed_id)
        owner=self.owner()
        eligible=k!='thunder' or (map_id,speed_id)==(1,1)
        round={'key':k,'owner':owner,'ticket':None,'waiting':bool(eligible and owner),'submitted':False}
        self.round=round
        self.pause.setEnabled(True);self.start.setText('重开')
        self.maps.setEnabled(False);self.speeds.setEnabled(False)
        self.rank_status.setText('' if round['waiting'] else '登录后可同步成绩。' if eligible else '雷霆战机仅中地图、正常速度参与站内排名。')
        b.start()
        for control in self.control_widgets.values():control.setEnabled(True)
        if not round['waiting']:return
        def ready(d,e):
            round['waiting']=False
            if self.round is not round:return
            if e:
                self.rank_status.setText('排行榜暂不可用，本局仅记录到这台电脑。')
            else:
                round['ticket']=d.get('ticket')
                self.best.setText('最高 '+f"{max(self.local_best(k),d.get('best',0)):,}"+' 分')
                self.maybe_submit(round)
        self.app.job(lambda:self.app.api.call('/api/game-rank',body={'action':'start','game':k}),ready,'view')

    def scored(self,k,points):
        if k==self.game:
            self.score.setText(f'{points:,} 分')
            if points>self.local_best(k):
                self.settings.setValue('best/'+(self.owner() or '_guest')+'/'+k,points)
                self.best.setText('最高 '+f'{points:,}'+' 分')
            self.finish_btn.setEnabled(k=='merge' and points>0 and self.boards[k].running)

    def note(self,k,note):
        if k==self.game:self.note_text.setText(note)

    def paused_changed(self,k,paused):
        if k==self.game:
            self.pause.setText('继续' if paused else '暂停')
            for b in self.control_widgets.values():b.setEnabled(not paused and self.boards[k].running)

    def submit(self,k,points):
        if k!=self.game or not self.round:return
        self.pause.setEnabled(False);self.finish_btn.setEnabled(False)
        for b in self.control_widgets.values():b.setEnabled(False)
        self.maps.setEnabled(True);self.speeds.setEnabled(True)
        if points>self.local_best(k):
            self.settings.setValue('best/'+(self.owner() or '_guest')+'/'+k,points)
            self.best.setText('最高 '+f'{points:,}'+' 分')
        self.round['points']=points
        self.maybe_submit(self.round)

    def maybe_submit(self,round):
        if not round.get('points',0) or not round['ticket'] or round['submitted'] or round['owner']!=self.owner():return
        round['submitted']=True
        def try_send(retry=False):
            def done(d,e):
                if e and getattr(e,'status',0)==409 and not retry and self.round is round:
                    QTimer.singleShot(2200,self,lambda:try_send(True));return
                if self.round is round:
                    status=self.sudoku_rank_status if round['key']=='sudoku' else self.rank_status
                    status.setText('本局成绩已同步至站内榜单。' if not e else '本局仅确认保存到这台电脑。')
                if not e and self.stack.currentWidget() is self.pages['rank']:
                    self.refresh_ranks()
            body={'action':'submit','game':round['key'],'ticket':round['ticket']}
            if round['key']=='sudoku':body['board']=round['board']
            else:body['score']=round['points']
            self.app.job(lambda:self.app.api.call('/api/game-rank',body=body),done,'view')
        try_send()

    def build_ranks(self):
        l=self.make_page('rank')
        header=frame('ArcHero');h=QVBoxLayout(header);h.setContentsMargins(20,13,20,13)
        top=QHBoxLayout();top.addWidget(button('‹ 返回',self.rank_back));top.addWidget(label('BOWEN / HIGH SCORES','ArcEyebrow'),1)
        top.addWidget(button('刷新',self.refresh_ranks,True));h.addLayout(top)
        h.addWidget(label('站内排行榜','ArcTitle'));h.addWidget(label('比一比最高分。点击玩家头像或昵称，可查看个人主页。'))
        self.game_rank=QComboBox();self.game_rank.addItems(list(NAMES.values()));self.game_rank.currentIndexChanged.connect(self.refresh_ranks)
        h.addWidget(self.game_rank);l.addWidget(header)
        scroll=QScrollArea();scroll.setWidgetResizable(True);scroll.setFrameShape(QFrame.Shape.NoFrame)
        content=pane('ArcadePane');self.ranks=QVBoxLayout(content);self.ranks.setContentsMargins(0,0,5,0)
        scroll.setWidget(content);l.addWidget(scroll,1)

    def rank(self,where):
        self.rank_return=where
        if where=='play' and self.boards[self.game].running and not self.boards[self.game].paused:
            self.boards[self.game].toggle_pause()
        self.go('rank')
        i=self.keys.index(self.game)
        prev=self.game_rank.blockSignals(True);self.game_rank.setCurrentIndex(i);self.game_rank.blockSignals(prev)
        self.refresh_ranks()

    def rank_back(self):
        self.rank_generation+=1
        self.go(self.rank_return)
        if self.rank_return=='play' and self.boards[self.game].running:self.boards[self.game].setFocus()
        elif self.rank_return=='sudoku' and self.sudoku.running:self.sudoku.cells[self.sudoku.selected].setFocus()

    def refresh_ranks(self,*_):
        self.rank_generation+=1
        token=self.rank_generation;k=self.keys[self.game_rank.currentIndex()]
        key='arcade-rank:'+k
        signed=self.owner()
        rows=None  # read the TTL-validated disk snapshot, not an unbounded in-memory copy
        if rows is None:
            try:
                raw=(self.app.private_get(key) if signed else self.app.api.get_private('_public',key))
                if raw:rows=json.loads(raw.decode())
                if not isinstance(rows,list):rows=None
            except (UnicodeError,ValueError,OSError,AttributeError):rows=None
        if rows is not None:self.render_ranks(rows)
        else:clear(self.ranks)
        def done(d,e):
            if e:
                if rows is None and token==self.rank_generation:
                    clear(self.ranks);self.ranks.addWidget(QLabel('暂时加载不了排行榜，可以点刷新再试。'));self.ranks.addStretch(1)
                return
            result=d.get('rows',[])
            if not isinstance(result,list):return
            self.rank_cache[k]=result
            if signed and hasattr(self.app,'private_put'):
                self.app.private_put(key,json.dumps(result,ensure_ascii=False).encode())
            elif hasattr(self.app.api,'save_private'):
                public=[{a:v for a,v in r.items() if a in ('rank','nickname','score')} for r in result if isinstance(r,dict)]
                self.app.api.save_private('_public',key,json.dumps(public,ensure_ascii=False).encode())
            if token==self.rank_generation and result!=rows:self.render_ranks(result)
        self.app.job(lambda:self.app.api.call('/api/game-rank',{'game':k}),done,'view')

    def render_ranks(self,rows):
        clear(self.ranks)
        if not rows:
            self.ranks.addWidget(QLabel('还没有上榜成绩，来拿第一个名次。'));self.ranks.addStretch(1);return
        # The first three names form a podium; later rows each have profile and score.
        top=QHBoxLayout();top.setSpacing(8)
        podium=rows[:3]
        for index in ([1,0,2] if len(podium)==3 else range(len(podium))):
            r=podium[index];card=frame('ArcPodium');lay=QVBoxLayout(card)
            pos=label(('◆ 冠军','◇ 亚军','◇ 季军')[index],'ArcMedal')
            if index==0:card.setObjectName('ArcChampion')
            pos.setAlignment(Qt.AlignmentFlag.AlignCenter);lay.addWidget(pos)
            lay.addWidget(self.portrait(r,54),0,Qt.AlignmentFlag.AlignHCenter)
            nick=self.name_button(r);lay.addWidget(nick,0,Qt.AlignmentFlag.AlignHCenter)
            points=label(self.points(r),'ArcScore');points.setAlignment(Qt.AlignmentFlag.AlignCenter);lay.addWidget(points)
            top.addWidget(card,1)
        self.ranks.addLayout(top)
        for i,r in enumerate(rows[3:],4):
            card=frame('ArcRow');lay=QHBoxLayout(card);lay.setContentsMargins(12,6,12,6)
            place=label(str(r.get('rank') or i).rjust(2,'0'),'ArcPosition');place.setFixedWidth(32)
            lay.addWidget(place);lay.addWidget(self.portrait(r,36))
            lay.addWidget(self.name_button(r));lay.addStretch(1);lay.addWidget(label(self.points(r),'ArcScore'))
            self.ranks.addWidget(card)
        self.ranks.addStretch(1)

    def open_profile(self,h):
        self.app._arcade_return=self.keys[self.game_rank.currentIndex()]
        self.app.open_profile(h)

    def portrait(self,row,size):
        item=self.app.portrait(row,size,link=False)
        h=row.get('username')
        if h:item.clicked.connect(lambda:self.open_profile(h))
        return item

    def name_button(self,row):
        nick=str(row.get('nickname') or row.get('username') or '玩家')
        h=row.get('username')
        if not h:return label(nick,'ArcRankName')
        b=button(nick[:32].replace('&','&&'),lambda:self.open_profile(h))
        b.setObjectName('ArcProfile')
        b.setFlat(True)
        return b

    @staticmethod
    def points(row):
        try:return f"{int(row.get('score',0)):,} 分"
        except (ValueError,TypeError):return '0 分'

def install_games(app, layout):
    p=ArcadePanel(app);layout.addWidget(p,1)
    prior=getattr(app,'_arcade_return',None)
    app._arcade_return=None
    if getattr(app,'replay_route',False) and prior in NAMES:
        p.game=prior
        p.rank('lobby')
    return p

