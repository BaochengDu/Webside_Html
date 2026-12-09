const tool=/功能导航|图片小工具|PDF(?:\s*小工具)?|图片压缩|压缩(?:照片|图片|图像)|证件照|(?:相册一览|网站相册)|小游戏试玩|雷霆战机|小游戏|(?:文档|文件|纸质|黑白)扫描|扫描件|(?:视频|双语)字幕|(?:合并|提取)页面|人像换底|Bowen工具箱|网站客服/i;
const seeking=/怎么|如何|能不能|在哪|哪里|哪个|请问|可不可以|打不开|用不了|没反应|在哪里|帮我|教我|我想|能帮|(?:压缩|扫描|导出|合并|提取|下载|翻译|生成)(?:一下|我的|这个|到)|^(?:请)?(?:压缩图片|图片压缩|网站客服|功能导航|PDF 小工具|文档扫描|视频字幕|小游戏试玩)[？?！!\s]*$/i;
let extra=[];
if(typeof window!=='undefined')fetch('/tool-actions.json',{cache:'no-cache',signal:AbortSignal.timeout(2600)}).then(r=>r.json()).then(r=>{
  if(r.version===1&&Array.isArray(r.tools))extra=r.tools.slice(0,40).flatMap(x=>[x.title,...(Array.isArray(x.aliases)?x.aliases.slice(0,20):[])]).filter(x=>typeof x==='string'&&x.length>=3&&x.length<=32).map(x=>x.toLowerCase());
}).catch(()=>{});
export const siteToolQuestion = message => typeof message==='string' && (seeking.test(message)||/网站客服|功能导航/i.test(message)) && (tool.test(message)||extra.some(x=>message.toLowerCase().includes(x)));
