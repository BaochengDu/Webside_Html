import os, re, shutil, subprocess, tempfile, wave, hashlib
from decimal import Decimal, ROUND_UP
from pathlib import Path
from native_ui import *
from service import ServiceError

def picked(parent,title,filter):
    return QFileDialog.getOpenFileNames(parent,title,'',filter)[0]

def save(parent,title,default,filter):
    return QFileDialog.getSaveFileName(parent,title,default,filter)[0]

def install(app,n,l):
    {1:lambda:image_ui(app,l,False),2:lambda:pdf_ui(app,l),3:lambda:image_ui(app,l,True),4:lambda:subtitle_ui(app,l),5:lambda:games_ui(app,l)}[n]()

def box(l,name,maxi,initial=0):
    w=QSpinBox();w.setRange(0,maxi);w.setValue(initial);w.setSpecialValueText('自动')
    l.addRow(name,w);return w

def image_ui(app,l,scan):
    l.addWidget(wrap('文件只在电脑上处理，不上传。','Muted'))
    options=QFormLayout();l.addLayout(options)
    width=box(options,'输出宽度',9999);height=box(options,'输出高度',9999)
    names=['裁剪左边','裁剪顶部','裁剪右边','裁剪底部']
    margins=[box(options,n,4096) for n in names]
    fmt=QComboBox();fmt.addItems(['JPG','PNG','WebP','PDF'] if scan else ['JPG','PNG','WebP']);options.addRow('输出格式',fmt)
    quality=box(options,'压缩质量（越小越省空间）',100,85)
    tone=QComboBox();tone.addItems(['原色','黑白','灰度']);options.addRow('扫描滤镜',tone);tone.setVisible(scan);options.labelForField(tone).setVisible(scan)
    status=wrap('','Muted');l.addWidget(status)
    def render(f):
        source=QImageReader(f);source.setAutoTransform(True);s=source.size()
        if not s.isValid() or s.width()*s.height()>45_000_000:raise ValueError('图片格式不支持或尺寸过大。')
        pic=source.read();a,b,c,d=(x.value() for x in margins)
        if pic.isNull() or a+c>=pic.width() or b+d>=pic.height():raise ValueError('裁剪范围超出图片。')
        pic=pic.copy(a,b,pic.width()-a-c,pic.height()-b-d)
        if scan and tone.currentIndex()==1:pic=pic.convertToFormat(QImage.Format.Format_Mono)
        if scan and tone.currentIndex()==2:pic=pic.convertToFormat(QImage.Format.Format_Grayscale8)
        w,h=width.value(),height.value()
        if w and h:pic=pic.scaled(w,h,Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
        elif w:pic=pic.scaledToWidth(w,Qt.TransformationMode.SmoothTransformation)
        elif h:pic=pic.scaledToHeight(h,Qt.TransformationMode.SmoothTransformation)
        return pic
    def run():
        files=picked(app,'选择照片','照片 (*.jpg *.jpeg *.png *.webp *.bmp)')
        if not files:return
        f=fmt.currentText();ext=f.lower();count=0
        target=QFileDialog.getExistingDirectory(app,'选择导出文件夹') if len(files)>1 else save(app,'导出','图片处理.'+ext,f'{f} (*.{ext})')
        if not target:return
        for i,name in enumerate(files):
            try:
                p=render(name);dest=Path(target)/f'{i+1}-{Path(name).stem}-处理.{ext}' if len(files)>1 else Path(target)
                if dest.resolve()==Path(name).resolve():
                    status.setText('请选择不同的输出文件名，原图未覆盖。');return
                if f=='PDF':
                    from PySide6.QtGui import QPdfWriter
                    doc=QPdfWriter(str(dest));paint=QPainter(doc);area=paint.viewport()
                    pic=p.scaled(area.size(),Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
                    paint.drawImage((area.width()-pic.width())//2,(area.height()-pic.height())//2,pic);paint.end()
                elif not p.save(str(dest),f,quality.value() or -1):raise ValueError('无法保存 '+f)
                count+=1
            except (ValueError,OSError) as e:status.setText(str(e));return
        status.setText(f'已导出 {count} 张图片。')
    l.addWidget(button('选择图片并导出',run,'Primary'));l.addStretch()

def pdf_indices(value,n):
    result=[]
    for part in value.replace('，',',').split(','):
        nums=[int(i) for i in part.strip().split('-')]
        if not 1<=len(nums)<=2 or any(i<1 or i>n for i in nums):raise ValueError('页码超出范围。')
        start,end=nums[0],nums[-1];step=1 if start<=end else -1
        result.extend(range(start-1,end-1+step,step))
    if len(result)>1000:raise ValueError('一次最多导出 1000 页。')
    return result

def pdf_ui(app,l):
    mode=QComboBox();mode.addItems(['合并 PDF','提取/重排页','拆分成单页','图片转 PDF']);l.addWidget(mode)
    pages=QLineEdit();pages.setPlaceholderText('提取页码，例如 1,3,2,4-10');l.addWidget(pages);pages.hide()
    mode.currentIndexChanged.connect(lambda i:pages.setVisible(i==1));hint=wrap('文件只在本机处理。','Muted');l.addWidget(hint)
    def run():
        m=mode.currentIndex()
        files=picked(app,'选择文件','照片 (*.jpg *.jpeg *.png *.webp)' if m==3 else 'PDF (*.pdf)')
        if not files:return
        target=QFileDialog.getExistingDirectory(app,'选择拆分输出目录') if m==2 else save(app,'导出','处理结果.pdf','PDF (*.pdf)')
        if not target:return
        spec=pages.text().strip()
        def work():
            from pypdf import PdfReader,PdfWriter
            if m==3:
                from PySide6.QtGui import QPdfWriter
                output=QPdfWriter(target);p=QPainter(output)
                try:
                    for i,f in enumerate(files):
                        if i:output.newPage()
                        q=QImage(f);area=p.viewport();im=q.scaled(area.size(),Qt.AspectRatioMode.KeepAspectRatio,Qt.TransformationMode.SmoothTransformation)
                        p.drawImage((area.width()-im.width())//2,(area.height()-im.height())//2,im)
                finally:p.end()
                return
            if m!=2 and Path(target).resolve() in [Path(f).resolve() for f in files]:raise ServiceError('输出不能覆盖原文件。')
            readers=[PdfReader(f) for f in (files if m==0 else files[:1])]
            r=readers[0];w=PdfWriter()
            if m==2:
                for idx,p in enumerate(r.pages):
                    dest=Path(target)/f'{Path(files[0]).stem}-第{idx+1}页.pdf'
                    if dest.exists():raise ServiceError(f'{dest.name} 已存在，请选空文件夹。')
                for idx,p in enumerate(r.pages):
                    single=PdfWriter();single.add_page(p);single.write(Path(target)/f'{Path(files[0]).stem}-第{idx+1}页.pdf')
            else:
                try:
                    if m==1:
                        for i in pdf_indices(spec,len(r.pages)):w.add_page(r.pages[i])
                    else:
                        for source in readers:w.append(source)
                except ValueError:raise ServiceError('页码格式不对或超出范围。') from None
                w.write(target)
        if m==3 and Path(target).resolve() in [Path(f).resolve() for f in files]:hint.setText('输出不能覆盖原文件。');return
        hint.setText('正在处理…');app.job(work,lambda d,e:hint.setText(str(e) if e else '导出完成。'),'view')
    l.addWidget(button('选择并导出',run,'Primary'));l.addStretch()

def srt_parse(s):
    blocks=re.split(r'\n\s*\n',s.strip().replace('\r',''))
    result=[]
    for b in blocks:
        lines=b.splitlines()
        if lines and lines[0].strip().isdigit():lines=lines[1:]
        if len(lines)<2 or not re.fullmatch(r'\d{2}:\d{2}:\d{2}[,.]\d{3}\s*-->\s*\d{2}:\d{2}:\d{2}[,.]\d{3}',lines[0].strip()):return []
        result.append((lines[0], ' '.join(p.strip() for p in lines[1:])))
    return result

def srt_time(sec):
    ms=max(0,int(float(sec)*1000+0.5))
    return f'{ms//3600000:02}:{ms//60000%60:02}:{ms//1000%60:02},{ms%1000:03}'

def srt_render(items):
    return '\n\n'.join(f'{i+1}\n{time}\n{text}' for i,(time,text) in enumerate(items))+'\n'

def coin(d,k):
    if d.get(k) is None:return '未知'
    return format((Decimal(d[k])/Decimal(d['units_per_coin'])).quantize(Decimal('.0001'),rounding=ROUND_UP).normalize(),'f')

def subtitle_ui(app,l):
    row=QHBoxLayout();l.addLayout(row);edit=QTextEdit();edit.setPlaceholderText('在这里编辑 SRT 字幕');hint=wrap('可本地编辑字幕；云端服务先报价，确认后才上传内容和扣币。','Muted')
    def imp():
        f,_=QFileDialog.getOpenFileName(app,'导入字幕','','SRT (*.srt)')
        if f:
            try:edit.setPlainText(Path(f).read_text(encoding='utf-8-sig'))
            except (OSError,UnicodeError):hint.setText('无法读取字幕，请确认是 UTF-8 文件。')
    def exp():
        f=save(app,'导出字幕','字幕.srt','SRT (*.srt)')
        if f:
            try:Path(f).write_text(edit.toPlainText(),encoding='utf-8');hint.setText('已导出字幕。')
            except OSError:hint.setText('无法写入字幕文件。')
    row.addWidget(button('导入 SRT',imp));row.addWidget(button('导出 SRT',exp))
    languages=QComboBox();languages.addItems(['英语','日语','韩语','西班牙语','法语']);row.addWidget(languages)
    translate=button('DeepSeek 双语翻译',lambda:translate_now(),'Primary');row.addWidget(translate)
    recognize=button('云端识别',lambda:recognize_now());row.addWidget(recognize)
    retry=button('重试原任务',lambda:resume());retry.hide();row.addWidget(retry);l.addWidget(hint);l.addWidget(edit,1)
    pending={}
    def job(path,meta,payload,finish):
        if pending:hint.setText('上一次任务尚未确认，请先用「重试原任务」。');return
        if not app.owner:app.sign_in_dialog();return
        request=uid();base={'X-Bowen-Request':request}
        def got(d,e):
            if e:hint.setText(str(e));return
            if QMessageBox.question(app,'确认扣除潼币',f"本次最多扣除 {coin(d,'max_quanta')} 潼币。确认后提交给云端处理？")!=QMessageBox.StandardButton.Yes:
                hint.setText('已取消，未上传内容。');return
            hdr={**base,'X-Bowen-Quote':d['quote_token']}
            pending.update(path=path,payload=payload,headers=hdr,finish=finish)
            resume()
        app.job(lambda:app.api.call(path,{'billing':'precise','price':'site_fixed_v1','op':'quote'},meta,extra_headers=base),got,'view')
    def resume():
        if not pending:return
        retry.setEnabled(False);translate.setEnabled(False);recognize.setEnabled(False);hint.setText('正在等待云端结果…')
        def done(d,e):
            retry.setEnabled(True);translate.setEnabled(True);recognize.setEnabled(True)
            if e:
                if e.status in (0,409,503):
                    retry.show();hint.setText(str(e)+' 可重试同一个任务，不新建扣费请求。')
                else:pending.clear();retry.hide();hint.setText(str(e))
                return
            finish=pending.pop('finish');pending.clear();retry.hide();finish(d)
            hint.setText('本次扣除 '+coin(d,'charge_quanta')+' 潼币，剩余 '+coin(d,'balance_quanta')+' 潼币。')
        app.job(lambda:app.api.call(pending['path'],{'billing':'precise','price':'site_fixed_v1','op':'run'},pending['payload'],extra_headers=pending['headers'],timeout=80),done,'view')
    def translate_now():
        rows=srt_parse(edit.toPlainText());texts=[t for _,t in rows];sizes=[len(t.encode('utf-16-le'))//2 for t in texts]
        if not 1<=len(texts)<=25 or any(not 1<=n<=600 for n in sizes) or sum(sizes)>4000:
            hint.setText('请选择有效 SRT，每批 1–25 条，每条最多 600 字。');return
        lang=['en','ja','ko','es','fr'][languages.currentIndex()]
        job('/api/subtitle-translate',{'target':lang,'counts':[sizes]},{'target':lang,'texts':texts},lambda d:edit.setPlainText(srt_render([(t,zh+'\n'+target) for (t,zh),target in zip(rows,d['translations'])])))
    def recognize_now():
        f,_=QFileDialog.getOpenFileName(app,'选择视频或音频','','媒体 (*.wav *.mp4 *.mkv *.mov *.mp3 *.m4a)')
        if not f:return
        def read():
            with tempfile.TemporaryDirectory() as d:
                path=Path(f)
                exe=shutil.which('ffmpeg')
                if exe and re.match(r'(?i)^https?://',str(path)) is None and path.suffix.lower()!='.wav':
                    temp=Path(d)/'audio.wav'
                    subprocess.run([exe,'-nostdin','-loglevel','error','-i',str(path.resolve()),'-vn','-ac','1','-ar','16000','-t','60','-c:a','pcm_s16le',str(temp)],check=True,timeout=60,creationflags=0x08000000 if os.name=='nt' else 0)
                    path=temp
                try:
                    with wave.open(str(path),'rb') as w:
                        if (w.getnchannels(),w.getsampwidth(),w.getframerate())!=(1,2,16000):raise ValueError()
                        return w.readframes(60*16000)
                except (OSError,ValueError,wave.Error):raise ServiceError('请选择 16 kHz 单声道 WAV，或安装 FFmpeg 后选择视频。') from None
        def ready(d,e):
            if e:hint.setText(str(e));return
            def result(x):
                edit.setPlainText(srt_render([(srt_time(c['start'])+' --> '+srt_time(c['end']),c['text']) for c in x['cues']]))
            job('/api/subtitle-baidu',{'counts':[len(d)]},d,result)
        app.job(read,ready,'view')

def games_ui(app,l):
    from games import Board,NAMES
    selector=QComboBox();keys=list(NAMES);selector.addItems([NAMES[k] for k in keys]);head=QHBoxLayout();head.addWidget(selector,1)
    head.addWidget(button('开始',lambda:start(),'Primary'));head.addWidget(button('排行榜',lambda:rank()))
    l.addLayout(head);help=wrap('方向键或 WASD 操作；空格射击/速降；Esc 结束。登录后可同步已取得的成绩。','Muted')
    l.addWidget(help);display=QStackedWidget();l.addWidget(display,1);boards={k:Board(k) for k in keys}
    state={'ticket':None,'key':None,'owner':None}
    for k,b in boards.items():
        display.addWidget(b);b.result.connect(lambda score,k=k:result(k,score))
    def choose(i):
        for b in boards.values():b.timer.stop();b.running=False
        state.update(ticket=None,key=None,owner=None)
        display.setCurrentIndex(i);help.setText('点击开始。')
    selector.currentIndexChanged.connect(choose)
    def start():
        k=keys[selector.currentIndex()]
        for b in boards.values():b.timer.stop();b.running=False
        state.update(ticket=None,key=k,owner=app.owner.get('username'))
        if not state['owner']:boards[k].start();return
        def ready(d,e):
            if k!=keys[selector.currentIndex()]:return
            if not e:state['ticket']=d['ticket']
            else:help.setText('排行榜暂不可用，本局仅在本机游玩。')
            boards[k].start()
        app.job(lambda:app.api.call('/api/game-rank',body={'action':'start','game':k}),ready,'view')
    def result(k,score):
        ticket=state.get('ticket')
        if score<1 or not ticket or app.owner.get('username')!=state.get('owner'):return
        state['ticket']=None
        app.job(lambda:app.api.call('/api/game-rank',body={'action':'submit','game':k,'score':score,'ticket':ticket}),lambda d,e:help.setText(str(e) if e else '本局成绩已提交。'),'view')
    def rank():
        k=keys[selector.currentIndex()]
        def ready(d,e):
            if e:help.setText(str(e));return
            rows=d['rows'];dlg=QDialog(app);dlg.setWindowTitle(NAMES[k]+'排行榜')
            ll=QVBoxLayout(dlg);ll.addWidget(wrap('\n'.join(f"{r['rank']}. {r['nickname']}    {r['score']}" for r in rows) or '还没有分数。'))
            ll.addWidget(button('关闭',dlg.close));dlg.exec()
        app.job(lambda:app.api.call('/api/game-rank',{'game':k}),ready,'view')
