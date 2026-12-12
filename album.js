import {previews,publicPreview} from '/web-preview-cache.mjs?v=1';
import {profileName} from '/chat-identity.js?v=1';
let images=[];
const $=id=>document.getElementById(id);
const names={};
const itemsPerPage=15;
const grid=$('photo-grid'),search=$('search'),viewer=$('viewer'),large=$('large-photo');
const filterBar=document.querySelector('.filters');
let selection='all',page=1,visible=[],index=0,trigger=null,down=null,swiped=false;
const asset=(id,thumbnail=false)=>'/api/album?photo='+encodeURIComponent(id)+(thumbnail?'&thumb=1':'');
function node(tag,className,content){
 const n=document.createElement(tag);
 if(className)n.className=className;
 if(content!==undefined)n.textContent=content;
 return n;
}
function button(text,fn,attrs={}){
 const b=node('button','',text);b.type='button';b.onclick=fn;
 for(const [k,v] of Object.entries(attrs))b.setAttribute(k,v);
 return b;
}
function card(p,at){
 const b=button('',()=>open(at,b),{'aria-label':'查看大图：'+p.title});b.className='photo';
 const area=node('span','photo-img'),img=node('img');img.alt='';img.loading='lazy';img.decoding='async';img.src=asset(p.id,true);
 img.onerror=()=>{area.replaceChildren(node('span','','图片暂不可用'));};
 area.append(img);
 const copy=node('span','photo-copy');
 copy.append(node('span','category-label',names[p.category]),node('strong','',p.title),node('span','caption',p.caption));
 if(p.status!=='published')copy.append(node('span','caption',p.status==='pending'?'待审核':'已隐藏'));
 b.append(area,copy);return b;
}
function render(){
 const q=search.value.trim().toLocaleLowerCase('zh-CN');
 visible=images.filter(p=>(selection==='all'||p.category===selection||selection==='review'&&p.status!=='published')&&(!q||[p.title,p.caption,(names[p.category]||'')].some(v=>v.toLocaleLowerCase('zh-CN').includes(q))));
 const start=(page-1)*itemsPerPage, n=Math.max(1,Math.ceil(visible.length/itemsPerPage));
 grid.replaceChildren(...visible.slice(start,start+itemsPerPage).map((p,i)=>card(p,start+i)));
 $('photo-count').textContent=visible.length===images.length?`共 ${images.length} 张图片`:`${visible.length} 张符合条件 · 共 ${images.length} 张`;
 $('empty').hidden=visible.length>0;
 const pages=$('pages');pages.replaceChildren();pages.hidden=n<=1;
 for(let i=1;i<=n;i++)pages.append(button(String(i),()=>{page=i;render();$('photo-count').scrollIntoView({block:'nearest'});},{...(i===page?{'aria-current':'page'}:{})}));
}
function drawViewer(){
 const p=visible[index];if(!p)return;
 $('image-title').textContent=p.title;$('image-caption').textContent=p.caption;
 $('image-position').textContent=`${index+1} / ${visible.length}`;
 $('image-error').hidden=true;large.hidden=false;large.alt=p.title;large.src=asset(p.id);
 const caption=$('image-caption');caption.textContent=p.caption||'';
 if(p.uploader){caption.append(document.createTextNode((p.caption?' · ':'')+'上传：'),profileName(p.uploader_account,p.uploader,{avatar:!!p.uploader_account}));}
 const description=$('image-caption').parentElement;
 description.querySelector('.moderate')?.remove();
 if(current.staff&&!p.source_post_id){const control=node('div','album-actions moderate'),dest=albumSelect(false,p.category);control.append(dest);
  if(p.status!=='published'||p.category)control.append(button(p.status==='published'?'保存分类':'通过审核',()=>moderate(p,'published',dest.value)));
  if(p.status!=='hidden')control.append(button('隐藏照片',()=>moderate(p,'hidden')));
  description.append(control);}
 $('previous-photo').disabled=visible.length<2;$('next-photo').disabled=visible.length<2;
}
function open(at,source){index=at;trigger=source;drawViewer();viewer.showModal();$('close-picture').focus();}
function move(delta){if(!viewer.open||visible.length<2)return;index=(index+delta+visible.length)%visible.length;drawViewer();}
$('previous-photo').onclick=()=>move(-1);$('next-photo').onclick=()=>move(1);
$('close-picture').onclick=()=>viewer.close();
large.onerror=()=>{large.hidden=true;$('image-error').hidden=false;};
viewer.addEventListener('close',()=>trigger?.focus());
viewer.addEventListener('click',e=>{if(e.target===viewer){const b=viewer.getBoundingClientRect();if(e.clientX<b.left||e.clientX>b.right||e.clientY<b.top||e.clientY>b.bottom)viewer.close();}});
viewer.addEventListener('keydown',e=>{if(e.key==='ArrowLeft'||e.key==='ArrowRight'){e.preventDefault();move(e.key==='ArrowLeft'?-1:1);}});
large.onpointerdown=e=>{if(e.isPrimary){swiped=false;down={x:e.clientX,y:e.clientY};}};
large.onpointerup=e=>{if(down){const dx=e.clientX-down.x,dy=e.clientY-down.y;if(Math.abs(dx)>45&&Math.abs(dx)>Math.abs(dy)){swiped=true;move(dx<0?1:-1);}}down=null;};
large.onpointercancel=()=>{down=null;};
large.onclick=()=>{if(!swiped)viewer.close();};

