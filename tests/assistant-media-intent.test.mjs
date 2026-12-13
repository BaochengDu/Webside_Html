import test from 'node:test';
import assert from 'node:assert/strict';
import {mediaIntent} from '../assistant-media-intent.mjs';

test('subtitle requests preselect only supplied choices',()=>{
 assert.deepEqual(mediaIntent('给这个视频加中英双语字幕'),{kind:'subtitles',target:'en',output:null,bilingual:true,requirements:''});
 assert.deepEqual(mediaIntent('帮我导出日文 SRT 字幕'),{kind:'subtitles',target:'ja',output:'srt',bilingual:null,requirements:''});
 assert.equal(mediaIntent('生成法语字幕成片').output,'video');
 assert.equal(mediaIntent('帮我做英文或者日文字幕').target,null);
 assert.equal(mediaIntent('给我字幕 SRT 和带字幕的视频').output,null);
});
test('meeting keeps optional emphasis separate from transcript',()=>{
 assert.deepEqual(mediaIntent('把这段会议录音整理成纪要，重点列谁负责、什么时候完成。'),{kind:'minutes',target:null,output:null,bilingual:null,requirements:'重点列谁负责、什么时候完成'});
 assert.equal(mediaIntent('请帮我生成会议纪要').requirements,'');
});
test('not a trigger for questions, negatives, mixed or unrelated tools',()=>{
 for(const message of ['假如你要生成视频字幕会怎么处理','帮我查一下生成会议纪要多少钱','不用生成会议纪要','我要了解视频字幕和会议纪要','帮我做证件照','你能做字幕吗','请帮我上传视频，不要生成字幕']){
  assert.equal(mediaIntent(message),null,message);
 }
});
