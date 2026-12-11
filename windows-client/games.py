"""Small native, keyboard-controlled desktop arcade."""
import random, time
from PySide6.QtCore import Qt,QTimer,QRectF,Signal
from PySide6.QtGui import QPainter,QColor
from PySide6.QtWidgets import QWidget

NAMES={'snake':'贪吃蛇','merge':'2048','blocks':'俄罗斯方块','thunder':'雷霆战机','bricks':'打砖块'}

def merge_line(line):
    a=[n for n in line if n]; out=[];points=0
    while a:
        x=a.pop(0)
        if a and x==a[0]:x+=a.pop(0);points+=x
        out.append(x)
    return out+[0]*(4-len(out)),points

class Board(QWidget):
    result=Signal(int)
    def __init__(self,key):
        super().__init__(); self.key=key; self.score=0;self.running=False
        self.setMinimumSize(380,420);self.setFocusPolicy(Qt.FocusPolicy.StrongFocus)
        self.timer=QTimer(self);self.timer.timeout.connect(self.step);self.timer.setInterval(62)
    def start(self):
        self.score=0;self.running=True;self.tick=0;self.d=(1,0);self.wanted=self.d
        self.sn=[(5,8),(4,8),(3,8)];self.food=(10,8);self.food_time=time.monotonic()
        self.grid=[[0]*4 for _ in range(4)];self.spawn();self.spawn()
        self.sealed=set();self.piece=[];self.new_piece()
        self.paddle=7;self.ball=[8.,13.];self.speed=[.26,-.34];self.wall={(x,y) for x in range(1,15) for y in range(2,6)}
        self.ship=8;self.shots=[];self.invaders=[]
        self.timer.start();self.setFocus();self.update()
    def finish(self):
        if self.running:
            self.running=False;self.timer.stop();self.result.emit(self.score);self.update()
    def spawn(self):
        cells=[(x,y) for y in range(4) for x in range(4) if not self.grid[y][x]]
        if cells:
            x,y=random.choice(cells);self.grid[y][x]=random.choice([2,2,2,4])
    def new_piece(self):
        s=random.choice([[(0,0),(1,0),(2,0),(3,0)],[(0,0),(1,0),(0,1),(1,1)],[(0,0),(1,0),(2,0),(1,1)],[(0,1),(1,1),(1,0),(2,0)],[(0,0),(0,1),(1,1),(2,1)]])
        self.piece=[(x+4,y) for x,y in s]
        return self.valid(self.piece)
    def valid(self,coords):
        return all(0<=x<12 and 0<=y<19 and (x,y) not in self.sealed for x,y in coords)
    def shift(self,x,y):
        new=[(a+x,b+y) for a,b in self.piece]
        if self.valid(new):self.piece=new;return True
        return False
    def rotate_piece(self):
        x,y=self.piece[1]
        turn=[(x-(b-y),y+(a-x)) for a,b in self.piece]
        for offset in (0,-1,1,-2,2):
            p=[(a+offset,b) for a,b in turn]
            if self.valid(p):self.piece=p;break
    def step(self):
        if not self.running:return
        self.tick+=1
        if self.key=='snake' and self.tick%2==0:
            self.d=self.wanted; x,y=self.sn[0];r=(x+self.d[0],y+self.d[1])
            if not (0<=r[0]<18 and 0<=r[1]<19) or r in (self.sn if r==self.food else self.sn[:-1]):self.finish();return
            self.sn.insert(0,r)
            if r==self.food:
                self.score+=max(0,10-int(max(0,time.monotonic()-self.food_time-2)*2))
                cells=[(x,y) for x in range(18) for y in range(19) if (x,y) not in self.sn]
                if not cells:self.finish();return
                self.food=random.choice(cells);self.food_time=time.monotonic()
            else:self.sn.pop()
        elif self.key=='blocks' and self.tick%6==0:
            if not self.shift(0,1):
                self.sealed.update(self.piece)
                full=[y for y in range(19) if all((x,y) in self.sealed for x in range(12))]
                self.sealed={(x,y+sum(i>y for i in full)) for x,y in self.sealed if y not in full};self.score+=len(full)**2*100
                if not self.new_piece():self.finish()
        elif self.key=='bricks':
            x,y=self.ball;dx,dy=self.speed;nx,ny=x+dx,y+dy
            if nx<.5 or nx>15.5:dx=-dx;nx=x+dx
            if ny<.5:dy=-dy;ny=y+dy
            if dy>0 and y<17.5<=ny and self.paddle-.1<=nx<=self.paddle+3.2:
                dy=-dy;ny=y+dy;dx=(nx-self.paddle-1.4)*.25
            hit=(int(nx),int(ny))
            if hit in self.wall:
                self.wall.remove(hit);self.score+=10;dy=-dy
            self.speed=[dx,dy];self.ball=[nx,ny]
            if ny>=19 or not self.wall:self.finish()
        elif self.key=='thunder':
            if self.tick%12==0:self.invaders.append((random.randrange(16),1))
            if self.tick%3==0:self.invaders=[(x,y+1) for x,y in self.invaders]
            self.shots=[(x,y-1) for x,y in self.shots if y>0]
            for shot in self.shots[:]:
                hit=next((e for e in self.invaders if e[0]==shot[0] and abs(e[1]-shot[1])<=1),None)
                if hit:self.shots.remove(shot);self.invaders.remove(hit);self.score+=10
            if any(y>=18 for _,y in self.invaders):self.finish()
        self.update()
    def keyPressEvent(self,e):
        if not self.running:return super().keyPressEvent(e)
        k=e.key()
        if k==Qt.Key.Key_Escape:self.finish();return
        ds={Qt.Key.Key_Left:(-1,0),Qt.Key.Key_A:(-1,0),Qt.Key.Key_Right:(1,0),Qt.Key.Key_D:(1,0),
            Qt.Key.Key_Up:(0,-1),Qt.Key.Key_W:(0,-1),Qt.Key.Key_Down:(0,1),Qt.Key.Key_S:(0,1)}
        if self.key=='thunder' and k==Qt.Key.Key_Space:self.shots.append((self.ship,17));return
        if self.key=='blocks' and k==Qt.Key.Key_Space:
            while self.shift(0,1):pass
            return
        if k not in ds:return
        dx,dy=ds[k]
        if self.key=='snake' and (dx,dy)!=(-self.d[0],-self.d[1]):self.wanted=(dx,dy)
        elif self.key=='bricks' and dx:self.paddle=max(0,min(13,self.paddle+dx))
        elif self.key=='thunder' and dx:self.ship=max(0,min(15,self.ship+dx))
        elif self.key=='blocks':
            if dx:self.shift(dx,0)
            if dy==-1:self.rotate_piece()
            if dy==1:self.shift(0,1)
        elif self.key=='merge':
            old=[x[:] for x in self.grid];delta=0
            for i in range(4):
                pairs=[(x,i) for x in range(4)] if dx else [(i,y) for y in range(4)]
                if dx==1 or dy==1:pairs.reverse()
                line,p=merge_line([self.grid[y][x] for x,y in pairs]);delta+=p
                for val,(x,y) in zip(line,pairs):self.grid[y][x]=val
            if old!=self.grid:self.score+=delta;self.spawn()
            if not any(not v or x and v==line[x-1] or y and v==self.grid[y-1][x] for y,line in enumerate(self.grid) for x,v in enumerate(line)):self.finish()
        self.update()
    def paintEvent(self,event):
        p=QPainter(self);p.setRenderHint(QPainter.RenderHint.Antialiasing)
        p.setPen(QColor('#6d4f9f'));p.drawText(12,25,f'{NAMES[self.key]}   ·   {self.score} 分')
        if not hasattr(self,'grid'):
            p.drawText(12,58,'点击开始。方向键或 WASD 操作，Esc 结束。');return
        cols=4 if self.key=='merge' else 12 if self.key=='blocks' else 18 if self.key=='snake' else 16
        rows=4 if cols==4 else 19;u=min((self.width()-22)/cols,(self.height()-45)/rows);x0=(self.width()-cols*u)/2;y0=36
        def tile(x,y,color,number='',w=1):
            p.setPen(Qt.PenStyle.NoPen);p.setBrush(QColor(color));r=QRectF(x0+x*u+2,y0+y*u+2,w*u-4,u-4);p.drawRoundedRect(r,5,5)
            if number:
                p.setPen(QColor('#392856'));p.drawText(r,Qt.AlignmentFlag.AlignCenter,number)
        p.fillRect(QRectF(x0,y0,cols*u,rows*u),QColor('#eee4fa'))
        if self.key=='merge':
            for y,line in enumerate(self.grid):
                for x,v in enumerate(line):tile(x,y,'#d7c1fe' if v>4 else '#ffe394' if v else '#fcf7ff',str(v) if v else '')
        elif self.key=='snake':
            for x,y in self.sn:tile(x,y,'#9b70e3')
            tile(*self.food,'#ffcf72')
        elif self.key=='bricks':
            for x,y in self.wall:tile(x,y,'#ba99f0')
            tile(self.paddle,18,'#9466db',w=3);tile(*self.ball,'#ffbc45')
        elif self.key=='blocks':
            for x,y in self.sealed:tile(x,y,'#bc94f5')
            for x,y in self.piece:tile(x,y,'#ffcf72')
        else:
            tile(self.ship,18,'#9a6fe0')
            for x,y in self.invaders:tile(x,y,'#d76598')
            for x,y in self.shots:tile(x,y,'#f4af33')
        if not self.running:
            p.setPen(QColor('#5e3b92'));p.drawText(self.rect(),Qt.AlignmentFlag.AlignCenter,'本局结束')
