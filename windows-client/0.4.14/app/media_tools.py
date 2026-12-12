"""Native local media tools; never upload the viewer's files."""
from __future__ import annotations

from io import BytesIO
from itertools import islice
from math import hypot
from pathlib import Path
import os
import re
import tempfile
import warnings
import zipfile

from PySide6.QtCore import QRectF, QMarginsF, QPointF, QSizeF, Qt
from PySide6.QtGui import QColor, QImage, QPainter, QPageLayout, QPageSize, QPdfWriter, QPen, QPolygonF
from pypdf.errors import PdfReadError
from PySide6.QtWidgets import (QCheckBox, QComboBox, QFileDialog, QFormLayout, QHBoxLayout,
    QLabel, QLineEdit, QListWidget, QPushButton, QSpinBox, QTabWidget, QVBoxLayout, QWidget, QGridLayout)
from native_ui import button, wrap
from discover_chrome import card, columns, empty_preview, is_dark, workspace

FORMATS = '图片 (*.jpg *.jpeg *.png *.webp *.bmp *.heic *.heif)'
RESAMPLE = 1  # Pillow LANCZOS
SIZE_LIMIT = 45_000_000
PRESETS = [
    ('保持原比例', None, None, 300), ('中国护照', (33, 48), (390, 567), 300),
    ('居民身份证', (26, 32), (358, 441), 350), ('一寸', (25, 35), (295, 413), 300),
    ('二寸', (35, 49), (413, 579), 300), ('自定义毫米', None, None, 300),
]
FULL = [(0.,0.),(1.,0.),(1.,1.),(0.,1.)]


def open_image(path, cap=5200):
    from PIL import Image, ImageOps
    if Path(path).suffix.lower() in ('.heic','.heif'):
        try:
            from pillow_heif import register_heif_opener
        except ImportError as exc:
            raise ValueError('当前包不支持 HEIC，请先转换为 JPG。') from exc
        register_heif_opener()
    try:
        with warnings.catch_warnings():
            warnings.simplefilter('error', Image.DecompressionBombWarning)
            with Image.open(path) as im:
                if im.width*im.height > SIZE_LIMIT:
                    raise ValueError('单张图片最多支持 4500 万像素。')
                im = ImageOps.exif_transpose(im).convert('RGBA')
    except (OSError, Image.DecompressionBombError, Image.DecompressionBombWarning) as exc:
        raise ValueError('打不开这张图片或图片过大：' + Path(path).name) from exc
    im.thumbnail((cap,cap), RESAMPLE)
    return im


def rgb(im):
    from PIL import Image
    if im.mode != 'RGBA':
        return im.convert('RGB')
    white = Image.new('RGB', im.size, 'white')
    white.paste(im, mask=im.getchannel('A'))
    return white


def encode_image(im, fmt, target=0, dpi=300):
    fmt = {'JPG':'JPEG', 'WEBP':'WEBP', 'PNG':'PNG'}[fmt.upper()]
    if fmt == 'JPEG': im=rgb(im)
    best=None
    for _ in range(19):
        # PNG keeps transparency; first try a full-color encode, then a palette.
        opts=[(im, 0), (im.quantize(colors=256),0)] if fmt=='PNG' and target else [(im,q) for q in (
            [94,86,76,65,54,42,30,18] if target and fmt!='PNG' else [90])]
        for pic, q in opts:
            b=BytesIO()
            pic.save(b,fmt,**({'optimize':True} if fmt=='PNG' else {'quality':q}),
                     **({'dpi':(dpi,dpi)} if fmt!='WEBP' else {}))
            data=b.getvalue()
            if best is None or len(data)<len(best): best=data
            if not target or len(data)<=target: return data
        w,h=im.size
        nw,nh=max(1,round(w*.82)),max(1,round(h*.82))
        if (nw,nh)==(w,h): break
        im=im.resize((nw,nh),RESAMPLE)
    raise ValueError(f'无法满足 {target/1000:g} KB 的上限；最小尝试为 {len(best)/1000:.1f} KB。')


def resize_crop(im,width,height,margins):
    a,b,c,d=margins
    if a+c>=im.width or b+d>=im.height: raise ValueError('裁剪边距超出图片范围。')
    im=im.crop((a,b,im.width-c,im.height-d))
    scale=min(1., (width or 8192)/im.width, (height or 8192)/im.height,
              (16_000_000/(im.width*im.height))**.5)
    if scale<1:
        im=im.resize((max(1,round(im.width*scale)),max(1,round(im.height*scale))),RESAMPLE)
    return im


def qimage(im):
    rgba=im.convert('RGBA')
    return QImage(rgba.tobytes(),rgba.width,rgba.height,rgba.width*4,QImage.Format.Format_RGBA8888).copy()


