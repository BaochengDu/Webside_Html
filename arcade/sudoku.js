const RULES = Object.freeze({
  easy: Object.freeze({title:'简单', score:100, seeds:["000004692015062308290700500730081469064007851000609237329005046001000005080406920","167340000582010493009000106095280600020004309000905810958126030010403900003598201","236080059070020184014000306007503061953060807020807593100475900045902000090600470","170240063006100080200930050007814030020097040010603509002700410760050028451382796"]}),
  medium: Object.freeze({title:'普通', score:200, seeds:["790050032000700601005002709087260040030000200006900108000020890300804010009507326","760030850008640012010580000000020986080000000502090041025000003400013520071250600","003072000581400000900008306100300070006125004300009205074201500009853060800000920","300080460046700000029450003080500006954307021037810000000078000295640000010005600"]}),
  hard: Object.freeze({title:'困难', score:300, seeds:["000710006030506040008490100070030680100000090000020305080000700094270008200000460","005000000860420003000000240040072001500301490001900700050200008008050000207090560","000609457000010000806000021000054000040003769038006045300060000002000076070000980","000700000085000169203090000078020500020009380510370000030002005800007006902800000"]}),
});
const digits = '123456789';
const indices = Array.from({length: 9}, (_, i) => i);
const rows = indices.map(r => indices.map(c => r * 9 + c));
const cols = indices.map(c => indices.map(r => r * 9 + c));
const boxes = indices.map(b => indices.map(n => 27 * Math.floor(b / 3) + (b % 3) * 3 + Math.floor(n / 3) * 9 + n % 3));
const units = [...rows, ...cols, ...boxes];
const peers = Array.from({length: 81}, (_, i) => [...new Set(units.filter(unit => unit.includes(i)).flat())].filter(j => j !== i));
const BEST_KEY = 'bowen-arcade.best.sudoku';
const KEYPAD_KEY = 'bowen-arcade.keys.sudoku.visible';

export function readPuzzle(puzzle) {
  if (typeof puzzle !== 'string' || !/^[0-9]{81}$/.test(puzzle) || !puzzle.includes('0')) return null;
  const board = Array.from(puzzle, Number);
  return conflicts(board).size || !board.some(Boolean) ? null : board;
}
export function conflicts(board) {
  const result = new Set();
  for (const unit of units) {
    const seen = new Map();
    for (const i of unit) {
      const n = board[i];
      if (!n) continue;
      if (seen.has(n)) {
        result.add(i);
        result.add(seen.get(n));
      } else seen.set(n, i);
    }
  }
  return result;
}
export function solved(board) {
  return board.length === 81 && board.every(n => Number.isInteger(n) && n >= 1 && n <= 9) && conflicts(board).size === 0;
}
function shuffle(input) {
  const a = [...input];
  for (let i = a.length - 1; i > 0; --i) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}
const reorder = () => shuffle([0, 1, 2]).flatMap(band => shuffle([0, 1, 2]).map(n => band * 3 + n));
export function localPuzzle(difficulty) {
  const seeds = RULES[difficulty].seeds;
  const seed = seeds[Math.floor(Math.random()*seeds.length)];
  const r = reorder(), c = reorder(), mapped = [0, ...shuffle(Array.from(digits, Number))];
  const transpose = Math.random() < .5;
  return r.flatMap(row => c.map(col => mapped[Number(seed[transpose ? col * 9 + row : row * 9 + col])]));
}
async function server(payload) {
  if (typeof window.bowenSudokuRequest === 'function') return window.bowenSudokuRequest(payload);
  const abort = new AbortController();
  const timer = window.setTimeout(() => abort.abort(), 4500);
  try {
    const response = await fetch('/api/game-rank', {
      method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(payload),
      cache: 'no-store', signal: abort.signal, keepalive: payload.action === 'submit'
    });
    const data = await response.json();
    if (!response.ok) {
      const error = new Error(data.error || '暂时无法连接站内排行榜。');
      error.http = response.status;
      throw error;
    }
    return data;
  } finally { window.clearTimeout(timer); }
}
const load = (key, fallback) => { try { return localStorage.getItem(key) ?? fallback; } catch { return fallback; } };
const save = (key, value) => { try { localStorage.setItem(key, String(value)); } catch {} };

