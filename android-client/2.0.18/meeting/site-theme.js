/* Shared device preference; no login or server request needed. */
(() => {
  'use strict';
  const root = document.documentElement;
  const key = 'bowen.site.theme';
  const control = 'select[data-bowen-theme]';
  const valid = value => ['system', 'light', 'dark'].includes(value);
  const media = window.matchMedia('(prefers-color-scheme: dark)');
  function load() {
    try {
      const saved = localStorage.getItem(key);
      if (valid(saved)) return saved;
      const legacy = localStorage.getItem('bowen.album.theme');
      if (legacy === 'dark' || legacy === 'light') {
        localStorage.setItem(key, legacy);
        return legacy;
      }
    } catch {}
    return 'system';
  }
  let mode = load();
  function paint() {
    root.dataset.theme = mode === 'system' ? (media.matches ? 'dark' : 'light') : mode;
    for (const element of document.querySelectorAll(control)) element.value = mode;
  }
  paint();
  document.addEventListener('DOMContentLoaded', paint, {once:true});
  document.addEventListener('change', event => {
    const element = event.target;
    if (!element?.matches?.(control) || !valid(element.value)) return;
    mode = element.value;
    try { localStorage.setItem(key, mode); } catch {}
    paint();
  });
  if (media.addEventListener) media.addEventListener('change', paint);
  else media.addListener(paint);
  window.addEventListener('storage', event => {
    if (event.key !== key && event.key !== null) return;
    mode = valid(event.newValue) ? event.newValue : 'system';
    paint();
  });
  window.addEventListener('pageshow', event => {
    if (!event.persisted) return;
    mode = load();
    paint();
  });
})();

