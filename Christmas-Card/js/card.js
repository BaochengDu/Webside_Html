'use strict';
const get = id => document.getElementById(id);
const cover = get('cover'), inside = get('inside'), dialog = get('photo');
const openButton = get('open'), dayArt = get('dayArt'), ordinaryArt = get('ordinaryArt');
const countdown = get('count'), numbers = countdown.querySelectorAll('b');
const motion = matchMedia('(prefers-reduced-motion: reduce)');
let previousState, activeOrnament, photoFlight, photoRequest = 0;
let rotation = 0.30, frame = 0, lastTime = 0;

function updateDate() {
  const now = new Date();
  const year = now.getFullYear();
  const eve = new Date(year, 11, 24);
  const christmas = new Date(year, 11, 25);
  const end = new Date(year, 11, 26);
  const state = now >= end ? 'past' : now >= christmas ? 'day' : now >= eve ? 'eve' : 'waiting';
  if (state !== previousState) {
    document.body.dataset.state = state;
    const heading = get('stateHeading');
    heading.textContent = {eve:'平安夜快乐',day:'圣诞快乐',past:'把祝福留到明年'}[state] || '';
    heading.hidden = !heading.textContent;
    get('status').textContent = {
      past:'今年的圣诞节已经结束啦，明年见！',
      day:'点开信封，收下我送给你的圣诞祝福。',
      eve:'等零点的钟声一响，就可以打开贺卡啦。',
      waiting:'这份惊喜将在 12 月 25 日开启，还有'
    }[state];
    countdown.hidden = state === 'day' || state === 'past';
    dayArt.hidden = state !== 'day';
    ordinaryArt.hidden = state === 'day';
    if (state !== 'day' && !inside.hidden) showCover();
    previousState = state;
  }
  if (!countdown.hidden) {
    const seconds = Math.ceil((christmas - now) / 1000);
    const values = [Math.floor(seconds/86400),Math.floor(seconds/3600)%24,Math.floor(seconds/60)%60,seconds%60];
    numbers.forEach((node,i) => {node.textContent = String(values[i]).padStart(2,'0');});
  }
  return state;
}

function showCover() {
  if (dialog.open) dialog.close();
  resetPhoto();
  cancelAnimationFrame(frame);
  frame = 0;
  inside.hidden = true;
  cover.hidden = false;
  (dayArt.hidden ? get('recipient') : openButton).focus();
}

for (let i = 0; i < 48; i++) {
  const flake = document.createElement('i');
  flake.className = 'flake';
  const size = 1 + Math.random()*3;
  Object.assign(flake.style,{left:Math.random()*100+'%',width:size+'px',height:size+'px',opacity:.15+Math.random()*.65,
    animationDuration:9+Math.random()*13+'s',animationDelay:-Math.random()*23+'s'});
  flake.style.setProperty('--rest',Math.random()*100+'%');
  document.querySelector('.snow').append(flake);
}

const treeStar = get('treeStar'), treeGift = get('treeGift');
const scene = get('scene'), canvas = get('tree'), ctx = canvas.getContext('2d');
const photos = [
  {
    "original": "assets/photos/original/photo-01.jpg",
    "thumb": "assets/photos/thumb/photo-01.webp"
  },
  {
    "original": "assets/photos/original/photo-02.jpg",
    "thumb": "assets/photos/thumb/photo-02.webp"
  },
  {
    "original": "assets/photos/original/photo-03.jpg",
    "thumb": "assets/photos/thumb/photo-03.webp"
  },
  {
    "original": "assets/photos/original/photo-04.jpg",
    "thumb": "assets/photos/thumb/photo-04.webp"
  },
  {
    "original": "assets/photos/original/photo-05.jpg",
    "thumb": "assets/photos/thumb/photo-05.webp"
  },
  {
    "original": "assets/photos/original/photo-06.jpg",
    "thumb": "assets/photos/thumb/photo-06.webp"
  },
  {
    "original": "assets/photos/original/photo-07.jpg",
    "thumb": "assets/photos/thumb/photo-07.webp"
  },
  {
    "original": "assets/photos/original/photo-08.jpg",
    "thumb": "assets/photos/thumb/photo-08.webp"
  },
  {
    "original": "assets/photos/original/photo-09.jpg",
    "thumb": "assets/photos/thumb/photo-09.webp"
  },
  {
    "original": "assets/photos/original/photo-10.jpg",
    "thumb": "assets/photos/thumb/photo-10.webp"
  }
];
const ornaments = [];
const needles = [], lights = [], decorations = [];
const tau = Math.PI*2;
const greens = ['#544495','#765bb6','#8975c7','#a58ce0','#b8acec','#c2d8ff','#e6bef3'];
const colors = ['#ffafd8','#fff7fc','#a8e8ff','#ffe2a9','#e8bbff'];
const rings = [4,3,2,1];