def atomic_file(target,data):
    path=Path(target)
    fd,name=tempfile.mkstemp(prefix='.tongchat-',dir=path.parent)
    try:
        with os.fdopen(fd,'wb') as f: f.write(data)
        os.replace(name,path)
    finally:
        Path(name).unlink(missing_ok=True)


def safe_save(app,name,pattern,sources=()):
    path=QFileDialog.getSaveFileName(app,'导出',name,pattern)[0]
    if path and Path(path).resolve() in {Path(f).resolve() for f in sources}:
        raise ValueError('请使用不同的输出文件名，原文件未修改。')
    return path


def guarded(status, fn):
    try: return fn()
    except (OSError,RuntimeError,ValueError,ImportError,PdfReadError) as exc:
        status.setText(str(exc))


def select(app,label='选择图片',multiple=True,pattern=FORMATS):
    if multiple: return QFileDialog.getOpenFileNames(app,label,'',pattern)[0]
    f=QFileDialog.getOpenFileName(app,label,'',pattern)[0]
    return [f] if f else []


def limited(files, max_count, max_bytes):
    if len(files)>max_count or sum(Path(f).stat().st_size for f in files)>max_bytes:
        raise ValueError(f'最多 {max_count} 个文件，总大小不超过 {max_bytes//1_000_000} MB。')
    return files


def field(form, label, bottom, top, default=0):
    w=QSpinBox();w.setRange(bottom,top);w.setValue(default);form.addRow(label,w);return w


def combo(form,label,options):
    w=QComboBox();w.addItems(options);form.addRow(label,w);return w


class Preview(QWidget):
    def __init__(self, title='还没有图片', detail='选择图片后在这里查看效果', kind='image'):
        super().__init__()
        self.setMinimumHeight(184)
        self.empty_title=title;self.empty_detail=detail;self.empty_kind=kind
        self.img=QImage();self.points=None;self.drag=-1;self.guide=False
        self.changed=None
        self.setFocusPolicy(Qt.FocusPolicy.StrongFocus)
        self.setAccessibleName('图片预览')
    def show_image(self,im,points=None,guide=False):
        self.img=qimage(im) if im is not None else QImage()
        self.points=points;self.guide=guide;self.update()
    def image_rect(self):
        if self.img.isNull():return QRectF()
        r=QRectF(self.rect()).adjusted(8,8,-8,-8)
        f=min(r.width()/self.img.width(),r.height()/self.img.height())
        iw,ih=self.img.width()*f,self.img.height()*f
        return QRectF(r.center().x()-iw/2,r.center().y()-ih/2,iw,ih)
    def to_px(self,point):
        r=self.image_rect();x,y=point
        return QPointF(r.x()+x*r.width(),r.y()+y*r.height())
    def paintEvent(self,event):
        p=QPainter(self);p.setRenderHint(QPainter.RenderHint.Antialiasing)
        p.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
        if self.img.isNull():
            empty_preview(p,self,self.empty_title,self.empty_detail,self.empty_kind)
            return
        p.setPen(Qt.PenStyle.NoPen)
        p.setBrush(QColor('#2b233b' if is_dark(self) else '#f5f0fb'))
        p.drawRoundedRect(QRectF(self.rect()),12,12)
        r=self.image_rect();p.drawImage(r,self.img)
        if self.guide:
            p.setPen(QPen(QColor('#7253ba'),1,Qt.PenStyle.DashLine))
            for y in (.18,.38,.8):p.drawLine(self.to_px((.07,y)),self.to_px((.93,y)))
            p.drawLine(self.to_px((.5,.06)),self.to_px((.5,.94)))
        if self.points:
            pts=QPolygonF([self.to_px(q) for q in self.points])
            p.setBrush(QColor(103,71,188,50));p.setPen(QPen(QColor('#6747bc'),3));p.drawPolygon(pts)
            for i,q in enumerate(pts):
                p.setBrush(QColor('#ffdd80') if i==self.drag else QColor('#ffffff'));p.drawEllipse(q,7,7)
    def mousePressEvent(self,e):
        if not self.points or e.button()!=Qt.MouseButton.LeftButton:return
        xy=e.position();dist=[(self.to_px(q)-xy).manhattanLength() for q in self.points]
        k=dist.index(min(dist))
        if dist[k]<=32:self.drag=k;self.update()
    def alter(self, x,y):
        if self.drag<0 or self.points is None:return
        q=list(self.points);q[self.drag]=(max(0.,min(1.,x)),max(0.,min(1.,y)))
        if valid_quad(q):
            self.points[:]=q;self.update()
            if self.changed:self.changed()
    def mouseMoveEvent(self,e):
        r=self.image_rect()
        if self.drag>=0 and e.buttons() & Qt.MouseButton.LeftButton and r.width() and r.height():
            self.alter((e.position().x()-r.x())/r.width(),(e.position().y()-r.y())/r.height())
    def keyPressEvent(self,e):
        if self.points and e.key() in (Qt.Key.Key_1,Qt.Key.Key_2,Qt.Key.Key_3,Qt.Key.Key_4):
            self.drag=e.key()-Qt.Key.Key_1;self.update();return
        dirs={Qt.Key.Key_Left:(-1,0),Qt.Key.Key_Right:(1,0),Qt.Key.Key_Up:(0,-1),Qt.Key.Key_Down:(0,1)}
        if self.points and self.drag>=0 and e.key() in dirs:
            dx,dy=dirs[e.key()];x,y=self.points[self.drag];self.alter(x+dx*.005,y+dy*.005);return
        super().keyPressEvent(e)


