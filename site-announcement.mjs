const KEY = 'tongchat.announcement.day';
const formatter = new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Shanghai', year: 'numeric', month: '2-digit', day: '2-digit' });
export const beijingDay = (now = new Date()) => {
  const p = Object.fromEntries(formatter.formatToParts(now).map(({type,value}) => [type,value]));
  return `${p.year}-${p.month}-${p.day}`;
};
export const announcementLines = Object.freeze([
  '本站不收费，部分功能需要登录。',
  '预计 2027 年起，网站启用会员制，届时仅会员可使用网站功能。',
  '2027 年 6 月 30 日（含当天）前注册的账号可获得永久会员。',
]);
const emphasis = new Set(['会员制', '仅会员']);
export function noticeTextParts(line) {
  return line.split(/(会员制|仅会员)/u).filter(Boolean).map(text => ({text, emphasis:emphasis.has(text)}));
}
let seen;
function previous(today) {
  try { if (window.localStorage.getItem(KEY) === today) return true; } catch {}
  try { return document.cookie.split(';').some(c => c.trim() === KEY + '=' + today); } catch { return false; }
}
function record(today) {
  seen = today;
  try { window.localStorage.setItem(KEY, today); return; } catch {}
  try {
    document.cookie = KEY + '=' + today + '; Max-Age=172800; Path=/; SameSite=Lax' + (location.protocol === 'https:' ? '; Secure' : '');
  } catch {}
}
function el(tag, label) {
  const node = document.createElement(tag);
  if (label) node.textContent = label;
  return node;
}
function open() {
  const today = beijingDay();
  if (seen === today || previous(today) || document.prerendering || document.getElementById('tongchat-notice') || !document.body) return;
  const dialog = el('dialog');
  if (typeof dialog.showModal !== 'function') return;
  dialog.id = 'tongchat-notice';
  dialog.setAttribute('aria-labelledby', 'tongchat-notice-title');
  dialog.setAttribute('aria-describedby', 'tongchat-notice-copy');
  const star = el('span', '✦');
  star.className = 'tongchat-notice-badge';
  star.setAttribute('aria-hidden', 'true');
  const heading = el('h2', '网站与会员公告');
  heading.id = 'tongchat-notice-title';
  const copy = el('div');
  copy.id = 'tongchat-notice-copy';
  copy.append(...announcementLines.map(line => {
    const paragraph = el('p');
    for (const part of noticeTextParts(line)) {
      if (part.emphasis) {
        const highlight = el('strong', part.text);
        highlight.className = 'tongchat-notice-emphasis';
        paragraph.append(highlight);
      } else paragraph.append(document.createTextNode(part.text));
    }
    return paragraph;
  }));
  const dismiss = el('button', '我知道了');
  dismiss.type = 'button';
  const focused = document.activeElement;
  dismiss.addEventListener('click', () => dialog.close());
  dialog.addEventListener('close', () => { dialog.remove(); focused?.focus({ preventScroll: true }); }, { once: true });
  dialog.append(star, heading, copy, dismiss);
  document.body.append(dialog);
  try { dialog.showModal(); record(today); dismiss.focus({ preventScroll: true }); }
  catch { dialog.remove(); }
}
function onVisit() {
  const locks = navigator.locks;
  if (typeof locks?.request === 'function') locks.request(KEY, open).catch(open);
  else open();
}
if (typeof window !== 'undefined' && window.top === window) {
  window.addEventListener('pageshow', e => { if (e.persisted) onVisit(); });
  document.addEventListener('prerenderingchange', onVisit, { once: true });
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', onVisit, { once: true });
  else onVisit();
}
