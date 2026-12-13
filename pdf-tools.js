'use strict';
(() => {
  const $ = id => document.getElementById(id);
  const buttons = [...document.querySelectorAll('[data-mode]')];
  const picker = $('picker');
  const maxFiles = 30, maxBytes = 60_000_000, maxPages = 400;
  const modes = {
    merge: {title:'把多份 PDF 合成一份', hint:'按列表顺序合并。手机点上下箭头，电脑也可以拖动排序。', pick:'选择 PDF 文件', help:'选两份或更多，也可拖到这里。最多 30 个文件，共 60 MB。', run:'合并 PDF', name:'合并文件.pdf', min:2},
    extract: {title:'只保留你需要的页面', hint:'选一份 PDF，输入页码或页码范围，生成一份新文件。', pick:'选择一份 PDF', help:'一次处理一份。文件最大 60 MB。', run:'提取页面', name:'提取页面.pdf', min:1},
    images: {title:'把手机照片整理成 PDF', hint:'每张图片一页，支持调整顺序。A4 模式会按照片自动选横版或竖版。', pick:'选择照片或图片', help:'支持 JPG、PNG、WebP；HEIC 取决于浏览器。最多 30 张，共 60 MB。', run:'生成 PDF', name:'图片转PDF.pdf', min:1}
  };
  const params = new URLSearchParams(location.search);


  const requested = params.get('assist');
  const assist = Object.hasOwn(modes,requested) ? requested : null;
  const pagePreset = params.get('pages') || '';
  const usablePreset = pagePreset.length <= 256 && /^[0-9,，、；;－–—至到\-\s]+$/u.test(pagePreset) ? pagePreset.trim() : '';
  const assistedHint = {
    merge:'AI 代办 · 选好至少两份 PDF 后，按所选顺序自动生成。也可调整文件顺序，再点「合并 PDF」。',
    extract:'AI 代办 · 选一份 PDF，填好要保留的页码后按回车或离开输入框，会自动生成新文件。',
    images:'AI 代办 · 选好照片后自动生成 PDF。还可以调整顺序、纸张或清晰度，再重新生成。'
  };
  const lists = {merge:[], extract:[], images:[]};
  let mode = 'merge', busy = false, readyUrl = '', readyFile = null, dragFrom = null;
  let counter = 0;
  const imageExt = /\.(jpe?g|png|webp|heic|heif)$/i;
  const imageMime = /^image\/(jpeg|png|webp|heic|heif)$/i;
  const canDrag = !matchMedia('(pointer:coarse)').matches;

  const size = n => n < 1e6 ? Math.max(1,Math.round(n/1000)) + ' KB' : (n/1e6).toFixed(1) + ' MB';
  function message(text, error=false) {
    $('status').textContent = text;
    $('status').dataset.error = String(error);
  }
  let previewDoc=null, previewRender=null, previewVersion=0, previewPage=1;
  let previewFrame=0;
  function clearPdfPreview(){
    ++previewVersion; ++previewFrame;
    if(previewRender){previewRender.cancel();previewRender=null;}
    if(previewDoc){void previewDoc.destroy().catch(()=>{});previewDoc=null;}
    const canvas=$('local-preview-canvas');
    canvas.hidden=true;canvas.width=1;canvas.height=1;
    $('local-preview-nav').hidden=true;
    $('local-preview-status').textContent='';
  }
  async function drawPdfPage(requested) {
    if(!previewDoc)return;
    const current=previewDoc,frame=++previewFrame;
    previewPage=Math.max(1,Math.min(requested,current.numPages));
    if(previewRender){previewRender.cancel();try{await previewRender.promise;}catch(_){}}
    if(frame!==previewFrame||current!==previewDoc)return;
    try{
      const page=await current.getPage(previewPage);
      if(frame!==previewFrame||current!==previewDoc)return;
      const natural=page.getViewport({scale:1});
      const ratio=Math.min(1.6,1080/natural.width,1440/natural.height);
      const viewport=page.getViewport({scale:ratio});
      const canvas=$('local-preview-canvas');
      canvas.width=Math.max(1,Math.floor(viewport.width));canvas.height=Math.max(1,Math.floor(viewport.height));
      previewRender=page.render({canvasContext:canvas.getContext('2d',{alpha:false}),viewport});
      await previewRender.promise;
      if(frame!==previewFrame||current!==previewDoc)return;
      canvas.hidden=false;$('local-preview-status').textContent='第 '+previewPage+' / '+current.numPages+' 页';
      $('local-preview-prev').disabled=previewPage===1;$('local-preview-next').disabled=previewPage===current.numPages;
      $('local-preview-nav').hidden=current.numPages<2;
    }catch(err){if(frame===previewFrame&&err?.name!=='RenderingCancelledException')$('local-preview-status').textContent='这一页暂时无法预览；生成的 PDF 文件没有改动。';}
  }
  async function displayPdfPreview(blob){
    const mark=previewVersion;
    $('local-preview-status').textContent='正在本机绘制 PDF 预览…';
    try{
      const lib=await import('/vendor/local-pdf-preview/pdf.min.mjs');
      lib.GlobalWorkerOptions.workerSrc='/vendor/local-pdf-preview/pdf.worker.min.mjs';
      const source=lib.getDocument({data:new Uint8Array(await blob.arrayBuffer()),isEvalSupported:false,
        useSystemFonts:true,enableXfa:false,disableAutoFetch:true,disableStream:true,disableRange:true});
      const result=await source.promise;
      if(mark!==previewVersion){void result.destroy();return;}
      previewDoc=result;await drawPdfPage(1);
    }catch(_){if(mark===previewVersion)$('local-preview-status').textContent='当前设备无法绘制预览，PDF 已生成；可以手动保存查看。';}
  }
  $('local-preview-prev').onclick=()=>void drawPdfPage(previewPage-1);
  $('local-preview-next').onclick=()=>void drawPdfPage(previewPage+1);
  function clearResult() {
    clearPdfPreview();
    if (readyUrl) URL.revokeObjectURL(readyUrl);
    readyUrl = ''; readyFile = null;
    $('result').hidden = true;
    $('download').removeAttribute('href');
    $('share').hidden = true;
  }
  function syncControls() {
    const spec = modes[mode];
    buttons.forEach(button => {
      button.disabled = busy;
      button.setAttribute('aria-pressed', String(button.dataset.mode === mode));
    });
    for (const id of ['pick','picker','clear','range','paper','quality']) $(id).disabled = busy;
    $('run').disabled = busy || !window.PDFLib || lists[mode].length < spec.min;
    $('run').textContent = busy ? '处理中…' : spec.run;
    $('drop').setAttribute('aria-busy',String(busy));
  }
  function invalidate() { clearResult(); message(''); }
  function move(from,to) {
    if (busy || from === to || from < 0 || to < 0 || to >= lists[mode].length) return;
    const rows = lists[mode], [entry] = rows.splice(from,1);
    rows.splice(to,0,entry);
    invalidate();
    render(entry.id);
    message('已把“' + entry.file.name + '”移到第 ' + (to+1) + ' 位。');
  }
  function render(focusId, focusRole='up') {
    const rows = lists[mode], ol = $('files');
    ol.replaceChildren();
    $('queued').hidden = rows.length === 0;
    $('queueTitle').textContent = rows.length + ' 个文件' + (mode === 'extract' ? '' : ' · 输出顺序');
    rows.forEach(({id,file}, i) => {
      const li = document.createElement('li'); li.className = 'file'; li.dataset.id = String(id);
      const number = document.createElement('span'); number.className = 'order'; number.textContent = i+1;
      const info = document.createElement('div');
      const name = document.createElement('div'); name.className = 'filename'; name.textContent = file.name;
      const amount = document.createElement('div'); amount.className = 'size'; amount.textContent = size(file.size);
      info.append(name,amount);
      const actions = document.createElement('div'); actions.className = 'actions';
      function action(role,label,symbol,disabled,fn) {
        const button = document.createElement('button');
        button.type = 'button'; button.className = 'icon-btn'; button.textContent = symbol;
        button.dataset.action = role;
        button.setAttribute('aria-label',label + ' ' + file.name);
        button.title = label;
        button.disabled = busy || disabled;
        button.addEventListener('click',fn);
        actions.append(button);
      }
      if (mode !== 'extract') {
        action('up','上移','↑',i === 0,() => move(i,i-1));
        action('down','下移','↓',i === rows.length-1,() => move(i,i+1));
      }
      action('remove','移除','×',false,() => {
        if (busy) return;
        rows.splice(i,1); invalidate();
        const next = rows[Math.min(i,rows.length-1)];
        render(next?.id,'remove');
        if (!next) $('pick').focus({preventScroll:true});
      });
      if (canDrag && mode !== 'extract' && rows.length > 1 && !busy) {
        li.draggable = true;
        li.addEventListener('dragstart',e => {
          dragFrom = i;
          e.dataTransfer.effectAllowed = 'move';
          e.dataTransfer.setData('text/plain',String(i+1));
        });
        li.addEventListener('dragover',e => {
          if (dragFrom === null) return;
          e.preventDefault(); e.dataTransfer.dropEffect = 'move'; li.classList.add('drag-over');
        });
        li.addEventListener('dragleave',() => li.classList.remove('drag-over'));
        li.addEventListener('dragend',() => { dragFrom = null; li.classList.remove('drag-over'); });
        li.addEventListener('drop',e => {
          if (dragFrom === null) return;
          e.preventDefault();
          const from = dragFrom; dragFrom = null;
          li.classList.remove('drag-over'); move(from,i);
        });
      }
      li.append(number,info,actions); ol.append(li);
      if (focusId === id) {
        const preferred = actions.querySelector('[data-action="' + focusRole + '"]:not(:disabled)');
        (preferred || actions.querySelector('button:not(:disabled)'))?.focus({preventScroll:true});
      }
    });
    syncControls();
  }
  function choose(next) {
    if (busy || mode === next || !Object.hasOwn(modes,next)) return;
    mode = next; dragFrom = null; invalidate();
    const spec = modes[mode];
    $('toolTitle').textContent = spec.title;
    $('toolHint').textContent = mode === assist ? assistedHint[mode] : spec.hint;
    $('pick').textContent = spec.pick;
    $('pickHelp').textContent = spec.help;
    picker.accept = mode === 'images' ? '.jpg,.jpeg,.png,.webp,.heic,.heif,image/jpeg,image/png,image/webp,image/heic,image/heif' : '.pdf,application/pdf';
    picker.multiple = mode !== 'extract';
    picker.value = '';
    $('extractOptions').hidden = mode !== 'extract';
    $('imageOptions').hidden = mode !== 'images';
    render();
    if (!window.PDFLib) message('PDF 组件没有载入，请刷新页面重试。',true);
  }
  function addFiles(inputFiles) {
    if (busy || !inputFiles.length) return false;
    const rejected = [];
    const rows = lists[mode];
    let total = mode === 'extract' ? 0 : rows.reduce((sum,e) => sum + e.file.size,0);
    let accepted = 0;
    for (const file of inputFiles) {
      const correct = mode === 'images' ? (imageExt.test(file.name) || imageMime.test(file.type)) :
                     (/\.pdf$/i.test(file.name) || file.type === 'application/pdf');
      if (!correct || file.size === 0) { rejected.push(file.name + '：格式不支持或文件为空'); continue; }
      if (mode === 'extract' && accepted > 0) { rejected.push(file.name + '：一次只能选一份'); continue; }
      if ((mode !== 'extract' && rows.length >= maxFiles) || total + file.size > maxBytes) {
        rejected.push(file.name + '：超过文件数或 60 MB 上限'); continue;
      }
      if (mode === 'extract') rows.length = 0;
      total += file.size; accepted++;
      rows.push({id:++counter,file});
    }
    if (accepted) invalidate();
    render();
    if (rejected.length) message(rejected.slice(0,2).join('；') + (rejected.length > 2 ? ' 等 ' + rejected.length + ' 个文件未添加。' : '。'),true);
    // Never silently omit rejected inputs from an automatic result.
    return accepted > 0 && rejected.length === 0;
  }
  function pageIndices(pattern,count) {
    const parts = pattern.trim().replace(/[，、；;]/g,',').replace(/[－–—至到]/g,'-').split(',');
    if (parts.length > maxPages) throw Error('最多一次输出 ' + maxPages + ' 页。');
    if (!pattern.trim()) throw Error('请输入页码，例如 1, 3-5。此文件共 ' + count + ' 页。');
    const out = [], seen = new Set();
    for (const part of parts) {
      const match = part.trim().match(/^(\d+)\s*(?:-\s*(\d+))?$/);
      if (!match) throw Error('页码格式不对。请用 1, 3-5 这种写法。');
      const first = Number(match[1]), last = Number(match[2] || match[1]);
      if (!Number.isSafeInteger(first) || !Number.isSafeInteger(last) || first < 1 || last > count || last < first) {
        throw Error('页码或范围不正确。此文件共 ' + count + ' 页，可选 1 到 ' + count + '。');
      }
      for (let page = first; page <= last; page++) {
        if (seen.has(page)) continue;
        if (out.length >= maxPages) throw Error('最多一次输出 ' + maxPages + ' 页。');
        seen.add(page); out.push(page-1);
      }
    }
    return out;
  }
  async function readPdf(file) {
    try {
      return await window.PDFLib.PDFDocument.load(await file.arrayBuffer(), {updateMetadata:false});
    } catch (err) {
      const hint = /encrypt|password/i.test(String(err)) ? '为加密 PDF，请先在本地解锁。' : '无法读取，请确认能正常打开且没有损坏。';
      throw Error('“' + file.name + '”' + hint);
    }
  }
  async function renderImage(file,limit,compression) {
    const url = URL.createObjectURL(file);
    const img = new Image();
    let canvas;
    try {
      await new Promise((resolve,reject) => {
        img.onload = resolve; img.onerror = reject; img.src = url;
      });
      const w = img.naturalWidth,h = img.naturalHeight;
      if (!w || !h) throw Error('invalid dimensions');
      const scale = Math.min(1,limit / Math.max(w,h));
      canvas = document.createElement('canvas');
      canvas.width = Math.max(1,Math.round(w*scale)); canvas.height = Math.max(1,Math.round(h*scale));
      const context = canvas.getContext('2d',{alpha:false});
      if (!context) throw Error('canvas unavailable');
      context.fillStyle = '#fff'; context.fillRect(0,0,canvas.width,canvas.height);
      context.drawImage(img,0,0,canvas.width,canvas.height);
      const jpeg = await new Promise((resolve,reject) => {
        canvas.toBlob(blob => blob ? resolve(blob) : reject(Error('encode')), 'image/jpeg',compression);
      });
      return await jpeg.arrayBuffer();
    } catch (_) {
      throw Error('无法读取“' + file.name + '”。如果是 HEIC，请转成 JPG 或 PNG 后再试。');
    } finally {
      URL.revokeObjectURL(url); img.removeAttribute('src');
      if (canvas) { canvas.width = 1; canvas.height = 1; }
    }
  }
  async function addImage(out,file) {
    const quality = {normal:[2200,.84],high:[3200,.93],small:[1450,.72]}[$('quality').value];
    const image = await out.embedJpg(await renderImage(file,...quality));
    let width, height, pad = 0;
    if ($('paper').value === 'a4') {
      [width,height] = image.width > image.height ? [841.89,595.28] : [595.28,841.89]; pad = 24;
    } else {
      const unit = 760 / Math.max(image.width,image.height);
      width = Math.max(1,image.width * unit); height = Math.max(1,image.height * unit);
    }
    const page = out.addPage([width,height]);
    const fit = image.scaleToFit(width - 2*pad,height - 2*pad);
    page.drawImage(image,{x:(width-fit.width)/2,y:(height-fit.height)/2,...fit});
  }
  async function run() {
    if (busy || !window.PDFLib || lists[mode].length < modes[mode].min) return;
    clearResult(); busy = true; render(); message('正在本地处理…');
    try {
      const out = await window.PDFLib.PDFDocument.create();
      const rows = lists[mode];
      const take = $('range').value;
      for (let i = 0; i < rows.length; i++) {
        const {file} = rows[i];
        message('正在处理第 ' + (i+1) + ' / ' + rows.length + ' 个文件…');
        await new Promise(resolve => setTimeout(resolve,0));
        if (mode === 'images') { await addImage(out,file); continue; }
        const source = await readPdf(file);
        const count = source.getPageCount();
        if (!count) throw Error('“' + file.name + '”没有可用的页面。');
        if (mode === 'merge' && out.getPageCount() + count > maxPages) throw Error('一次最多合并 ' + maxPages + ' 页，请分批处理。');
        const indices = mode === 'extract' ? pageIndices(take,count) : source.getPageIndices();
        const copied = await out.copyPages(source,indices);
        copied.forEach(page => out.addPage(page));
      }
      const pdf = await out.save();
      const blob = new Blob([pdf],{type:'application/pdf'});
      const name = modes[mode].name;
      readyUrl = URL.createObjectURL(blob);
      const download = $('download');
      download.href = readyUrl; download.download = name;
      $('resultName').textContent = name;
      $('resultInfo').textContent = ' · ' + out.getPageCount() + ' 页 · ' + size(blob.size);
      if (typeof navigator.share === 'function' && typeof navigator.canShare === 'function') {
        try {
          readyFile = new File([blob],name,{type:'application/pdf'});
          $('share').hidden = !navigator.canShare({files:[readyFile]});
        } catch (_) { readyFile = null; }
      }
      $('result').hidden = false;
      message('已生成，可先预览，再手动保存。');
      void displayPdfPreview(blob);
    } catch (err) {
      clearResult();
      message(err instanceof Error && /[\u4e00-\u9fff]/.test(err.message) ? err.message : '生成失败。请检查文件，或减少文件数后重试。',true);
    } finally {
      busy = false;
      render();
    }
  }
  function maybeAssist() {
    if (mode !== assist || busy || !window.PDFLib || lists[mode].length < modes[mode].min) return;
    if (mode === 'extract' && !$('range').value.trim()) {
      message('PDF 已选好。填好要保留的页码后，按回车或离开输入框自动生成。');
      return;
    }
    void run();
  }
  function addAndAssist(inputFiles) {
    if (addFiles(inputFiles)) maybeAssist();
  }
  $('share').addEventListener('click',async () => {
    if (!readyFile) return;
    try { await navigator.share({files:[readyFile]}); }
    catch (err) { if (err?.name !== 'AbortError') message('没能打开分享菜单，还可以点「下载 PDF」。',true); }
  });
  buttons.forEach(button => button.addEventListener('click',() => choose(button.dataset.mode)));
  $('pick').addEventListener('click',() => picker.click());
  picker.addEventListener('change',() => { addAndAssist(picker.files); picker.value = ''; });
  $('clear').addEventListener('click',() => { if (!busy) { lists[mode].length = 0; invalidate(); render(); $('pick').focus(); } });
  $('range').addEventListener('input',invalidate);
  $('range').addEventListener('change',maybeAssist);
  $('range').addEventListener('keydown',event => {
    if (event.key !== 'Enter' || event.isComposing || mode !== assist) return;
    event.preventDefault();
    maybeAssist();
  });
  for (const id of ['paper','quality']) $(id).addEventListener('change',invalidate);
  $('run').addEventListener('click',run);
  const drop = $('drop');
  document.addEventListener('dragover',e => { if ([...(e.dataTransfer?.types || [])].includes('Files')) e.preventDefault(); });
  document.addEventListener('drop',e => { if (e.dataTransfer?.files.length) e.preventDefault(); });
  drop.addEventListener('dragover',e => {
    if (busy || ![...(e.dataTransfer?.types || [])].includes('Files')) return;
    e.preventDefault(); drop.classList.add('over');
  });
  drop.addEventListener('dragleave',e => { if (!drop.contains(e.relatedTarget)) drop.classList.remove('over'); });
  drop.addEventListener('drop',e => {
    if (!e.dataTransfer?.files.length) return;
    e.preventDefault(); drop.classList.remove('over'); addAndAssist(e.dataTransfer.files);
  });
  if (assist) {
    choose(assist);
    $('toolHint').textContent = assistedHint[assist];
    if (assist === 'extract' && usablePreset) $('range').value = usablePreset;
  }
  render();
  if (!window.PDFLib) message('PDF 组件没有载入，请刷新页面重试。',true);

})();
