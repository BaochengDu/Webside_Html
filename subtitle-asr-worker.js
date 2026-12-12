/* Mandarin speech-to-text in a dedicated worker with no media network calls. */
'use strict';

importScripts('./model-cache-retention.js?v=1');
const retention=self.tongModelCache;
void retention.sweep();

const RATE = 16000, FEED = 1600;
const ASSETS = new URL('./vendor/', self.location.href);
const REV = 'zipformer-ctc-zh-20250401-sherpa203-v3';
const remote={
  'sherpa-onnx-wasm-nodejs.wasm':['https://cdn.jsdelivr.net/npm/sherpa-onnx@2.0.3/sherpa-onnx-wasm-nodejs.wasm','3e076d413f2fdc8de760e35c608ec9573099db5549b0ddbb6e73ec3d7072abd9'],
  'model.int8.onnx':['https://huggingface.co/csukuangfj/sherpa-onnx-streaming-zipformer-small-ctc-zh-int8-2025-04-01/resolve/8ff62f1/model.int8.onnx','68c9c943840f7d9cf3e8a4970ba50f404feb5277f611fa82b7e72267786fa84a'],
};
const cacheName = 'local-subtitle-asr-' + REV;
const posix = (() => {
  function normalize(value) {
    const absolute = value.startsWith('/');
    const parts = [];
    for (const part of value.split('/')) {
      if (!part || part === '.') continue;
      if (part !== '..') parts.push(part);
      else if (parts.length && parts.at(-1) !== '..') parts.pop();
      else if (!absolute) parts.push(part);
    }
    return (absolute ? '/' : '') + parts.join('/') || '.';
  }
  const join = (...p) => normalize(p.filter(Boolean).join('/'));
  const resolve = (...p) => {
    let i = p.length - 1;
    while (i >= 0 && !p[i].startsWith('/')) --i;
    return normalize((i < 0 ? '/' : '') + p.slice(Math.max(0, i)).filter(Boolean).join('/'));
  };
  return {
    isAbsolute: p => p.startsWith('/'), normalize, join, resolve,
    dirname(p) {
      p = p.replace(/\/+$/, '');
      const i = p.lastIndexOf('/');
      return i <= 0 ? (p.startsWith('/') ? '/' : '.') : p.slice(0, i);
    },
    basename: p => p.replace(/\/+$/, '').split('/').pop(),
    relative(from, to) {
      const a = resolve(from).split('/').filter(Boolean), b = resolve(to).split('/').filter(Boolean);
      while (a.length && b.length && a[0] === b[0]) { a.shift(); b.shift(); }
      return a.map(() => '..').concat(b).join('/');
    },
  };
})();
self.subtitleAsrPath = Object.assign({posix}, posix);

function progress(phase, value) {
  self.postMessage({type:'progress', phase, progress:Math.max(0, Math.min(1, value))});
}

async function asset(name) {
  const url = new URL(remote[name]?.[0] || name + '?v=' + REV, ASSETS);
  let cache, hit;
  try {
    cache = await self.caches.open(cacheName);
    hit = await cache.match(url);
  } catch (_) { /* Private sessions can disable durable cache. */ }
  let bytes;
  if (retention.valid(hit)) {
    try { bytes=new Uint8Array(await hit.arrayBuffer()); } catch {}
    if(bytes&&await validateRemote(name,bytes))return bytes;
  }
  if(hit)await cache?.delete(url).catch(()=>{});
  const response = await fetch(url, {cache:'no-store', credentials:remote[name]?'omit':'same-origin',referrerPolicy:'no-referrer'});
  if (!response.ok) throw new Error('暂时无法下载本地识别组件，请检查网络后重试。');
  bytes = new Uint8Array(await response.arrayBuffer());
  if(!await validateRemote(name,bytes))throw new Error('本地模型组件校验失败，请刷新重试。');
  if (cache) await cache.put(url, new Response(bytes, {headers:{
    'Content-Type': response.headers.get('Content-Type') || 'application/octet-stream',
    [retention.header]:String(Date.now()),
  }})).catch(() => {});
  return bytes;
}
async function validateRemote(name,bytes){
  if(!remote[name])return true;
  const digest=Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),b=>b.toString(16).padStart(2,'0')).join('');
  return digest===remote[name][1];
}

let engine, modulesLoaded = false, running = false;
async function load() {
  if (engine) return engine;
  progress('download', 0);
  const bytes = await Promise.all(['sherpa-onnx-wasm-nodejs.wasm','model.int8.onnx','video-subtitles-zh-tokens.txt'].map(asset));
  if (bytes[1].byteLength !== 26342340 || bytes[2].byteLength !== 13366) {
    throw new Error('识别模型文件不完整，请刷新页面后重试。');
  }
  if (!modulesLoaded) {
    importScripts(new URL('sherpa-onnx-wasm-nodejs.js?v=' + REV, ASSETS).href,
                  new URL('sherpa-onnx-asr.js?v=' + REV, ASSETS).href);
    modulesLoaded = true;
  }
  progress('initialize', 0);
  const wasm = await self.Module({
    wasmBinary: bytes[0],
    locateFile: name => new URL(name, ASSETS).href,
    print: () => {},
    printErr: () => {},
  });
  wasm.FS.writeFile('/model.int8.onnx', bytes[1], {canOwn:true});
  wasm.FS.writeFile('/tokens.txt', bytes[2], {canOwn:true});
  const result = createOnlineRecognizer(wasm, {
    featConfig:{sampleRate:RATE,featureDim:80},
    modelConfig:{zipformer2Ctc:{model:'/model.int8.onnx'},tokens:'/tokens.txt',numThreads:1,
      provider:'cpu',debug:0,modelingUnit:'cjkchar'},
    decodingMethod:'greedy_search',
    enableEndpoint:1, rule1MinTrailingSilence:2.4, rule2MinTrailingSilence:0.75, rule3MinUtteranceLength:18,
  });
  if (!result.handle) throw new Error('设备未能初始化本地识别。可以尝试最新版浏览器。');
  engine = result;
  return result;
}

