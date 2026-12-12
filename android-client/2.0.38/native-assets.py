from pathlib import Path
D=Path(__file__).parent/'overlay'
p=D/'arcade/native-ranking.js'
s=p.read_text()
def replace(a,b):
    global s
    assert s.count(a)==1, a
    s=s.replace(a,b,1)
replace("document.documentElement.dataset.arcade==='play'?q.get('game'):null;",
    "['play','sudoku'].includes(document.documentElement.dataset.arcade)?q.get('game'):null;")
replace("const games=new Set(['thunder','snake','blocks','bricks','merge']);",
    "const games=new Set(['thunder','snake','blocks','bricks','merge','sudoku']);")
replace(" let port=null,active=null,turn=0,board=0,lastResume=0;",''' let port=null,active=null,turn=0,board=0,lastResume=0, sudokuId=0;
 const requests=new Map(), waiters=new Set();
 async function waitForPort(){
  if(port)return;
  await new Promise(resolve=>{
   const check=()=>{clearTimeout(timer);waiters.delete(check);resolve();};
   const timer=setTimeout(check,1300);
   waiters.add(check);
  });
  if(!port)throw new Error('站内排行暂未连接。');
 }
 if(current==='sudoku') window.bowenSudokuRequest=async input=>{
  await waitForPort();
  const id=++sudokuId;
  const request=input.action==='start'
   ? {op:'sudokuRequest',id,action:'start',difficulty:input.difficulty}
   : {op:'sudokuRequest',id,action:'submit',ticket:input.ticket,board:input.board};
  return new Promise((resolve,reject)=>{
   const timeout=setTimeout(()=>{requests.delete(id);reject(new Error('站内排行请求超时。'));},5500);
   requests.set(id,{resolve,reject,timeout});
   try{emit(request);}catch(e){requests.delete(id);clearTimeout(timeout);reject(e);}
  });
 };''')
replace("   if(d.type==='notice'){",'''   if(d.type==='sudokuResponse'){
    const promise=requests.get(d.id);if(!promise)return;
    requests.delete(d.id);clearTimeout(promise.timeout);
    if(d.error){const e=new Error(d.error);if(d.http)e.http=d.http;promise.reject(e);}
    else promise.resolve(d.data);
   }else if(d.type==='notice'){''')
replace("  port.start();resume();if(panel.open)reload();",'''  port.start();for(const resolve of [...waiters])resolve();resume();if(panel.open)reload();''')
replace(" document.addEventListener('visibilitychange',resume);"," document.addEventListener('visibilitychange',resume);\n document.addEventListener('bowen-sudoku-ranked',()=>{if(panel.open&&select.value==='sudoku')reload();});")
p.write_text(s)
