export const isHandle=value=>typeof value==='string'&&/^[a-z0-9_]{3,32}$/i.test(value);
export const isChatId=value=>typeof value==='string'&&/^[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/i.test(value);
export const profileLink=handle=>'/profile.html?user='+encodeURIComponent(handle);
export function portrait(name,handle,asset){
  const icon=document.createElement('span');
  icon.className='bowen-chat-icon';icon.setAttribute('aria-hidden','true');
  const label=typeof name==='string'?name.trim():'';
  icon.textContent=Array.from(label||(isHandle(handle)?handle:'✦'))[0];
  if(asset||isHandle(handle)){
    const img=document.createElement('img');img.alt='';img.decoding='async';
    img.src=asset||'/api/user-avatar?user='+encodeURIComponent(handle);
    img.addEventListener('error',()=>img.remove(),{once:true});icon.append(img);
  }
  return icon;
}
export function profileName(handle,name,{avatar=false,newTab=false}={}){
  const valid=isHandle(handle),link=document.createElement(valid?'a':'span');
  link.className='bowen-chat-identity';
  if(valid){link.href=profileLink(handle);if(newTab){link.target='_blank';link.rel='noopener';}}
  const label=document.createElement('span');label.textContent=name;
  if(avatar)link.append(portrait(name,handle));
  link.append(label);return link;
}