def qpdf(path, pages, dpi=140):
    """Write to a sibling temporary file and only replace a complete PDF."""
    if not pages:raise ValueError('请先选择文件。')
    target=Path(path)
    fd,tmp=tempfile.mkstemp(prefix='.tongchat-',suffix='.pdf',dir=target.parent);os.close(fd)
    writer=QPdfWriter(tmp)
    writer.setResolution(dpi)
    def page_layout(mm):
        writer.setPageLayout(QPageLayout(QPageSize(QSizeF(*mm),QPageSize.Unit.Millimeter,
             '',QPageSize.SizeMatchPolicy.ExactMatch),QPageLayout.Orientation.Portrait,QMarginsF()))
    page_layout(pages[0][0])
    paint=QPainter(writer)
    if not paint.isActive():
        Path(tmp).unlink(missing_ok=True)
        raise ValueError('无法创建 PDF。')
    try:
        for i,(mm,draw) in enumerate(pages):
            if i:
                page_layout(mm)
                if not writer.newPage(): raise ValueError('无法写入 PDF 下一页。')
            paint.save()
            try:
                paint.scale(dpi/25.4,dpi/25.4)
                paint.setRenderHint(QPainter.RenderHint.SmoothPixmapTransform)
                draw(paint)
            finally:paint.restore()
        paint.end()
        del writer
        os.replace(tmp,target)
    finally:
        if paint.isActive():paint.end()
        Path(tmp).unlink(missing_ok=True)


def image_page_layout(ww, hh, proportional=False):
    mm=(210.,297.) if hh>=ww else (297.,210.)
    pad=9
    if proportional:
        scale=210/max(ww,hh);mm=(max(10.,ww*scale),max(10.,hh*scale));pad=0
    k=min((mm[0]-2*pad)/ww,(mm[1]-2*pad)/hh)
    w,h=ww*k,hh*k
    return mm, QRectF((mm[0]-w)/2,(mm[1]-h)/2,w,h)


def image_pdf(path, pictures, proportional=False, quality=1):
    dims=(1250,2050,3400)[quality]
    pages=[]
    for pic in pictures:
        pic=rgb(pic);pic.thumbnail((dims,dims),RESAMPLE)
        mm,area=image_page_layout(pic.width,pic.height,proportional)
        pages.append((mm,lambda p,im=qimage(pic),r=area:p.drawImage(r,im)))
    qpdf(path,pages,(100,155,250)[quality])


