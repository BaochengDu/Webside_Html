import {createPreciseSubtitle} from './_private/precise-subtitle.mjs';

const precise=createPreciseSubtitle('translate');
const minutes=createPreciseSubtitle('minutes');
export default function route(req,res){
 if(req.query?.billing==='precise')return req.query?.tool==='minutes'?minutes(req,res):precise(req,res);
 // Old pages may still display the former estimate from browser cache.
 // Reject unquoted jobs instead of silently charging at a changed price.
 res.setHeader('Cache-Control','private, no-store');
 if(req.method==='GET')return res.status(200).json({available:false,requires_quote:true});
 return res.status(409).json({error:'翻译价格已更新，请刷新工具页，确认新报价后再翻译。'});
}
