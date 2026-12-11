import verifySignup from './_private/signup-captcha.mjs';
import {settings} from './_private/credits.mjs';
export default function(req,res){
 res.setHeader('Cache-Control','no-store');
 if(req.method==='POST')return verifySignup(req,res);
 if(req.method!=='GET'){res.setHeader('Allow','GET, POST');return res.status(405).end();}
 const cfg=settings(process.env,{requireServer:false});
 if(!cfg)return res.status(503).json({error:'账号服务暂未开放。'});
 return res.status(200).json({host:cfg.host,key:cfg.publicKey,signupImageCaptcha:process.env.BOWEN_SIGNUP_CAPTCHA==='1'});
}