def batch_panel(app,l):
    files=[];preview=Preview('还没有图片','可一次导入多张，逐张预览处理效果');data={}
    left, right=columns(l)
    source=card(left,'导入图片','支持 JPG、PNG、WebP 等，原图不会被修改。','01  /  预览')
    actions=QHBoxLayout();source.addLayout(actions)
    source.addWidget(preview)
    table=QListWidget();table.setMaximumHeight(91);table.setAccessibleName('已选文件');table.hide()
    source.addWidget(table)
    controls=card(right,'调整输出参数','宽高设为 0 时自动，大小设为 0 时不限。','02  /  参数')
    form=QFormLayout();form.setRowWrapPolicy(QFormLayout.RowWrapPolicy.WrapLongRows);controls.addLayout(form)
    width=field(form,'最大宽度（像素）',0,8500)
    height=field(form,'最大高度（像素）',0,8500)
    kb=field(form,'大小上限（KB）',0,10000)
    fmt=combo(form,'输出格式',['JPG','PNG','WebP'])
    margins=QGridLayout();margins.setContentsMargins(0,0,0,0);border=QWidget();border.setLayout(margins);ms=[]
    for i,name in enumerate(('左','上','右','下')):
        spin=QSpinBox();spin.setRange(0,5000);spin.setPrefix(name+' ');margins.addWidget(spin,i//2,i%2);ms.append(spin)
    form.addRow('裁剪边距（像素）',border)
    presets=QHBoxLayout();controls.addLayout(presets)
    controls.insertWidget(controls.count()-1,wrap('大小快捷设置','Muted'))
    footer=QHBoxLayout();controls.addLayout(footer)
    status=wrap('导出的副本会移除照片定位等原始元数据。','ToolStatus')
    l.addWidget(status)
    def output(im):
        return resize_crop(im,width.value(),height.value(),[m.value() for m in ms])
    def paint(*_):
        i=table.currentRow()
        if i>=0 and i<len(files):
            f=files[i]
            if data.get('path')!=f:
                data.update(path=f,im=open_image(f))
            im=output(data['im']);im.thumbnail((1000,1000),RESAMPLE);preview.show_image(im)
            status.setText(f'{Path(f).name} · {data["im"].width} × {data["im"].height} px')
    def picked():
        chosen=select(app)
        if not chosen:return
        files[:]=limited(chosen,16,60_000_000)
        table.clear();table.addItems([Path(f).name for f in files]);table.show();table.setCurrentRow(0);export_button.setEnabled(True);clear_button.setEnabled(True)
    def clear():
        files.clear();data.clear();table.clear();table.hide();preview.show_image(None);status.setText('已清空选图。');export_button.setEnabled(False);clear_button.setEnabled(False)
    def export():
        if not files:raise ValueError('请先选择图片。')
        extension=fmt.currentText().lower()
        if len(files)>1:
            target=safe_save(app,'处理后的图片.zip','ZIP (*.zip)',files)
        else:
            target=safe_save(app,Path(files[0]).stem+'-处理.'+extension,fmt.currentText()+f' (*.{extension})',files)
        if not target:return
        outputs=[]
        for i,f in enumerate(files):
            result=encode_image(output(open_image(f)),extension,kb.value()*1000)
            outputs.append((f'{i+1:02d}-{Path(f).stem}-处理.{extension}',result))
        if len(outputs)==1:atomic_file(target,outputs[0][1])
        else:
            b=BytesIO()
            with zipfile.ZipFile(b,'w',zipfile.ZIP_DEFLATED) as z:
                for name,result in outputs:z.writestr(name,result)
            atomic_file(target,b.getvalue())
        status.setText(f'已导出 {len(outputs)} 张图片。')
    actions.addWidget(button('＋ 选择图片',lambda:guarded(status,picked),'Primary'))
    clear_button=button('清空',clear);clear_button.setEnabled(False);actions.addWidget(clear_button);actions.addStretch()
    footer.addStretch();export_button=button('处理并导出',lambda:guarded(status,export),'Primary')
    export_button.setEnabled(False);footer.addWidget(export_button)
    for value in (100,200,500):presets.addWidget(button(str(value)+' KB',lambda v=value:kb.setValue(v)))
    presets.addStretch()
    for spin in [width,height,*ms]:spin.valueChanged.connect(lambda:guarded(status,paint))
    table.currentRowChanged.connect(lambda:guarded(status,paint))


def portrait_mask(im):
    from PIL import Image
    import numpy as np
    model=Path(__file__).resolve().parent/'models'/'selfie_segmentation.tflite'
    try:
        from ai_edge_litert.interpreter import Interpreter
    except ImportError as exc:
        raise ValueError('安装包缺少离线人像模型运行组件；不能自动换底。') from exc
    if not model.is_file(): raise ValueError('找不到离线人像模型文件。')
    t=Interpreter(model_content=model.read_bytes(),num_threads=2)
    t.allocate_tensors()
    a=t.get_input_details()[0];b=t.get_output_details()[0]
    _,h,w,_=a['shape']
    pix=np.asarray(rgb(im).resize((int(w),int(h)),RESAMPLE),dtype=np.float32)/255.
    t.set_tensor(a['index'],pix[None,...].astype(a['dtype']))
    t.invoke()
    raw=t.get_tensor(b['index']).squeeze()
    if raw.ndim!=2 or not np.isfinite(raw).all(): raise ValueError('模型未返回有效人像轮廓。')
    mask=np.uint8(255*np.clip((raw-.08)/.88,0,1))
    if np.percentile(mask,98)<155:raise ValueError('没有识别到清晰人像，请尝试正面照片。')
    return Image.fromarray(mask).resize(im.size,RESAMPLE)


def portrait_panel(app,l):
    from PIL import Image, ImageOps
    data={};preview=Preview('还没有人像','正面、头顶与肩膀完整的照片效果更好')
    left, right=columns(l)
    source=card(left,'人像预览','可换底、调整构图，也可生成 A4 排版。','01  /  预览')
    picker=QHBoxLayout();source.addLayout(picker)
    source.addWidget(preview)
    controls=card(right,'规格与构图','证件照要求以办理方为准。','02  /  参数')
    form=QFormLayout();form.setRowWrapPolicy(QFormLayout.RowWrapPolicy.WrapLongRows);controls.addLayout(form)
    preset=combo(form,'证件照规格',[a[0] for a in PRESETS]);colors=combo(form,'背景',['原背景','白','黑','红','蓝'])
    wm=field(form,'自定义宽（毫米）',10,190,33);hm=field(form,'自定义高（毫米）',10,270,48)
    zoom=field(form,'缩放 %',100,285,100);xpos=field(form,'横向构图 %',0,100,50);ypos=field(form,'纵向构图 %',0,100,50)
    cap=field(form,'电子照大小上限（KB）',0,10000)
    copies=combo(form,'A4 张数',['4','6','8','12','铺满一页'])
    guide=QCheckBox('显示构图辅助线');guide.setChecked(True);controls.addWidget(guide)
    actions=QHBoxLayout();controls.addLayout(actions)
    status=wrap('电子照大小设为 0 时不限。','ToolStatus');l.addWidget(status)
    def sizes():
        i=preset.currentIndex();_,mm,px,dpi=PRESETS[i]
        if i==5:
            mm=(wm.value(),hm.value());px=tuple(round(n*dpi/25.4) for n in mm)
        return mm,px,dpi
    def portrait(for_preview=False):
        im=data.get('im')
        if im is None:raise ValueError('请先选一张人像。')
        _,dims,_=sizes();color=colors.currentIndex()
        if color:
            if 'mask' not in data:data['mask']=portrait_mask(im)
            bg=Image.new('RGB',im.size,['','#fff','#111','#db2735','#438edb'][color])
            bg.paste(rgb(im),mask=data['mask']);im=bg
        else:im=rgb(im)
        original=im.size;z=zoom.value()/100
        if z>1:
            cw,ch=(max(1,round(n/z)) for n in im.size)
            left=round((im.width-cw)*xpos.value()/100);top=round((im.height-ch)*ypos.value()/100)
            im=im.crop((left,top,left+cw,top+ch))
        if dims or z>1:
            dims=dims or original
            if for_preview:
                ratio=min(1,810/max(dims));dims=tuple(max(1,round(n*ratio)) for n in dims)
            im=ImageOps.fit(im,dims,method=RESAMPLE,centering=(xpos.value()/100,ypos.value()/100))
        if for_preview:im.thumbnail((810,810),RESAMPLE)
        return im
    def paint(*_):
        custom=preset.currentIndex()==5
        for w in (wm,hm):
            w.setVisible(custom);form.labelForField(w).setVisible(custom)
        for action in work_actions:action.setEnabled('im' in data)
        if 'im' not in data:return
        im=portrait(True);preview.show_image(im,guide=guide.isChecked())
        mm,px,dpi=sizes()
        info=(f'{mm[0]} × {mm[1]} mm · {px[0]} × {px[1]} px · {dpi} DPI' if mm else '原比例')
        status.setText(info + (' · 已在本机识别人像，请检查发丝和肩膀' if colors.currentIndex() else ' · 原背景'))
    def pick():
        chosen=select(app,'选择一张人像',False)
        if not chosen:return
        im=open_image(chosen[0],3800);data.clear();data.update(im=im,path=chosen[0]);paint()
    def export_photo():
        im=portrait()
        _,_,dpi=sizes();target=safe_save(app,'证件照.jpg','JPG (*.jpg)',[data['path']])
        if target:
            cap_bytes=cap.value()*1000
            contents=encode_image(im,'JPG',cap_bytes,dpi)
            if sizes()[0] and Image.open(BytesIO(contents)).size != im.size:
                raise ValueError('指定大小过小，会改变证件照像素；请调高上限以保留所选规格。')
            atomic_file(target,contents);status.setText(f'已导出电子照 · {len(contents)/1000:.1f} KB')
    def export_a4():
        mm,_,dpi=sizes()
        if mm is None:raise ValueError('A4 排版需先选择证件照规格。')
        im=qimage(portrait());w,h=mm;step=3;cols=int((190+step)//(w+step));rows=int((265+step)//(h+step))
        count=rows*cols if copies.currentIndex()==4 else int(copies.currentText())
        if not cols or count>rows*cols:raise ValueError('这个尺寸放不下所选张数，请减少张数。')
        cols=min(cols,count);rows=(count+cols-1)//cols
        x0=(210-(cols*w+(cols-1)*step))/2;y0=(283-(rows*h+(rows-1)*step))/2
        def draw(p):
            p.fillRect(QRectF(0,0,210,297),QColor('white'));p.setPen(QPen(QColor('#666666'),.15))
            for i in range(count):
                y,x=divmod(i,cols);area=QRectF(x0+x*(w+step),y0+y*(h+step),w,h);p.drawImage(area,im);p.drawRect(area)
            p.save();p.translate(10,286);p.scale(.35,.35);p.drawText(QRectF(0,0,550,20),Qt.AlignmentFlag.AlignLeft,
                f'{count} copies · {w} x {h} mm · Print at 100% / Actual size');p.restore()
        target=safe_save(app,'证件照-A4.pdf','PDF (*.pdf)',[data['path']])
        if target:qpdf(target,[((210,297),draw)],dpi);status.setText(f'已导出 A4 · {count} 张；请按实际大小（100%）打印。')
    def reset():
        zoom.setValue(100);xpos.setValue(50);ypos.setValue(50);guarded(status,paint)
    picker.addWidget(button('＋ 选择人像',lambda:guarded(status,pick),'Primary'))
    work_actions=[]
    actions.addStretch()
    for name,fn in [('重置构图',reset),('电子照 JPG',export_photo),('A4 打印 PDF',export_a4)]:
        action=button(name,lambda f=fn:guarded(status,f),'Primary' if fn is export_photo else '')
        work_actions.append(action)
        (picker if fn is reset else actions).addWidget(action)
    picker.addStretch()
    for widget in (preset,colors,wm,hm,zoom,xpos,ypos,guide):
        sig=(widget.currentIndexChanged if isinstance(widget,QComboBox) else widget.toggled if isinstance(widget,QCheckBox) else widget.valueChanged)
        sig.connect(lambda:guarded(status,paint))
    paint()


def cross(a,b,c): return (b[0]-a[0])*(c[1]-b[1])-(b[1]-a[1])*(c[0]-b[0])
def polygon_area(q): return abs(sum(x*v-u*y for (x,y),(u,v) in zip(q,q[1:]+q[:1])))/2
def valid_quad(q): return polygon_area(q)>.003 and all(cross(q[i],q[(i+1)%4],q[(i+2)%4])>.0003 for i in range(4))


def hull(points):
    def part(rows):
        out=[]
        for p in rows:
            while len(out)>1 and cross(out[-2],out[-1],p)<=0:out.pop()
            out.append(p)
        return out[:-1]
    ps=sorted(set(points))
    return part(ps)+part(reversed(ps))


def refine_quad(quad, edge):
    """Fit each accepted hull side to the actual boundary pixels."""
    import numpy as np
    cloud = np.asarray(edge)
    lines = []
    for i, a in enumerate(quad):
        a=np.asarray(a);b=np.asarray(quad[(i+1)%4]);d=b-a
        length=np.linalg.norm(d)
        if length<.04:return quad
        v=d/length;normal=np.array([-v[1],v[0]])
        along=(cloud-a)@v;across=(cloud-a)@normal
        use=(along>length*.1)&(along<length*.9)&(abs(across)<.028)
        if use.sum()<8:return quad
        slope,shift=np.polyfit(along[use],across[use],1)
        residual=across[use]-along[use]*slope-shift
        keep=abs(residual-np.median(residual))<=.009
        if keep.sum()>6:slope,shift=np.polyfit(along[use][keep],across[use][keep],1)
        fit_normal=normal-v*slope
        lines.append((fit_normal,float(a@fit_normal+shift)))
    result=[]
    try:
        for i in range(4):
            lhs,lv=lines[i-1];rhs,rv=lines[i]
            xy=np.linalg.solve([lhs,rhs],[lv,rv])
            if np.linalg.norm(xy-np.asarray(quad[i]))>.064:return quad
            result.append(tuple(np.clip(xy,0,1)))
    except np.linalg.LinAlgError:return quad
    return result if valid_quad(result) else quad


def find_edges(image):
    from PIL import ImageFilter
    im=image.convert('L');im.thumbnail((220,220),RESAMPLE);im=im.filter(ImageFilter.MedianFilter(3))
    w,h=im.size;n=w*h;hist=im.histogram();total=sum(i*v for i,v in enumerate(hist))
    best=0;a=b=0;threshold=0
    for i,c in enumerate(hist):
        a+=c;b+=i*c
        if not a or a==n:continue
        score=a*(n-a)*(b/a-(total-b)/(n-a))**2
        if score>best:best=score;threshold=i
    if best/(n*n)<90:return None
    pix=im.tobytes();win=None;rank=0.
    for light in (True,False):
        seen=bytearray(n);binary=bytearray((p>threshold)==light for p in pix)
        for i in range(n):
            if seen[i] or not binary[i]:continue
            queue=[i];seen[i]=1;edges=[];rim=0
            for k in queue:
                y,x=divmod(k,w)
                if not x or not y or x==w-1 or y==h-1:rim+=1
                border=False
                for z in (k-1 if x else -1,k+1 if x<w-1 else -1,k-w if y else -1,k+w if y<h-1 else -1):
                    if z<0 or not binary[z]:border=True;continue
                    if not seen[z]:seen[z]=1;queue.append(z)
                if border:edges.append((x/max(1,w-1),y/max(1,h-1)))
            if len(queue)<n*.055 or rim>min(w,h)*.6 or len(edges)<4:continue
            p=hull(edges);orig=polygon_area(p)
            if not .065<=orig<=.96 or len(queue)/n/orig<.60:continue
            while len(p)>4:
                j=min(range(len(p)),key=lambda j:cross(p[j-1],p[j],p[(j+1)%len(p)]))
                p.pop(j)
            if len(p)!=4 or not valid_quad(p) or polygon_area(p)/orig<.78:continue
            score=polygon_area(p)*(1.12 if light else 1)*len(queue)/n/orig
            if score>rank:
                j=min(range(4),key=lambda j:sum(p[j]));win=refine_quad(p[j:]+p[:j],edges);rank=score
    return win


def rectify(im,p,mode=0,cap=2400):
    import numpy as np
    from PIL import Image,ImageOps
    src=rgb(im);q=[(x*(src.width-1),y*(src.height-1)) for x,y in p]
    length=lambda a,b:hypot(q[a][0]-q[b][0],q[a][1]-q[b][1])
    w=(length(0,1)+length(2,3))/2;h=(length(0,3)+length(1,2))/2;scale=min(1,cap/max(w,h,1))
    w,h=max(2,round(w*scale)),max(2,round(h*scale));dest=[(0,0),(w-1,0),(w-1,h-1),(0,h-1)]
    rows=[];values=[]
    for (x,y),(u,v) in zip(dest,q):
        rows.extend([[x,y,1,0,0,0,-u*x,-u*y],[0,0,0,x,y,1,-v*x,-v*y]]);values.extend([u,v])
    try: coefficients=np.linalg.solve(rows,values)
    except np.linalg.LinAlgError as exc:raise ValueError('裁切角太靠近，请拉开四个角。') from exc
    out=src.transform((w,h),Image.Transform.PERSPECTIVE,coefficients,Image.Resampling.BICUBIC,fillcolor='white')
    if not mode:return out
    gray=np.asarray(out.convert('L'))
    if mode==1:return out.convert('L').convert('RGB')
    r=max(6,round(min(w,h)*.035));integral=np.pad(gray.astype(np.int64),((1,0),(1,0))).cumsum(0).cumsum(1)
    x=np.arange(w);y=np.arange(h);x0=np.maximum(0,x-r);x1=np.minimum(w,x+r+1);y0=np.maximum(0,y-r);y1=np.minimum(h,y+r+1)
    v=(integral[np.ix_(y1,x1)]-integral[np.ix_(y0,x1)]-integral[np.ix_(y1,x0)]+integral[np.ix_(y0,x0)])
    mean=v/((y1-y0)[:,None]*(x1-x0)[None,:])
    fg=gray<mean-np.maximum(9,mean*.11)
    if mode==2:return Image.fromarray(np.where(fg,20,255).astype(np.uint8)).convert('RGB')
    # Keep colored ink/seals; lift the neutral paper toward white.
    a=np.asarray(out,dtype=np.int16);color=(a.max(2)-a.min(2)>35)
    enhanced=np.clip(a + np.maximum(0,235-mean)[:,:,None]*.88,0,255)
    mostly_paper=~(fg|color)
    enhanced[mostly_paper]=np.minimum(255, enhanced[mostly_paper]*.4+153)
    enhanced[color]=a[color]
    return Image.fromarray(enhanced.astype(np.uint8))


def scan_panel(app,l):
    rows=[];state={};prev=Preview('还没有文档','导入纸张照片后自动找边','document')
    left, right=columns(l)
    source=card(left,'取景与裁切','拖动四角可微调；也可按 1–4 选角，用方向键调整。','01  /  工作区')
    source_tools=QHBoxLayout();source.addLayout(source_tools)
    source.addWidget(prev)
    pages=QListWidget();pages.setMaximumHeight(100);pages.setAccessibleName('扫描页');pages.hide();source.addWidget(pages)
    order_tools=QHBoxLayout();reorder=QWidget();reorder.setLayout(order_tools);order_tools.setContentsMargins(0,0,0,0)
    source.addWidget(reorder);reorder.hide()
    controls=card(right,'滤镜与导出','可保存当前页，也可将全部页面合成 PDF。','02  /  输出')
    form=QFormLayout();controls.addLayout(form)
    style=combo(form,'扫描滤镜',['原色','灰度','黑白增强','增强色调 · 保留彩色印章'])
    corrected=QCheckBox('预览裁正后的效果');form.addRow(corrected)
    status=wrap('先导入一张文档照片开始。','ToolStatus');l.addWidget(status)
    bottom=QHBoxLayout();controls.addLayout(bottom)
    def loadrow():
        i=pages.currentRow()
        if i<0 or i>=len(rows):raise ValueError('请先选择照片。')
        row=rows[i]
        if state.get('name')!=row['name']:
            state.update(name=row['name'],im=open_image(row['name']))
        if row['p'] is None:
            q=find_edges(state['im']);row['p']=q if q else list(FULL);row['detected']=bool(q)
        return row,state['im']
    def paint():
        selected=0<=pages.currentRow()<len(rows)
        for widget in work_actions:widget.setEnabled(selected)
        pages.setVisible(bool(rows));reorder.setVisible(bool(rows))
        if not selected:
            prev.show_image(None);status.setText('先导入一张文档照片开始。');return
        row,im=loadrow()
        was=style.blockSignals(True);style.setCurrentIndex(row['mode']);style.blockSignals(was)
        if corrected.isChecked():prev.show_image(rectify(im,row['p'],row['mode'],900))
        else:
            src=im.copy();src.thumbnail((950,950),RESAMPLE);prev.show_image(src,row['p'])
        status.setText(('已自动找边。' if row['detected'] else '可拖动四角设置裁切范围。')+' 可查看裁正效果后再导出。')
    def populate(selected):
        pages.blockSignals(True);pages.clear()
        pages.addItems([str(i+1)+' · '+Path(row['name']).name for i,row in enumerate(rows)])
        pages.setCurrentRow(selected);pages.blockSignals(False);paint()
    def pick():
        chosen=select(app,'选择文档照片')
        if not chosen:return
        allnames=[row['name'] for row in rows]+chosen
        limited(allnames,30,125_000_000)
        start=len(rows)
        rows.extend({'name':f,'p':None,'mode':0,'detected':False} for f in chosen)
        populate(start)
    def auto():
        row,im=loadrow();q=find_edges(im);row.update(p=q if q else list(FULL),detected=bool(q));paint()
    def full():
        row,_=loadrow();row.update(p=list(FULL),detected=False);paint()
    def tone(i):
        row,_=loadrow();row['mode']=i;paint()
    def order(delta):
        a=pages.currentRow();b=a+delta
        if a>=0 and 0<=b<len(rows):rows[a],rows[b]=rows[b],rows[a];populate(b)
    def remove():
        a=pages.currentRow()
        if a>=0:
            rows.pop(a);populate(min(a,len(rows)-1))
    def export_jpg():
        row,im=loadrow();target=safe_save(app,'扫描件.jpg','JPG (*.jpg)',[r['name'] for r in rows])
        if target:
            atomic_file(target,encode_image(rectify(im,row['p'],row['mode']),'JPG'))
            status.setText('已保存当前页 JPG。')
    def export_pdf():
        if not rows:raise ValueError('请先选择照片。')
        target=safe_save(app,'扫描件.pdf','PDF (*.pdf)',[r['name'] for r in rows])
        if not target:return
        images=[]
        for row in rows:
            im=open_image(row['name']);q=row['p'] or find_edges(im) or FULL
            images.append(rectify(im,q,row['mode']))
        image_pdf(target,images);status.setText(f'已导出 {len(images)} 页 PDF。')
    source_tools.addWidget(button('＋ 选择照片',lambda:guarded(status,pick),'Primary'))
    work_actions=[style,corrected]
    for row,btns in ((source_tools,[('自动找边',auto),('使用整图',full)]),
                     (order_tools,[('上移',lambda:order(-1)),('下移',lambda:order(1)),('移除',remove)]),
                     (bottom,[('保存当前页 JPG',export_jpg),('全部导出 PDF',export_pdf)])):
        for name,fn in btns:
            action=button(name,lambda f=fn:guarded(status,f),'Primary' if fn is export_pdf else '')
            row.addWidget(action);work_actions.append(action)
        row.addStretch()
    paint()
    pages.currentRowChanged.connect(lambda:guarded(status,paint))
    corrected.toggled.connect(lambda:guarded(status,paint))
    style.currentIndexChanged.connect(lambda i:guarded(status,lambda:tone(i)))


def indices(spec,n):
    result=[]
    for item in spec.replace('，',',').replace('–','-').split(','):
        m=re.fullmatch(r'\s*(\d+)(?:\s*-\s*(\d+))?\s*',item)
        if not m:raise ValueError('请填写有效页码，例如 1,3,2,4-10。')
        a=int(m[1]);b=int(m[2] or m[1])
        if not 1<=a<=n or not 1<=b<=n:raise ValueError(f'页码应在 1–{n} 内。')
        step=1 if a<=b else -1
        result.extend(islice(range(a-1,b-1+step,step),1001))
        if len(result)>1000:raise ValueError('一次最多导出 1000 页。')
    return result


def pdf_panel(app,l):
    from pdf_previews import install_pdf_previews
    return install_pdf_previews(app,l)


def install_media(app,n,layout):
    """Replacement for legacy image/PDF/scan panes; returns False for others."""
    if n not in (1,2,3):return False
    if n==1:
        tabs=QTabWidget();layout.addWidget(tabs,1)
        for name,f in [('批量处理',batch_panel),('人像 / 证件照',portrait_panel)]:
            w=QWidget();v=QVBoxLayout(w);v.setContentsMargins(0,8,0,0)
            work=workspace(v);f(app,work);work.addStretch();tabs.addTab(w,name)
    elif n==2:pdf_panel(app,layout)
    else:
        work=workspace(layout);scan_panel(app,work);work.addStretch()
    return True
