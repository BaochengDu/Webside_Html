const images = [
  { name: "《原神》明霄灯海 甘雨 刻晴 黑裤袜3440x1440游戏壁纸.jpg", category: "city", title: "明霄灯海", caption: "甘雨 刻晴" },
  { name: "Zelda.jpg", category: "nature", title: "塞尔达", caption: "塞尔达是天" },
  { name: "霞.jpg", category: "landscape", title: "英雄联盟", caption: "凤凰传奇" },
  { name: "img4.jpg", category: "landscape", title: "KDA", caption: "POP/Star" },
  { name: "img5.jpg", category: "nature", title: "这是啥啊", caption: "我忘了" },
  { name: "200F6093053-7.jpg", category: "nature", title: "小姐姐", caption: "全是白丝" },
  { name: "1054256.jpg", category: "nature", title: "自然风光", caption: "壮丽的自然山水景观" },
  { name: "1109233.jpg", category: "city", title: "诺艾尔", caption: "女仆大战4小宝" },
  { name: "1110631.png", category: "city", title: "蒙德", caption: "风起蒙德" },
  { name: "1110664.png", category: "city", title: "菲谢尔", caption: "现身吧！奥兹！" },
  { name: "1111113.jpg", category: "city", title: "七七", caption: "想喝椰奶了" },
];

const $=id=>document.getElementById(id);
const names={landscape:'英雄联盟',city:'原神',nature:'其他'};
const itemsPerPage=15;
const grid=$('photo-grid'),search=$('search'),viewer=$('viewer'),large=$('large-photo'),theme=$('theme');
const filters=[...document.querySelectorAll('[data-category]')];
let selection='all',page=1,visible=[],index=0,trigger=null,down=null,swiped=false;
const asset=file=>'/image/'+encodeURIComponent(file);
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
 const area=node('span','photo-img'),img=node('img');img.alt='';img.loading='lazy';img.decoding='async';img.src=asset(p.name);
 img.onerror=()=>{area.replaceChildren(node('span','','图片暂不可用'));};
 area.append(img);
 const copy=node('span','photo-copy');
 copy.append(node('span','category-label',names[p.category]),node('strong','',p.title),node('span','caption',p.caption));
 b.append(area,copy);return b;
}
function render(){
 const q=search.value.trim().toLocaleLowerCase('zh-CN');
 visible=images.filter(p=>(selection==='all'||p.category===selection)&&(!q||[p.title,p.caption,names[p.category]].some(v=>v.toLocaleLowerCase('zh-CN').includes(q))));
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
 $('image-error').hidden=true;large.hidden=false;large.alt=p.title;large.src=asset(p.name);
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
for(const b of filters)b.onclick=()=>{
 selection=b.dataset.category;page=1;for(const t of filters)t.setAttribute('aria-pressed',String(t===b));render();
};
search.oninput=()=>{page=1;render();};
function setTheme(dark){
 document.documentElement.dataset.theme=dark?'dark':'light';theme.setAttribute('aria-pressed',String(dark));theme.textContent=dark?'浅色':'深色';
}
try{setTheme(localStorage.getItem('bowen.album.theme')==='dark');}catch{}
theme.onclick=()=>{const d=theme.getAttribute('aria-pressed')!=='true';setTheme(d);try{localStorage.setItem('bowen.album.theme',d?'dark':'light');}catch{}};
render();