function treeRadius(height) {
  const tier = Math.min(4,Math.floor(height*5));
  return 168*(1-height)*(.61+.39*((height*5)%1 === 0 ? 1 : 1-(height*5-tier)));
}

for (let i=0;i<3100;i++) {
  const height=Math.random()*.97;
  needles.push({y:height*390,r:treeRadius(height)*Math.sqrt(Math.random()),a:Math.random()*tau,
    size:2+Math.random()*12,color:greens[Math.floor(Math.random()*greens.length)]});
}
for (let i=0;i<158;i++) {
  const height=.03+i/158*.93;
  lights.push({y:height*390,r:treeRadius(height)+5,a:height*tau*5,size:1.3+Math.random()*1.8,color:colors[i%colors.length]});
}

for (let i=0;i<46;i++) {
  const height=.07+i/46*.85;
  decorations.push({y:height*390,r:treeRadius(height)+11,a:i*2.39996,size:5+i%5,
    color:colors[i%colors.length],kind:i%6});
}

async function showPhoto(item,index) {
  if (activeOrnament || updateDate()!=='day') return;
  const request = ++photoRequest;
  activeOrnament = item;
  const origin = item.getBoundingClientRect();
  const large = get('large');
  const target = get('photoFrame');
  large.src = photos[index].original;
  large.alt = '圣诞树上的第 '+(index+1)+' 张照片原图';
  try {
    await large.decode();
  } catch {
    if (request === photoRequest) activeOrnament = undefined;
    return;
  }
  if (request !== photoRequest || inside.hidden || updateDate()!=='day') return;
  item.classList.add('detached');
  dialog.classList.toggle('is-moving',!motion.matches);
  dialog.showModal();
  if (motion.matches) return;

  const destination = target.getBoundingClientRect();
  const flight = item.querySelector('img').cloneNode();
  photoFlight = flight;
  flight.className = 'photo-flight';
  Object.assign(flight.style,{left:origin.left+'px',top:origin.top+'px',width:origin.width+'px',height:origin.height+'px'});
  dialog.append(flight);
  target.style.opacity = '0';
  const move = flight.animate([
    {transform:'translate(0, 0) rotate(-7deg) scale(1)',opacity:1},
    {transform:'translate(3px, 23px) rotate(9deg) scale(1.07)',opacity:1,offset:.23},
    {transform:'translate('+(destination.left-origin.left)+'px,'+(destination.top-origin.top)+'px) scale('+
      destination.width/origin.width+','+destination.height/origin.height+')',opacity:.95}
  ],{duration:510,easing:'cubic-bezier(.21,.66,.29,1)',fill:'forwards'});
  try {
    await move.finished;
    if (request !== photoRequest) return;
    target.style.opacity = '1';
    await flight.animate([{opacity:.95},{opacity:0}],{duration:145,fill:'forwards'}).finished;
  } catch {
    return;
  } finally {
    if (request===photoRequest) {
      flight.remove();
      photoFlight = undefined;
      target.style.opacity = '1';
      dialog.classList.remove('is-moving');
      dialog.querySelector('button').focus();
    }
  }
}
function resetPhoto() {
  ++photoRequest;
  if(activeOrnament) activeOrnament.classList.remove('detached');
  activeOrnament = undefined;
  if(photoFlight) {
    photoFlight.getAnimations().forEach(animation=>animation.cancel());
    photoFlight.remove();
    photoFlight = undefined;
  }
  get('photoFrame').style.opacity = '1';
  dialog.classList.remove('is-moving');
}
dialog.addEventListener('close',resetPhoto);
dialog.addEventListener('click',event=>{if(event.target===dialog) dialog.close();});

