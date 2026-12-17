import {readdir,readFile,writeFile} from 'node:fs/promises';
import {join} from 'node:path';
const skip = new Set(['api','deploy','downloads','node_modules','source-archive','supabase','tests','vendor','android-release','windows-release']);
// 独立贺卡只借用域名，不是潼Chat功能。
const standaloneCards = new Set(['birthday','Christmas-Card']);
const assets = '<link rel="stylesheet" href="/site-announcement.css?v=2">\n<script type="module" src="/site-announcement.mjs?v=2"></script>\n';
export function injectNotice(html) {
  if (/<script\b[^>]*\bsrc=["']\/site-announcement\.mjs(?:\?[^"']*)?["']/i.test(html)) return html;
  const head=/<\/head\s*>/i, end=/(?:<\/body\s*>\s*)?<\/html\s*>\s*$/i;
  return head.test(html) ? html.replace(head,m=>assets+m) : end.test(html) ? html.replace(end,m=>assets+m) : html+'\n'+assets;
}
async function walk(dir, root = true) {
  for (const ent of await readdir(dir,{withFileTypes:true})) {
    if (ent.name.startsWith('.')) continue;
    const path=join(dir,ent.name);
    if (ent.isDirectory()&&!skip.has(ent.name)&&!(root&&standaloneCards.has(ent.name))) await walk(path,false);
    else if (ent.isFile()&&ent.name.endsWith('.html')) {
      const html=await readFile(path,'utf8'), output=injectNotice(html);
      if (output!==html) await writeFile(path,output);
    }
  }
}
import {pathToFileURL} from 'node:url';
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await walk(process.cwd());
