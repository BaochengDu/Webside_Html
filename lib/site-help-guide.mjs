import {readFileSync} from "node:fs";
import {join} from "node:path";
export const SITE_HELP_GUIDE=readFileSync(join(process.cwd(),"site-help-guide.md"),"utf8");

const PAGE_NAMES=Object.freeze({
  '潼Chat Windows':'潼Chat Windows','/':'首页','/index.html':'首页','/account.html':'账户中心','/function.html':'功能导航','/document-scan.html':'文档扫描',
  '/pdf-tools.html':'PDF 小工具','/image-tools.html':'图片小工具','/video-subtitles.html':'视频字幕',
  '/ai-avatar.html':'AI 分身','/friends.html':'我的朋友圈','/profile.html':'用户主页','/direct-messages.html':'站内私信','/album.html':'相册一览','/games.html':'小游戏试玩','/travel.html':'旅行行程','/site-help.html':'网站客服'
});
const registry=JSON.parse(readFileSync(join(process.cwd(),"tool-actions.json"),"utf8"));
const dynamicNames=new Map();
for(const tool of (Array.isArray(registry.tools)?registry.tools.slice(0,40):[])){
  if(/^\/[a-z0-9][a-z0-9-]{0,47}\.html$/.test(tool.path)&&typeof tool.title==='string')dynamicNames.set(tool.path,tool.title.slice(0,48));
}
export function pageName(path){
  return typeof path==='string'?(Object.hasOwn(PAGE_NAMES,path)?PAGE_NAMES[path]:dynamicNames.get(path)??null):null;
}
