import test from 'node:test';
import assert from 'node:assert/strict';
import {answerAndroidUpdate} from '../site-help-android-update.mjs';
import {createHelp} from '../api/site-help.mjs';
import {answerLocal} from '../site-help-knowledge.js';

const examples=['潼Chat下载完了，点安装更新没反应','软件内更新不成功','小米点安装更新弹窗消失但没有安装页','潼Chat安装未知应用权限在哪里'];
test('answers install handoff failures in both native API and browser fallback',async()=>{
 const endpoint=createHelp({env:{},upstream:()=>{throw new Error('No model call needed')}});
 for(const question of examples){
  const record={setHeader(){},status(code){this.code=code;return this;},json(data){this.data=data}};
  await endpoint({method:'POST',headers:{origin:'https://duyuetong.com',host:'duyuetong.com','content-type':'application/json'},body:{question,history:[]}},record);
  assert.equal(record.code,200);
  assert.match(record.data.answer,/系统设置里搜索「安装未知应用」.*选「潼Chat」.*允许来自此来源/);
  assert.equal(answerLocal(question).answer,record.data.answer);
 }
});
test('the local answer does not diagnose uncompleted downloads or unrelated requests as permission problems',()=>{
 for(const question of ['潼Chat应用内更新下载失败','安卓更新校验失败','朋友圈更新不出来','潼Chat是什么','怎么充值'])
  assert.equal(answerAndroidUpdate(question),null,question);
});
