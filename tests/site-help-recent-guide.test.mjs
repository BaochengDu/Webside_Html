import assert from 'node:assert/strict';
import {test} from 'node:test';
import {answerLocal} from '../site-help-knowledge.js';
import {SITE_HELP_GUIDE} from '../lib/site-help-guide.mjs';
test('server guide describes the released versions and distinguishes pending and platform-specific features',()=>{
  assert.match(SITE_HELP_GUIDE,/安卓 2\.0\.59/);
  assert.match(SITE_HELP_GUIDE,/Windows 0\.4\.30 提供独立 EXE 和应用内签名更新包/);
  assert.match(SITE_HELP_GUIDE,/2\.0\.58 修复「选择国家或地区」/);
  assert.match(SITE_HELP_GUIDE,/安卓 2\.0\.59 和 Windows 0\.4\.30 在「发现」打开原生界面/);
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
  assert.match(answerLocal('安卓最新版是什么')?.answer??'',/2\.0\.59/);
});

test('PDF-to-Word and per-game rankings get platform-specific answers',()=>{
  assert.match(answerLocal('安卓 PDF 转 Word')?.answer??'',/2\.0\.59.*0\.4\.30.*本机|2\.0\.59.*0\.4\.30.*原生/);
  assert.match(answerLocal('单机排行榜怎么看前10')?.answer??'',/公开前 10/);
  assert.match(answerLocal('安卓日历选择国家或地区')?.answer??'',/2\.0\.58 修复/);
});
