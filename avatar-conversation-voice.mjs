const random = (lo, hi) => lo + Math.floor(Math.random() * (hi - lo + 1));
const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
const sensitive = /自杀|轻生|自残|急救|救命|报警|去世|紧急|危险|密码|验证码|银行卡|投诉|退款/;
const quote = /[“”"「」『』]/;
const negation = /(?:不想听|不用发|不要发|别发|不用(?:用)?语音|不要(?:用)?语音|别(?:用)?语音|不需要(?:发)?语音|不是让)/;

export function splitReply(reply) {
    const text = reply.trim();
    if (/\x60\x60\x60|https?:\/\/|^\s*(?:[-*+]\s|\d+[.、)）]\s)/m.test(text)) return [text];
    const parts = text.match(/[^。！？!?]+[。！？!?]*[”’」』）)]*|[。！？!?]+[”’」』）)]*/g);
    if (!parts || parts.length < 2) return [text];
    return [...parts.slice(0, 2), parts.slice(2).join('')].map(s => s.trim()).filter(Boolean);
}

export function wantsVoice(text) {
    if (quote.test(text) || negation.test(text)) return false;
    return /(?:想|要|让我)(?:听|听听)(?:一下)?你(?:的)?声[音线]|(?:想|要|让我)听(?:听)?(?:你(?:的)?)?语音|用语音(?:来)?(?:回|说|讲)|语音(?:回[复復]|回答)|发(?:给我)?(?:我)?(?:一条|一段|个|条)?语音|语音(?:发|说)(?:一条|一句|一段|给我)/.test(text);
}

export function recordTurn(storage, account, message) {
    if (!account) return null;
    const key = 'bowen-avatar-voice-turn:' + account;
    let count = 0;
    try {
        count = Number(storage.getItem(key));
        if (!Number.isSafeInteger(count) || count < 0 || count >= 30) count = 0;
        storage.setItem(key, String((count + 1) % 30));
    } catch { /* With storage blocked, explicit requests still work. */ }
    if (sensitive.test(message)) return null;
    return wantsVoice(message) ? 'requested' : count === 29 ? 'egg' : null;
}

async function accountName(signal) {
    const response = await fetch('/api/cloud-session', {
        method: 'PUT', credentials:'same-origin', cache:'no-store', signal,
        headers: {'Content-Type':'application/json'},
        body: JSON.stringify({action:'bowen_account',args:{}})
    });
    if (!response.ok) return null;
    const row = await response.json();
    return typeof row?.username === 'string' && row.username ? row.username : null;
}

export async function voicePlan(message) {
    try {
        const account = await accountName(AbortSignal.timeout(4000));
        let storage;
        try { storage = localStorage; } catch { /* storage is disabled */ }
        const kind = recordTurn(storage, account, message);
        return kind ? {account, kind, pick: random(0, 1023)} : null;
    } catch {
        return null;
    }
}

async function getClip(plan, signal) {
    try {
        const response = await fetch('/api/avatar-voice?'+new URLSearchParams({kind:plan.kind,pick:plan.pick}), {
            credentials:'same-origin', cache:'no-store', signal
        });
        if (!response.ok) return null;
        const body = await response.json();
        if (body?.mime !== 'audio/mpeg' || !Number.isFinite(body.duration_ms) || body.duration_ms <= 0 ||
            typeof body.transcript !== 'string' || !body.transcript.trim() ||
            typeof body.audio_b64 !== 'string' || !body.audio_b64 || body.audio_b64.length > 1_500_000) return null;
        return body;
    } catch { return null; }
}

export async function releaseVoice(plan, stillCurrent, addVoice) {
    if (!plan || !stillCurrent()) return;
    const signal = AbortSignal.timeout(12000);
    const [clip] = await Promise.all([getClip(plan, signal), sleep(random(10000, 20000))]);
    if (!clip || !stillCurrent()) return;
    try {
        if (await accountName(AbortSignal.timeout(4000)) !== plan.account || !stillCurrent()) return;
        addVoice(clip);
    } catch { /* Voice never interrupts text. */ }
}

export async function addBubbles(parts, insert, stillCurrent, pause = sleep, waitBeforeFirst=false) {
    let anchor = null;
    for (const part of parts) {
        if (anchor || waitBeforeFirst) await pause(random(2000, 5000));
        if (!stillCurrent()) return;
        anchor = insert(part, anchor);
    }
}
