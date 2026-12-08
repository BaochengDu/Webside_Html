import { readFile } from 'node:fs/promises';

const presetPath = new URL('../ai-preset.txt', import.meta.url);
const json = (status, data) => Response.json(data, {status, headers: {'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'}});
const post = (body, headers, ms = 22000) => ({method:'POST', headers, body, signal:AbortSignal.timeout(ms)});

async function readLimit(request, limit) {
  if (Number(request.headers.get('Content-Length')) > limit) throw new RangeError();
  const reader = request.body?.getReader();
  if (!reader) throw new TypeError();
  const parts = [];
  let size = 0;
  try {
    while (true) {
      const {done, value} = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > limit) { await reader.cancel(); throw new RangeError(); }
      parts.push(value);
    }
    return Buffer.concat(parts);
  } finally { reader.releaseLock(); }
}

export function makeHandler({env=process.env, fetcher=globalThis.fetch, loadPreset=()=>readFile(presetPath,'utf8')}={}) {
  let presetPromise;
  let tokenCache;
  // Limits are local to a warm server instance, not a global billing cap.
  let windowStart = 0, total = 0, active = 0;
  const byVisitor = new Map();
  function reserve(request) {
    const t = Date.now();
    if (t - windowStart >= 60000) {
      windowStart = t; total = 0; byVisitor.clear();
    }
    const ip = (request.headers.get('x-forwarded-for') || 'unidentified').split(',')[0].trim().slice(0,80);
    const used = byVisitor.get(ip) || 0;
    if (total >= 60 || used >= 15 || active >= 6) return false;
    byVisitor.set(ip, used + 1); total++; active++;
    return true;
  }
  async function baiduToken() {
    if (tokenCache?.expires > Date.now()) return tokenCache.token;
    const response = await fetcher('https://aip.baidubce.com/oauth/2.0/token', post(new URLSearchParams({
      grant_type:'client_credentials', client_id:env.BAIDU_API_KEY, client_secret:env.BAIDU_SECRET_KEY,
    }), {'Content-Type':'application/x-www-form-urlencoded'}, 8000));
    if (!response.ok) throw new Error('asr credential');
    const data = await response.json();
    if (typeof data.access_token !== 'string' || !data.access_token) throw new Error('asr credential');
    tokenCache = {token:data.access_token, expires:Date.now()+Math.min(86400,Math.max(0,(Number(data.expires_in)||0)-300))*1000};
    return tokenCache.token;
  }
  return async request => {
    if (request.method !== 'POST') return json(405,{error:'只支持 POST。'});
    const route = new URL(request.url).searchParams.get('kind');
    const type = request.headers.get('Content-Type')?.split(';')[0].trim();
    try {
      if (route === 'speech') {
        if (env.AVATAR_ENABLE_SPEECH !== '1') return json(404,{error:'语音暂未开放。'});
        if (!env.BAIDU_API_KEY || !env.BAIDU_SECRET_KEY) return json(503,{error:'语音转文字尚未配置，仍可用文字聊天。'});
        if (type !== 'application/octet-stream') return json(415,{error:'录音格式不支持。'});
        const raw = await readLimit(request, 16000*2*60);
        if (!raw.length || raw.length%2) return json(400,{error:'没有有效的录音。'});
        const token = await baiduToken();
        const payload = {format:'pcm',rate:16000,channel:1,dev_pid:1537,cuid:'bowen-web-avatar',token,speech:raw.toString('base64'),len:raw.length};
        const response = await fetcher('https://vop.baidu.com/server_api',post(JSON.stringify(payload),{'Content-Type':'application/json'},16000));
        if (!response.ok) return json(502,{error:'语音识别暂不可用。'});
        const data = await response.json();
        if (data.err_no === 3302 || data.err_no === 3304) tokenCache = undefined;
        const text = data.result?.[0];
        return typeof text==='string' && text.trim() ? json(200,{text}) : json(422,{error:'没识别到语音，请重试。'});
      }
      if (route !== 'chat') return json(404,{error:'接口不存在。'});
      if (!env.DEEPSEEK_API_KEY) return json(503,{error:'DeepSeek 尚未配置。'});
      if (type !== 'application/json') return json(415,{error:'请求格式不支持。'});
      const raw = await readLimit(request, 36*1024);
      const list = JSON.parse(raw.toString('utf8'))?.messages;
      if (!Array.isArray(list) || !list.length || list.length > 9 || list.at(-1)?.role !== 'user' ||
          list.some(m=>!['user','assistant'].includes(m?.role)||typeof m?.content!=='string'||!m.content.trim()||(m.role==='user'&&m.content.length>1500))) {
        return json(400,{error:'对话内容无效。'});
      }
      let remaining=7500;
      const history=[];
      for (const {role,content} of list.slice().reverse()) {
        if (content.length>remaining) break;
        remaining-=content.length;
        history.unshift({role,content});
      }
      if (history[0]?.role==='assistant') history.shift();
      presetPromise ??= loadPreset().catch(()=>{presetPromise=undefined;return '';});
      const preset = (await presetPromise).trim();
      if (!preset) return json(503,{error:'网站的角色设定文件尚未加载。'});
      const body = {model:'deepseek-flash',messages:[{role:'system',content:preset},...history],thinking:{type:'disabled'},max_tokens:700,stream:false};
      if (!reserve(request)) return json(429,{error:'请求太频繁，请稍后再试。'});
      try {
        const response=await fetcher('https://api.deepseek.com/chat/completions',post(JSON.stringify(body),{'Content-Type':'application/json',Authorization:'Bearer '+env.DEEPSEEK_API_KEY}));
        if (response.status===402) return json(402,{error:'DeepSeek API 余额不足，请到开放平台充值。'});
        if (response.status===429) return json(429,{error:'请求太频繁，请稍后再试。'});
        if (!response.ok) return json(502,{error:'DeepSeek 暂不可用，请检查后端配置。'});
        const reply = (await response.json())?.choices?.[0]?.message?.content;
        return typeof reply==='string' && reply.trim() ? json(200,{reply}) : json(502,{error:'模型这次没返回文字。'});
      } finally { active--; }
    } catch (e) {
      if (e instanceof RangeError) return json(413,{error:'这次发送的内容太长。'});
      if (e instanceof SyntaxError) return json(400,{error:'请求格式不正确。'});
      return json(502,{error:route==='speech'?'语音识别连接失败。':'DeepSeek 连接超时或暂不可用。'});
    }
  };
}

export default {fetch:makeHandler()};
