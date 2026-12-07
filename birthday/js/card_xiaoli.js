"use strict";


const $ = id => document.getElementById(id);
$("recipient").textContent = greeting.name + "，生日快乐";
const letterParagraphs = greeting.letter.split(/\n{2,}/);
letterParagraphs.forEach((paragraph,index) => {
  const line = document.createElement("p");
  if (index === 0) line.className = "salutation";
  line.textContent = paragraph;
  $("letter-copy").append(line);
});
$("signature").textContent = greeting.signature;
$("signature").hidden = !greeting.signature;

const template = $("cake-template");
for (const id of ["hero-cake", "wish-cake"]) $(id).append(template.content.cloneNode(true));
const portrait = $("portrait");
if (portrait) {
  function showPortrait() { $("hero-cake").hidden = true; }
  if (portrait.complete && portrait.naturalWidth) showPortrait();
  else portrait.addEventListener("load", showPortrait, {once:true});
  portrait.addEventListener("error", () => { portrait.hidden = true; });
}

const panels = ["welcome", "wish", "gallery", "videos", "robin", "letter-scene", "ending"].map($);
const steps = [...document.querySelectorAll(".step")];
let current = -1;
let wished = false;
let chapterTransition;
let chapterRequest = 0;
function showPage(page) {
  if (!cardOpen || (page === current && !chapterTransition)) return;
  const activeRequest = ++chapterRequest;
  chapterTransition?.skipTransition();
  const direction = current > page ? "back" : "forward";
  document.documentElement.dataset.chapterDirection = direction;
  const changeChapter = (nativeTransition) => {
    if (activeRequest !== chapterRequest || page === current) return;
    if (current >= 0) {
      if (panels[current].id === "videos") video.pause();
      panels[current].hidden = true;
      panels[current].classList.remove("enter");
      steps[current].removeAttribute("aria-current");
    } else {
      $("gate").hidden = true;
      $("gate-footer").hidden = true;
      $("steps").hidden = false;
    }
    current = page;
    const panel = panels[page];
    panel.hidden = false;
    loadChapterAssets(panel);
    if (!nativeTransition) panel.classList.add("enter");
    steps[page].setAttribute("aria-current","step");
    panel.querySelector("h1,h2").focus({preventScroll:true});
    window.scrollTo(0,0);
    if (!reducedMotion.matches) animateAgain($("chapter-light"),"sweep");
  };
  if (!document.startViewTransition || reducedMotion.matches) {
    changeChapter(false);
    return;
  }
  const transition = document.startViewTransition(() => changeChapter(true));
  chapterTransition = transition;
  transition.ready.catch(() => {});
  transition.finished.catch(() => {}).then(() => {
    if (chapterTransition === transition) chapterTransition = undefined;
  });
}
function setWish(blown) {
  wished = blown;
  $("wish-art").classList.toggle("is-blown", blown);
  $("wish-art").setAttribute("aria-label", blown ? "蜡烛已吹灭的生日蛋糕" : "点着三支蜡烛的生日蛋糕");
  $("wish-title").textContent = blown ? "愿望已收下" : "许个愿吧";
  const copy = blown ? ["愿今天许下的愿望，", "在未来某个平常的日子里悄悄实现。"] : ["想一件你最希望成真的事。", "悄悄放在心里，准备好就吹蜡烛。"];
  $("wish-copy").replaceChildren(copy[0], document.createElement("br"), copy[1]);
  $("wish-action").lastElementChild.textContent = blown ? "翻开生日相册" : "吹灭蜡烛";
}

