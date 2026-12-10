export function enterSubmits(control,submit){
 let composing=false;
 control.addEventListener('compositionstart',()=>{composing=true;});
 control.addEventListener('compositionend',()=>{composing=false;});
 control.addEventListener('keydown',event=>{
  if(event.key!=='Enter'||event.shiftKey||event.altKey||event.ctrlKey||event.metaKey||event.isComposing||composing||event.keyCode===229)return;
  event.preventDefault();
  if(!event.repeat)submit();
 });
}
export function submitForm(form){
 const button=form.querySelector('button[type=submit]');
 if(!button||button.disabled)return;
 if(typeof form.requestSubmit==='function')form.requestSubmit(button);
 else button.click();
}