const dialog=$('album-dialog'), form=$('album-form'), formBody=$('album-form-body'), formNote=$('album-form-note'), save=$('submit-album-dialog'), editAlbum=$('edit-friend-album');
let current={albums:[],photos:[]},mode='',busy=false,reviewLink=new URLSearchParams(location.search).get('review')==='1';
async function call(data,path='/api/album'){
 const response=await fetch(path,{cache:'no-store',...(data?{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)}:{})});
 const doc=await response.json();
 if(!response.ok){const error=new Error(doc.error||'照片操作失败。');error.code=response.status;throw error;}
 return doc;
}
function pick(category){selection=category;editAlbum.hidden=!current.albums.find(a=>a.id===selection)?.can_rename;page=1;for(const b of filterBar.querySelectorAll('button'))b.setAttribute('aria-pressed',String(b.dataset.category===selection));render();}
function albumSelect(onlySub,initial){
 const s=node('select');s.name='album';s.required=true;s.setAttribute('aria-label','选择相册');
 for(const a of current.albums.filter(a=>!a.is_friends&&(!onlySub||a.is_submission))){const o=node('option','',a.title+(a.visibility==='private'?'（私密）':''));o.value=a.id;s.append(o);}
 if([...s.options].some(x=>x.value===initial))s.value=initial;
 return s;
}
const ALBUM_PREVIEW='album:public';
let loadSerial=0;
function publicAlbum(data){
 if(data?.signedIn!==false||data.staff!==false||!Array.isArray(data.albums)||!Array.isArray(data.photos))return null;
 const albums=data.albums.filter(a=>a.visibility==='public').map(({id,title,is_submission,visibility,is_friends})=>({id,title,is_submission,visibility,is_friends}));
 const ids=new Set(albums.map(a=>a.id));
 const photos=data.photos.filter(p=>p.status==='published'&&ids.has(p.album_id)).map(({id,album_id,title,caption,status})=>({id,album_id,title,caption,status}));
 return {albums,photos,signedIn:false,staff:false,canCreate:false};
}
function applyAlbum(data,preview=false){
 const showing=viewer.open?visible[index]?.id:null;
 current=data;
 if(!preview&&reviewLink&&current.staff){selection='review';reviewLink=false;}
 else if(selection==='review'&&!current.staff)selection='all';
 for(const a of current.albums)names[a.id]=a.title;
 images=current.photos.map(p=>({...p,category:p.album_id}));
 if(selection!=='review'&&selection!=='all'&&!current.albums.some(a=>a.id===selection)){selection='all';page=1;}
 filterBar.replaceChildren(...[{id:'all',title:'全部'},...current.albums].map(a=>button(a.title,()=>pick(a.id),{'data-category':a.id,'aria-pressed':String(selection===a.id)})));
 $('add-album').hidden=preview||!current.canCreate;$('review').hidden=preview||!current.staff;$('add-photo').disabled=preview;
 editAlbum.hidden=preview||!current.albums.find(a=>a.id===selection)?.can_rename;
 render();
 if(viewer.open){
  const next=visible.findIndex(p=>p.id===showing);
  if(next<0)viewer.close();
  else{index=next;drawViewer();}
 }
}
async function load(){
 const made=++loadSerial,started=Date.now(),stored=previews.get(ALBUM_PREVIEW);
 $('add-photo').disabled=true;
 if(stored){applyAlbum(stored,true);$('album-note').textContent='显示上次公开相册，正在刷新…';}
 try{
  const live=await call();
  if(made!==loadSerial)return;
  if(!Array.isArray(live?.albums)||!Array.isArray(live?.photos))throw Error();
  applyAlbum(live);$('album-note').textContent='';
  const publicRows=publicAlbum(live);
  if(publicRows)previews.put(ALBUM_PREVIEW,publicRows,started);
  else{
   // A separate cookie-free fetch is deliberate: the logged-in response may
   // contain private albums, pending photos, uploader identities or rights.
   const publicStarted=Date.now();
   void publicPreview('/api/album').then(result=>{
    const safe=publicAlbum(result);
    if(made===loadSerial&&safe)previews.put(ALBUM_PREVIEW,safe,publicStarted);
   }).catch(error=>{if(made===loadSerial&&[401,403,404,410].includes(error.status))previews.drop(ALBUM_PREVIEW);});
  }
 }catch(error){
  if(made!==loadSerial)return;
  if([401,403,404,410].includes(error.code)){previews.drop(ALBUM_PREVIEW);applyAlbum({albums:[],photos:[]},true);}
  $('album-note').textContent=previews.get(ALBUM_PREVIEW)?'未能刷新，显示上次公开相册。':'相册暂时无法连接。请刷新后重试。';
  $('add-photo').disabled=true;
 }
}
function field(title,control){const label=node('label');label.append(node('span','',title),control);return label;}
function input(name,max,required=true){const n=node('input');n.name=name;n.maxLength=max;n.required=required;return n;}
function show(which){
 if(which==='upload'&&!current.signedIn){mode='login';$('album-dialog-title').textContent='请先登录';formBody.replaceChildren(node('p','','你还没有登录，请登录后再进行操作。'));save.textContent='去登录';}
 else{
 mode=which;
 if(which==='upload'){
  $('album-dialog-title').textContent='上传照片';const file=node('input');file.type='file';file.name='file';file.accept='image/jpeg,image/png,image/webp';file.required=true;
  formBody.replaceChildren(field('投稿相册',albumSelect(true,selection)),field('选择照片（JPG、PNG、WebP）',file),field('标题',input('title',80)),field('说明（选填）',input('caption',250,false)),node('p','','照片会压缩并去除定位等元数据。审核通过后才公开。'));
  save.textContent=current.staff?'直接发布':'提交审核';
 }else if(which==='edit-friends'){
  const album=current.albums.find(a=>a.id===selection&&a.is_friends&&a.can_rename);if(!album)return;
  $('album-dialog-title').textContent='朋友圈相册设置';
  const title=input('title',80);title.value=album.title;
  formBody.replaceChildren(field('相册名称',title));
  if(album.can_publish){
   const visibility=node('select');visibility.name='visibility';
   for(const [v,t] of [['private','不在相册列表公开'],['public','公开到相册列表']]){const o=node('option','',t);o.value=v;visibility.append(o);}
   visibility.value=album.visibility;
   formBody.append(field('相册可见范围',visibility),node('p','','单条已公开的动态和照片仍可以在朋友圈看到。'));
  }
  save.textContent='保存';
 }else{
  $('album-dialog-title').textContent='新建相册';const visibility=node('select');visibility.name='visibility';
  for(const [v,t] of [['private','私密'],['public','公开']]){const option=node('option','',t);option.value=v;visibility.append(option);}
  formBody.replaceChildren(field('相册名称',input('title',40)),field('可见范围',visibility),node('p','','自建相册不接收公开投稿，可由管理人员归类照片。'));
  save.textContent='创建相册';
 }}
 formNote.textContent='';dialog.showModal();
}
async function photoData(file){
 if(!file||file.size>25000000)throw Error('请选一张不超过 25 MB 的照片。');
 const bitmap=await createImageBitmap(file);
 try{
 const scale=Math.min(1,2200/Math.max(bitmap.width,bitmap.height)),canvas=document.createElement('canvas');
 canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
 const ctx=canvas.getContext('2d',{alpha:false});ctx.fillStyle='#fff';ctx.fillRect(0,0,canvas.width,canvas.height);ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);
 return canvas.toDataURL('image/jpeg',.85).split(',')[1];
 }finally{bitmap.close();}
}
form.onsubmit=async e=>{
 e.preventDefault();if(busy)return;
 if(mode==='login'){location.assign('/account.html?return=album');return;}
 busy=true;save.disabled=true;formNote.textContent='处理中…';
 try{
 const d=new FormData(form);const activeMode=mode;
 if(mode==='upload')await call({action:'upload',album:d.get('album'),title:d.get('title'),caption:d.get('caption'),image:await photoData(d.get('file'))});
 else if(activeMode==='edit-friends'){
  await call({action:'album_edit',id:selection,title:d.get('title'),...(d.has('visibility')?{visibility:d.get('visibility')}:{})},'/api/friend-media');
 }else await call({action:'create',title:d.get('title'),visibility:d.get('visibility')});
 dialog.close();await load();$('album-note').textContent=activeMode==='upload'?(current.staff?'照片已发布。':'已提交，正在等审核。'):activeMode==='edit-friends'?'相册设置已保存。':'相册已创建。';
 }catch(error){formNote.textContent=error.code===401?'登录已过期，请重新登录。':error.message||'操作没有完成。';}
 finally{busy=false;save.disabled=false;}
};
async function moderate(p,status,album){
 if(busy)return;busy=true;
 try{await call({action:'moderate',id:p.id,status,album});viewer.close();await load();$('album-note').textContent='已保存审核结果。';window.dispatchEvent(new Event('bowen:notices-refresh'));}
 catch(error){$('image-caption').textContent=error.message||'审核暂未保存。';}
 finally{busy=false;}
}
$('close-album-dialog').onclick=()=>{if(!busy)dialog.close();};
dialog.addEventListener('cancel',e=>{if(busy)e.preventDefault();});
$('add-photo').disabled=true;$('add-photo').onclick=()=>{if(!$('add-photo').disabled)show('upload');};$('add-album').onclick=()=>show('create');
editAlbum.onclick=()=>show('edit-friends');
$('review').onclick=()=>pick(selection==='review'?'all':'review');
search.oninput=()=>{page=1;render();};
window.addEventListener('pageshow',e=>{if(e.persisted){
 if(viewer.open)viewer.close();if(dialog.open)dialog.close();
 applyAlbum({albums:[],photos:[]},true);load();
}});
load();