const reducedMotion = matchMedia("(prefers-reduced-motion: reduce)");
const canvas = $("party");
const context = canvas.getContext("2d");
const colors = ["#ffd1da","#ffc375","#f089ad","#fff1d7","#eaa6ed"];
let particles = [];
let frame = 0;
let previous = 0;
function launch(kind) {
  if (!context || reducedMotion.matches) return;
  const width = window.innerWidth;
  const height = window.innerHeight;
  const ratio = Math.min(2, window.devicePixelRatio || 1);
  canvas.width = width * ratio;
  canvas.height = height * ratio;
  context.setTransform(ratio,0,0,ratio,0,0);
  const card = document.querySelector(".card").getBoundingClientRect();
  const fireworks = kind === "fireworks";
  const magic = kind === "magic";
  const origins = fireworks
    ? [[.23,.38],[.73,.29],[.52,.46],[.82,.53]]
    : magic ? [[.50,.43],[.37,.49],[.64,.52]] : [[.16,.60],[.84,.60]];
  particles = particles.slice(-230);
  for (const [index, [left, top]] of origins.entries()) {
    for (let count = 0; count < (magic ? 23 : fireworks ? 42 : 40); count++) {
      const angle = fireworks || magic ? Math.random() * Math.PI * 2 : -Math.PI * (.21 + Math.random() * .58);
      const speed = 1.8 + Math.random() * (fireworks ? 5 : 8);
      particles.push({
        x:card.left + left * card.width, y:height * top,
        vx:Math.cos(angle)*speed, vy:Math.sin(angle)*speed,
        size:2+Math.random()*5, age:-index*(fireworks ? 13 : 1),
        life:48+Math.random()*45, roll:Math.random()*7, color:colors[count%colors.length],
        heart:!fireworks && count%5===0, star:magic || (fireworks && count%7===0), fireworks
      });
    }
  }
  if (!frame) {
    previous = performance.now();
    frame = requestAnimationFrame(paint);
  }
}
function paint(now) {
  const step = Math.min(2.5, (now-previous)/16.67);
  previous = now;
  context.clearRect(0,0,window.innerWidth,window.innerHeight);
  particles = particles.filter(p => p.age < p.life);
  for (const p of particles) {
    p.age += step;
    if (p.age < 0) continue;
    p.x += p.vx * step;
    p.y += p.vy * step;
    p.vy += (p.fireworks ? .045 : .108) * step;
    p.vx *= Math.pow(.987, step);
    p.roll += step * .14;
    context.save();
    context.translate(p.x,p.y);
    context.globalAlpha = Math.max(0,Math.min(1,(p.life-p.age)/28));
    context.fillStyle = p.color;
    if (p.star) {
      context.rotate(p.roll);
      context.shadowColor = p.color;
      context.shadowBlur = 9;
      context.font = (p.size + 10) + "px serif";
      context.textAlign = "center";
      context.fillText(p.heart ? "♡" : "✦",0,0);
    } else if (p.fireworks) {
      context.shadowColor = p.color;
      context.shadowBlur = 9;
      context.beginPath();
      context.arc(0,0,p.size*.30,0,Math.PI*2);
      context.fill();
    } else {
      context.rotate(p.roll);
      if (p.heart) {
        context.font = (p.size+8) + "px serif";
        context.fillText("♥",0,0);
      } else {
        context.fillRect(-p.size/2,-p.size/2,p.size,p.size*(.46+.37*Math.abs(Math.sin(p.roll))));
      }
    }
    context.restore();
  }
  frame = particles.length ? requestAnimationFrame(paint) : 0;
}

$("start").addEventListener("click", () => { showPage(1); launch("confetti"); });
$("wish-action").addEventListener("click", () => {
  if (wished) {
    showPage(2);
    launch("magic");
  } else {
    setWish(true);
    $("status").textContent = "蜡烛已吹灭。愿你的愿望成真。";
    launch("confetti");
  }
});
$("fireworks").addEventListener("click", () => {
  launch("fireworks");
  $("status").textContent = "满天的烟花都送给你，生日快乐。";
});
$("close-card").addEventListener("click", () => showPage(panels.length - 1));
$("restart").addEventListener("click", () => {
  $("letter-scroll").scrollTop = 0;
  setWish(false);
  $("status").textContent = "";
  showPage(0);
});
steps.forEach((step,index) => step.addEventListener("click", () => showPage(index)));

