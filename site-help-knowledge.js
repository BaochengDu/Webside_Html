export const tools = Object.freeze({
  scan:{name:'文档扫描',path:'document-scan.html'},
  pdf:{name:'PDF 小工具',path:'pdf-tools.html'},
  image:{name:'图片小工具',path:'image-tools.html'},
  subtitles:{name:'视频字幕',path:'video-subtitles.html'},
  avatar:{name:'AI 分身',path:'ai-avatar.html'},
  album:{name:'相册一览',path:'album.html'},
  game:{name:'小游戏试玩',path:'games.html'}
});

const topics=[
  ['scan','扫描证件','扫描不是文字识别。打开「文档扫描」，拍照或从相册导入，自动找纸张四角。拖动四角修正，再开启扫描预览。证件和印章建议保留原色。可导出 JPG，或将多张照片排序后导出 A4 PDF；原图不会上传。',/扫描|拍歪|四角|找边|扫证件|纸质|桌面杂物|透视|证件.*拍/u],
  ['pdf','调整 PDF 页序','打开「PDF 小工具」，选择提取页面功能，导入 PDF 后按你想要的顺序填写页码。例如 10 页 PDF 交换第 2、3 页，填写 1,3,2,4-10，再导出。',/pdf.*(换|调|页码|重排|顺序)|交换.*页|页序|调换.*页/u],
  ['pdf','合并或提取 PDF','打开「PDF 小工具」。合并：导入多个 PDF，确认文件顺序后下载。提取：导入单个 PDF，输入想保留的页码或范围，如 2,4-6。也可以将多张图片合成 PDF。',/pdf|抽页|提取页面|合并文档/u],
  ['image','证件照换底色','打开「图片小工具」的证件照功能，导入人像，等浏览器完成抠图，再选择背景色和尺寸。确认构图后导出 JPG，也可导出 A4 排版 PDF。正式证件请以接收单位的要求为准。',/证件照|换底|抠图|去背景|白底|蓝底|红底|黑底|护照照/u],
  ['image','压缩或调整图片','打开「图片小工具」，选择压缩或改尺寸，再挑图片、调整参数、预览并保存。不要把已有输出覆盖为唯一原件。',/图片|改尺寸|压缩|照片.*(调|大小)/u],
  ['subtitles','生成双语字幕','打开「视频字幕」，先生成或导入中文字幕。选择目标语言，再确认 DeepSeek 翻译。网站会提示预计 API 成本，当前访客实付 ¥0。生成后可编辑译文，预览双语效果，再导出。',/双语|译|日语字幕|英语字幕/u],
  ['subtitles','给视频加字幕','打开「视频字幕」，导入视频并选择普通话转写方式。本地模型在浏览器运行，首次需加载模型；百度试用需要把音频发送给服务。生成字幕后可调整样式、检查时间轴并导出。',/字幕|视频.*(文字|转写)|百度.*(语音|转写)/u],
  ['avatar','使用 AI 分身','打开「AI 分身」可发文字或录音转文字。网页语音要允许麦克风访问；安卓独立版支持在本机识别普通话，聊天回复仍需联网。App 本机聊天记录不会自动同步到其他设备。',/分身|聊天记录|发送消息|麦克风/u],
  ['album','浏览相册','从功能导航打开「相册一览」浏览网站公开照片。相册不是私人文件上传入口。',/相册|照片墙/u],
  ['game','手机玩小游戏','从功能导航打开「小游戏试玩」，在雷霆战机里用触屏操控。结束后可以用页面返回按钮回到功能导航。',/雷霆|游戏|战机|触屏/u],
  [null,'了解本网站','这里可以查文档扫描、PDF、图片、视频字幕、AI 分身、相册和小游戏的用法。你可以直接问「怎么扫纸质文件」「怎么给证件照换底」「怎么做双语字幕」。',/^(你是谁|你好|都能做什么|有什么功能|功能导航|帮助)[？?！!。]?$/u]
];
const guard=/密码|验证码|密钥|身份证号(?:码)?|api\s*key|access\s*token|银行卡(?:号)?/iu;
export function asksSensitive(question){return guard.test(question)}
export function answerLocal(question){
  if(asksSensitive(question))return {answer:'请不要在客服里填写身份证号、密码、验证码或 API 密钥。只要描述你想完成的操作，我就可以提供步骤。',tool:null};
  // A named feature wins over broad words like 图片 or PDF.
  const sorted=[0,5,4,1,6,7,8,9,2,3,10];
  const hit=sorted.map(i=>topics[i]).find(t=>t[3].test(question));
  return hit?{answer:hit[2],tool:hit[0]}:null;
}
export const examples=Object.freeze(['怎么扫描纸质文件？','怎么给证件照换底？','怎么调换 PDF 页序？','怎么做双语字幕？']);
