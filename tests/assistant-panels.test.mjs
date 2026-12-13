import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {loadAssistantPanel,parseAssistantPanel} from '../assistant-panels.mjs';
const manifest=()=>JSON.parse(readFileSync(new URL('../assistant-panels.v1.json',import.meta.url),'utf8'));
const focus='subtitles.mode';
test('same-origin catalog changes copy and order without changing native action IDs',async()=>{
 const cfg=manifest(), panel=cfg.panels[focus];
 panel.choices.reverse();panel.choices[0].label='使用云端识别';
 const parsed=await loadAssistantPanel(focus,{fetcher:async(url,o)=>{
  assert.equal(url,'/assistant-panels.v1.json');assert.equal(o.credentials,'omit');assert.equal(o.redirect,'error');
  return Response.json(cfg);
 }});
 assert.equal(parsed.choices[0].label,'使用云端识别');assert.equal(parsed.choices[0].id,'cloud');
 assert.equal(parsed.choices[1].id,'local');assert.ok(Object.isFrozen(parsed.choices));
 for(const id of Object.keys(cfg.panels))assert.ok(parseAssistantPanel(cfg,id));
});
test('unavailable, invalid, oversized or unsupported content uses baked copy',async()=>{
 const fallback=await loadAssistantPanel(focus,{fetcher:async()=>{throw Error('offline');}});
 assert.equal(fallback.title,'字幕怎么转写？');
 for(const mutate of [
  d=>d.version=2,
  d=>d.panels[focus].choices[0].id='pay-now',
  d=>d.panels[focus].choices[1].id='local',
  d=>d.panels[focus].choices[1].label=d.panels[focus].choices[0].label,
  d=>d.panels[focus].choices[0].url='https://outside.invalid',
  d=>d.panels[focus].title='<input>',
  d=>d.panels[focus].message='伪装\u202e文本',
  d=>d.panels[focus].run=true,
  d=>d.panels['large']=Array(17000).fill('xx')
 ]){
   const cfg=manifest();mutate(cfg);assert.equal(await loadAssistantPanel(focus,{fetcher:async()=>Response.json(cfg)}),fallback);
 }
 assert.equal(await loadAssistantPanel('charge.now',{fetcher:()=>assert.fail('unknown panel made a request')}),null);
 assert.equal(await loadAssistantPanel(focus,{fetcher:async()=>new Response('<html>not a manifest</html>')}),fallback);
});