const unlockAt = Date.parse(greeting.unlockAt);
const unlockConfigured = Number.isFinite(unlockAt);
let cardOpen = false;
let countdownTimer;
let gateReady = false;
function updateGate() {
  clearTimeout(countdownTimer);
  const remaining = unlockAt - Date.now();
  const ready = unlockConfigured && remaining <= 0;
  if (gateReady !== ready) {
    gateReady = ready;
    $("gate-title").querySelector("span").textContent = ready ? "生日贺卡" : "生日倒计时";
    $("time-grid").hidden = ready;
    $("enter-card").hidden = !ready;
    $("gate-caption").textContent = ready ? "为小离准备的礼物，可以拆开啦。" : "有一份生日礼物，正在等零点。";
    if (ready) $("status").textContent = "生日到了，贺卡已解锁。";
  }
  if (unlockConfigured) {
    const total = Math.max(0, Math.ceil(remaining / 1000));
    const values = {days: Math.floor(total / 86400),hours: Math.floor(total / 3600) % 24,minutes: Math.floor(total / 60) % 60,seconds: total % 60};
    for (const [id,value] of Object.entries(values)) $(id).textContent = String(value).padStart(2,"0");
    if (!cardOpen && remaining > 0) countdownTimer = setTimeout(updateGate, remaining % 1000 || 1000);
  }
  return ready;
}
if (unlockConfigured) {
  const format = new Intl.DateTimeFormat("zh-CN",{timeZone:"Asia/Shanghai",year:"numeric",month:"long",day:"numeric"});
  $("time-line").textContent = format.format(unlockAt) + " · 北京时间 00:00 解锁";
}
$("enter-card").addEventListener("click", () => {
  if (!updateGate()) return;
  cardOpen = true;
  showPage(0);
  animateAgain($("magic-ring"),"play");
  launch("magic");
});
document.addEventListener("visibilitychange", () => {
  if (!document.hidden && !cardOpen) updateGate();
});
updateGate();

function animateAgain(element,className) {
  element.classList.remove(className);
  void element.offsetWidth;
  element.classList.add(className);
}
$("mascot").addEventListener("click", () => {
  animateAgain($("mascot"),"hop");
  launch("magic");
});
const moon = $("moon");
if (moon) {
  function showMoon() { $("mascot-fallback").hidden = true; }
  if (moon.complete && moon.naturalWidth) showMoon();
  else moon.addEventListener("load",showMoon,{once:true});
  moon.addEventListener("error",() => { moon.hidden = true; });
}
const petals = [
  ["✦",8,15,-4,45,11],["♡",24,21,-14,-44,16],["·",39,16,-7,30,18],
  ["✧",55,18,-12,52,13],["✦",73,23,-3,-40,10],["♡",89,18,-14,-26,14]
];
for (const [symbol,left,speed,delay,drift,size] of petals) {
  const petal = document.createElement("span");
  petal.className = "petal";
  petal.textContent = symbol;
  petal.style.cssText = `--x:${left}%;--pace:${speed}s;--delay:${delay}s;--drift:${drift}px;--size:${size}px`;
  $("petals").append(petal);
}

let photoIndex = 0;
function showPhoto(index,animate = true) {
  if (!galleryPhotos.length) return;
  photoIndex = (index + galleryPhotos.length) % galleryPhotos.length;
  const photo = galleryPhotos[photoIndex];
  $("photo-empty").hidden = true;
  $("photo-image").hidden = false;
  $("photo-image").src = photo.src;
  $("photo-image").alt = photo.alt || "小离的生日相册，第 " + (photoIndex + 1) + " 张";
  $("photo-counter").textContent = (photoIndex + 1) + " / " + galleryPhotos.length;
  $("photo-controls").hidden = galleryPhotos.length < 2;
  if (animate) animateAgain($("photo-wrap"),"flip");
}
$("photo-prev").addEventListener("click",() => showPhoto(photoIndex - 1));
$("photo-next").addEventListener("click",() => showPhoto(photoIndex + 1));
let touchStart;
$("photo-frame").addEventListener("touchstart",event => {
  touchStart = [event.touches[0].clientX,event.touches[0].clientY];
},{passive:true});
$("photo-frame").addEventListener("touchend",event => {
  if (!touchStart) return;
  const deltaX = event.changedTouches[0].clientX - touchStart[0];
  const deltaY = event.changedTouches[0].clientY - touchStart[1];
  touchStart = undefined;
  if (Math.abs(deltaX) > 40 && Math.abs(deltaX) > Math.abs(deltaY)) showPhoto(photoIndex + (deltaX < 0 ? 1 : -1));
},{passive:true});
$("photo-frame").addEventListener("touchcancel",() => { touchStart = undefined; },{passive:true});

