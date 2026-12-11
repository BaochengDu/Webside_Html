"""Native meeting minutes. Pricing only receives counts; never submits before confirmation."""
from pathlib import Path
from decimal import Decimal, ROUND_CEILING, ROUND_DOWN
from datetime import datetime, timezone
import re
from native_ui import (QFileDialog,QApplication,QMessageBox,QScrollArea,QTextEdit,QHBoxLayout,wrap,button,panel,uid,
                       ServiceError)

ROUTES={'speech':'/api/subtitle-baidu','minutes':'/api/subtitle-translate'}
def units(text):return len(text.encode('utf-16-le'))//2

def amount(q,u,up=True):
    return format((Decimal(str(q))/Decimal(str(u))).quantize(Decimal('.0001'),rounding=ROUND_CEILING if up else ROUND_DOWN),'f').rstrip('0').rstrip('.') or '0'

def request(api,segment,op,body):
    q={'billing':'precise','price':'site_fixed_v1','op':op}
    if segment['kind']=='minutes':q['tool']='minutes'
    hdr={'X-Bowen-Request':segment['id']}
    if segment.get('quote') and op!='quote':hdr['X-Bowen-Quote']=segment['quote']['quote_token']
    return api.call(ROUTES[segment['kind']],q,body,extra_headers=hdr,timeout=85 if op=='run' else 16)

def quote(api,s):
    return request(api,s,'quote',{'counts':s['counts']})

def resolve(api,s):
    if s.get('receipt'):return s['receipt']
    key='minutes' if s['kind']=='minutes' else 'cues'
    if s.get('attempted'):
        d=request(api,s,'status',{})
        if key in d:s['receipt']=d;return d
        reason=d.get('settlement_state')
        if reason=='paid_result_expired':
            s['closed']=True;raise ServiceError('原任务已扣币，结果已过可恢复期限。不会再次提交。',409)
        if reason=='released':
            s['closed']=True;raise ServiceError('原任务失败，未扣币。可重新获取报价。',422)
        if reason not in ('not_found','not_launched'):raise ServiceError('原任务仍未结算，请稍后查原任务。',409)
    try:expiry=datetime.fromisoformat(s['quote']['expires_at'].replace('Z','+00:00'))
    except (ValueError,KeyError,AttributeError):raise ServiceError('报价无效，请重新报价。',422)
    if (expiry-datetime.now(timezone.utc)).total_seconds()<2:
        q=quote(api,s);old=s['quote']
        if q['units_per_coin']!=old['units_per_coin'] or int(q['max_quanta'])>int(old['max_quanta']):
            s['closed']=True;raise ServiceError('价格已变化，请重新报价确认。',422)
        s['quote']=q
    s['attempted']=True
    try:
        result=request(api,s,'run',s['payload'])
        if key not in result:raise ServiceError('服务器未返回完整结果，请查询原任务。',503)
        s['receipt']=result
        return result
    except ServiceError as e:
        if e.status in (401,402,429):s['attempted']=False
        raise

def draft(data):
    actions=[str(x['task'])+'｜负责人：'+(x.get('owner') or '未明确')+'｜截止：'+(x.get('due') or '未明确')
             for x in data.get('actions',[])]
    groups=[('讨论要点',data.get('topics',[])),('会议决议',data.get('decisions',[])),('行动事项',actions),('待确认问题',data.get('open',[]))]
    return '# '+str(data['title'])+'\n\n## 摘要\n'+str(data['summary'])+'\n\n'+'\n\n'.join('## '+t+'\n'+'\n'.join('- '+str(x) for x in (rows or ['未明确提及'])) for t,rows in groups)+'\n'

def audio_segments(path):
    from subtitles_native import media_pcm, pcm_parts
    f=Path(path)
    if f.stat().st_size>35*1024*1024:raise ServiceError('请选择 35 MB 内的音频。')
    raw=media_pcm(f,max_seconds=600)
    if not 32000<=len(raw)<=600*32000:raise ServiceError('音频长度需在 1 秒到 10 分钟之间。')
    offset=0;out=[]
    for part in pcm_parts(raw,85):
        out.append({'kind':'speech','id':uid(),'counts':[len(part)],'payload':part,'offset':offset})
        offset+=len(part)/32000
    return out

