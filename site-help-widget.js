const query=new URLSearchParams(location.search);
if(!(query.get('widget')==='1'&&window.parent!==window))try{
  if(location.pathname==='/function.html'&&query.get('app')==='1')sessionStorage.setItem('bowen-native-tools','1');
  if(sessionStorage.getItem('bowen-native-tools')==='1') { /* The Android shell supplies its own button. */ }
  else init();
}catch{if(query.get('app')!=='1')init();}

function init(){
  if(document.getElementById('bowen-help-widget')||['/site-help.html','/direct-messages.html'].includes(location.pathname))return;
  const box=document.createElement('div');box.id='bowen-help-widget';box.dataset.page=location.pathname;
  const button=document.createElement('button');button.type='button';button.id='bowen-help-launch';
  button.title='消息中心';button.setAttribute('aria-label','打开消息中心');button.setAttribute('aria-expanded','false');button.setAttribute('aria-controls','bowen-help-panel');
  const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
  svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');
  for(const path of ['M5 4h14a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2h-8l-5 3v-3H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z','M8 10h8M8 13h5']){
    const p=document.createElementNS(svg.namespaceURI,'path');p.setAttribute('d',path);svg.append(p);
  }
  button.append(svg);
  const panel=document.createElement('section');panel.id='bowen-help-panel';panel.hidden=true;panel.setAttribute('aria-label','消息中心');
  const header=document.createElement('div');header.className='bowen-help-title';
  const menu=document.createElement('div');menu.className='bowen-help-options';menu.id='bowen-chat-options';menu.hidden=true;
  menu.setAttribute('aria-label','选择聊天类型');
  const title=document.createElement('button');title.type='button';title.className='bowen-help-select';
  title.setAttribute('aria-controls',menu.id);title.setAttribute('aria-expanded','false');
  const close=document.createElement('button');close.type='button';close.textContent='×';close.setAttribute('aria-label','关闭消息中心');header.append(title,close);
  const defs=[['网站客服 · AI','/site-help.html'],['Bowen 分身 · AI','/ai-avatar.html'],['真人私信','/direct-messages.html']];
  let active=query.get('chat')==='avatar'?1:0;
  const views=defs.map(([name,path],index)=>{
    const option=document.createElement('button');option.type='button';option.textContent=name;
    option.addEventListener('click',()=>{activate(index);showMenu(false);title.focus();});menu.append(option);
    const view=document.createElement('div');view.className='bowen-help-view';
    const frame=document.createElement('iframe');frame.title=name;frame.referrerPolicy='same-origin';
    frame.setAttribute('sandbox','allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox'+(index===1?' allow-downloads':index===2?' allow-modals':''));
    frame.allow="microphone 'self'";
    const url=new URL(path,location.origin);if(index===0)url.searchParams.set('page',location.pathname);
    const link=document.createElement('a');link.textContent='在新页面打开';link.href=index===1?'/function.html?chat=avatar':url.href;link.target='_blank';link.rel='noopener noreferrer';
    const ux=document.createElement('div');ux.className='bowen-help-portal';
    const context=document.createElement('span');context.textContent=index===2?'站内账号之间的私信':'当前是 AI 对话';
    ux.append(context,link);view.append(ux,frame);url.searchParams.set('widget','1');
    return {name,option,view,frame,url};
  });
  panel.append(header,menu,...views.map(v=>v.view));box.append(panel,button);document.body.append(box);
  function pauseAudio(index){views[index]?.frame.contentWindow?.postMessage('bowen-voice-stop',location.origin);}
  function activate(index){
    if(active!==index)pauseAudio(active);active=index;title.textContent=views[active].name+' ▾';
    title.setAttribute('aria-label','当前聊天：'+views[active].name+'，切换聊天');
    for(let i=0;i<views.length;i++){
      const {option,view,frame,url}=views[i];const selected=active===i;
      option.setAttribute('aria-pressed',String(selected));view.hidden=!selected;
      if(selected&&!panel.hidden&&!frame.hasAttribute('src'))frame.src=url.href;
    }
  }
  function showMenu(open){
    menu.hidden=!open;title.setAttribute('aria-expanded',String(open));
    if(open)views[active].option.focus();
  }
  function toggle(open){
    panel.hidden=!open;button.setAttribute('aria-expanded',String(open));
    button.setAttribute('aria-label',open?'收起消息中心':'打开消息中心');
    if(open){activate(active);title.focus();}
    else{pauseAudio(active);showMenu(false);button.focus();}
  }
  button.addEventListener('click',()=>toggle(panel.hidden));close.addEventListener('click',()=>toggle(false));
  title.addEventListener('click',()=>showMenu(menu.hidden));
  box.addEventListener('keydown',e=>{if(e.key==='Escape'&&!panel.hidden){
    e.preventDefault();if(!menu.hidden){showMenu(false);title.focus();}else toggle(false);
  }});
  // These are independent frames. The only child message acted on closes the help window.
  window.addEventListener('message',e=>{if(e.source===views[0].frame.contentWindow&&e.origin===location.origin&&e.data==='bowen-help-close'&&!panel.hidden&&active===0)toggle(false);});
  activate(active);
  if(query.get('chat')==='avatar')toggle(true);
  function resize(){
    const v=window.visualViewport;if(!v)return;
    box.style.setProperty('--bowen-viewport',Math.round(v.height)+'px');
    box.style.setProperty('--bowen-keyboard',Math.max(0,Math.round(window.innerHeight-v.height-v.offsetTop))+'px');
  }
  window.visualViewport?.addEventListener('resize',resize);window.visualViewport?.addEventListener('scroll',resize);resize();
}