export function mountSudoku(root) {
  document.title = '数独 · Bowen 小游戏';
  root.innerHTML = `
    <section class="sudoku-room" aria-labelledby="sudoku-title">
      <header class="sudoku-head">
        <div><span class="eyebrow">06 / SUDOKU</span><h1 id="sudoku-title">数独</h1><p>让每行、每列、每个九宫格都刚好包含 1–9。</p></div>
        <div class="sudoku-best"><span>本机最高</span><strong data-sudoku-best>0</strong></div>
      </header>
      <div class="sudoku-toolbar">
        <label>难度 <select data-sudoku-difficulty><option value="easy">简单 · 100 分</option><option value="medium">普通 · 200 分</option><option value="hard">困难 · 300 分</option></select></label>
        <button class="btn primary" type="button" data-sudoku-new>开始游戏</button>
      </div>
      <p class="sudoku-help" data-sudoku-help>选好难度后开始。完成正确的棋盘才计分。</p>
      <div class="sudoku-body" hidden>
        <div class="sudoku-topline"><span data-sudoku-round></span><span data-sudoku-left></span></div>
        <div class="sudoku-grid" aria-label="数独棋盘" role="grid" aria-rowcount="9" aria-colcount="9"></div>
        <div class="sudoku-keyhead">
          <button class="btn" type="button" data-sudoku-toggle aria-expanded="false" aria-controls="sudoku-keys">显示数字键</button>
          <button class="btn" type="button" data-sudoku-clear>擦除所选格</button>
        </div>
        <div class="sudoku-keys" id="sudoku-keys" role="group" aria-label="数字输入"></div>
      </div>
      <p class="sudoku-status" role="status" data-sudoku-status></p>
      <div class="sudoku-actions">
        <button type="button" class="btn" data-sudoku-rank>数独排行榜</button>
        <button type="button" class="btn" data-sudoku-retry hidden>重试提交成绩</button>
      </div>
      <p class="sudoku-foot">有效通关后只保留最高分，同分时先获得该分数的玩家排在前面。未登录的成绩仅记在本机。</p>
    </section>`;
  const el = name => root.querySelector('[data-sudoku-' + name + ']');
  const grid = root.querySelector('.sudoku-grid'), keypad = root.querySelector('.sudoku-keys');
  const body = root.querySelector('.sudoku-body'), cells = [], keys = [];
  const best = el('best'), difficulty = el('difficulty'), newButton = el('new');
  const toggle = el('toggle'), clear = el('clear'), retry = el('retry'), status = el('status');
  const coarse = matchMedia('(pointer: coarse)'), touch = matchMedia('(any-pointer: coarse)');
  const nativeTouch = typeof window.bowenSudokuRequest === 'function' || /BowenOfflineTools|Android|iPhone|iPod|iPad/i.test(navigator.userAgent) || (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1);
  let showKeys = load(KEYPAD_KEY, 'false') === 'true';
  let handheld = false, bestScore = Math.max(0, Math.min(300, Number(load(BEST_KEY, 0)) || 0));
  let round = null, selected = 0, starting = false, submitting = false;

  best.textContent = String(bestScore);
  const tell = message => { status.textContent = message; };
  const deviceChange = () => {
    handheld = nativeTouch || coarse.matches || (touch.matches && matchMedia('(hover: none)').matches);
    keypad.hidden = !(handheld || showKeys);
    toggle.hidden = handheld;
    toggle.textContent = showKeys ? '隐藏数字键' : '显示数字键';
    toggle.setAttribute('aria-expanded', String(!keypad.hidden));
    el('help').textContent = handheld ? '点选空格，再点下方数字键。红色表示数字重复。' : '点选空格或用方向键移动；按 1–9 填入，按 Backspace 或 Delete 擦除。';
  };
  toggle.onclick = () => { showKeys = !showKeys; save(KEYPAD_KEY, showKeys); deviceChange(); };
  for (const query of [coarse, touch]) {
    if (query.addEventListener) query.addEventListener('change', deviceChange);
    else query.addListener(deviceChange);
  }
  deviceChange();

  for (let i = 0; i < 9; i++) {
    const row = document.createElement('div');
    row.className = 'sudoku-row'; row.setAttribute('role', 'row');
    for (let j = 0; j < 9; j++) {
      const index = i * 9 + j;
      const cell = document.createElement('button');
      cell.type = 'button'; cell.className = 'sudoku-cell'; cell.tabIndex = -1;
      cell.setAttribute('role', 'gridcell');
      cell.setAttribute('aria-rowindex', i + 1); cell.setAttribute('aria-colindex', j + 1);
      cell.onclick = () => select(index, false);
      cells.push(cell); row.append(cell);
    }
    grid.append(row);
  }
  for (const char of digits) {
    const button = document.createElement('button');
    button.type = 'button'; button.className = 'btn'; button.textContent = char;
    button.setAttribute('aria-label', '填入 ' + char);
    button.onclick = () => put(Number(char));
    keys.push(button); keypad.append(button);
  }
  function setCellDisabled(disabled) {
    newButton.disabled = starting;
    difficulty.disabled = starting;
    for (const key of keys) key.disabled = disabled;
    clear.disabled = disabled;
  }
  function draw() {
    if (!round) return;
    const invalid = conflicts(round.board), related = new Set(peers[selected]);
    const match = round.board[selected];
    for (let i = 0; i < 81; i++) {
      const btn = cells[i], value = round.board[i], given = Boolean(round.given[i]), current = i === selected;
      btn.textContent = value || '';
      btn.tabIndex = current ? 0 : -1;
      btn.setAttribute('aria-label', `第 ${Math.floor(i / 9) + 1} 行，第 ${i % 9 + 1} 列，${value || '空格'}${given ? '（题目数字）' : ''}${invalid.has(i) ? '，数字冲突' : ''}`);
      btn.setAttribute('aria-selected', String(current));
      btn.classList.toggle('sudoku-given', given);
      btn.classList.toggle('sudoku-related', related.has(i));
      btn.classList.toggle('sudoku-match', Boolean(match && value === match));
      btn.classList.toggle('sudoku-conflict', invalid.has(i));
    }
    const left = round.board.filter(n => !n).length;
    el('left').textContent = left ? '剩余 ' + left + ' 格' : invalid.size ? '还有冲突' : '已填满';
    setCellDisabled(starting || round.won || Boolean(round.given[selected]));
  }
  function select(index, focus) {
    if (!round || starting) return;
    selected = index;
    draw();
    if (focus) cells[index].focus({preventScroll: true});
  }
  async function submit(played) {
    if (!played.ticket || submitting || played.submitted || round !== played) return;
    submitting = true; newButton.disabled = true; retry.hidden = true;
    tell('已通关，正在同步站内成绩…');
    try {
      const response = await server({action:'submit', game:'sudoku', ticket:played.ticket, board:played.board.join('')});
      if (!Number.isFinite(response?.best)) throw new Error('站内没有确认更新。');
      played.submitted = true;
      if (round === played) {
        tell(`通关 +${played.score} 分｜${response.status === 'recorded' ? '已更新' : '站内最高'} ${response.best} 分。`);
        document.dispatchEvent(new CustomEvent('bowen-sudoku-ranked'));
      }
    } catch (error) {
      if (round === played) {
        tell(`本机已记录 ${played.score} 分；${error.http === 401 ? '登录状态已失效。' : error.message || '站内暂未确认。'}`);
        retry.hidden = error.http === 401;
      }
    } finally { submitting = false; newButton.disabled = false; }
  }
  function put(n) {
    if (starting || !round || round.won || round.given[selected]) return;
    round.board[selected] = n;
    if (!solved(round.board)) { draw(); return; }
    const played = round;
    played.won = true;
    if (played.score > bestScore) {
      bestScore = played.score;
      best.textContent = String(bestScore);
      save(BEST_KEY, bestScore);
    }
    draw();
    if (played.ticket) void submit(played);
    else tell(`通关 +${played.score} 分，已保存本机纪录。`);
  }
  clear.onclick = () => put(0);
  retry.onclick = () => round && submit(round);
  el('rank').onclick = () => {
    const rank = document.getElementById('arc-ranking') || document.getElementById('native-rank-panel');
    const select = document.getElementById('rank-game') || document.getElementById('native-rank-game');
    if (!rank || !select) return;
    if (select.value !== 'sudoku') {
      select.value = 'sudoku'; select.dispatchEvent(new Event('change'));
    }
    rank.open = true;
    rank.scrollIntoView({block:'start', behavior:'auto'});
  };
  async function newRound() {
    if (starting || submitting || !Object.hasOwn(RULES, difficulty.value)) return;
    starting = true; retry.hidden = true; setCellDisabled(true);
    tell('正在准备新题…');
    const level = difficulty.value, rule = RULES[level];
    let ticket = null, puzzle = null, note = '';
    try {
      const response = await server({action:'start', game:'sudoku', difficulty:level});
      puzzle = readPuzzle(response?.puzzle);
      if (puzzle && typeof response?.ticket === 'string' && response.ticket) ticket = response.ticket;
      else puzzle = null;
    } catch (error) {
      note = error.http === 401 || error.status === 401 ? '未登录，本局仅记本机成绩。' : '';
    }
    if (!puzzle) { puzzle = localPuzzle(level); note ||= '站内排行暂不可用，本局仅记本机成绩。'; }
    round = {given:puzzle, board:[...puzzle], won:false, ticket, score:rule.score};
    starting = false; body.hidden = false; newButton.textContent = '新一局';
    el('round').textContent = `${rule.title} · 通关 ${rule.score} 分`;
    tell(note || '本局可参加站内排行榜。');
    select(puzzle.indexOf(0), !handheld);
  }
  newButton.onclick = newRound;
  root.addEventListener('keydown', event => {
    if (event.altKey || event.ctrlKey || event.metaKey || event.isComposing || !round || starting) return;
    if (/^(SELECT|INPUT|TEXTAREA)$/.test(event.target.tagName) || event.target.isContentEditable) return;
    const row = Math.floor(selected / 9), col = selected % 9;
    const arrows = {ArrowUp: row > 0 ? selected - 9 : selected, ArrowDown: row < 8 ? selected + 9 : selected,
      ArrowLeft: col > 0 ? selected - 1 : selected, ArrowRight: col < 8 ? selected + 1 : selected};
    if (Object.hasOwn(arrows, event.key)) { event.preventDefault(); select(arrows[event.key], true); }
    else if (/^[1-9]$/.test(event.key)) { event.preventDefault(); put(Number(event.key)); }
    else if (['Backspace','Delete','0'].includes(event.key)) { event.preventDefault(); put(0); }
  });
  return {newRound};
}
if (typeof document !== 'undefined' && document.documentElement.dataset.arcade === 'sudoku') {
  const root = document.getElementById('sudoku-app');
  if (root) mountSudoku(root);
}