const stickerLayer = document.querySelector(".anime-stickers");
const stickerPositions = new Map();
function placeSticker(sticker,x,y) {
  const maxX = Math.max(0,stickerLayer.clientWidth - sticker.offsetWidth);
  const minY = 57;
  const maxY = Math.max(minY,stickerLayer.clientHeight - sticker.offsetHeight - 95);
  const left = Math.min(maxX,Math.max(0,x));
  const top = Math.min(maxY,Math.max(minY,y));
  sticker.style.left = left + "px";
  sticker.style.right = "auto";
  sticker.style.top = top + "px";
  sticker.style.bottom = "auto";
  stickerPositions.set(sticker,[left,top]);
}
for (const sticker of stickerLayer.querySelectorAll(".anime-sticker")) {
  let drag;
  sticker.addEventListener("pointerdown", event => {
    if (event.button !== 0 || drag) return;
    drag = {id:event.pointerId, x:event.clientX, y:event.clientY, left:sticker.offsetLeft, top:sticker.offsetTop};
    sticker.setPointerCapture(event.pointerId);
    sticker.classList.add("is-dragging");
  });
  sticker.addEventListener("pointermove", event => {
    if (!drag || event.pointerId !== drag.id) return;
    placeSticker(sticker, drag.left + event.clientX - drag.x, drag.top + event.clientY - drag.y);
  });
  function finishDrag(event) {
    if (!drag || event.pointerId !== drag.id) return;
    drag = undefined;
    sticker.classList.remove("is-dragging");
  }
  sticker.addEventListener("pointerup",finishDrag);
  sticker.addEventListener("pointercancel",finishDrag);
  sticker.addEventListener("lostpointercapture",finishDrag);
  sticker.addEventListener("keydown",event => {
    const offset = {ArrowLeft:[-12,0], ArrowRight:[12,0], ArrowUp:[0,-12], ArrowDown:[0,12]}[event.key];
    if (!offset) return;
    event.preventDefault();
    placeSticker(sticker,sticker.offsetLeft + offset[0],sticker.offsetTop + offset[1]);
  });
}
new ResizeObserver(() => {
  for (const [sticker,[left,top]] of stickerPositions) placeSticker(sticker,left,top);
}).observe(stickerLayer);


