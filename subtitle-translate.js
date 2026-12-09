/**
 * Chinese → English subtitle translation. Native browser translator first;
 * bundled browser worker fallback. Neither path uploads subtitle text.
 */
export const translationNetworkNotice =
  "英文翻译在浏览器内处理，不会上传字幕。首次若使用备用模型，需另外下载约 113 MB 的模型文件；如果下载失败，可以继续手动填写英文。";

function aborted(signal) {
  if (signal?.aborted) throw signal.reason ??
    new DOMException("已取消翻译。", "AbortError");
}
function notify(callback, data) {
  if (callback) callback(data);
}
function deadline(signal, timeout) {
  const local = new AbortController();
  const cancel = () => local.abort(signal?.reason);
  signal?.addEventListener("abort", cancel, { once: true });
  if (signal?.aborted) cancel();
  const timer = setTimeout(() => local.abort(new Error("翻译模型加载超时。")), timeout);
  return {
    signal: local.signal,
    done() {
      clearTimeout(timer);
      signal?.removeEventListener("abort", cancel);
    },
  };
}

async function nativeTranslations(rows, signal, onProgress) {
  const api = globalThis.Translator;
  if (!api?.availability || !api?.create) return null;
  let translator;
  const wait = deadline(signal, 30_000);
  try {
    let sourceLanguage = "zh";
    let options = { sourceLanguage, targetLanguage: "en" };
    let availability = await api.availability(options);
    if (availability === "unavailable") {
      sourceLanguage = "zh-Hans";
      options = { sourceLanguage, targetLanguage: "en" };
      availability = await api.availability(options);
    }
    aborted(wait.signal);
    if (!["available", "downloadable", "downloading"].includes(availability)) return null;
    // Some browsers only allow a model download in direct response to a click.
    if (availability !== "available" && globalThis.navigator?.userActivation &&
        !globalThis.navigator.userActivation.isActive) return null;
    translator = await api.create({
      ...options,
      signal: wait.signal,
      monitor(target) {
        target.addEventListener("downloadprogress", event => {
          notify(onProgress, {
            backend: "browser", stage: "download", completed: 0,
            total: rows.length, percent: Math.round(event.loaded * 100),
          });
        });
      },
    });
    wait.done();
    const result = await translateRows(rows, s => translator.translate(s, { signal }), signal, onProgress, "browser");
    return result;
  } catch (error) {
    aborted(signal);
    return null; // Gracefully fall back on denied capability, offline model, or unsupported pair.
  } finally {
    wait.done();
    translator?.destroy?.();
  }
}

function splitText(text) {
  // Subtitle cues are short, but pasted paragraphs can exceed the tokenizer's input window.
  const source = Array.from(text);
  const chunks = [];
  while (source.length) {
    let end = Math.min(source.length, 160);
    for (let j = end - 1; j > 80 && source.length > end; j--) {
      if (/[。！？；，.!?;\n]/u.test(source[j])) { end = j + 1; break; }
    }
    chunks.push(source.splice(0, end).join("").trim());
  }
  return chunks.filter(Boolean);
}

async function translateRows(rows, translate, signal, onProgress, backend) {
  const out = [];
  for (const [index, original] of rows) {
    const fragments = [];
    for (const fragment of splitText(original)) {
      aborted(signal);
      const text = await translate(fragment);
      aborted(signal);
      if (typeof text !== "string" || !text.trim()) throw new Error("翻译未返回文字。");
      fragments.push(text.trim());
    }
    out.push([index, fragments.join(" ")]);
    notify(onProgress, { backend, stage: "translate", completed: out.length, total: rows.length });
  }
  return out;
}

function localTranslations(rows, signal, onProgress) {
  return new Promise((resolve, reject) => {
    aborted(signal);
    let worker;
    try {
      worker = new Worker(new URL("./subtitle-translate-worker.js", import.meta.url), { type: "module" });
    } catch (error) {
      reject(new Error("这个浏览器无法启动本地翻译。你可以手动填写英文。", { cause: error }));
      return;
    }
    let idle, settled = false;
    const finish = (error, value) => {
      if (settled) return;
      settled = true;
      worker.terminate();
      clearTimeout(idle);
      signal?.removeEventListener("abort", cancel);
      if (error) reject(error); else resolve(value);
    };
    const resetIdle = () => {
      clearTimeout(idle);
      idle = setTimeout(() => finish(new Error("本地翻译长时间没有响应。请重试，或手动填写英文。")), 120_000);
    };
    const cancel = () => finish(signal?.reason ?? new DOMException("已取消翻译。", "AbortError"));
    signal?.addEventListener("abort", cancel, { once: true });
    if (signal?.aborted) return cancel();
    worker.onmessage = ({ data }) => {
      resetIdle();
      if (data.type === "progress") notify(onProgress, {
        backend: "local-model", ...data.progress,
      });
      else if (data.type === "result") finish(null, data.translations);
      else if (data.type === "error") finish(new Error(data.message));
    };
    worker.onerror = event => {
      event.preventDefault?.();
      finish(new Error("本地翻译组件未能加载。请重试，或手动填写英文。"));
    };
    notify(onProgress, { backend: "local-model", stage: "download", completed: 0, total: rows.length });
    resetIdle();
    worker.postMessage({ type: "translate", rows: rows.map(([index, cue]) => [index, splitText(cue)]) });
  });
}

export async function translateCues(cues, { signal, onProgress } = {}) {
  aborted(signal);
  const rows = [];
  const output = cues.map((cue, index) => {
    const text = typeof cue.text === "string" ? cue.text.trim() : "";
    if (text && !(typeof cue.en === "string" && cue.en.trim())) rows.push([index, text]);
    return { ...cue };
  });
  if (!rows.length) return output;
  const translations = await nativeTranslations(rows, signal, onProgress) ??
    await localTranslations(rows, signal, onProgress);
  aborted(signal);
  for (const [index, en] of translations) output[index].en = en;
  return output;
}