function segments(raw, stop, prior, total) {
  const text = String(raw.text || '').trim();
  if (!text || stop <= prior) return [];
  const base = Number.isFinite(raw.start_time) ? raw.start_time : prior;
  const times = (Array.isArray(raw.timestamps) ? raw.timestamps : []).filter(Number.isFinite);
  const start = Math.min(stop - 0.02, Math.max(prior, base + (times[0] || 0)));
  const end = Math.min(total, stop, Math.max(start + 0.25,
    times.length ? base + times.at(-1) + 0.28 : stop));
  if (end <= start) return [];
  if (end - start < 0.25) return [{start,end,text}];

  // Chinese words are rendered by the upstream byte-BPE decoder. Raw tokens
  // are not text: use their word-start markers as timing, only when aligned.
  const glyphs = Array.from(text);
  const nonSpace = glyphs.filter(g => !/\s/.test(g));
  const starts = Array.isArray(raw.tokens)
    ? times.filter((_, i) => String(raw.tokens[i] || '').startsWith('▁')).map(t => t + base)
    : [];
  const reliable = starts.length === nonSpace.length;
  let nonSpacePos = 0;
  const marks = glyphs.map((g, i) => reliable
    ? starts[Math.min(nonSpacePos += /\s/.test(g) ? 0 : 1, starts.length) - 1] ?? start
    : start + (end - start) * i / glyphs.length);
  const out = [];
  let from = 0, cueStart = start;
  for (let i = 0; i < glyphs.length; ++i) {
    const next = marks[i+1] ?? end;
    const final = i === glyphs.length - 1;
    const elapsed = next - cueStart;
    const hard = i-from >= 19 || elapsed >= 5.75;
    const natural = i-from >= 5 && (/[。！？；.!?;]/.test(glyphs[i]) ||
      (reliable && next - marks[i] >= 0.58));
    if (!final && ((!hard && !natural) || (glyphs.length-i <= 4 && i-from < 23 && elapsed < 6.2))) continue;
    const cueText = glyphs.slice(from, i+1).join('').trim();
    const cueEnd = Math.min(end, Math.max(cueStart+0.12, final ? end : next - 0.04));
    if (!final && cueEnd >= end) continue;
    if (cueText && cueEnd > cueStart) out.push({start:cueStart,end:cueEnd,text:cueText});
    cueStart = Math.max(cueEnd, Math.min(end, next));
    from = i+1;
  }
  return out.length ? out : [{start,end,text}];
}

async function transcribe(pcm) {
  if (!(pcm instanceof Float32Array) || pcm.length < 4000) {
    throw new Error('没有可识别的音频，或音频太短。');
  }
  if (pcm.length > 7200 * RATE) throw new Error('单段音频不能超过 120 分钟。');
  const recognizer = await load();
  const stream = recognizer.createStream(), cues = [];
  const total = pcm.length/RATE;
  let previous = 0, lastProgress = 0;
  const collect = stop => {
    const items = segments(recognizer.getResult(stream), stop, previous, total);
    if (items.length) { cues.push(...items); previous = items.at(-1).end; }
  };
  try {
    for (let offset=0; offset<pcm.length; offset+=FEED) {
      const next = Math.min(pcm.length, offset+FEED);
      stream.acceptWaveform(RATE, pcm.subarray(offset, next));
      while (recognizer.isReady(stream)) recognizer.decode(stream);
      if (recognizer.isEndpoint(stream)) { collect(next/RATE); recognizer.reset(stream); }
      const now = performance.now();
      if (now-lastProgress > 200) { progress('recognize', next/pcm.length); lastProgress = now; }
    }
    stream.acceptWaveform(RATE, new Float32Array(9600));
    stream.inputFinished();
    while (recognizer.isReady(stream)) recognizer.decode(stream);
    collect(total);
    return cues;
  } finally {stream.free();}
}

self.addEventListener('message', async event => {
  if (event.data?.type !== 'transcribe' || running) return;
  running = true;
  try {
    const cues = await transcribe(event.data.pcm);
    self.postMessage({type:'result', cues:cues.map(c => ({...c, start:Math.round(c.start*1000)/1000, end:Math.round(c.end*1000)/1000}))});
  } catch (error) {
    const message = error instanceof Error ? error.message : String(error);
    self.postMessage({type:'error', message: message || '本地识别未完成。'});
  } finally { running = false; }
});
