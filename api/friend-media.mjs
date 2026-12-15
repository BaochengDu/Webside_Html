import {beforeWebSession} from './_private/web-session.mjs';
import {settings} from './_private/credits.mjs';
import {siteAllowed} from './_private/credits.mjs';
import {mediaServices,uuid} from './_private/friend-media-service.mjs';
import {prepareFriendImages} from './_private/friend-images.mjs';
const clean=(v,n)=>typeof v==='string'&&Array.from(v.trim()).length<=n?v.trim():null;
const photoInfo=a=>Array.isArray(a)?a.filter(x=>uuid(x?.id)).map(({id})=>({id})):[];
const postInfo=x=>({id:x.id,body:x.body,status:x.status,created_at:x.created_at,nickname:x.nickname,username:x.username,photos:photoInfo(x.photos),likes:x.likes,replies:x.replies,liked:x.liked===true});
const mime=/^application\/json(?:\s*;|$)/i;
export function createFriendMedia({env=process.env,net=fetch,prepare=prepareFriendImages}={}){
 return async(req,res)=>{
  res.setHeader('Cache-Control','private, no-store');
  try{const refresh=beforeWebSession({req,res,cfg:()=>settings(env,{requireServer:false}),net});if(refresh)await refresh;}
  catch{return res.status(503).json({error:'暂时无法续期登录，请稍后重试。'});}
  res.setHeader('Vary','Cookie, Origin');
  res.setHeader('X-Content-Type-Options','nosniff');
  const ok=(v,code=200)=>res.status(code).json(v);
  const bad=(code,error)=>ok({error},code);
  if(!['GET','POST'].includes(req.method)){res.setHeader('Allow','GET, POST');return bad(405,'请从朋友圈页面操作。');}
  if(req.method==='POST'&&(!siteAllowed(req,env)||req.headers.origin!=='https://'+req.headers.host||!mime.test(req.headers['content-type']||'')))return bad(403,'请从朋友圈页面操作。');
  if(req.method==='POST'&&Number(req.headers['content-length'])>3400000)return bad(413,'照片总大小超出限制。');
  const respond=s=>{
   const status=typeof s==='string'?s:s?.status;
   if(['ok','published','pending'].includes(status))return ok({status});
   if(status==='login')return bad(401,'请登录后再进行操作。');
   if(status==='denied'||status==='forbidden')return bad(403,'你的账号不能进行这项操作。');
   if(status==='missing'||status==='gone')return bad(404,'这条记录不存在或已处理。');
   if(status==='conflict')return bad(409,'这条动态已被修改，请重新打开后再编辑。');
   if(status==='limited')return bad(429,'上传过于频繁，或已到容量上限。');
   if(status==='invalid')return bad(400,'请检查填写内容。');
   throw Error('unexpected media result');
  };
  try{
   const svc=mediaServices(req,env,net),actor=await svc.actor();
   if(req.method==='GET'){
    const q=req.query||{};
    if(q.photo!==undefined){
     if(!uuid(q.photo))return bad(404,'照片不可见。');
     const {key}=await svc.op('file',actor,{id:q.photo})??{};
     if(!uuid(key))return bad(404,'照片不可见。');
     const r=await svc.object(key+(q.thumb==='1'?'-thumb.jpg':'.jpg'),true);
     if(!r.ok)return bad(r.status===404?404:503,'照片暂时无法读取。');
     res.setHeader('Content-Type','image/jpeg');
     return res.status(200).send(Buffer.from(await r.arrayBuffer()));
    }
    if(q.post!==undefined){
     if(!uuid(q.post))return bad(404,'动态不可见。');
     const data=await svc.op('single',actor,{id:q.post});
     return data?.id?ok({item:postInfo(data),signed_in:!!actor}):bad(404,'动态暂不可见。');
    }
    if(!actor)return bad(401,'请登录后查看。');
    if(q.mode==='person'){
     const p={user:q.user,limit:q.limit==='1'?1:12};
     if(typeof q.user!=='string'||!/^[a-z0-9_]{3,32}$/.test(q.user)||(q.limit!==undefined&&!['1','12'].includes(q.limit)))return bad(400,'请提供有效的账号与条数。');
     if(q.before!==undefined||q.prior!==undefined){
      if(typeof q.before!=='string'||q.before.length>45||!Number.isFinite(Date.parse(q.before))||!uuid(q.prior))return bad(400,'翻页位置不正确。');
      p.before=q.before;p.prior=q.prior;
     }
     const data=await svc.person(actor,p);
     if(data?.status!=='ok'||!Array.isArray(data.items))return respond(data);
     return ok({items:data.items.map(postInfo),has_more:data.has_more===true});
    }
    if(q.mode==='owner_edit_access'){
     const result=await svc.ownerEdit('access',actor);
     return result?.status==='ok'?ok({can_edit:true}):respond(result);
    }
    if(q.mode==='owner_edit'){
     if(!uuid(q.id))return bad(400,'动态位置不正确。');
     const result=await svc.ownerEdit('read',actor,{id:q.id});
     return result?.status==='ok'?ok({body:result.body,version:result.version,photos:result.photos}):respond(result);
    }
    if(q.mode==='review_access'){
     const result=await svc.moderation('access',actor);
     return result?.status==='ok'?ok({can_review:true}):respond(result);
    }
    if(q.mode==='pending_review'){
     const p={};
     if(q.before!==undefined||q.prior!==undefined){
      if(typeof q.before!=='string'||q.before.length>45||!Number.isFinite(Date.parse(q.before))||!uuid(q.prior))return bad(400,'翻页位置不正确。');
      p.before=q.before;p.prior=q.prior;
     }
     const result=await svc.moderation('list',actor,p);
     if(result?.status!=='ok'||!Array.isArray(result.items))return respond(result);
     return ok({items:result.items.map(postInfo),has_more:result.has_more===true});
    }
    if(q.mode==='mine'||q.mode==='review'){
     const p={};
     if(q.before!==undefined||q.prior!==undefined){
      if(typeof q.before!=='string'||q.before.length>45||!Number.isFinite(Date.parse(q.before))||!uuid(q.prior))return bad(400,'翻页位置不正确。');
      p.before=q.before;p.prior=q.prior;
     }
     const data=await svc.op(q.mode==='mine'?'history':'review_list',actor,p);
     if(!Array.isArray(data))return respond(data);
     return ok({items:data.map(postInfo),has_more:q.mode==='mine'&&data.length>=20});
    }
    return bad(400,'请选择操作。');
   }
   if(!actor)return bad(401,'你还没有登录，请登录后再进行操作。');
   let body;
   try{body=typeof req.body==='string'?JSON.parse(req.body):req.body;}catch{return bad(400,'提交格式不正确。');}
   if(!body||!uuid(body.id))return bad(400,'提交资料不正确。');
   const {id}=body;
   if(body.action==='owner_edit'){
    const message=clean(body.body,1000);
    const {version,keep,request_id,photos:received}=body;
    if(message===null||typeof version!=='string'||!/^[a-f0-9]{32}$/.test(version)||!uuid(request_id)||
       !Array.isArray(keep)||keep.some(x=>!uuid(x))||new Set(keep).size!==keep.length||
       !Array.isArray(received)||received.length+keep.length>3||(!message&&!received.length&&!keep.length))
      return bad(400,'请填写 1000 字以内的内容或保留照片，一条动态最多 3 张。');
    const access=await svc.ownerEdit('access',actor);
    if(access?.status!=='ok')return respond(access);
    // Check prior receipts before allocating storage on a retry.
    const existing=await svc.ownerEdit('receipt',actor,{id,request_id});
    if(existing?.status==='ok')return ok({status:'ok'});
    if(existing?.status!=='missing')return respond(existing);
    const snapshot=await svc.ownerEdit('read',actor,{id});
    if(snapshot?.status!=='ok')return respond(snapshot);
    if(snapshot.version!==version)return respond({status:'conflict'});
    if(keep.some(x=>!snapshot.photos.includes(x)))return respond({status:'invalid'});
    let images=[];
    try{if(received.length)images=await prepare(received);}catch{return bad(400,'请添加可读取的 JPG、PNG 或 WebP 图片。');}
    const pending=images.flatMap(x=>[[x.id+'.jpg',x.large],[x.id+'-thumb.jpg',x.thumb]]);
    const cleanFiles=async keys=>{try{if(keys.length)await svc.remove(keys);}catch{}};
    const attempts=await Promise.allSettled(pending.map(async ([key,body])=>{
     const out=await svc.object(key,false,{method:'POST',headers:{'Content-Type':'image/jpeg','x-upsert':'false'},body});
     if(!out.ok)throw Error('storage upload failed');
    }));
    if(attempts.some(x=>x.status==='rejected')){
     await cleanFiles(pending.map(f=>f[0]));
     return bad(503,'照片没有上传完成，请稍后重试。');
    }
    let result;
    try{
     result=await svc.ownerEdit('apply',actor,{id,request_id,version,body:message,keep,
      add:images.map(x=>({id:x.id,size:x.large.length,thumb:x.thumb.length}))});
    }catch{
     // An uncertain database response may already be committed. Never remove newly attached photos.
     try{result=await svc.ownerEdit('receipt',actor,{id,request_id});}catch{}
     if(result?.status!=='ok')return bad(503,'暂时无法确认保存结果，请稍后重试。');
     // A receipt does not establish whether this request or a concurrent retry uploaded the committed objects.
     await cleanFiles((result.removed||[]).filter(uuid).flatMap(key=>[key+'.jpg',key+'-thumb.jpg']));
     return ok({status:'ok'});
    }
    if(result?.status!=='ok'||result.replayed===true)await cleanFiles(pending.map(f=>f[0]));
    if(result?.status!=='ok')return respond(result);
    await cleanFiles((result.removed||[]).filter(uuid).flatMap(key=>[key+'.jpg',key+'-thumb.jpg']));
    return ok({status:'ok'});
   }
   if(body.action==='review_pending'){
    if(!['published','rejected'].includes(body.status))return bad(400,'审核操作不正确。');
    return respond(await svc.moderation('review',actor,{id,status:body.status}));
   }
   if(body.action==='review'){
    if(!['published','rejected','hidden'].includes(body.status))return bad(400,'审核操作不正确。');
    return respond(await svc.op('review',actor,{id,status:body.status}));
   }
   if(body.action==='album_edit'){
    const p={id};
    if(body.title!==undefined){p.title=clean(body.title,80);if(!p.title)return bad(400,'请填写相册名称。');}
    if(body.visibility!==undefined){if(!['private','public'].includes(body.visibility))return bad(400,'可见范围不正确。');p.visibility=body.visibility;}
    if(Object.keys(p).length<2)return bad(400,'没有需要保存的设置。');
    return respond(await svc.op('album_edit',actor,p));
   }
   if(body.action!=='post'||body.parent!=null)return bad(400,'只能在新动态中添加照片，回复只支持文字。');
   const message=clean(body.body,1000);
   if(message===null)return bad(400,'动态文字最多 1000 字。');
   let photos;
   try{photos=await prepare(body.photos);}catch{return bad(400,'请添加不超过 3 张可读取的 JPG、PNG 或 WebP 图片。');}
   const r=await svc.op('reserve',actor,{id,body:message,photos:photos.map(x=>({id:x.id,size:x.large.length,thumb:x.thumb.length}))});
   if(r!=='ok')return respond(r);
   const files=photos.flatMap(x=>[[x.id+'.jpg',x.large],[x.id+'-thumb.jpg',x.thumb]]);
   const uploaded=await Promise.allSettled(files.map(async ([key,body])=>{
    const out=await svc.object(key,false,{method:'POST',headers:{'Content-Type':'image/jpeg','x-upsert':'false'},body});
    if(!out.ok)throw Error('storage upload failed');
   }));
   if(uploaded.some(x=>x.status==='rejected')){
    try{const deleted=await svc.remove(files.map(f=>f[0]));if(deleted.ok)await svc.op('cancel',actor,{id});}catch{}
    return bad(503,'照片没有上传完成，请稍后重试。');
   }
   return respond(await svc.op('finish',actor,{id}));
  }catch{return bad(503,'朋友圈照片暂时无法连接，请稍后重试。');}
 };
}
export default createFriendMedia();
