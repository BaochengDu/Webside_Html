const SIZE = 17;
const CELL = 19;
const X = Math.floor((360 - SIZE * CELL) / 2);
const Y = Math.floor((420 - SIZE * CELL) / 2);
const DIRECTIONS = {up: [0,-1], down: [0,1], left: [-1,0], right:[1,0]};

export function fruitPoints(seconds) {
  // The first penalty is at 2.2 s; allow tiny floating-point clock error.
  const penalties = Math.floor(Math.max(0, seconds - 2) * 5 + 1e-9);
  return Math.max(0, 10 - penalties);
}

export default function snake(api) {
  let body, food, vector, turns, score, eaten, age, elapsed, dead;
  const has = (x, y, cells = body) => cells.some(([a,b]) => a === x && b === y);
  function placeFood() {
    const empty = [];
    for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
      if (!has(x,y)) empty.push([x,y]);
    }
    food = empty.length ? empty[Math.floor(Math.random() * empty.length)] : null;
  }
  function start() {
    body = [[8,8],[7,8],[6,8]];
    vector = DIRECTIONS.right;
    turns = [];
    food = [12,8];
    score = eaten = age = 0;
    elapsed = 0;
    dead = false;
    api.score(score);
  }
  function input(action) {
    const next = DIRECTIONS[action];
    if (!next || dead || turns.length === 2) return;
    const last = turns[turns.length - 1] || vector;
    if (last[0] * next[0] + last[1] * next[1] === 0) turns.push(next);
  }
  function finish(text) {
    dead = true;
    api.end(text);
  }
  function tick(dt) {
    if (dead || !body) return;
    elapsed += dt;
    const step = Math.max(.072, .18 - .005 * eaten);
    while (elapsed >= step && !dead) {
      elapsed -= step;
      age += step;
      vector = turns.shift() || vector;
      const x = body[0][0] + vector[0], y = body[0][1] + vector[1];
      const ate = food && x === food[0] && y === food[1];
      if (x < 0 || x >= SIZE || y < 0 || y >= SIZE || has(x,y,ate ? body : body.slice(0,-1))) {
        finish('撞到了！再来一局？');
        break;
      }
      body.unshift([x,y]);
      if (ate) {
        const earned=fruitPoints(age);
        score+=earned;eaten++;age=0;
        api.score(score);api.note?.(earned ? `这颗球 +${earned} 分` : '这颗球超时，本次 0 分');
        placeFood();
        if (!food) finish('填满整个棋盘，通关！');
      } else {
        body.pop();
      }
    }
  }
  function draw(c) {
    c.fillStyle = '#172b25';
    c.fillRect(0,0,360,420);
    c.textAlign = 'center';
    c.fillStyle = '#c8f0d0';
    c.font = 'bold 13px sans-serif';
    c.fillText('S N A K E  /  0 2', 180, 29);
    for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
      c.fillStyle = (x+y)%2 ? '#234334' : '#254839';
      c.fillRect(X+x*CELL,Y+y*CELL,CELL,CELL);
    }
    if (food) {
      const [fx, fy] = food, x = X+fx*CELL+CELL/2, y = Y+fy*CELL+CELL/2;
      c.fillStyle = '#ff8b97';
      c.beginPath(); c.arc(x,y+1,7,0,Math.PI*2); c.fill();
      c.fillStyle = '#ffdca8'; c.fillRect(x+1,y-9,5,3);
    }
    if (body) body.forEach(([x,y], i) => {
      c.fillStyle = i === 0 ? '#f5e979' : i%2 ? '#9be294' : '#7fcb83';
      c.fillRect(X+x*CELL+1,Y+y*CELL+1,CELL-2,CELL-2);
      if (i === 0) {
        c.fillStyle = '#172b25';
        for (const side of [-1,1]) {
          c.fillRect(X+x*CELL+8+4*(vector[0]+side*vector[1]),Y+y*CELL+8+4*(vector[1]+side*vector[0]),3,3);
        }
      }
    });
    c.fillStyle = '#c8f0d0';
    c.font = '13px sans-serif';
    // The residual time is rendered between movement steps but carried over on
    // a bite, exactly as it is for the simulation's next movement step.
    const fruitAge = food && !dead ? age + elapsed : 0;
    const secondsShown = Math.floor(Math.min(fruitAge,99)*10 + 1e-9)/10;
    c.fillText(food&&!dead?`本颗球：${fruitPoints(fruitAge)} 分 · ${secondsShown.toFixed(1)} 秒`:'滑动或用选定的按键转向',180,399);
  }
  return {start, input, tick, draw};
}
