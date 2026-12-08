const music = document.getElementById('music');
const musicButton = document.getElementById('musicButton');
let wantsAutoplay = true;
music.volume = .55;
function updateMusicButton(){
  const playing = !music.paused;
  if (playing) wantsAutoplay = false;
  musicButton.setAttribute('aria-pressed',String(playing));
  musicButton.textContent = playing ? 'Ⅱ 暂停音乐' : '♫ 播放音乐';
}
async function playMusic(){
  try {
    await music.play();
  } catch {
    updateMusicButton();
  }
}
for (const event of ['play','pause','ended']) music.addEventListener(event,updateMusicButton);
document.addEventListener('click', event=>{
  if (wantsAutoplay && music.paused && !musicButton.contains(event.target)) playMusic();
},true);
musicButton.addEventListener('click',()=>{
  wantsAutoplay = false;
  if (music.paused) playMusic();
  else music.pause();
});
playMusic();
