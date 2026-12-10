(() => {
  'use strict';
  const endpoint='/api/friend-notices';
  const byId=id=>document.getElementById(id);
  const make=(tag,content)=>{const el=document.createElement(tag);if(content!=null)el.textContent=content;return el;};
  const uuid=v=>typeof v==='string'&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(v);
  const label={mention:'提到了你',friend_photo:'朋友圈照片待审核',album_photo:'相册投稿待审核',feedback:'收到新反馈'};
  const dateFormat=new Intl.DateTimeFormat('zh-CN',{dateStyle:'short',timeStyle:'short'});
  const date=value=>{const d=new Date(value);return value&&Number.isFinite(d.getTime())?dateFormat.format(d):'';};
  const badges=[...document.querySelectorAll('a.personal-center[href="/account.html"],a.app-profile[href="/account.html"]')].map(link=>{
    const dot=make('span');dot.className='friend-red-dot';dot.hidden=true;dot.setAttribute('aria-hidden','true');link.append(dot);
    return {link,dot,label:link.getAttribute('aria-label')};
  });
  function badge(n) {
    for(const {link,dot,label} of badges){
      dot.hidden=!(n>0);
      if(n>0)link.setAttribute('aria-label',(label||'个人中心')+'，有未读提醒');
      else if(label)link.setAttribute('aria-label',label);else link.removeAttribute('aria-label');
    }
  }
  const accountHome=byId('account-home'),logout=byId('logout'),list=byId('reminders-items'),status=byId('reminders-status'),readAll=byId('reminders-read-all');
  const historyList=byId('my-moments-items'),historyStatus=byId('my-moments-status'),historyMore=byId('my-moments-more');
  let historyCursor=null;
  let version=0,historyVersion=0,mutating=false,siteSignedIn=false,lastBeat=0;
  async function heartbeat(){
    if(!siteSignedIn||document.hidden||Date.now()-lastBeat<30000)return;
    lastBeat=Date.now();
    try{
      const r=await fetch('/api/direct-messages',{method:'POST',cache:'no-store',credentials:'same-origin',headers:{'Content-Type':'application/json'},body:JSON.stringify({action:'presence'})});
      if(r.status===401)clearAccount();
    }catch{}
  }
  const accountVisible=()=>!!accountHome&&!accountHome.hidden;
  async function get(url,options){
    const res=await fetch(url,{credentials:'same-origin',cache:'no-store',...options});
    if(res.status===401)return null;
    if(!res.ok)throw new Error('暂时无法连接。');
    return res.json();
  }
  function linkFor(item){
    if(item.kind==='mention'&&uuid(item.root_id)){
      return '/friends.html?post='+item.root_id+(uuid(item.post_id)&&item.post_id!==item.root_id?'&reply='+item.post_id:'');
    }
    if(item.kind==='friend_photo')return '/friends.html?review=1';
    if(item.kind==='album_photo')return '/album.html?review=1';
    if(item.kind==='feedback')return '/account.html?panel=feedback#staff-feedback';
    return '';
  }
  function clearAccount(){
    ++version;++historyVersion;siteSignedIn=false;lastBeat=0;badge(0);
    if(list){list.replaceChildren();status.textContent='';readAll.hidden=true;}
    if(historyList){historyList.replaceChildren();historyStatus.textContent='';historyCursor=null;if(historyMore)historyMore.hidden=true;}
  }
  function fillNotices(data){
    if(!accountVisible()||!list)return;
    const n=Number.isSafeInteger(data.unread)?data.unread:0;
    status.textContent=n>0?'有 '+n+' 条未读提醒。':'暂无未读提醒。';
    readAll.hidden=n===0;
    const nodes=[];
    for(const item of Array.isArray(data.items)?data.items:[]){
      if(!Object.hasOwn(label,item.kind)||!uuid(item.id))continue;
      const li=make('li');li.className='friend-account-item';
      if(!item.read)li.dataset.unread='true';
      const title=make('strong',item.kind==='mention'?((item.nickname||'一位用户')+'提到了你'):label[item.kind]);
      if(item.kind==='mention'&&typeof item.username==='string'&&/^[a-z0-9_]{3,32}$/i.test(item.username)){
        const who=make('a',item.nickname||'一位用户');who.href='/profile.html?user='+encodeURIComponent(item.username);
        title.replaceChildren(who,document.createTextNode('提到了你'));
      }
      const info=make('small',date(item.created_at));info.className='friend-account-time';
      li.append(title,info);
      if(typeof item.excerpt==='string'&&item.excerpt)li.append(make('p',item.excerpt));
      const actions=make('div');actions.className='friend-account-actions';
      const url=linkFor(item);
      if(url){const a=make('a',item.kind==='mention'?'查看动态':'去处理');a.href=url;actions.append(a);}
      if(!item.read){
        const btn=make('button','标为已读');btn.type='button';btn.addEventListener('click',()=>void mark({action:'read',id:item.id,kind:item.kind},btn));actions.append(btn);
      }
      li.append(actions);nodes.push(li);
    }
    list.replaceChildren(...nodes);
  }
  async function refresh(){
    if(mutating)return;
    const own=accountVisible(), seq=++version;
    try{
      const data=await get(endpoint+(own?'':'?summary=1'));
      if(seq!==version)return;
      if(!data){clearAccount();return;}
      siteSignedIn=true;void heartbeat();badge(data.unread);
      if(own)fillNotices(data);
    }catch{if(own&&seq===version&&!list.children.length)status.textContent='提醒暂时加载失败，稍后会重试。';}
  }
  async function mark(payload,button){
    if(mutating)return;
    mutating=true;button.disabled=true;++version;
    try{
      const data=await get(endpoint,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)});
      if(!data||logout?.hidden){clearAccount();return;}
      badge(data.unread);status.textContent='已标为已读。';
    }catch{status.textContent='没能标为已读，请重试。';return;}
    finally{mutating=false;button.disabled=false;}
    void refresh();
  }
  async function refreshHistory(append=false){
    if(!accountVisible()||!historyList)return;
    if(append&&!historyCursor)return;
    const seq=++historyVersion;
    if(historyMore)historyMore.disabled=true;
    if(!historyList.children.length)historyStatus.textContent='正在读取动态…';
    try{
      const page=new URLSearchParams({mode:'mine'});
      if(append&&historyCursor){page.set('before',historyCursor.created_at);page.set('prior',historyCursor.id);}
      const data=await get('/api/friend-media?'+page);
      if(seq!==historyVersion||!accountVisible())return;
      if(!data){historyList.replaceChildren();historyStatus.textContent='';return;}
      const statusLabel={pending:'待审核',published:'已发布',rejected:'未通过',hidden:'已隐藏'};
      const nodes=[];
      for(const item of Array.isArray(data.items)?data.items:[]){
        if(!uuid(item.id))continue;
        const li=make('li');li.className='friend-account-item';
        const info=make('small',[date(item.created_at),Object.hasOwn(statusLabel,item.status)?statusLabel[item.status]:''].filter(Boolean).join(' · '));
        info.className='friend-account-time';
        li.append(info);
        if(item.body)li.append(make('p',item.body));
        const images=make('div');images.className='friend-account-photos';
        for(const p of Array.isArray(item.photos)?item.photos:[]){
          const id=typeof p==='string'?p:p?.id;if(!uuid(id))continue;
          const a=make('a');a.href='/api/friend-media?photo='+id;a.target='_blank';a.rel='noopener';a.setAttribute('aria-label','查看动态照片');
          const img=make('img');img.alt='动态照片';img.loading='lazy';img.src=a.href+'&thumb=1';img.addEventListener('error',()=>a.remove());
          a.append(img);images.append(a);
        }
        if(images.children.length)li.append(images);
        if(item.status==='published'){const a=make('a','查看动态');a.href='/friends.html?post='+item.id;li.append(a);}
        nodes.push(li);
      }
      if(append)historyList.append(...nodes);else historyList.replaceChildren(...nodes);
      historyCursor=data.items?.at(-1)||null;if(historyMore)historyMore.hidden=!data.has_more||!historyCursor;
      historyStatus.textContent=historyList.children.length?'':'你还没有发布动态。';
    }catch{if(seq===historyVersion)historyStatus.textContent='暂时无法加载朋友圈记录。';}
    finally{if(historyMore&&seq===historyVersion)historyMore.disabled=false;}
  }
  function focusFeedback(){
    const inbox=byId('staff-feedback');
    if(window.location.hash!=='#staff-feedback'||!inbox||inbox.hidden)return;
    const title=byId('staff-feedback-title');if(title){title.tabIndex=-1;title.focus({preventScroll:true});}
    inbox.scrollIntoView({block:'start'});
  }
  if(accountHome){
    historyMore?.addEventListener('click',()=>void refreshHistory(true));
    readAll?.addEventListener('click',()=>void mark({action:'read_all'},readAll));
    const observer=new MutationObserver(()=>{
      if(logout?.hidden){clearAccount();return;}
      if(accountVisible()){void refresh();void refreshHistory();}
      if(!logout?.hidden)focusFeedback();
    });
    for(const el of [accountHome,logout,byId('staff-feedback')])if(el)observer.observe(el,{attributes:true,attributeFilter:['hidden']});
  }
  window.addEventListener('pageshow',e=>{if(e.persisted)clearAccount();void refresh();void refreshHistory();});
  document.addEventListener('visibilitychange',()=>{if(!document.hidden)void refresh();});
  window.addEventListener('focus',()=>void refresh());
  window.addEventListener('bowen:notices-refresh',()=>void refresh());
  if(badges.length||list)window.setInterval(()=>{if(!document.hidden)void refresh();},45000);
  if(badges.length||list)window.setInterval(()=>void heartbeat(),30000);
  void refresh();void refreshHistory();
})();
