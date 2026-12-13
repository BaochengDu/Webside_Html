// Only prepares a local UI draft. No files, network calls, jobs or charges.
const subtitles=/(?:字幕|\bsrt\b|\bvtt\b)/i;
const minutes=/(?:会议纪要|会议记录|会议录音|会议.*逐字稿|逐字稿.*(?:整理|概括|提炼)|录音.*(?:纪要|总结))/u;
const action=/(?:帮我|给我|替我|我想|我要|想要|麻烦|请|生成|导出|转写|识别|整理|制作|翻译|做成|加上?|提取|总结|转成|弄个)/u;
const blocked=/(?:^\s*(?:假如|假设|比如说|举个例子)|(?:怎么|如何)(?:才能|能|样)?(?:做|用|收费|扣费|计算)|多少钱|收费吗|会扣|价格|有什么区别|(?:原理|是什么)|为什么|是否支持|需不需要|功能说明|不要(?:再)?(?:处理|做|上传|生成|转写|调用)|不(?:用|想|需要)(?:再)?(?:处理|做|上传|生成|转写|调用))/u;
const languagePatterns={
 en:/英语|英文|中英(?:双语|对照|字幕)|双语中英/u,
 ja:/日语|日文|中日(?:双语|对照|字幕)|双语中日/u,
 ko:/韩语|韩文|中韩(?:双语|对照|字幕)|双语中韩/u,
 es:/西班牙(?:语|文)|中西(?:双语|对照|字幕)/u,
 fr:/法语|法文|中法(?:双语|对照|字幕)|双语中法/u,
};
const ambiguousOutput=/只要.*(?:带字幕的视频|烧录).*(?:和|还有|以及).*\bsrt\b|\bsrt\b.*(?:和|还有|以及).*(?:带字幕的视频|烧录)/i;
export function mediaIntent(input){
 if(typeof input!=='string'||input.length>400)return null;
 const text=input.normalize('NFKC').trim();
 if(!text||blocked.test(text)||!action.test(text))return null;
 const isMinutes=minutes.test(text),isSubtitles=subtitles.test(text);
 if(isMinutes===isSubtitles)return null; // don't silently choose between two jobs
 if(isMinutes){
  const requirements=text.match(/(?:重点|着重|优先|要求|格式|只列|只保留|请列|请只写)[^。！？\n]{1,180}/u)?.[0]??'';
  return {kind:'minutes',target:null,output:null,bilingual:null,requirements};
 }
 const options=Object.entries(languagePatterns).filter(([,re])=>re.test(text)).map(([key])=>key);
 const output=ambiguousOutput.test(text)?null:/\bsrt\b/i.test(text)?'srt':/(?:带字幕的视频|内嵌字幕|嵌入字幕|烧录|字幕成片|导出视频)/u.test(text)?'video':null;
 const bilingual=/(?:双语|对照)/u.test(text)?true:/(?:仅|只要|只用|只留)(?:中文|原文|英文|译文|英语)/u.test(text)?false:null;
 return {kind:'subtitles',target:options.length===1?options[0]:null,output,bilingual,requirements:''};
}