let audio;
let musicTimer;
let master;
let soundOn = true;
let scorePosition = 0;
const melody = [
  [60,.65],[64,.65],[67,.65],[71,1.3],[69,.65],[67,.65],[64,1.3],
  [62,.65],[65,.65],[69,.65],[72,1.3],[71,.65],[67,.65],[65,1.3],
  [64,.65],[67,.65],[72,.65],[76,1.3],[74,.65],[72,.65],[69,1.3],
  [67,.65],[64,.65],[62,.65],[60,1.95]
];
function tickMusic() {
  const [midi,duration] = melody[scorePosition];
  scorePosition = (scorePosition + 1) % melody.length;
  const time = audio.currentTime;
  const voice = audio.createOscillator();
  const envelope = audio.createGain();
  voice.type = "sine";
  voice.frequency.value = 440 * 2 ** ((midi-69)/12);
  envelope.gain.setValueAtTime(.001,time);
  envelope.gain.exponentialRampToValueAtTime(.23,time+.033);
  envelope.gain.exponentialRampToValueAtTime(.001,time+duration);
  voice.connect(envelope).connect(master);
  voice.start(time);
  voice.stop(time+duration);
  musicTimer = setTimeout(tickMusic,duration*1000);
}
function renderSound(enabled) {
  $("sound").setAttribute("aria-pressed", String(enabled));
  $("sound-label").textContent = enabled ? "音乐开" : "音乐关";
}
function syncMusic() {
  if (!audio) return;
  if (!soundOn || document.hidden || !video.paused || audio.state !== "running") {
    clearTimeout(musicTimer);
    musicTimer = undefined;
    if (audio.state === "running") master.gain.setTargetAtTime(0,audio.currentTime,.045);
    return;
  }
  master.gain.setTargetAtTime(.42,audio.currentTime,.045);
  if (musicTimer === undefined) tickMusic();
}
function startMusic() {
  if (!soundOn || document.hidden) return;
  const Audio = window.AudioContext || window.webkitAudioContext;
  if (!Audio) {
    renderSound(false);
    $("sound-label").textContent = "音乐不可用";
    $("sound").disabled = true;
    return;
  }
  try {
    if (!audio) {
      audio = new Audio();
      master = audio.createGain();
      master.gain.value = 0;
      master.connect(audio.destination);
      audio.addEventListener("statechange",syncMusic);
    }
    if (audio.state === "running") syncMusic();
    else audio.resume().then(syncMusic, () => {});
  } catch {
    renderSound(false);
    $("sound-label").textContent = "音乐不可用";
  }
}
$("sound").addEventListener("click", () => {
  soundOn = !soundOn;
  renderSound(soundOn);
  if (soundOn) startMusic();
  else syncMusic();
});
document.addEventListener("click", event => {
  if (!$("sound").contains(event.target) && audio?.state !== "running") startMusic();
}, true);
document.addEventListener("visibilitychange", () => {
  if (document.hidden) syncMusic();
  else startMusic();
});

const video = $("memory-video");
const videoButtons = [];
let selectedVideo = -1;

function selectVideo(index) {
  if (selectedVideo === index) return;
  selectedVideo = index;
  const clip = birthdayVideos[index];
  video.pause();
  video.poster = clip.poster;
  video.src = clip.src;
  video.setAttribute("aria-label", "小离的影像，第 " + (index + 1) + " 段");
  $("film-status").hidden = true;
  videoButtons.forEach((button,i) => button.setAttribute("aria-pressed",String(i === index)));
}

birthdayVideos.forEach((clip,index) => {
  const button = document.createElement("button");
  button.type = "button";
  button.textContent = "片段 " + (index + 1);
  button.setAttribute("aria-pressed", "false");
  button.addEventListener("click", () => selectVideo(index));
  videoButtons.push(button);
  $("film-options").append(button);
});

for (const event of ["play","pause","ended","emptied"]) video.addEventListener(event,syncMusic);
video.addEventListener("error", () => {
  $("film-status").textContent = "这个片段暂时无法播放，可以试试其他片段。";
  $("film-status").hidden = false;
  syncMusic();
});
for (const [id,destination] of [["to-videos","videos"],["to-robin","robin"],["to-letter","letter-scene"]]) {
  $(id).addEventListener("click", () => showPage(panels.findIndex(panel => panel.id === destination)));
}

startMusic();

// 进入章节以后再请求该章节的贴图、相册或 3D 模型。
let cakeScript;
function loadChapterAssets(panel) {
  for (const image of panel.querySelectorAll("img[data-src]")) {
    image.src = image.dataset.src;
    delete image.dataset.src;
  }
  if (panel.id === "videos" && selectedVideo === -1) selectVideo(0);
  if (panel.id === "gallery" && !$("photo-image").hasAttribute("src")) showPhoto(0,false);
  if (panel.id === "welcome" && !cakeScript) {
    cakeScript = document.createElement("script");
    cakeScript.src = "./js/cake-3d.min_xiaoli.js";
    cakeScript.addEventListener("error", () => {
      cakeScript.remove();
      cakeScript = undefined;
    }, {once:true});
    document.body.append(cakeScript);
  }
}
