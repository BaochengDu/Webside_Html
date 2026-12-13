import {isChatId,isHandle,portrait,profileLink} from '/chat-identity.js?v=2';
import {onMobile} from '/site-device.js?v=1';
const query=new URLSearchParams(location.search);
if(!(query.get('widget')==='1'&&window.parent!==window))try{
  if(location.pathname==='/function.html'&&query.get('app')==='1')sessionStorage.setItem('bowen-native-tools','1');
  if(sessionStorage.getItem('bowen-native-tools')==='1') { /* The Android shell supplies its own button. */ }
  else init();
}catch{if(query.get('app')!=='1')init();}

function init(){
  if(document.getElementById('bowen-help-widget')||document.documentElement.dataset.avatarSolo==='true'||['/site-help.html','/direct-messages.html','/chat.html'].includes(location.pathname))return;
  const supportOnly=onMobile();
  const box=document.createElement('div');box.id='bowen-help-widget';box.dataset.page=location.pathname;
  const button=document.createElement('button');button.type='button';button.id='bowen-help-launch';
  const hubName=supportOnly?'AI 小助手':'消息中心';
  button.title=hubName;button.setAttribute('aria-label','打开'+hubName);button.setAttribute('aria-expanded','false');button.setAttribute('aria-controls','bowen-help-panel');
  const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
  svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');
  for(const path of ['M5 4h14a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2h-8l-5 3v-3H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z','M8 10h8M8 13h5']){
    const p=document.createElementNS(svg.namespaceURI,'path');p.setAttribute('d',path);svg.append(p);
  }
  button.append(svg);
  const panel=document.createElement('section');panel.id='bowen-help-panel';panel.hidden=true;panel.setAttribute('aria-label',hubName);
  const header=document.createElement('div');header.className='bowen-help-title';
  const menu=document.createElement('div');menu.className='bowen-help-options';menu.id='bowen-chat-options';menu.hidden=true;
  menu.setAttribute('aria-label','切换聊天对象');
  const title=document.createElement(supportOnly?'span':'button');title.className='bowen-help-select';
  if(supportOnly)title.tabIndex=-1;else{title.type='button';title.setAttribute('aria-controls',menu.id);title.setAttribute('aria-expanded','false');}
  const peerHeader=document.createElement('a');peerHeader.className='bowen-help-peer';peerHeader.hidden=true;
  peerHeader.textContent='主页 ↗';peerHeader.target='_blank';peerHeader.rel='noopener';
  const standalone=document.createElement('a');standalone.className='bowen-help-external';
  standalone.textContent='↗';standalone.target='_blank';standalone.rel='noopener';
  standalone.title='在新页面打开';standalone.setAttribute('aria-label',standalone.title);
  const close=document.createElement('button');close.type='button';close.textContent='×';close.setAttribute('aria-label','关闭消息中心');header.append(title,peerHeader,standalone,close);
  const defs=[['AI 小助手','/site-help.html','/image/brand/bowen.svg'],['Bowen 分身 · AI','/ai-avatar.html','/image/touxiang.png'],['发起聊天','/direct-messages.html',null]];
  let active=!supportOnly&&query.get('chat')==='avatar'?1:0, selected=null, peers=[], menuSerial=0, lastList=0, listBusy=false;
  window.addEventListener('pageshow',event=>{if(event.persisted&&!supportOnly){peers=[];lastList=0;void refreshPeers();}});
  const peerList=document.createElement('div');peerList.className='bowen-help-real';
  const prompt=document.createElement('p');prompt.className='bowen-help-chat-note';prompt.setAttribute('role','status');
  const more=document.createElement('button');more.type='button';more.textContent='更多会话';more.hidden=true;
  const personName=row=>String(row.nickname||'').trim()||row.username;
  function nameLabel(name){const label=document.createElement('span');label.className='bowen-help-name';label.textContent=name;return label;}
  function decorateChoice(control,name,handle,asset){
    control.className='bowen-help-chat-choice';
    control.replaceChildren(portrait(name,handle,asset),nameLabel(name));
  }
  const needSelect=()=>!panel.hidden;
  const views=defs.map(([name,path,asset],index)=>{
    const option=document.createElement('button');option.type='button';
    if(index===2){option.className='bowen-help-new';option.textContent='+ 发起聊天';}
    else decorateChoice(option,name,null,asset);
    option.addEventListener('click',()=>{if(index===2)selected=null;activate(index);showMenu(false);title.focus();});
    if(index!==2)menu.append(option);
    const view=document.createElement('div');view.className='bowen-help-view';
    const frame=document.createElement('iframe');frame.title=name;frame.referrerPolicy='same-origin';
    frame.setAttribute('sandbox','allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox'+(index===0?' allow-downloads allow-modals':index===1?' allow-downloads':index===2?' allow-modals':''));
    frame.allow="microphone 'self'";
    const url=new URL(path,location.origin);if(index===0)url.searchParams.set('page',location.pathname);
    const external=index===1?'/function.html?chat=avatar':url.pathname+url.search;
    view.append(frame);url.searchParams.set('widget','1');
    if(index===2)url.searchParams.set('picker','1');
    return {name,option,view,frame,url,asset,external};
  });
  menu.append(peerList,prompt,more,views[2].option);
  panel.append(header,...(supportOnly?[views[0].view]:[menu,...views.map(v=>v.view)]));box.append(panel,button);document.body.append(box);
  function command(data){views[2].frame.contentWindow?.postMessage(data,location.origin);}
  function pauseAudio(index){views[index]?.frame.contentWindow?.postMessage('bowen-voice-stop',location.origin);}
  function heading(){
    const dm=active===2&&selected;
    const name=dm?personName(selected):views[active].name;
    const switchIcon=document.createElement('span');switchIcon.className='bowen-help-caret';switchIcon.textContent='▾';switchIcon.setAttribute('aria-hidden','true');
    title.replaceChildren(portrait(name,dm?selected.username:null,views[active].asset),nameLabel(name),...(supportOnly?[]:[switchIcon]));
    if(!supportOnly)title.setAttribute('aria-label','当前聊天：'+name+'，切换聊天');
    peerHeader.hidden=!dm;
    if(dm){peerHeader.href=profileLink(selected.username);peerHeader.setAttribute('aria-label','查看 '+name+' 的主页');}
    else peerHeader.removeAttribute('href');
    standalone.hidden=!!dm;
    standalone.href=dm?'/direct-messages.html?thread='+encodeURIComponent(selected.id):views[active].external;
  }
  function activate(index){
    if(active!==index)pauseAudio(active);active=index;heading();
    for(let i=0;i<views.length;i++){
      const {option,view,frame,url}=views[i];const on=active===i;
      option.setAttribute('aria-pressed',String(on&&(i!==2||!selected)));view.hidden=!on;
      if(on&&needSelect()&&!frame.hasAttribute('src')){
        const to=new URL(url);if(i===2&&selected)to.searchParams.set('thread',selected.id);
        frame.src=to.href;
      }else if(on&&i===2&&needSelect()){
        command(selected?{type:'bowen-dm-select',id:selected.id}:{type:'bowen-dm-inbox'});
        command('bowen-dm-wake');
      }
    }
  }
  function renderPeers(){
    const focus=document.activeElement?.dataset?.peerRow;
    const nodes=peers.map(row=>{
      const line=document.createElement('div');line.className='bowen-help-chat-row';
      const chat=document.createElement('button');chat.type='button';chat.dataset.peerRow=row.id;
      decorateChoice(chat,personName(row),row.username,null);chat.setAttribute('aria-pressed',String(active===2&&selected?.id===row.id));
      chat.addEventListener('click',()=>{selected=row;activate(2);showMenu(false);title.focus();});
      const link=document.createElement('a');link.className='bowen-help-row-profile';
      link.href=profileLink(row.username);link.target='_blank';link.rel='noopener';link.textContent='主页 ↗';
      link.setAttribute('aria-label','查看 '+personName(row)+' 的主页');
      if(Number(row.unread)>0){const n=document.createElement('b');n.className='bowen-help-unread';n.textContent=row.unread;chat.append(n);}
      line.append(chat,link);return line;
    });
    peerList.replaceChildren(...nodes);
    if(isChatId(focus))peerList.querySelector('[data-peer-row="'+focus+'"]')?.focus({preventScroll:true});
  }
  async function refreshPeers(append=false){
    if(listBusy)return;
    if(!append&&Date.now()-lastList<1800)return;
    listBusy=true;lastList=Date.now();const serial=++menuSerial;
    const last=append&&peers.at(-1),q=last?'?'+new URLSearchParams({before:last.updated_at,prior:last.id}):'';
    try{
      const res=await fetch('/api/direct-messages'+q,{cache:'no-store',credentials:'same-origin',signal:AbortSignal.timeout(10000)});
      if(serial!==menuSerial)return;
      if(res.status===401){
        peers=[];selected=null;renderPeers();heading();more.hidden=true;prompt.textContent='登录后显示你的真人会话。';return;
      }
      if(!res.ok)throw Error();
      const data=await res.json();if(!Array.isArray(data.items))throw Error();
      const items=data.items.filter(row=>isChatId(row?.id)&&isHandle(row.username));
      const next=[...new Map([...(append?peers:[]),...items].map(row=>[row.id,row])).values()];
      if(JSON.stringify(next)!==JSON.stringify(peers)){peers=next;renderPeers();}
      if(selected){selected=peers.find(row=>row.id===selected.id)||selected;heading();}
      more.hidden=data.has_more!==true;prompt.textContent=peers.length?'':'还没有真人会话。';
    }catch{if(serial===menuSerial)prompt.textContent='会话暂时没加载出来，重新打开列表可重试。';}
    finally{listBusy=false;}
  }
  more.addEventListener('click',()=>void refreshPeers(true));
  function showMenu(open){
    if(supportOnly)return;
    menu.hidden=!open;title.setAttribute('aria-expanded',String(open));
    if(open){renderPeers();void refreshPeers();(active===2&&selected?peerList.querySelector('[data-peer-row="'+selected.id+'"]'):views[active].option)?.focus();}
  }
  function toggle(open){
    panel.hidden=!open;button.setAttribute('aria-expanded',String(open));
    button.setAttribute('aria-label',(open?'收起':'打开')+hubName);
    if(open){if(active===2&&views[2].frame.hasAttribute('src'))command('bowen-dm-wake');else activate(active);title.focus();}
    else{pauseAudio(active);showMenu(false);button.focus();}
  }
  button.addEventListener('click',()=>toggle(panel.hidden));close.addEventListener('click',()=>toggle(false));
  if(!supportOnly)title.addEventListener('click',()=>showMenu(menu.hidden));
  box.addEventListener('keydown',e=>{if(e.key==='Escape'&&!panel.hidden){
    e.preventDefault();if(!menu.hidden){showMenu(false);title.focus();}else toggle(false);
  }});
  window.addEventListener('message',e=>{
    if(e.origin!==location.origin||panel.hidden)return;
    if(e.source===views[0].frame.contentWindow&&e.data==='bowen-help-close'&&active===0)toggle(false);
    if(active!==2||e.source!==views[2].frame.contentWindow)return;
    if(e.data?.type==='bowen-dm-menu')showMenu(true);
    if(e.data?.type==='bowen-dm-logout'){peers=[];selected=null;renderPeers();heading();}
    if(e.data?.type==='bowen-dm-active'&&isChatId(e.data.id)){
      selected=peers.find(row=>row.id===e.data.id)||null;
      if(selected)heading();else void refreshPeers();
    }
    if(e.data?.type==='bowen-dm-peer'&&isChatId(e.data.id)&&isHandle(e.data.username)){
      selected=peers.find(row=>row.id===e.data.id)||{id:e.data.id,username:e.data.username,nickname:typeof e.data.nickname==='string'?e.data.nickname.slice(0,80):e.data.username};heading();
    }
  });
  window.setInterval(()=>{if(!document.hidden&&!panel.hidden&&!menu.hidden&&more.hidden)void refreshPeers();},8000);
  activate(active);
  if(!supportOnly&&location.pathname==='/function.html'){
    const entry=document.getElementById('avatar-chat-entry');
    entry?.addEventListener('click',event=>{
      if(event.defaultPrevented||event.button!==0||event.ctrlKey||event.metaKey||event.shiftKey||event.altKey)return;
      if(new URL(entry.href,location.href).searchParams.get('chat')!=='avatar')return;
      event.preventDefault();activate(1);toggle(true);
    });
    if(query.get('chat')==='avatar')toggle(true);
  }
  function resize(){
    const v=window.visualViewport;if(!v)return;
    box.style.setProperty('--bowen-viewport',Math.round(v.height)+'px');
    box.style.setProperty('--bowen-keyboard',Math.max(0,Math.round(window.innerHeight-v.height-v.offsetTop))+'px');
  }
  window.visualViewport?.addEventListener('resize',resize);window.visualViewport?.addEventListener('scroll',resize);resize();
}
