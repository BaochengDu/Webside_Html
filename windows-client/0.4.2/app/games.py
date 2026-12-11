"""Native Qt ports of the site's arcade simulations and canvas artwork."""
import math
import random
import time

from PySide6.QtCore import Qt, QTimer, QRectF, QPointF, Signal
from PySide6.QtGui import QPainter, QColor, QFont, QPolygonF, QPen, QRadialGradient
from PySide6.QtWidgets import QWidget
from games_audio import ArcadeSound

NAMES = dict(thunder='雷霆战机', snake='贪吃蛇', blocks='俄罗斯方块', bricks='打砖块', merge='2048')
SNAKE, MERGE, BLOCKS, BRICKS = '#172b25', '#2d2348', '#201932', '#1c1838'
COLORS = '#efebf7 #ffeeac #ffd0a3 #ffb8b6 #f2a6be #e5aaf7 #c2adff #a8c4ff #99e0d1 #a4eaad #e2f49b #fce483'.split()
BRICK_COLORS = '#ff9bbb #ffc09f #ffe083 #abe6ce #bdacf8'.split()
SHAPES = (
    ('#75dcf3', 4, [(0,1),(1,1),(2,1),(3,1)]), ('#ffe174', 2, [(0,0),(1,0),(0,1),(1,1)]),
    ('#bba7ff', 3, [(1,0),(0,1),(1,1),(2,1)]), ('#8de2a2', 3, [(1,0),(2,0),(0,1),(1,1)]),
    ('#ff8398', 3, [(0,0),(1,0),(1,1),(2,1)]), ('#8ca7ff', 3, [(0,0),(0,1),(1,1),(2,1)]),
    ('#ffb877', 3, [(2,0),(0,1),(1,1),(2,1)]))
ARROWS = tuple(map(int, (Qt.Key.Key_Left, Qt.Key.Key_Right, Qt.Key.Key_Up, Qt.Key.Key_Down)))
WASD = tuple(map(int, (Qt.Key.Key_A, Qt.Key.Key_D, Qt.Key.Key_W, Qt.Key.Key_S)))
DIR = ((-1,0),(1,0),(0,-1),(0,1))

def fruit_points(seconds):
    return max(0, 10-math.floor(max(0, seconds-2)*2+1e-9))

def merge_move(board, dx, dy):
    new = [0]*16
    paths, merged = [], set()
    score = 0
    for line in range(4):
        ids = [line*4+i if dx else i*4+line for i in range(4)]
        if dx == 1 or dy == 1:
            ids.reverse()
        src = [i for i in ids if board[i]]
        j = out = 0
        while j < len(src):
            a, b = src[j], ids[out]
            v = board[a]
            paths.append((a,b,v))
            if j+1 < len(src) and board[src[j+1]] == v:
                paths.append((src[j+1],b,v))
                j += 1
                v *= 2
                score += v
                merged.add(b)
            new[b] = v
            j += 1
            out += 1
    return new, score, paths, merged

def clamp(x, a, b):
    return max(a, min(x,b))