def install_minutes(app,layout):
    view=QScrollArea();view.setWidgetResizable(True);body,l=panel('Canvas');view.setWidget(body);layout.addWidget(view,1)
    coin,c=panel('Coin');c.addWidget(wrap('★ 使用潼币支付','PaneTitle'));balance=wrap('登录后显示余额');c.addWidget(balance);l.addWidget(coin)
    def update_balance(d):
        if 'balance_quanta' in d and d.get('units_per_coin'):
            balance.setText('剩余 '+amount(d['balance_quanta'],d['units_per_coin'],False)+' 潼币')
        elif 'balance_cents' in d:balance.setText('剩余 '+amount(d['balance_cents'],100,False)+' 潼币')
    if app.owner:app.cached_job('wallet',app.api.account,lambda d,e:update_balance(d) if not e else None)
    l.addWidget(wrap('1  选择录音并转写','PaneTitle'))
    l.addWidget(wrap('支持常见音频格式，最长 10 分钟、最多 35 MB。先报价，确认后才发送音频；请勿上传不宜外传的录音。','Muted'))
    file_label=wrap('未选择录音','Muted');l.addWidget(file_label)
    input_row=QHBoxLayout();l.addLayout(input_row)
    audio_status=wrap('','Muted');l.addWidget(audio_status)
    l.addWidget(wrap('2  核对逐字稿','PaneTitle'))
    transcript=QTextEdit();transcript.setPlaceholderText('转写后可在此核对人名、专有名词和数字，也可以直接粘贴已有逐字稿。');transcript.setMinimumHeight(160);l.addWidget(transcript)
    l.addWidget(wrap('给 AI 的编写要求（可选）','PaneTitle'))
    preferences=QTextEdit();preferences.setPlaceholderText('例如：把王力改成王莉；只列决议和待办；按发言议题分组。');preferences.setFixedHeight(82);l.addWidget(preferences)
    mins_row=QHBoxLayout();l.addLayout(mins_row);minutes_status=wrap('','Muted');l.addWidget(minutes_status)
    l.addWidget(wrap('3  查看、编辑和下载纪要','PaneTitle'))
    output=QTextEdit();output.setPlaceholderText('生成的会议纪要会显示在这里。');output.setMinimumHeight(180);l.addWidget(output)
    download=QHBoxLayout();l.addLayout(download)
    if not hasattr(app,'minutes_sessions'):app.minutes_sessions={}
    owner=app.owner.get('username','')
    epoch=app.view_epoch
    def visible():return app.view_epoch==epoch
    state=app.minutes_sessions.setdefault(owner,{'file':None,'audio':None,'minutes':None,'busy':False,'transcript':'','preferences':'','result':''})
    if state['file']:file_label.setText(Path(state['file']).name)
    state['refresh_view']=None
    for k,w in [('transcript',transcript),('preferences',preferences),('result',output)]:
        w.setPlainText(state[k]);w.textChanged.connect(lambda key=k,widget=w:state.__setitem__(key,widget.toPlainText()))
    def note_balance(r):
        if 'balance_quanta' in r:update_balance(r)
        if app.owner and any(k in r for k in ('balance_quanta','balance_cents')):
            f=app.read_json('read:wallet') or {}
            app.write_json('read:wallet',{**f,**{k:r[k] for k in ('balance_quanta','balance_cents','units_per_coin') if k in r}})
    def refresh():
        if not visible():return
        lock=state['busy'];a=state['audio'];m=state['minutes']
        select.setEnabled(not lock and not a);price_audio.setEnabled(not lock and bool(state['file']) and not a)
        retry_audio.setVisible(bool(a));retry_audio.setEnabled(not lock)
        price_minutes.setEnabled(not lock and bool(transcript.toPlainText().strip()) and not m)
        retry_minutes.setVisible(bool(m));retry_minutes.setEnabled(not lock)
        transcript.setReadOnly(lock);preferences.setReadOnly(lock or bool(m))
    state['refresh_view']=refresh
    def signed_work(fn,cb):
        def done(r,e):
            if visible():cb(r,e)
            else:
                state['busy']=False
                view_refresh=state.get('refresh_view')
                if view_refresh:view_refresh()
        app.job(fn,done,'session')
    def sign():
        if state['busy']:return False
        if not app.owner:
            app.sign_in_dialog(lambda:app.open_tool(6));return False
        return True
    def choose():
        f,_=QFileDialog.getOpenFileName(app,'选择会议录音','','音频 (*.wav *.mp3 *.m4a *.ogg *.flac *.aac *.opus *.webm);;所有文件 (*)')
        if f:state['file']=f;file_label.setText(Path(f).name);refresh()
    def priced_audio():
        if not sign() or not state['file']:return
        f=state['file'];state['busy']=True;audio_status.setText('正在本机读取音频、获取报价…');refresh()
        def work():
            segments=audio_segments(f)
            for s in segments:s['quote']=quote(app.api,s)
            return segments
        def done(parts,error):
            state['busy']=False
            if error:audio_status.setText(str(error));refresh();return
            total=sum(int(s['quote']['max_quanta']) for s in parts);u=parts[0]['quote']['units_per_coin']
            if any(s['quote']['units_per_coin']!=u for s in parts):
                audio_status.setText('分段报价单位不一致，请重试。');refresh();return
            if QMessageBox.question(app,'确认转写会议录音','本次最多扣除 '+amount(total,u)+' 潼币。\n确认后仅向语音服务发送音频，是否继续？')!=QMessageBox.StandardButton.Yes:
                audio_status.setText('已取消，未上传音频，未扣币。');refresh();return
            state['audio']=parts;run_audio()
        signed_work(work,done)
    def run_audio():
        if not sign():return
        parts=state['audio']
        if not parts:return
        state['busy']=True;refresh()
        def step():
            idx=next((i for i,s in enumerate(parts) if not (s.get('displayed') or s.get('closed'))),None)
            if idx is None:
                state['audio']=None;state['busy']=False
                audio_status.setText('已保留成功转写的段落。' if any(s.get('closed') for s in parts) else '转写完成，请核对逐字稿。')
                refresh();return
            seg=parts[idx];audio_status.setText(f'正在转写第 {idx+1}/{len(parts)} 段…')
            def done(r,e):
                if e:
                    state['busy']=False;audio_status.setText(str(e))
                    if seg.get('closed') and QMessageBox.question(app,'跳过未完成音频','保留已转写的部分，继续处理剩余段落？')==QMessageBox.StandardButton.Yes:
                        state['busy']=True;step();return
                    refresh();return
                if seg.get('displayed'):step();return
                note_balance(r)
                lines=[]
                for cue in r['cues']:
                    t=max(0,int(seg['offset']+float(cue['start'])))
                    lines.append(f'[{t//60:02d}:{t%60:02d}] '+str(cue['text']).strip())
                seg['displayed']=True
                original=transcript.toPlainText().rstrip()
                transcript.setPlainText((original+'\n' if original else '')+'\n'.join(lines))
                step()
            signed_work(lambda:resolve(app.api,seg),done)
        step()
    def priced_minutes():
        if not sign():return
        text=transcript.toPlainText().strip();extra=preferences.toPlainText().strip()
        if not 1<=units(text)<=12000 or units(extra)>600:
            minutes_status.setText('逐字稿须为 1–12000 字；AI 编写要求最多 600 字。');return
        seg={'kind':'minutes','id':uid(),'counts':[units(text)]+([units(extra)] if extra else []),
             'payload':{'transcript':text,**({'requirements':extra} if extra else {})}}
        state['busy']=True;minutes_status.setText('正在获取纪要报价…');refresh()
        def done(r,e):
            state['busy']=False
            if e:minutes_status.setText(str(e));refresh();return
            seg['quote']=r
            if QMessageBox.question(app,'确认生成会议纪要','本次最多扣除 '+amount(r['max_quanta'],r['units_per_coin'])+' 潼币。\n确认后将提交逐字稿'+('及 AI 编写要求' if extra else '')+'，是否继续？')!=QMessageBox.StandardButton.Yes:
                minutes_status.setText('已取消，未提交内容，未扣币。');refresh();return
            state['minutes']=seg;run_minutes()
        signed_work(lambda:quote(app.api,seg),done)
    def run_minutes():
        if not sign():return
        seg=state['minutes']
        if not seg:return
        state['busy']=True;minutes_status.setText('正在整理会议纪要…');refresh()
        def done(r,e):
            state['busy']=False
            if e:
                minutes_status.setText(str(e))
                if seg.get('closed'):state['minutes']=None
            else:
                state['minutes']=None;output.setPlainText(draft(r['minutes']));note_balance(r)
                minutes_status.setText('已生成纪要，实扣 '+amount(r['charge_quanta'],r['units_per_coin'])+' 潼币。')
            refresh()
        signed_work(lambda:resolve(app.api,seg),done)
    def save(w,name,txt=False):
        body=w.toPlainText().strip()
        if not body:return
        out,_=QFileDialog.getSaveFileName(app,'保存文件',name,'文本文件 (*.txt)' if txt else 'Markdown (*.md)')
        if not out:return
        try:Path(out).write_text(re.sub(r'^#{1,4}[ \t]+','',body,flags=re.M) if txt and w is output else body,encoding='utf-8-sig' if txt else 'utf-8')
        except OSError:minutes_status.setText('无法写入文件，请改用其他位置。')
    select=button('选择录音',choose);price_audio=button('获取转写报价',priced_audio,'Primary');retry_audio=button('继续原转写',run_audio)
    for b in (select,price_audio,retry_audio):input_row.addWidget(b)
    price_minutes=button('获取纪要报价',priced_minutes,'Primary');retry_minutes=button('查询或继续原任务',run_minutes)
    for b in (price_minutes,retry_minutes,button('下载逐字稿',lambda:save(transcript,'会议逐字稿.txt',True))):mins_row.addWidget(b)
    for title,fn in [('下载 Markdown',lambda:save(output,'会议纪要.md')),('下载 TXT',lambda:save(output,'会议纪要.txt',True)),('复制纪要',lambda:QApplication.clipboard().setText(output.toPlainText()))]:
        download.addWidget(button(title,fn))
    transcript.textChanged.connect(refresh);refresh()
