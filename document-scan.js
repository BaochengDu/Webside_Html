import {findEdges,valid,rectify,makePdf} from './scan-engine.js?v=2';
const $=s=>document.querySelector(s), canvas=$('#canvas'), ctx=canvas.getContext('2d'), handles=[...document.querySelectorAll('.corner')], pages=[];
const startup=new URLSearchParams(location.search);
const preset=startup.get('filter')==='bw'&&startup.get('preview')==='1';
let active=null, source=null, busy=false, frame=0, drag=null;
const status=s=>{$('#status').textContent=s};
const nextFrame=()=>new Promise(r=>requestAnimationFrame(()=>setTimeout(r,0)));
function blank(w,h){const c=document.createElement('canvas');c.width=w;c.height=h;return c}
function decoded(file){
  return new Promise((ok,no)=>{const url=URL.createObjectURL(file), img=new Image();
    img.onload=()=>{URL.revokeObjectURL(url);ok(img)};img.onerror=()=>{URL.revokeObjectURL(url);no(new Error('无法读取这张照片，请先转成 JPG 或 PNG。'))};img.src=url;
  });
}
async function pixels(file,cap){
  const img=await decoded(file),s=Math.min(1,cap/Math.max(img.naturalWidth,img.naturalHeight));
  const c=blank(Math.max(1,Math.round(img.naturalWidth*s)),Math.max(1,Math.round(img.naturalHeight*s))),g=c.getContext('2d',{willReadFrequently:true});
  if(c.width<4||c.height<4)throw new Error('这张图片太小，无法扫描。');
  g.fillStyle='white';g.fillRect(0,0,c.width,c.height);g.drawImage(img,0,0,c.width,c.height);
  const out=g.getImageData(0,0,c.width,c.height);c.width=c.height=1;return out;
}
function reduced(src,cap){
  const c=blank(src.width,src.height);c.getContext('2d').putImageData(src,0,0);
  const scale=Math.min(1,cap/Math.max(src.width,src.height)), sub=blank(Math.max(1,Math.round(src.width*scale)),Math.max(1,Math.round(src.height*scale))),g=sub.getContext('2d',{willReadFrequently:true});
  g.drawImage(c,0,0,sub.width,sub.height);const data=g.getImageData(0,0,sub.width,sub.height);
  c.width=c.height=sub.width=sub.height=1;return data;
}
function edge(src){return findEdges(reduced(src,320))}
function selection(){const {points}=active;$('#quad').setAttribute('points',points.map(p=>p.map(x=>100*x).join(',')).join(' '));
  handles.forEach((b,i)=>{b.style.left=100*points[i][0]+'%';b.style.top=100*points[i][1]+'%'});
}
function render(){
  const show=!!(active&&source);
  $('#editor').hidden=!show;$('#empty').hidden=show||busy;
  if(!show)return;
  const preview=$('#preview').checked;$('#overlay').hidden=preview;
  const bits=preview?rectify(source,active.points,active.mode,900):source;
  canvas.width=bits.width;canvas.height=bits.height;ctx.putImageData(bits,0,0);selection();
  document.querySelectorAll('[name=effect]').forEach(x=>{x.checked=x.value===active.mode});
}
function schedule(){cancelAnimationFrame(frame);frame=requestAnimationFrame(render)}
function makeButton(label,action,title){const b=document.createElement('button');b.type='button';b.textContent=label;b.title=title;b.setAttribute('aria-label',title);b.onclick=action;return b}
function list(){
  const o=$('#pages');o.replaceChildren();
  pages.forEach((p,i)=>{
    const li=document.createElement('li'), sel=makeButton('',()=>run(()=>open(p)),'编辑第 '+(i+1)+' 页');
    sel.className='select';sel.setAttribute('aria-pressed',String(p===active));
    const im=document.createElement('img');im.src=p.thumb;im.alt='';
    const name=document.createElement('span');name.textContent=(i+1)+'. '+p.file.name;name.title=p.file.name;sel.append(im,name);
    const up=makeButton('↑',()=>move(i,-1),'上移第 '+(i+1)+' 页'),down=makeButton('↓',()=>move(i,1),'下移第 '+(i+1)+' 页'),del=makeButton('×',()=>run(()=>remove(p)),'移除第 '+(i+1)+' 页');
    sel.disabled=del.disabled=busy;up.disabled=busy||!i;down.disabled=busy||i===pages.length-1;
    li.append(sel,up,down,del);o.append(li);
  });
  $('#jpg').disabled=busy||!active;$('#pdf').disabled=busy||!pages.length;
  for(const x of document.querySelectorAll('#take,#files,#editor button,#editor input')) x.disabled=busy;
}
async function run(fn){
  if(busy)return;
  busy=true;drag=null;list();
  try{await fn()}catch(err){status(err.message||'处理失败，请重试。')}
  finally{busy=false;render();list()}
}
async function open(p){
  if(p===active)return;
  const src=await pixels(p.file,1280);
  if(!p.points){const found=edge(src);p.points=found||[[0,0],[1,0],[1,1],[0,1]];p.found=!!found}
  source=src;active=p;$('#preview').checked=p.mode!=='color';
  status(p.found?'已找到边框，可拖动四角检查。':'没找到可靠的边框，请拖动四角。');
}
async function add(files){
  let skipped=0;const fresh=[];
  for(const f of files){
    if(pages.length===30||f.size>40*1024*1024){skipped++;continue}
    status('正在读取照片…');
    try{
      const data=await pixels(f,128),c=blank(data.width,data.height);c.getContext('2d').putImageData(data,0,0);
      const p={file:f,thumb:c.toDataURL('image/jpeg',.65),points:null,mode:preset?'bw':'color'};pages.push(p);fresh.push(p);
    }catch{skipped++}
  }
  if(fresh.length)await open(fresh[0]);
  if(skipped)status((fresh.length?'已导入 '+fresh.length+' 张。':'没有导入照片。')+skipped+' 张未导入：最多 30 页，单张不超 40 MB，不兼容格式可转成 JPG 或 PNG。');
}
function move(i,d){
  if(busy||!pages[i+d])return;
  [pages[i],pages[i+d]]=[pages[i+d],pages[i]];list();
  $('#pages').children[i+d].querySelector('.select').focus();
  status('已移到第 '+(i+d+1)+' 页。');
}
async function remove(p){
  const i=pages.indexOf(p);pages.splice(i,1);
  if(active===p){active=null;source=null;if(pages.length)await open(pages[Math.min(i,pages.length-1)])}
  if(!pages.length)status('');
}
function update(i,x,y){
  if(!active||!source||busy)return;
  const points=active.points.map((p,j)=>j===i?[Math.min(1,Math.max(0,x)),Math.min(1,Math.max(0,y))]:p);
  if(valid(points)){active.points=points;selection()}
}
handles.forEach((b,i)=>{
  b.onpointerdown=e=>{if(busy||e.button!==0||drag)return;e.preventDefault();b.setPointerCapture(e.pointerId);const r=canvas.getBoundingClientRect(),[x,y]=active.points[i];drag={i,id:e.pointerId,x:e.clientX-x*r.width,y:e.clientY-y*r.height}};
  b.onpointermove=e=>{if(drag?.id!==e.pointerId||i!==drag.i)return;const r=canvas.getBoundingClientRect();update(i,(e.clientX-drag.x)/r.width,(e.clientY-drag.y)/r.height)};
  b.onlostpointercapture=()=>{drag=null};
  b.onkeydown=e=>{const step=e.shiftKey?.025:.005, move={ArrowLeft:[-step,0],ArrowRight:[step,0],ArrowUp:[0,-step],ArrowDown:[0,step]}[e.key];if(move){e.preventDefault();const p=active.points[i];update(i,p[0]+move[0],p[1]+move[1])}};
});
for(const box of [$('#take'),$('#files')])box.onchange=()=>{const files=[...box.files];box.value='';if(files.length)run(()=>add(files))};
$('#detect').onclick=()=>{const p=edge(source);if(p){active.points=p;active.found=true;status('已重新找到边框。')}else status('没找到可靠边框，保留现有裁剪，请手动微调。');schedule()};
$('#full').onclick=()=>{active.points=[[0,0],[1,0],[1,1],[0,1]];status('已改为使用整张照片。');schedule()};
$('#preview').onchange=schedule;
$('#filters').onchange=e=>{active.mode=e.target.value;$('#preview').checked=true;schedule()};
function save(blob,filename){
  const a=document.createElement('a'),u=URL.createObjectURL(blob);a.href=u;a.download=filename;document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(u),60000);
}
async function encode(p){
  const src=await pixels(p.file,2600);
  if(!p.points){const found=edge(src);p.points=found||[[0,0],[1,0],[1,1],[0,1]];p.found=!!found}
  const out=rectify(src,p.points,p.mode), c=blank(out.width,out.height);c.getContext('2d').putImageData(out,0,0);
  const jpg=await new Promise(r=>c.toBlob(r,'image/jpeg',.9));
  c.width=c.height=1;if(!jpg)throw new Error('无法生成图片，请换一张照片重试。');return {jpg,width:out.width,height:out.height};
}
$('#jpg').onclick=()=>run(async()=>{status('正在生成 JPG…');await nextFrame();const {jpg}=await encode(active);save(jpg,'扫描-'+active.file.name.replace(/\.[^.]+$/,'')+'.jpg');status('JPG 已生成。')});
$('#pdf').onclick=()=>run(async()=>{
  const results=[];
  for(let i=0;i<pages.length;i++){
    status('正在生成 PDF：第 '+(i+1)+' / '+pages.length+' 页…');await nextFrame();
    const {jpg,width,height}=await encode(pages[i]);results.push({width,height,bytes:new Uint8Array(await jpg.arrayBuffer())});
  }
  save(makePdf(results),'文档扫描-'+new Date().toISOString().slice(0,10)+'.pdf');status('PDF 已生成，共 '+results.length+' 页。');
});
