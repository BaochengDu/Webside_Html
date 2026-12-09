// Download code and model weights only. Subtitle text stays in this worker.
// Runtime: Hugging Face Transformers.js, Apache-2.0.
// Model: Helsinki-NLP OPUS-MT Chinese→English, CC BY 4.0.
// Quantized ONNX conversion by Xenova; see https://huggingface.co/Xenova/opus-mt-zh-en .
const RUNTIME = "https://cdn.jsdelivr.net/npm/@huggingface/transformers@3.8.1/dist/transformers.min.js";
const MODEL = "Xenova/opus-mt-zh-en";
const REVISION = "39d480d52a9ea3065a1f117adfe4dbc55de10e6f";

self.onmessage = async ({ data }) => {
  if (data.type !== "translate") return;
  const { rows } = data;
  let translator;
  let processed = 0;
  try {
    const { env, pipeline } = await import(RUNTIME);
    env.allowLocalModels = false;
    env.useBrowserCache = typeof caches !== "undefined";
    env.remoteHost = "https://huggingface.co/";
    env.backends.onnx.wasm.numThreads = 1;
    env.backends.onnx.wasm.proxy = false;
    const downloads = new Map();
    translator = await pipeline("translation", MODEL, {
      device: "wasm",
      dtype: "q8",
      revision: REVISION,
      progress_callback({ status, file, loaded, total }) {
        if (status === "progress" && file && Number.isFinite(total) && total > 0) {
          downloads.set(file, [loaded, total]);
        }
        let bytes = 0, size = 0;
        for (const [now, max] of downloads.values()) { bytes += now; size += max; }
        self.postMessage({
          type: "progress",
          progress: {
            stage: "download", completed: 0, total: rows.length,
            ...(size ? { percent: Math.min(99, Math.round(bytes / size * 100)) } : {}),
          },
        });
      },
    });
    const output = [];
    for (const [index, fragments] of rows) {
      const en = [];
      for (const text of fragments) {
        const [result] = await translator(text, { max_new_tokens: 192, num_beams: 1 });
        if (!result?.translation_text?.trim()) throw new Error("empty translation");
        en.push(result.translation_text.trim());
      }
      output.push([index, en.join(" ")]);
      self.postMessage({
        type: "progress",
        progress: { stage: "translate", completed: ++processed, total: rows.length },
      });
    }
    self.postMessage({ type: "result", translations: output });
  } catch (error) {
    self.postMessage({
      type: "error",
      message: translator
        ? "有字幕未能完成本地翻译。请重试，或手动填写英文。"
        : "本地翻译模型未能下载或启动。请检查网络或换浏览器，也可以手动填写英文。",
    });
  } finally {
    try { await translator?.dispose?.(); } catch {}
  }
};
