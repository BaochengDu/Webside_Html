import assert from 'node:assert/strict';
import {test} from 'node:test';
import {answerLocal} from '../site-help-knowledge.js';
import {SITE_HELP_GUIDE} from '../lib/site-help-guide.mjs';
test('server guide describes the released versions and distinguishes pending and platform-specific features',()=>{
  assert.match(SITE_HELP_GUIDE,/安卓 2\.0\.57/);
  assert.match(SITE_HELP_GUIDE,/Windows 客户端最新版 0\.4\.28 和独立 EXE 安装器 0\.4\.27/);
  assert.match(SITE_HELP_GUIDE,/选择国家或地区.{0,30}仍为空白/);
  assert.match(SITE_HELP_GUIDE,/安卓可用网页版此功能，不把它说成安卓本机转换/);
  assert.match(SITE_HELP_GUIDE,/不替用户操作/);
});
test('online-game, lightweight app and notice fallback do not offer obsolete single-player cards',()=>{
  for(const [query, pattern] of [
    ['三人五子棋怎么玩',/2 或 3 人/],
    ['斗地主能人机吗',/斗地主仅 3 位登录真人/],
    ['对手退出我要重新匹配',/由你选择/],
    ['轻应用没有联机游戏',/不需要再注册或登录一遍/],
    ['什么时候启用会员制',/预计 2027 年/],
    ['站长怎么修改朋友圈',/普通管理员没有/]
  ]){
    const r=answerLocal(query);
    assert.equal(r?.tool,null,query);
    assert.match(r.answer,pattern,query);
  }
  assert.equal(answerLocal('2048 点再来一局会清分吗')?.tool,'game');
  assert.match(answerLocal('安卓最新版是什么')?.answer??'',/2\.0\.57/);
});
