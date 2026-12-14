const enc=new TextEncoder();
const mime='application/vnd.openxmlformats-officedocument.wordprocessingml.document';
const esc=s=>s.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\ufffe\uffff]/g,'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&apos;'}[c]));
const xml='<?xml version="1.0" encoding="UTF-8" standalone="yes"?>';
const w='http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const rel='http://schemas.openxmlformats.org/package/2006/relationships';
function crc(bytes){let v=-1;for(const x of bytes){v^=x;for(let j=0;j<8;j++)v=(v>>>1)^((v&1)?0xedb88320:0);}return (v^-1)>>>0;}
const fontAliases={timesnewroman:'Times New Roman',timesroman:'Times New Roman',arial:'Arial',helvetica:'Arial',courier:'Courier New',dengxian:'DengXian',dengxianlight:'DengXian Light',aptos:'Aptos',aptosdisplay:'Aptos Display',simsun:'SimSun',simhei:'SimHei',microsoftyahei:'Microsoft YaHei',segoeuiemoji:'Segoe UI Emoji'};
function fontInfo(raw,fallback){
 const n=(raw||fallback||'Arial').replace(/^[A-Z]{6}\+/,'');
 const k=n.toLowerCase().replace(/[^a-z0-9]+/g,'').replace(/(?:psmt|ps|mt|bolditalic|boldoblique|semibold|bold|italic|oblique|regular)$/,'');
 const family=fontAliases[k]||(n==='sans-serif'?'Arial':n==='serif'?'Times New Roman':n.replace(/(?:[- ,]?(?:BoldItalic|BoldOblique|SemiBold|Bold|Italic|Oblique|Regular))+$/i,'')||'Arial');
 return {family,bold:/bold|heavy|black/i.test(n),italic:/italic|oblique/i.test(n)};
}
// PDF.js getTextContent omits fill colors. Read the matching glyph stream
// from the operator list, failing closed to default ink when it does not match.
export function textPaint(tx,ops,O){
 const items=new Map(), colors=[], seq=[];
 let fill='000000', stroke='000000', mode=0;
 const stack=[];
 const rgb=arg=>arg?.length===3?[...arg].map(n=>Math.max(0,Math.min(255,Number(n)||0)).toString(16).padStart(2,'0')).join(''):null;
 const normalize=t=>t.normalize('NFKC').replace(/[\s\u200b\u200e\u200f\u202a-\u202e\ufeff]/gu,'');
 for(let i=0;i<ops.fnArray.length;i++){
   const n=ops.fnArray[i],a=ops.argsArray[i];
   if(n===O.save||n===O.paintFormXObjectBegin)stack.push([fill,stroke,mode]);
   else if(n===O.restore||n===O.paintFormXObjectEnd){if(stack.length)[fill,stroke,mode]=stack.pop();}
   else if(n===O.setFillRGBColor)fill=rgb(a)||fill;
   else if(n===O.setStrokeRGBColor)stroke=rgb(a)||stroke;
   else if(n===O.setTextRenderingMode)mode=Number(a?.[0])||0;
   else if(n===O.showText&&Array.isArray(a?.[0])&&mode%4!==3){
     for(const glyph of a[0]){
       if(typeof glyph?.unicode!=='string')continue;
       const key=normalize(glyph.unicode);
       for(let j=0;j<key.length;j++){
         if(seq.length>=2200000)return items;
         seq.push(key[j]);colors.push(mode%4===1?stroke:fill);
       }
     }
   }
 }
 const text=seq.join('');let pos=0;
 for(const t of tx.items){
   if(typeof t.str!=='string')continue;
   const key=normalize(t.str);
   if(!key)continue;
   let match=pos;
   if(!text.startsWith(key,pos)){
      match=text.slice(pos,pos+Math.max(160,key.length+128)).indexOf(key);
      if(match<0)continue;
      match+=pos;
   }
   const shades=colors.slice(match,match+key.length);
   pos=match+key.length;
   let offset=0;const spans=[];
   for(const char of t.str.trim()){
      const n=normalize(char).length,ink=shades[offset]||spans.at(-1)?.color||'000000';
      offset+=n;
      if(spans.at(-1)?.color===ink)spans.at(-1).text+=char;
      else spans.push({text:char,color:ink});
   }
   if(spans.length)items.set(t,spans);
 }
 return items;
}
export function pageLayout(tx,viewport,fontLookup=()=>null,paint=new Map()){
 const {width,height}=viewport;
 const rows=[];
 for(const t of tx.items){
  if(typeof t.str!=='string'||!t.transform||!t.str.trim())continue;
  const [a,b,c,d,e,f]=t.transform;
  const [x,baseline]=viewport.convertToViewportPoint(e,f);
  const size=Math.min(180,Math.max(3,Math.hypot(c,d)||Math.hypot(a,b)||t.height||11));
  const style=tx.styles[t.fontName]||{};
  const visible=t.str.trim();
  const weight=t.width/Math.max(1,Array.from(t.str).length);
  const start=x+(t.str.length-t.str.trimStart().length)*weight;
  const end=x+t.width-(t.str.length-t.str.trimEnd().length)*weight;
  const top=baseline-size*(Number.isFinite(style.ascent)?style.ascent:.82);
  const row=rows.findLast(r=>Math.abs(r.baseline-baseline)<2.2 && start>=r.x1-1.5);
  const font=fontInfo(fontLookup(t.fontName),style.fontFamily);
  const source=paint.get(t)||[{text:visible,color:'000000'}];
  const runs=source.map(r=>({...r,x0:start,x1:end,size,...font}));
  const run=runs[0];
  if(row){
   const prior=row.runs.at(-1);
   if((/^\s/.test(t.str)||start-prior.x1>size*.20) && !(/[\u2e80-\uffef]$/.test(prior.text)&&/^[\u2e80-\uffef]/.test(run.text))) run.text=' '+run.text;
   row.runs.push(...runs);row.x1=Math.max(row.x1,end);row.y=Math.min(row.y,top);row.step=Math.max(row.step,size*1.13);
  }else rows.push({x0:start,x1:end,y:top,baseline,step:size*1.13,runs});
 }
 rows.sort((a,b)=>a.y-b.y||a.x0-b.x0);
 const side=Math.min(72,width*.12), usable=width-2*side;
 const edges=new Map();
 for(const r of rows){const key=Math.round(r.x1/2)*2;if(r.runs.map(x=>x.text).join('').length>8)edges.set(key,(edges.get(key)||0)+1);}
 const right=[...edges].sort((a,b)=>b[1]-a[1])[0]?.[0];
 let prev=12;
 for(const row of rows){
   row.before=Math.max(0,row.y-prev);
   row.alignment=row.x1-row.x0<usable*.85&&Math.abs(row.x0+row.x1-width)<6?'center':
       right&&row.x0>side+36&&row.x1-row.x0<usable*.80&&Math.abs(row.x1-right)<4?'right':'left';
   prev=Math.max(row.y,prev)+row.step;
 }
 return {width,height,side,rows};
}
export function docx(pages,pictures=new Map()){
 const tw=n=>Math.round(n*20);
 const run=r=>'<w:r><w:rPr><w:rFonts w:ascii="'+esc(r.family)+'" w:hAnsi="'+esc(r.family)+'" w:eastAsia="'+esc(r.family)+'" w:cs="'+esc(r.family)+'"/>'+(r.bold?'<w:b/>':'')+(r.italic?'<w:i/>':'')+(r.color?'<w:color w:val="'+r.color+'"/>':'')+'<w:sz w:val="'+Math.round(r.size*2)+'"/><w:szCs w:val="'+Math.round(r.size*2)+'"/></w:rPr><w:t xml:space="preserve">'+esc(r.text)+'</w:t></w:r>';
 const drawing=(i,p)=>`<w:p><w:pPr><w:spacing w:before="0" w:after="0" w:line="240" w:lineRule="auto"/><w:jc w:val="center"/></w:pPr><w:r><w:drawing><wp:inline><wp:extent cx="${p.w}" cy="${p.h}"/><wp:docPr id="${i+1}" name="Page ${i+1}"/><a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic><pic:nvPicPr><pic:cNvPr id="${i+1}" name="Page ${i+1}"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="rId${i+1}"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="${p.w}" cy="${p.h}"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>`;
 const document=xml+`<w:document xmlns:w="${w}" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture"><w:body>`+
  pages.map((page,i)=>{
    let body='',section='';
    if(Array.isArray(page)){ // Older callers can still pass plain text.
      body=page.map(line=>'<w:p>'+run({text:line,family:'Arial',size:11})+'</w:p>').join('');
      section='<w:sectPr/>';
    }else{
      const {width,height,side,rows}=page,picture=pictures.get(i);
      const left=picture?360:tw(side),top=picture?360:240;
      section=`<w:sectPr><w:type w:val="nextPage"/><w:pgSz w:w="${tw(width)}" w:h="${tw(height)}"${width>height?' w:orient="landscape"':''}/><w:pgMar w:top="${top}" w:right="${left}" w:bottom="${top}" w:left="${left}" w:header="0" w:footer="0" w:gutter="0"/></w:sectPr>`;
      body=picture?drawing(i,picture):rows.map(row=>{
        const ind=row.alignment==='center'?0:tw(row.x0-side);
        const right=row.alignment==='center'?0:Math.min(0,tw(width-side-row.x1-2));
        return `<w:p><w:pPr><w:widowControl w:val="0"/><w:spacing w:before="${tw(row.before)}" w:after="0" w:line="${tw(row.step)}" w:lineRule="exact"/><w:ind w:left="${ind}" w:right="${right}"/><w:jc w:val="${row.alignment}"/></w:pPr>`+row.runs.map(run).join('')+'</w:p>';
      }).join('');
    }
    const marker='<w:p><w:pPr><w:spacing w:before="0" w:after="0" w:line="20" w:lineRule="exact"/>';
    return body+(i===pages.length-1?section:marker+section+'</w:pPr></w:p>');
  }).join('')+'</w:body></w:document>';
 const data={'[Content_Types].xml':xml+'<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="jpg" ContentType="image/jpeg"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
 '_rels/.rels':xml+'<Relationships xmlns="'+rel+'"><Relationship Id="rId1" Target="word/document.xml" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument"/></Relationships>','word/document.xml':document};
 if(pictures.size){
   let rs='';
   for(const [i,p] of pictures){data[`word/media/page-${i+1}.jpg`]=p.bytes;rs+=`<Relationship Id="rId${i+1}" Target="media/page-${i+1}.jpg" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image"/>`;}
   data['word/_rels/document.xml.rels']=xml+`<Relationships xmlns="${rel}">${rs}</Relationships>`;
 }
 const chunks=[], central=[];let offset=0,total=0;
 for(const [path,value] of Object.entries(data)){
   const k=enc.encode(path),v=typeof value==='string'?enc.encode(value):value,sum=crc(v);
   const a=new Uint8Array(30+k.length),b=new Uint8Array(46+k.length),l=new DataView(a.buffer),r=new DataView(b.buffer);
   l.setUint32(0,0x04034b50,true);l.setUint16(4,20,true);l.setUint16(12,33,true);l.setUint32(14,sum,true);l.setUint32(18,v.length,true);l.setUint32(22,v.length,true);l.setUint16(26,k.length,true);a.set(k,30);
   r.setUint32(0,0x02014b50,true);r.setUint16(4,20,true);r.setUint16(6,20,true);r.setUint16(14,33,true);r.setUint32(16,sum,true);r.setUint32(20,v.length,true);r.setUint32(24,v.length,true);r.setUint16(28,k.length,true);r.setUint32(42,offset,true);b.set(k,46);
   chunks.push(a,v);central.push(b);offset+=a.length+v.length;total+=b.length;
 }
 const tail=new DataView(new ArrayBuffer(22));tail.setUint32(0,0x06054b50,true);tail.setUint16(8,central.length,true);tail.setUint16(10,central.length,true);tail.setUint32(12,total,true);tail.setUint32(16,offset,true);
 return new Blob([...chunks,...central,tail.buffer],{type:mime});
}
if(typeof document!=="undefined" && document.getElementById("word-mode")){
 const $=id=>document.getElementById(id), mode=$('word-mode');
 const input=$('word-file'), result=$('word-result'), notice=$('word-status'), quote=$('word-quote'),buy=$('word-buy');
 let current=null, index=0, busy=false, pending=false, downloading=false;
 const msg=s=>{notice.textContent=s;};
 const showWord=yes=>{mode.setAttribute('aria-pressed',String(yes));$('pdf-other').hidden=yes;$('pdf-word').hidden=!yes;};
 mode.addEventListener('click',()=>{document.querySelectorAll('[data-mode]').forEach(x=>x.setAttribute('aria-pressed','false'));showWord(true);});
 document.querySelectorAll('[data-mode]').forEach(x=>x.addEventListener('click',()=>showWord(false)));
 if(location.hash==='#word')mode.click();
 let previewUrl='';
 function render(){
   const p=current.pages,area=$('word-preview');$('word-pages').textContent=`第 ${index+1} / ${p.length} 页`;
   if(previewUrl){URL.revokeObjectURL(previewUrl);previewUrl='';}
   if(current.pictures.has(index)){
     const img=document.createElement('img');img.alt='原 PDF 图片页（不转为文字）';img.style.maxWidth='100%';img.width=Math.round(current.pages[index].width);
     previewUrl=URL.createObjectURL(new Blob([current.pictures.get(index).bytes],{type:'image/jpeg'}));img.src=previewUrl;area.replaceChildren(img);
   }else{
     const page=p[index], sheet=document.createElement('div');
     sheet.style.cssText='background:#fff;color:#171222;margin:auto;position:relative;overflow:hidden;box-shadow:0 1px 5px #2a16342b;';
     const scale=Math.max(.15,Math.min(1,(area.clientWidth-24)/page.width));
     sheet.style.width=page.width*scale+'px';sheet.style.height=page.height*scale+'px';
     for(const row of page.rows){
       const node=document.createElement('div');
       node.style.cssText='position:absolute;white-space:pre;line-height:1.1;max-width:100%;';
       node.style.left=(row.alignment==='center'?0:row.x0*scale)+'px';
       node.style.top=row.y*scale+'px';
       if(row.alignment==='center'){node.style.width='100%';node.style.textAlign='center';}
       for(const r of row.runs){
         const span=document.createElement('span');span.textContent=r.text;
         span.style.fontFamily=r.family;span.style.fontSize=r.size*scale+'px';
         span.style.color='#'+r.color;span.style.fontWeight=r.bold?'bold':'normal';span.style.fontStyle=r.italic?'italic':'normal';
         node.append(span);
       }
       sheet.append(node);
     }
     area.replaceChildren(sheet);
   }
   $('word-back').disabled=!index;$('word-next').disabled=index+1>=p.length;
 }
 $('word-back').onclick=()=>{index--;render();};$('word-next').onclick=()=>{index++;render();};
 $('word-pick').onclick=()=>input.click();
 function update(){input.disabled=busy||pending;$('word-pick').disabled=busy||pending;quote.disabled=busy||pending;buy.disabled=busy;}
 input.onchange=async()=>{
   const file=input.files[0];input.value='';if(!file||busy||pending)return;
   if(previewUrl){URL.revokeObjectURL(previewUrl);previewUrl='';$('word-preview').replaceChildren();}
   result.hidden=true;buy.hidden=true;$('word-login').hidden=true;current=null;downloading=false;
   if(file.size>30000000){msg('文件超过 30 MB。');return;}
   busy=true;update();msg('正在本机读取文字层…');let task;
   try{
     const lib=await import('/vendor/local-pdf-preview/pdf.min.mjs');
     lib.GlobalWorkerOptions.workerSrc='/vendor/local-pdf-preview/pdf.worker.min.mjs';
     const buffer=await file.arrayBuffer();
     const hash=[...new Uint8Array(await crypto.subtle.digest('SHA-256',buffer))].map(x=>x.toString(16).padStart(2,'0')).join('');
     task=lib.getDocument({data:new Uint8Array(buffer),isEvalSupported:false,useSystemFonts:true,enableXfa:false,fontExtraProperties:true,disableAutoFetch:true,disableStream:true,disableRange:true});
     const pdf=await task.promise;
     if(pdf.numPages<1||pdf.numPages>100){msg('目前仅支持 1 至 100 页的 PDF。');return;}
     const pages=[],picturePages=[];let count=0,images=0,structured=false;
     const imageOps=new Set(['paintImageXObject','paintInlineImageXObject','paintImageXObjectRepeat','paintInlineImageXObjectGroup'].map(k=>lib.OPS[k]).filter(k=>k!==undefined));
     for(let n=1;n<=pdf.numPages;n++){
       const page=await pdf.getPage(n);const tx=await page.getTextContent();
       for(const t of tx.items) if(typeof t.str==='string'){ count+=t.str.length; if(count>2000000)throw new Error('text_limit'); }
       const ops=await page.getOperatorList();const pageImages=ops.fnArray.filter(x=>imageOps.has(x)).length;images+=pageImages;
       const mapped=pageLayout(tx,page.getViewport({scale:1}),key=>{try{return page.commonObjs.get(key)?.name||null;}catch{return null;}},textPaint(tx,ops,lib.OPS));
       pages.push(mapped);
       if(pageImages && (!mapped.rows.length || (mapped.rows.length===1 && mapped.rows[0].y>mapped.height*.88 && mapped.rows[0].runs.map(r=>r.text).join('').trim().length<=6)))picturePages.push(n);
       structured||=Boolean(await page.getStructTree());
       page.cleanup();
     }
     if(!pages.some((page,i)=>page.rows.length&&!picturePages.includes(i+1))){msg('这是图片 PDF，没有可编辑文字层。当前不支持 OCR，不会扣费。');return;}
     const pictures=new Map();let bytesUsed=0;
     for(const n of picturePages){
       msg(`正在本机保留原图：第 ${n} / ${pages.length} 页…`);
       const page=await pdf.getPage(n),natural=page.getViewport({scale:1});
       const viewport=page.getViewport({scale:Math.min(2,1280/natural.width,1680/natural.height)});
       const canvas=document.createElement('canvas');canvas.width=Math.ceil(viewport.width);canvas.height=Math.ceil(viewport.height);
       await page.render({canvasContext:canvas.getContext('2d',{alpha:false}),viewport}).promise;
       const jpg=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',0.94));
       if(!jpg)throw new Error('image_render');
       bytesUsed+=jpg.size;if(bytesUsed>64000000)throw new Error('image_limit');
       const ratio=Math.min(Math.max(1,natural.width-36)*12700/viewport.width,Math.max(1,natural.height-56)*12700/viewport.height);
       pictures.set(n-1,{bytes:new Uint8Array(await jpg.arrayBuffer()),w:Math.round(viewport.width*ratio),h:Math.round(viewport.height*ratio)});
       canvas.width=canvas.height=1;page.cleanup();
     }
     const output=docx(pages,pictures);
     current={pages,pictures,hash,output,name:file.name.replace(/\.pdf$/i,'')+'.docx',features:{pages:pages.length,many_images:images>=5,structured}};
     index=0; $('word-name').textContent=file.name;result.hidden=false;render();msg('预览已完成。查看最终价格不会扣费。');
   }catch(e){msg(e?.name==='PasswordException'?'不支持加密 PDF，不会扣费。':e?.message==='text_limit'?'文字内容过长，不会扣费。':e?.message==='image_limit'?'图片页过大，请拆分 PDF 后再试，不会扣费。':'无法读取这个 PDF，不会扣费。');}
   finally{try{await task?.destroy();}catch{}busy=false;update();}
 };
 async function rpc(action,args){
   const r=await fetch('/api/cloud-session',{method:'PUT',credentials:'same-origin',cache:'no-store',headers:{'Content-Type':'application/json'},body:JSON.stringify({action,args}),signal:AbortSignal.timeout(12000)});
   if(r.status===401)return {status:'login'};
   return r.json();
 }
 const price=c=>(c/100).toFixed(2).replace(/0$/,'');
 const validPrice=c=>Number.isInteger(c)&&c>=20&&c<=240&&c%20===0;
 function download(){const u=URL.createObjectURL(current.output),a=document.createElement('a');a.href=u;a.download=current.name;a.click();setTimeout(()=>URL.revokeObjectURL(u),20000);}
 quote.onclick=async()=>{
   if(busy||pending||!current)return;
   busy=true;buy.hidden=true;$('word-login').hidden=true;update();
   try{
     const saved=crypto.randomUUID();
     const response=await rpc('pdf_word_quote',{...current.features,job:saved,expected_cents:20});
     if(response.status==='login'){$('word-login').hidden=false;msg('请先登录，再回来确认价格。');return;}
     if(response.status!=='quoted'||!validPrice(response.cost_cents)||!/^[0-9a-f-]{36}$/i.test(response.actor)){msg('暂时无法查看价格，不会扣费。');return;}
     const key='tongchat.pdf-word.'+response.actor+'.'+current.hash;
     let stored;
     try{stored=JSON.parse(localStorage.getItem(key));}catch{}
     const h=[...new Uint8Array(await crypto.subtle.digest('SHA-256',enc.encode(key)))].map(x=>x.toString(16).padStart(2,'0')).join('');
     const deterministic=`${h.slice(0,8)}-${h.slice(8,12)}-4${h.slice(13,16)}-8${h.slice(17,20)}-${h.slice(20,32)}`;
     const job=/^[0-9a-f-]{36}$/i.test(stored?.job||'')?stored.job:deterministic;
     current.purchase={job,key,actor:response.actor,cents:response.cost_cents};
     msg('本次需付：'+price(response.cost_cents)+' 潼币。确认后下载 Word。');
     buy.textContent='确认支付 '+price(response.cost_cents)+' 潼币并下载';buy.hidden=false;
   }catch{msg('暂时无法查看价格，不会扣费。');}
   finally{busy=false;update();}
 };
 buy.onclick=async()=>{
   if(busy||!current?.purchase)return;
   if(downloading){download();return;}
   const {job,key,actor,cents}=current.purchase;
   try{localStorage.setItem(key,JSON.stringify({job}));}
   catch{msg('浏览器无法保存交易凭据，未发起扣费。');return;}
   busy=true;pending=true;update();msg('正在核对本次支付…');
   try{
     const r=await rpc('pdf_word_web_charge',{...current.features,job,actor,expected_cents:cents});
     if(r.status==='paid'&&r.cost_cents===cents){
       msg('已核对支付成功，可重复下载，不会再扣费。');downloading=true;pending=false;
       buy.textContent='再次下载 Word';download();return;
     }
     if(r.status==='quote_changed'&&validPrice(r.cost_cents)){
       pending=false;current.purchase.cents=r.cost_cents;msg('价格已更新，请核对后再确认。本次未扣费。');
       buy.textContent='确认支付 '+price(r.cost_cents)+' 潼币并下载';return;
     }
     if(r.status==='insufficient'){pending=false;msg('潼币余额不足，未扣费。');return;}
     if(r.status==='login'||r.status==='account_changed'){$('word-login').hidden=false;msg('请登录原账号再核对本次支付。');return;}
     if(r.status==='disabled'||r.status==='conflict'||r.status==='invalid'){pending=false;buy.hidden=true;msg('付费下载暂不可用，请重新查看价格。');return;}
     throw new Error('unknown');
   }catch{msg('支付结果暂未确认。请用同一笔交易重试，不会重复扣费。');}
   finally{if(pending)buy.textContent='重新核对并下载';busy=false;update();}
 };
}