function mountPhotos() {
  if (ornaments.length) return;
  const layer = get('ornaments');
  let index = 0;
  rings.forEach((count,ring) => {
    const height=[.14,.34,.54,.73][ring];
    for(let slot=0;slot<count;slot++){
      const photoIndex=index++;
      const item=document.createElement('button');
      item.className='ornament';
      item.setAttribute('aria-label','查看照片 '+(photoIndex+1));
      const image=new Image();
      image.src=photos[photoIndex].thumb;
      image.alt='';
      item.append(image);
      item.addEventListener('click',()=>showPhoto(item,photoIndex));
      layer.append(item);
      ornaments.push({item,y:height*390,r:treeRadius(height)+23,a:slot/count*tau+ring*.84,tilt:slot%2 ? 7 : -7});
    }
  });
}
function project(point,scale,cx,base) {
  const angle=point.a+rotation;
  const depth=Math.sin(angle)*point.r;
  const perspective=600/(600-depth);
  return {x:cx+Math.cos(angle)*point.r*scale*perspective,
    y:base-(point.y-depth*.20)*scale*perspective,depth,scale:scale*perspective};
}

function render() {
  const width=scene.clientWidth, height=scene.clientHeight;
  if(!width || !height) return;
  const ratio=Math.min(devicePixelRatio,2);
  if(canvas.width!==Math.round(width*ratio)||canvas.height!==Math.round(height*ratio)){
    canvas.width=Math.round(width*ratio);
    canvas.height=Math.round(height*ratio);
  }
  ctx.setTransform(ratio,0,0,ratio,0,0);
  ctx.clearRect(0,0,width,height);
  const scale=Math.min(width/414,height/504);
  const cx=width/2, base=height-53*scale;

  ctx.fillStyle='#9a70c02b';
  ctx.beginPath();
  ctx.ellipse(cx,base+20*scale,174*scale,20*scale,0,0,tau);
  ctx.fill();
  ctx.fillStyle='#aa75ad';
  ctx.fillRect(cx-11*scale,base-32*scale,22*scale,51*scale);
  const projected = [...needles,...lights].map((point,i)=>({...point,...project(point,scale,cx,base),light:i>=needles.length}));
  projected.sort((a,b)=>a.depth-b.depth);
  for (const p of projected) {
    ctx.fillStyle=p.color;
    ctx.beginPath();
    if(p.light){
      ctx.shadowColor=p.color;
      ctx.shadowBlur=9*scale;
      ctx.arc(p.x,p.y,p.size*p.scale,0,tau);
      ctx.fill();
      ctx.shadowBlur=0;
    } else {
      ctx.globalAlpha=.76;
      ctx.ellipse(p.x,p.y,p.size*p.scale,1.6*p.scale,Math.atan((p.x-cx)/95),0,tau);
      ctx.fill();
      ctx.globalAlpha=1;
    }
  }
  const frontDecor = decorations.map(point=>({...point,...project(point,scale,cx,base)}))
    .filter(point=>point.depth>0).sort((a,b)=>a.depth-b.depth);
  const symbols = ['●','✦','♥','●','✿','🎀'];
  for(const p of frontDecor) {
    ctx.textAlign='center';
    ctx.textBaseline='middle';
    ctx.font='bold '+Math.round(p.size*2.1*p.scale)+'px system-ui';
    ctx.strokeStyle='#734999';
    ctx.lineWidth=1.4*p.scale;
    ctx.fillStyle=p.color;
    ctx.strokeText(symbols[p.kind],p.x,p.y);
    ctx.fillText(symbols[p.kind],p.x,p.y);
  }
  for(const [x,y,size,box,ribbon] of [
    [-103,14,25,'#f6acd3','#ae67b7'],[-78,23,19,'#bbdfff','#846bc5'],
    [76,21,20,'#d6bcff','#aa6bc0'],[101,18,27,'#b8e8fa','#aa83ca']
  ]) {
    const left=cx+x*scale, top=base+(y-size)*scale, side=size*scale;
    ctx.fillStyle=box;
    ctx.beginPath();
    ctx.roundRect(left,top,side,side,3*scale);
    ctx.fill();
    ctx.fillStyle=ribbon;
    ctx.fillRect(left+side*.44,top,side*.14,side);
    ctx.fillRect(left,top+side*.30,side,side*.12);
    ctx.strokeStyle=ribbon;
    ctx.lineWidth=1.7*scale;
    for(const sideOfBow of [-1,1]) {
      ctx.beginPath();
      ctx.ellipse(left+side*(.5+.12*sideOfBow),top-2*scale,side*.16,side*.09,sideOfBow*.42,0,tau);
      ctx.stroke();
    }
  }
  const starY=base-407*scale;
  Object.assign(treeStar.style,{left:cx+'px',top:starY+'px'});
  Object.assign(treeGift.style,{left:cx+114.5*scale+'px',top:base+4.5*scale+'px'});
  ctx.beginPath();
  for(let i=0;i<10;i++){
    const a=i*Math.PI/5-Math.PI/2;
    const r=(i%2?10:25)*scale;
    const x=cx+Math.cos(a)*r,y=starY+Math.sin(a)*r;
    if(i===0) ctx.moveTo(x,y); else ctx.lineTo(x,y);
  }
  ctx.closePath();
  ctx.fillStyle='#ffde9e';ctx.shadowColor='#e68ec8';ctx.strokeStyle='#b776b6';ctx.lineWidth=1.7*scale;ctx.stroke();ctx.shadowBlur=24*scale;
  ctx.fill();ctx.shadowBlur=0;

  for (const ornament of ornaments) {
    const p=project(ornament,scale,cx,base);
    const hidden=p.depth < -ornament.r*.19;
    ornament.item.style.visibility=hidden?'hidden':'visible';
    ornament.item.style.opacity=String(Math.max(.66,.92+p.depth/520));
    ornament.item.style.zIndex=String(Math.round(p.depth+220));
    ornament.item.style.transform='translate('+p.x+'px,'+p.y+'px) translate(-50%,-50%) rotate('+ornament.tilt+'deg) scale('+p.scale+')';
  }
}
let treeDrag = null;
let suppressTreeClick = false;
scene.addEventListener('pointerdown', event => {
  if (!event.isPrimary || event.button !== 0 || activeOrnament) return;
  suppressTreeClick = false;
  treeDrag = {id:event.pointerId, x:event.clientX, y:event.clientY, angle:rotation, moving:false};
});
scene.addEventListener('pointermove', event => {
  if (!treeDrag || event.pointerId !== treeDrag.id) return;
  const dx = event.clientX - treeDrag.x;
  if (!treeDrag.moving) {
    if (Math.abs(dx) < 7 || Math.abs(dx) < Math.abs(event.clientY - treeDrag.y)) return;
    treeDrag.moving = true;
    suppressTreeClick = true;
    scene.setPointerCapture(event.pointerId);
    scene.classList.add('dragging');
  }
  // A horizontal sweep across the tree turns it once, in the direction of the gesture.
  rotation = (treeDrag.angle - dx * tau / scene.clientWidth) % tau;
});
function endTreeDrag(event) {
  if (!treeDrag || event.pointerId !== treeDrag.id) return;
  treeDrag = null;
  scene.classList.remove('dragging');
}
window.addEventListener('pointerup',endTreeDrag);
window.addEventListener('pointercancel',endTreeDrag);
scene.addEventListener('lostpointercapture',endTreeDrag);
scene.addEventListener('pointerleave',event=>{
  if (!treeDrag?.moving) endTreeDrag(event);
});
scene.addEventListener('click',event=>{
  if (!suppressTreeClick || event.detail === 0) return;
  event.preventDefault();
  event.stopImmediatePropagation();
  suppressTreeClick = false;
},true);
scene.addEventListener('keydown',event=>{
  if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
  event.preventDefault();
  rotation = (rotation + (event.key === 'ArrowLeft' ? 1 : -1)*Math.PI/8) % tau;
});

