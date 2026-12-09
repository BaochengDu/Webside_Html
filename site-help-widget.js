const query=new URLSearchParams(location.search);
try{
  if(location.pathname==='/function.html'&&query.get('app')==='1')sessionStorage.setItem('bowen-native-tools','1');
  if(sessionStorage.getItem('bowen-native-tools')==='1') { /* The Android shell supplies its own button. */ }
  else init();
}catch{if(query.get('app')!=='1')init();}

function init(){
  if(document.getElementById('bowen-help-widget')||location.pathname==='/site-help.html')return;
  const box=document.createElement('div');box.id='bowen-help-widget';box.dataset.page=location.pathname;
  const button=document.createElement('button');button.type='button';button.id='bowen-help-launch';
  button.title='AI 客服';button.setAttribute('aria-label','打开网站 AI 客服');button.setAttribute('aria-expanded','false');button.setAttribute('aria-controls','bowen-help-panel');
  const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
  svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');
  for(const path of ['M5 4h14a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2h-8l-5 3v-3H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z','M8 10h8M8 13h5']){
    const p=document.createElementNS(svg.namespaceURI,'path');p.setAttribute('d',path);svg.append(p);
  }
  button.append(svg);
  const panel=document.createElement('section');panel.id='bowen-help-panel';panel.hidden=true;panel.setAttribute('aria-label','网站客服聊天窗');
  const header=document.createElement('div');header.className='bowen-help-title';
  const title=document.createElement('b');title.textContent='网站 AI 客服';
  const close=document.createElement('button');close.type='button';close.textContent='×';close.setAttribute('aria-label','关闭客服聊天窗');header.append(title,close);
  const frame=document.createElement('iframe');frame.title='网站客服对话';frame.referrerPolicy='same-origin';
  panel.append(header,frame);box.append(panel,button);document.body.append(box);
  function toggle(open){
    panel.hidden=!open;button.setAttribute('aria-expanded',String(open));
    button.setAttribute('aria-label',open?'收起网站 AI 客服':'打开网站 AI 客服');
    if(open){
      if(!frame.hasAttribute('src')){const u=new URL('/site-help.html',location.origin);u.searchParams.set('widget','1');u.searchParams.set('page',location.pathname);frame.src=u.href;}
      close.focus();
    }else button.focus();
  }
  button.addEventListener('click',()=>toggle(panel.hidden));close.addEventListener('click',()=>toggle(false));
  box.addEventListener('keydown',e=>{if(e.key==='Escape'&&!panel.hidden){e.preventDefault();toggle(false)}});
  window.addEventListener('message',e=>{if(e.source===frame.contentWindow&&e.origin===location.origin&&e.data==='bowen-help-close'&&!panel.hidden)toggle(false)});
  function resize(){
    const v=window.visualViewport;if(!v)return;
    box.style.setProperty('--bowen-viewport',Math.round(v.height)+'px');
    box.style.setProperty('--bowen-keyboard',Math.max(0,Math.round(window.innerHeight-v.height-v.offsetTop))+'px');
  }
  window.visualViewport?.addEventListener('resize',resize);window.visualViewport?.addEventListener('scroll',resize);resize();
}
