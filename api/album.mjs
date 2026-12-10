import {beforeWebSession} from './_private/web-session.mjs';
import {randomUUID} from 'node:crypto';
import sharp from 'sharp';
import {settings,siteAllowed,identify,cookieName} from './_private/credits.mjs';
const uuid=/^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
const jpeg='/storage/v1/object/bowen-album/';
const text=(v,n)=>typeof v==='string'&&Array.from(v.trim()).length<=n?v.trim():null;
const jsonType=/^application\/json(?:\s*;|$)/i;
export function createAlbum({env=process.env,net=fetch,makeImage=sharp}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  try{const refresh=beforeWebSession({req,res,cfg:()=>settings(env,{requireServer:false}),net});if(refresh)await refresh;}
  catch{return res.status(503).json({error:'暂时无法续期登录，请稍后重试。'});}
  res.setHeader('X-Content-Type-Options','nosniff');
  const fail=(code,error)=>res.status(code).json({error});
  const cfg=settings(env);
  if(!cfg)return fail(503,'云端相册暂时无法连接。');
  if(req.method!=='GET'&&req.method!=='POST'){res.setHeader('Allow','GET, POST');return fail(405,'请从相册页面操作。');}
  if(req.method==='POST'&&(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||!jsonType.test(req.headers['content-type']||'')))return fail(403,'请从相册页面操作。');
  if(req.method==='POST'&&Number(req.headers['content-length'])>3980000)return fail(413,'照片太大，请换一张。');
  const headers={apikey:cfg.serviceKey,...(cfg.serviceKey.startsWith('eyJ')?{Authorization:'Bearer '+cfg.serviceKey}:{})};
  const call=(path,options={})=>net(cfg.host+path,{...options,headers:{...headers,...options.headers},cache:'no-store',signal:AbortSignal.timeout(10000)});
  const token=(typeof req.headers.cookie==='string'?req.headers.cookie:'').split(';').map(x=>x.trim()).find(x=>x.startsWith(cookieName+'='))?.slice(cookieName.length+1);
  try{
   const actor=await identify(cfg,token,net);
   const rpc=async(op,p={})=>{
    const r=await call('/rest/v1/rpc/bowen_album_op',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({op,actor,p})});
    if(!r.ok)throw Error('album database unavailable');
    return r.json();
   };
   if(req.method==='GET'){
    if(req.query?.photo===undefined)return res.status(200).json(await rpc('list'));
    const id=req.query.photo, thumb=req.query.thumb==='1';
    if(typeof id!=='string'||!uuid.test(id))return fail(404,'照片不可见。');
    const {key}=await rpc('file',{id});
    if(typeof key!=='string'||!uuid.test(key))return fail(404,'照片不可见。');
    const r=await call('/storage/v1/object/authenticated/bowen-album/'+key+(thumb?'-thumb.jpg':'.jpg'));
    if(!r.ok)return fail(r.status===404?404:503,'照片暂时无法读取。');
    const bytes=Buffer.from(await r.arrayBuffer());
    res.setHeader('Content-Type','image/jpeg');
    return res.status(200).send(bytes);
   }
   if(!actor)return fail(401,'你还没有登录，请登录后再进行操作。');
   let body;
   try{body=typeof req.body==='string'?JSON.parse(req.body):req.body}catch{return fail(400,'提交格式不正确。');}
   if(!body||typeof body!=='object')return fail(400,'提交格式不正确。');
   const result=r=>r==='ok'?res.status(200).json({ok:true}):
    r==='denied'?fail(403,'你的账号不能进行这项操作。'):
    r==='limited'?fail(429,'已到每日上传或相册容量上限。'):
    r==='missing'?fail(404,'记录不存在。'):fail(400,'请检查填写内容。');
   if(body.action==='create'){
    const title=text(body.title,40);
    if(!title||!['public','private'].includes(body.visibility))return fail(400,'请填写相册名称和可见范围。');
    return result(await rpc('create',{title,visibility:body.visibility}));
   }
   if(body.action==='moderate'){
    if(typeof body.id!=='string'||!uuid.test(body.id)||!['published','hidden'].includes(body.status))return fail(400,'审核资料不正确。');
    const album=body.album??null;
    if(album!==null&&(typeof album!=='string'||!uuid.test(album)))return fail(400,'相册不正确。');
    return result(await rpc('moderate',{id:body.id,status:body.status,album}));
   }
   if(body.action!=='upload')return fail(400,'不支持这项操作。');
   const title=text(body.title,80),caption=text(body.caption??'',250);
   if(!title||caption===null||typeof body.album!=='string'||!uuid.test(body.album)||typeof body.image!=='string'||body.image.length>3900000||!/^[A-Za-z0-9+/]+={0,2}$/.test(body.image))return fail(400,'请填写标题并选一张可用的照片。');
   let full,thumb;
   try{
    const src=makeImage(Buffer.from(body.image,'base64'),{limitInputPixels:26000000,failOn:'warning'});
    const meta=await src.metadata();
    if(!['jpeg','png','webp'].includes(meta.format)||(meta.pages||1)!==1)throw Error();
    full=await src.rotate().resize({width:2200,height:2200,fit:'inside',withoutEnlargement:true}).flatten({background:'#fff'}).jpeg({quality:82,mozjpeg:true}).toBuffer();
    thumb=await makeImage(full).resize({width:560,height:560,fit:'inside',withoutEnlargement:true}).jpeg({quality:75,mozjpeg:true}).toBuffer();
    if(full.length>2200000||thumb.length>500000)throw Error();
   }catch{return fail(400,'无法处理这张照片，请换一张 JPG、PNG 或 WebP。');}
   const id=randomUUID(), reserve=await rpc('reserve',{id,album:body.album,title,caption,size:full.length,thumb:thumb.length});
   if(reserve!=='ok')return result(reserve);
   const fullKey=id+'.jpg',thumbKey=id+'-thumb.jpg';
   try{
    for(const [key,bytes] of [[fullKey,full],[thumbKey,thumb]]){
     const r=await call(jpeg+key,{method:'POST',headers:{'Content-Type':'image/jpeg','x-upsert':'false'},body:bytes});
     if(!r.ok)throw Error('storage write failed');
    }
   }catch{
    try{
     const del=await call('/storage/v1/object/bowen-album',{method:'DELETE',headers:{'Content-Type':'application/json'},body:JSON.stringify({prefixes:[fullKey,thumbKey]})});
     if(del.ok)await rpc('cancel',{id});
    }catch{}
    throw Error('storage upload failed');
   }
   return result(await rpc('finish',{id}));
  }catch{return fail(503,'云端相册暂时无法连接，请稍后重试。');}
 };
}
export default createAlbum();