function animate(time) {
  if(lastTime && !motion.matches && !activeOrnament && !treeDrag) rotation=(rotation+Math.min(time-lastTime,40)*.00030)%tau;
  lastTime=time;
  render();
  frame=requestAnimationFrame(animate);
}
const starLayer = get('treeStars');
const starColors = ['#b46bd2','#df79ae','#668fc6','#b88a3c'];
for (let i = 0; i < 36; i++) {
  const star = document.createElement('span');
  star.textContent = i%3 === 0 ? '✧' : '✦';
  star.style.left = (4 + (i*19)%92)+'%';
  star.style.top = (7 + (i*31)%87)+'%';
  star.style.setProperty('--star-color',starColors[i%4]);
  star.style.setProperty('--star-size',(7+(i*3)%12)+'px');
  star.style.setProperty('--star-delay',-(i*.29)+'s');
  star.style.setProperty('--star-speed',(1.8+(i%7)*.28)+'s');
  starLayer.append(star);
}

function showInside() {
  if (updateDate()!=='day' || !inside.hidden) return;
  mountPhotos();
  cover.hidden = true;
  inside.hidden = false;
  lastTime = 0;
  render();
  frame = requestAnimationFrame(animate);
  get('greeting').focus();
}

async function turnCard() {
  if (updateDate()!=='day' || !inside.hidden || openButton.disabled) return;
  if (motion.matches) {
    showInside();
    return;
  }

  const overlay = get('cardTurn');
  const rect = cover.getBoundingClientRect();
  const leaf = document.createElement('div');
  leaf.className = 'card-leaf';
  Object.assign(leaf.style,{
    left:rect.left+'px', top:rect.top+'px', width:rect.width+'px', height:rect.height+'px'
  });
  const front = cover.cloneNode(true);
  front.removeAttribute('id');
  front.removeAttribute('aria-labelledby');
  front.querySelectorAll('[id]').forEach(element=>element.removeAttribute('id'));
  front.classList.add('card-leaf-front');
  front.inert = true;
  const back = document.createElement('div');
  back.className = 'card-leaf-back';
  leaf.append(front,back);
  overlay.append(leaf);
  overlay.hidden = false;
  openButton.disabled = true;
  showInside();
  try {
    await leaf.animate([
      {transform:'perspective(1050px) rotateY(0deg)',opacity:1},
      {transform:'perspective(1050px) rotateY(-54deg)',opacity:1,offset:.52},
      {transform:'perspective(1050px) rotateY(-118deg)',opacity:1,offset:.85},
      {transform:'perspective(1050px) rotateY(-168deg)',opacity:0}
    ],{duration:1050,easing:'cubic-bezier(.39,.06,.33,1)',fill:'forwards'}).finished;
  } finally {
    overlay.hidden = true;
    leaf.remove();
    openButton.disabled = false;
  }
}
openButton.addEventListener('click',turnCard);
get('back').addEventListener('click',showCover);
document.addEventListener('visibilitychange',updateDate);
const effects = {
  seal:{icons:['♥','♡','✧'],colors:['#dc65a7','#b861bc','#8a75cf']},
  star:{icons:['✦','✧','⋆'],colors:['#d58031','#b46dd5','#ec79b6'],message:'嘘，许个圣诞愿望吧！'},
  gift:{icons:['♥','◆','✿','★'],colors:['#ce5897','#866ad0','#3c91c8'],message:'叮！圣诞好运已送达'},
  snow:{icons:['❄','✧','·'],colors:['#487eb5','#7c71cb','#8aadd8'],message:'送你一场小小的雪'}
};