class Board(QWidget):
    result = Signal(int)
    scored = Signal(int)
    noted = Signal(str)
    paused_changed = Signal(bool)

    def __init__(self,key):
        super().__init__()
        self.key = key
        self.running = self.paused = self.over = self.ready = False
        self.score = 0
        self.keys = ARROWS
        self.map = (600,800)
        self.speed = 1
        self.held = set()
        self.reduce_motion = False
        self.audio = ArcadeSound() if key=='thunder' else None
        if self.audio:self.destroyed.connect(self.audio.close)
        self.drag=None
        self.setMinimumHeight(300)
        self.setFocusPolicy(Qt.FocusPolicy.StrongFocus)
        self.setMouseTracking(True)
        self.timer = QTimer(self)
        self.timer.setTimerType(Qt.TimerType.PreciseTimer)
        self.timer.setInterval(16)
        self.timer.timeout.connect(self.step)

    def start(self):
        self.score = 0
        self.running, self.paused, self.over, self.ready = True, False, False, True
        self.clock = self.elapsed = self.carry = 0.
        self.last = time.monotonic()
        self.held.clear()
        self.drag=None
        if self.key == 'snake':
            self.sn = [(8,8),(7,8),(6,8)]
            self.d, self.turns, self.food = (1,0), [], (12,8)
            self.age = self.eaten = 0
            self.noted.emit('前 2 秒得 10 分，此后每满 0.5 秒少 1 分，7 秒起得 0 分。')
        elif self.key == 'merge':
            self.grid = [0]*16
            self.spawn(); self.spawn()
            self.motion, self.pending_end, self.won = None, False, False
            self.noted.emit('合并相同数字，挑战 2048')
        elif self.key == 'blocks':
            self.blocks = [[-1]*10 for _ in range(20)]
            self.bag, self.lines = [], 0
            self.next = self.bag_pick()
            self.new_block()
            self.noted.emit('↑ 旋转 · ↓ 加速 · 空格落到底')
        elif self.key == 'bricks':
            self.bat, self.lives, self.level, self.aim = 143.,3,1,1
            self.new_level()
        else:
            w,h = self.map
            self.ship = [w/2-15,h-50]
            self.stars = [[random.uniform(0,w),random.uniform(0,h),random.uniform(1,3),random.uniform(.5,1)] for _ in range(round(w*h*.0003))]
            self.enemies,self.shots,self.enemy_shots,self.powerups,self.explosions = [],[],[],[],[]
            self.hp,self.invincible,self.power = 3,0,0
            self.wave,self.count,self.wave_size = 1,0,10
            self.last_fire,self.last_enemy = -.2,0
            self.thunder_note()
            self.audio.play('music')
        self.scored.emit(0)
        self.paused_changed.emit(False)
        self.timer.start()
        self.setFocus()
        self.update()

    def cancel(self):
        self.running = self.paused = False
        self.timer.stop()
        if self.audio:self.audio.stop()
        self.held.clear()
        self.update()

    def toggle_pause(self):
        if self.running:
            self.paused = not self.paused
            self.last = time.monotonic()
            self.held.clear()
            if self.audio:
                if self.paused:self.audio.stop()
                else:self.audio.play('music')
            self.paused_changed.emit(self.paused)
            self.update()
            if not self.paused:
                self.setFocus()

    def finish(self, message):
        if not self.running:
            return
        self.cancel()
        self.over = True
        if self.audio:self.audio.play('end')
        self.noted.emit(message)
        self.result.emit(self.score)
        self.update()

    def add(self,points):
        self.score += points
        self.scored.emit(self.score)

    def spawn(self):
        empty = [i for i,v in enumerate(self.grid) if not v]
        if empty:
            i = random.choice(empty)
            self.grid[i] = 2 if random.random() < .9 else 4
            return i
        return -1

    def snake_tick(self, dt):
        self.elapsed += dt
        step = max(.072, .18-.005*self.eaten)
        while self.elapsed >= step and self.running:
            self.elapsed -= step
            self.age += step
            if self.turns:
                self.d = self.turns.pop(0)
            x,y = self.sn[0]
            head = (x+self.d[0],y+self.d[1])
            ate = head == self.food
            if not (0 <= head[0] < 17 and 0 <= head[1] < 17) or head in (self.sn if ate else self.sn[:-1]):
                self.finish('撞到了！再来一局？')
                return
            self.sn.insert(0,head)
            if ate:
                points = fruit_points(self.age)
                self.add(points)
                self.eaten += 1
                self.age = 0
                self.noted.emit(f'这颗球 +{points} 分' if points else '这颗球超时，本次 0 分')
                taken = set(self.sn)
                available = [(x,y) for y in range(17) for x in range(17) if (x,y) not in taken]
                self.food = random.choice(available) if available else None
                if not self.food:
                    self.finish('填满整个棋盘，通关！')
            else:
                self.sn.pop()

    def bag_pick(self):
        if not self.bag:
            self.bag = list(range(len(SHAPES)))
            random.shuffle(self.bag)
        return self.bag.pop()

    def new_block(self):
        self.block_id, self.next = self.next, self.bag_pick()
        self.cells = SHAPES[self.block_id][2]
        self.bx,self.by = 3,0
        if not self.fits(self.cells,self.bx,self.by):
            self.finish('方块堆满了！再来一局？')

    def fits(self,cells,x,y):
        return all(0 <= x+a < 10 and y+b < 20 and (y+b < 0 or self.blocks[y+b][x+a] < 0) for a,b in cells)

    def shift(self,dx,dy):
        if self.fits(self.cells,self.bx+dx,self.by+dy):
            self.bx += dx
            self.by += dy
            return True
        return False

    def lock_block(self):
        if any(self.by+y<0 for _,y in self.cells):
            self.finish('方块堆满了！再来一局？')
            return
        for x,y in self.cells:
            self.blocks[self.by+y][self.bx+x]=self.block_id
        remain=[r for r in self.blocks if -1 in r]
        n=20-len(remain)
        self.blocks=[[-1]*10 for _ in range(n)] + remain
        if n:
            self.add([0,100,300,500,800][n]*(1+self.lines//10))
            self.lines += n
        self.elapsed=0
        self.new_block()

    def rotate(self):
        if self.block_id==1:
            return
        s=SHAPES[self.block_id][1]
        cells=[(s-1-y,x) for x,y in self.cells]
        for dx,dy in ((0,0),(-1,0),(1,0),(-2,0),(2,0),(0,-1),(0,-2)):
            if self.fits(cells,self.bx+dx,self.by+dy):
                self.bx+=dx;self.by+=dy;self.cells=cells
                return

    def reset_ball(self):
        self.ball=[self.bat+37,371,0.,0.]
        self.wait=1.05

    def new_level(self):
        self.bricks=[(14+i%7*48,52+i//7*22,BRICK_COLORS[i//7]) for i in range(35)]
        self.reset_ball()
        self.bricks_note()

    def bricks_note(self):
        self.noted.emit(f'第 {self.level} 关 · 剩余 {self.lives} 球')

    def serve(self):
        if self.wait:
            self.wait=0
            self.ball[2]=145*self.aim
            self.ball[3]=-205-min(self.level-1,9)*20
            self.aim=-self.aim

    def bricks_tick(self,dt):
        if self.wait:
            self.ball[0]=self.bat+37
            if dt>=self.wait:self.serve()
            else:self.wait-=dt
            return
        n=max(1,math.ceil(dt*160))
        for _ in range(n):
            ox,oy,vx,vy=self.ball
            x,y=ox+vx*dt/n,oy+vy*dt/n
            if not 6<=x<=354:
                x=clamp(x,6,354);vx=-vx
            if y<6:
                y=6;vy=abs(vy)
            if vy>0 and oy+6<=378<=y+6 and self.bat-6<=x<=self.bat+80:
                y=372
                pos=clamp((x-self.bat-37)/37,-1,1)
                speed=min(440,math.hypot(vx,vy)*1.025)
                vx,vy=math.sin(pos*1.02)*speed,-math.cos(pos*1.02)*speed
            hit=next((b for b in self.bricks if (x-clamp(x,b[0],b[0]+44))**2+(y-clamp(y,b[1],b[1]+16))**2<=36),None)
            if hit:
                bx,by,_=hit
                if oy<=by-6 or oy>=by+22:y=oy;vy=-vy
                elif ox<=bx-6 or ox>=bx+50:x=ox;vx=-vx
                else:y=oy;vy=-vy
                self.bricks.remove(hit);self.add(10)
                if not self.bricks:
                    self.level+=1;self.new_level();return
            self.ball=[x,y,vx,vy]
            if y>426:
                self.lives-=1;self.bricks_note()
                if self.lives:self.reset_ball()
                else:self.finish('球用完啦，再来一局？')
                return

    def thunder_note(self):
        self.noted.emit(f'第 {self.wave} 波 · 生命 {self.hp}/3' + (' · 超级射击' if self.power>self.clock else ''))

    def thunder_tick(self,dt):
        w,h=self.map
        s=self.speed*dt*60
        now=self.clock
        if self.power and self.power<=now:
            self.power=0;self.thunder_note()
        x,y=self.ship
        x=clamp(x+(int(1 in self.held)-int(0 in self.held))*5*s,0,w-30)
        y=clamp(y+(int(3 in self.held)-int(2 in self.held))*5*s,0,h-30)
        self.ship=[x,y]
        player=QRectF(x,y,30,30)
        if now-self.last_fire>(.1 if self.power else .2):
            self.last_fire=now
            self.audio.play('shoot')
            offs=[(13,0),(0,15),(26,15)] if self.power else [(13,0)]
            self.shots.extend([[x+a,y+b,0,-10 if self.power else -7] for a,b in offs])
        if now-self.last_enemy>1.5/self.speed:
            self.last_enemy=now
            k=random.randrange(3)
            if self.wave>=3 and random.random()>.7:k=1
            if self.wave>=5 and random.random()>.8:k=2
            size=(20,30,50)[k]
            self.enemies.append(dict(x=random.uniform(0,w-size),y=-size,size=size,k=k,hp=(1,2,5)[k],speed=random.uniform(1,3),direction=random.choice((-1,1)),turn=now+random.uniform(1,2),fire=now+random.uniform(2,4)))
            self.count+=1
            if self.count>=self.wave_size:
                self.wave+=1;self.wave_size=int(self.wave_size*1.2);self.count=0;self.thunder_note()
        for star in self.stars:star[1]=(star[1]+star[3]*s)%h
        for e in self.enemies[:]:
            e['y']+=e['speed']*s
            if e['y']>h:
                self.enemies.remove(e);continue
            if now>=e['turn']:
                e['direction']*=-1;e['turn']=now+random.uniform(1,2)
            e['x']+=e['direction']*(.5 if e['k']==2 else 1)*s
            if not 0<=e['x']<=w-e['size']:
                e['direction']*=-1;e['x']=clamp(e['x'],0,w-e['size'])
            if e['k'] and now>=e['fire']:
                e['fire']=now+random.uniform(2,4)
                a=e['x']+e['size']/2-2;b=e['y']+e['size']
                self.enemy_shots.extend([[a,b,5*math.cos(t),5*math.sin(t)] for t in ([math.pi/2-.25,math.pi/2+.25] if e['k']==1 else [math.pi/2-.25,math.pi/2,math.pi/2+.25])])
        for shots in (self.shots,self.enemy_shots):
            for shot in shots:
                shot[0]+=shot[2]*s;shot[1]+=shot[3]*s
            shots[:]=[b for b in shots if -10<=b[1]<=h and -4<=b[0]<=w]
        def enemy_rect(e):return QRectF(e['x'],e['y'],e['size'],e['size'])
        def boom(e):self.explosions.append((e['x']+e['size']/2,e['y']+e['size']/2,e['size'],now))
        for shot in self.shots[::-1]:
            e=next((e for e in self.enemies if enemy_rect(e).intersects(QRectF(*shot[:2],4,10))),None)
            if e is not None:
                self.shots.remove(shot)
                self.audio.play('hit')
                e['hp']-=1
                if e['hp']==0:
                    boom(e)
                    if e['k'] and random.random()>.7:
                        self.powerups.append([e['x']+e['size']/2-15,e['y']+e['size']/2-15,random.randrange(2)])
                    self.enemies.remove(e);self.add((1,5,10)[e['k']])
        if now>=self.invincible:
            shot=next((b for b in self.enemy_shots if player.intersects(QRectF(*b[:2],4,10))),None)
            enemy=next((e for e in self.enemies if player.intersects(enemy_rect(e))),None) if not shot else None
            if shot or enemy:
                if shot:self.enemy_shots.remove(shot)
                else:boom(enemy);self.enemies.remove(enemy)
                self.audio.play('damage');self.hp-=1;self.invincible=now+2;self.thunder_note()
                if not self.hp:self.finish('游戏结束，再来一局？');return
        for p in self.powerups[::-1]:
            p[1]+=2*s
            if player.intersects(QRectF(*p[:2],30,30)):
                if p[2]:self.power=now+10
                else:self.hp=min(3,self.hp+1)
                self.powerups.remove(p);self.audio.play('power');self.thunder_note()
            elif p[1]>h:self.powerups.remove(p)
        self.explosions[:]=[e for e in self.explosions if now-e[3]<.18]

    def step(self):
        now=time.monotonic()
        dt=clamp(now-self.last,0,.05)
        self.last=now
        if not self.running or self.paused:
            return
        if self.key=='thunder':
            self.carry+=dt
            while self.carry>=1/60 and self.running:
                self.clock+=1/60
                self.carry-=1/60
                self.thunder_tick(1/60)
            self.update()
            return
        self.clock+=dt
        if self.key=='snake':self.snake_tick(dt)
        elif self.key=='blocks':
            self.elapsed+=dt
            interval=max(.1,.75*.83**(self.lines//10))
            if self.elapsed>=interval:
                self.elapsed-=interval
                if not self.shift(0,1):self.lock_block()
        elif self.key=='bricks':self.bricks_tick(dt)
        elif self.motion and self.clock-self.motion[0]>=.210:
            self.motion=None
            if self.pending_end:self.finish('棋盘满了，再挑战一次？')
        self.update()

    def keyPressEvent(self,e):
        k=e.key()
        if k in (Qt.Key.Key_Escape, Qt.Key.Key_P) and self.running:
            if not e.isAutoRepeat():self.toggle_pause()
            e.accept();return
        if not self.running or self.paused:return super().keyPressEvent(e)
        if k==Qt.Key.Key_Space and self.key in ('blocks','bricks'):
            if not e.isAutoRepeat():self.input_action(4)
            e.accept();return
        if k not in self.keys:
            return super().keyPressEvent(e)
        if not e.isAutoRepeat() or self.key not in ('snake','merge'):
            self.input_action(self.keys.index(k))
        e.accept()

    def input_action(self,i):
        if not self.running or self.paused:return
        if i==4:
            if self.key=='bricks':self.serve()
            elif self.key=='blocks':
                distance=0
                while self.shift(0,1):distance+=1
                self.add(distance*2);self.lock_block()
            self.update()
            return
        dx,dy=DIR[i]
        if self.key=='thunder':self.held.add(i)
        elif self.key=='snake':
            a,b=self.turns[-1] if self.turns else self.d
            if len(self.turns)<2 and a*dx+b*dy==0:self.turns.append((dx,dy))
        elif self.key=='blocks':
            if dx:self.shift(dx,0)
            if dy<0:self.rotate()
            elif dy>0:
                if self.shift(0,1):self.add(1)
                else:self.lock_block()
                self.elapsed=0
        elif self.key=='bricks':
            if dx:self.bat=clamp(self.bat+dx*22,4,282)
            elif dy<0:self.serve()
        elif self.key=='merge' and not self.pending_end:
            nxt,points,paths,merged=merge_move(self.grid,dx,dy)
            if nxt!=self.grid:
                self.grid=nxt
                new=self.spawn()
                self.motion=None if self.reduce_motion else (self.clock,paths,merged,new)
                self.add(points)
                if not self.won and any(nxt[i]>=2048 for i in merged):
                    self.won=True;self.noted.emit('达成 2048！还可以继续合并')
                if not any(not v or (i%4<3 and self.grid[i+1]==v) or (i<12 and self.grid[i+4]==v) for i,v in enumerate(self.grid)):
                    if self.motion:self.pending_end=True
                    else:self.finish('棋盘满了，再挑战一次？')
        self.update()

    def keyReleaseEvent(self,e):
        if not e.isAutoRepeat() and e.key() in self.keys:
            self.held.discard(self.keys.index(e.key()))

    def focusOutEvent(self,e):
        self.held.clear()
        super().focusOutEvent(e)

    def canvas(self):
        w,h=self.map if self.key=='thunder' else (360,420)
        s=min(self.width()/w,self.height()/h)
        return w,h,s,(self.width()-s*w)/2,(self.height()-s*h)/2

    def mousePressEvent(self,e):
        if not self.running or self.paused or e.button()!=Qt.MouseButton.LeftButton:return
        self.drag=e.position();self.setFocus()
        if self.key=='bricks':self.mouseMoveEvent(e)

    def mouseMoveEvent(self,e):
        if not self.running or self.paused or self.drag is None:return
        w,h,s,x,y=self.canvas()
        if not s:return
        if self.key=='bricks':self.bat=clamp((e.position().x()-x)/s-37,4,282)
        elif self.key=='thunder':
            delta=e.position()-self.drag
            self.ship=[clamp(self.ship[0]+delta.x()/s,0,w-30),clamp(self.ship[1]+delta.y()/s,0,h-30)]
            self.drag=e.position()
        elif self.key!='merge':
            if self.swipe(e.position(),22):self.drag=e.position()

    def mouseReleaseEvent(self,e):
        if self.drag is not None and e.button()==Qt.MouseButton.LeftButton:
            if self.key not in ('bricks','thunder'):self.swipe(e.position(),15)
            self.drag=None

    def swipe(self,pos,threshold):
        dx,dy=(pos-self.drag).toTuple()
        if max(abs(dx),abs(dy))<threshold:return False
        self.input_action(int(dx>0) if abs(dx)>abs(dy) else 2+int(dy>0))
        return True

    def paintEvent(self,_event):
        p=QPainter(self)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        w,h,s,x,y=self.canvas()
        p.translate(x,y);p.scale(s,s)
        p.setClipRect(QRectF(0,0,w,h))
        def rect(x,y,w,h,c):p.fillRect(QRectF(x,y,w,h),QColor(c))
        def oval(x,y,r,c):
            p.setPen(Qt.PenStyle.NoPen);p.setBrush(QColor(c));p.drawEllipse(QPointF(x,y),r,r)
        def label(x,y,w,h,t,c='#ffffff',size=13,bold=False):
            f=QFont();f.setPixelSize(max(1,round(size)));f.setBold(bold)
            p.setFont(f);p.setPen(QColor(c));p.drawText(QRectF(x,y,w,h),Qt.AlignmentFlag.AlignCenter,t)
        bg=dict(snake=SNAKE,merge=MERGE,blocks=BLOCKS,bricks=BRICKS,thunder='#121128')[self.key]
        if self.key=='thunder':
            space=QRadialGradient(w*.55,h*.43,h*.85,w*.65,h*.34)
            for stop,c in ((0,'#312355'),(.54,'#191533'),(1,'#0d0d20')):space.setColorAt(stop,QColor(c))
            p.fillRect(QRectF(0,0,w,h),space)
        else:rect(0,0,w,h,bg)
        if self.key=='snake':
            label(0,10,w,28,'S N A K E  /  0 2','#c8f0d0',13,True)
            for j in range(17):
                for i in range(17):
                    rect(18+i*19,48+j*19,19,19,'#234334' if (i+j)%2 else '#254839')
            if self.ready:
                if self.food:
                    i,j=self.food
                    oval(27.5+i*19,58.5+j*19,7,'#ff8b97');rect(28.5+i*19,48.5+j*19,5,3,'#ffdca8')
                for n,(i,j) in enumerate(self.sn):
                    a,b=18+i*19,48+j*19
                    rect(a+1,b+1,17,17,'#f5e979' if n==0 else '#9be294' if n%2 else '#7fcb83')
                    if n==0:
                        dx,dy=self.d
                        for side in (-1,1):rect(a+8+4*(dx+side*dy),b+8+4*(dy+side*dx),3,3,SNAKE)
                age=self.age+self.elapsed
                label(0,383,w,26,f'本颗球：{fruit_points(age)} 分 · {int(min(age,99)*10+1e-9)/10:.1f} 秒','#c8f0d0')
        elif self.key=='merge':
            rect(12,44,336,336,'#44365f')
            xpos=lambda i:20+i%4*82; ypos=lambda i:52+i//4*82
            for i in range(16):rect(xpos(i),ypos(i),74,74,'#554672')
            def tile(v,x,y,z=1):
                a=(74-74*z)/2
                rect(x+a,y+a,74*z,74*z,COLORS[min(11,v.bit_length()-1)])
                label(x,y,74,74,str(v),'#291e44',(21 if v>=1000 else 30)*z,True)
            if self.ready:
                ms=self.clock-self.motion[0] if self.motion else 1
                if self.motion and ms<.115:
                    t=1-(1-ms/.115)**3
                    for a,b,v in self.motion[1]:
                        tile(v,xpos(a)+(xpos(b)-xpos(a))*t,ypos(a)+(ypos(b)-ypos(a))*t)
                else:
                    t=clamp((ms-.115)/.095,0,1)
                    for i,v in enumerate(self.grid):
                        if not v:continue
                        z=1
                        if self.motion:
                            if i==self.motion[3]:z=.58+.42*(1-(1-t)**3)
                            elif i in self.motion[2]:z=1+.12*math.sin(math.pi*t)
                        tile(v,xpos(i),ypos(i),z)
        elif self.key=='blocks':
            label(20,5,150,24,'B L O C K S  /  0 3','#dfd3fe',12,True)
            def tile(x,y,n,size=18,ghost=False):
                p.setOpacity(.25 if ghost else 1.)
                rect(x+1,y+1,size-2,size-2,SHAPES[n][0])
                if not ghost:rect(x+2,y+2,size-4,2,'#47ffffff')
                p.setOpacity(1.)
            for j in range(20):
                for i in range(10):
                    x,y=35+i*18,34+j*18
                    rect(x,y,18,18,'#312647' if (i+j)%2 else '#2c2242')
                    if self.ready and self.blocks[j][i]>=0:tile(x,y,self.blocks[j][i])
            if self.ready and not self.over:
                gy=self.by
                while self.fits(self.cells,self.bx,gy+1):gy+=1
                for i,j in self.cells:
                    if gy+j>=0:tile(35+(self.bx+i)*18,34+(gy+j)*18,self.block_id,ghost=True)
                for i,j in self.cells:
                    if self.by+j>=0:tile(35+(self.bx+i)*18,34+(self.by+j)*18,self.block_id)
            rect(231,36,100,108,'#34264e');rect(231,158,100,120,'#34264e')
            label(231,42,100,27,'下一块','#dfd3fe',13,True)
            label(231,168,100,23,'已消除行数','#dfd3fe',13,True)
            label(231,220,100,24,'等级','#dfd3fe',13,True)
            lines=self.lines if self.ready else 0
            label(231,190,100,26,str(lines),'#fff0af',21,True)
            label(231,243,100,26,str(1+lines//10),'#fff0af',21,True)
            if self.ready:
                cells=SHAPES[self.next][2];left=281-(max(a for a,_ in cells)+1)*8.5
                for a,b in cells:tile(left+a*17,82+b*17,self.next,17)
        elif self.key=='bricks':
            for i in range(14,360,16):
                for j in range(13,420,16):rect(i,j,1.5,1.5,'#393157')
            if self.ready:
                for bx,by,c in self.bricks:
                    rect(bx,by+3,44,16,'#110d24');rect(bx,by,44,16,c);rect(bx+3,by+2,38,3,'#4dffffff')
                rect(self.bat,382,74,12,'#120f26');rect(self.bat,378,74,12,'#cfb8ff')
                oval(self.ball[0],self.ball[1],6,'#fff1aa')
        elif self.ready:
            for a,b,z,_ in self.stars:rect(a,b,z*.68,z,'#e6d6ff' if z>2.6 else '#798d79b4')
            def poly(x,y,points,fill,stroke=None):
                p.setBrush(QColor(fill))
                p.setPen(QPen(QColor(stroke),1.3) if stroke else Qt.PenStyle.NoPen)
                p.drawPolygon(QPolygonF([QPointF(x+a,y+b) for a,b in points]))
            if self.clock>=self.invincible or int(self.clock/.105)%2:
                x,y=self.ship[0]+15,self.ship[1]+15
                poly(x,y,((-4,9),(4,9),(0,15)),'#fff2a0' if self.power else '#64deff')
                poly(x,y,((0,-14),(5,-4),(14,9),(4,6),(0,10),(-4,6),(-14,9),(-5,-4)),'#bc9bff','#ffecff')
                rect(x-2,y-5,4,7,'#474077')
            for e in self.enemies:
                x,y=e['x'],e['y'];k=e['k']
                color=('#10b981','#f59e0b','#ef4444')[k]
                shapes=(((5,5,10,10),(0,8,5,4),(15,8,5,4)),
                        ((10,10,10,10),(5,15,5,5),(20,15,5,5),(12,0,6,10)),
                        ((15,15,20,20),(5,20,10,10),(35,20,10,10),(18,0,14,15)))
                for a,b,c,d in shapes[k]:rect(x+a,y+b,c,d,color)
                if k==2:
                    for i in range(e['hp']):rect(x+5+i*8,y+45,6,3,'#ffffff')
            for a,b,*_ in self.shots:rect(a,b,4,10,'#ffffff')
            for a,b,*_ in self.enemy_shots:rect(a,b,4,10,'#f59e0b')
            for a,b,k in self.powerups:
                color='#f59e0b' if k else '#ef4444'
                rect(a+10,b+5,10,20,color);rect(a+5,b+10,20,10,color)
                if k:rect(a+12,b+8,6,14,'#000000');rect(a+8,b+12,14,6,'#000000')
            for a,b,span,start in self.explosions:
                t=clamp((self.clock-start)/.18,0,1)
                p.setOpacity(1-t);oval(a,b,span*(1-t/2),'#10b981' if span<=20 else '#f59e0b' if span<=40 else '#ef4444');p.setOpacity(1.)
        if not self.ready or self.over or self.paused:
            rect(0,0,w,h,'#a9171429')
            label(0,h*.41,w,h*.12,'已暂停' if self.paused else '本局结束' if self.over else NAMES[self.key],size=27,bold=True)
            label(0,h*.52,w,h*.08,'按 Esc 继续' if self.paused else '点击开始再玩一局' if self.over else '点击开始游戏','#ede2ff')