function burst(button, kind) {
  const effect = effects[kind];
  document.querySelector('.burst')?.remove();
  const rect = button.getBoundingClientRect();
  const cluster = document.createElement('div');
  cluster.className = 'burst';
  cluster.setAttribute('aria-hidden','true');
  cluster.style.left = (rect.left+rect.width/2)+'px';
  cluster.style.top = (rect.top+rect.height/2)+'px';
  if (effect.message) {
    const bubble = document.createElement('span');
    bubble.className = 'burst-message';
    bubble.textContent = effect.message;
    cluster.append(bubble);
  }
  document.body.append(cluster);
  get('surprise').textContent = effect.message || '';
  if (!motion.matches) {
    for (let i=0;i<18;i++) {
      const particle = document.createElement('span');
      particle.className = 'burst-particle';
      particle.textContent = effect.icons[i%effect.icons.length];
      particle.style.color = effect.colors[i%effect.colors.length];
      cluster.append(particle);
      const angle = (i/18)*Math.PI*2;
      const distance = 30+Math.random()*55;
      const x = Math.cos(angle)*distance, y = Math.sin(angle)*distance;
      particle.animate([
        {transform:'translate(-50%,-50%) scale(.4)',opacity:.9},
        {transform:'translate('+x+'px,'+y+'px) rotate(43deg) scale(1.2)',opacity:1,offset:.64},
        {transform:'translate('+x*1.1+'px,'+(y+20)+'px) rotate(70deg) scale(.75)',opacity:0}
      ],{duration:850+i*15,easing:'ease-out',fill:'forwards'});
    }
  }
  setTimeout(()=>cluster.remove(),1650);
}

get('treeStar').addEventListener('click',event=>burst(event.currentTarget,'star'));
get('treeGift').addEventListener('click',event=>burst(event.currentTarget,'gift'));

get('character').addEventListener('click',event=>{
  const character = event.currentTarget;
  const waving = character.getAttribute('aria-pressed') !== 'true';
  character.setAttribute('aria-pressed',String(waving));
  if (!motion.matches) {
    character.getAnimations().forEach(animation=>animation.cancel());
    character.animate([
      {transform:'translateY(0) rotate(0)'},
      {transform:'translateY(-9px) rotate('+(waving ? 4 : -4)+'deg)'},
      {transform:'translateY(0) rotate(0)'}
    ],{duration:360,easing:'ease-out'});
  }
  burst(character,previousState==='past'?'snow':'seal');
});

updateDate();
setInterval(updateDate,250);
