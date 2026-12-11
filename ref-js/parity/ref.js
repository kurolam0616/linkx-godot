const NCOL = 9;
const NROW = 9;
const SHAPES = [
  [[0,0]],
  [[0,0],[1,0]],
  [[0,0],[1,0],[2,0]],
  [[0,0],[1,0],[0,1]],
  [[1,0],[0,1],[1,1],[0,2]],
  [[0,0],[1,0],[2,0],[1,1]],
  [[0,0],[1,0],[2,0],[0,1]]
];

function ckey(cells) {
  return cells.map(c => `${c[0]},${c[1]}`).sort().join(';');
}

function cnorm(cells) {
  let mx = 99, my = 99;
  for (const [x, y] of cells) {
    if (x < mx) mx = x;
    if (y < my) my = y;
  }
  return cells.map(([x, y]) => [x - mx, y - my]);
}

function crot(cells) { return cells.map(([x, y]) => [-y, x]); }
function cmir(cells) { return cells.map(([x, y]) => [-x, y]); }

const ORS = [];
const PRO = [];

function buildTables() {
  for (let s = 0; s < 7; s++) {
    const seen = new Set();
    const list = [];
    let cur = SHAPES[s];
    for (let pass = 0; pass < 2; pass++) {
      for (let k = 0; k < 4; k++) {
        const n = cnorm(cur);
        const key = ckey(n);
        if (!seen.has(key)) {
          seen.add(key);
          list.push(n);
        }
        cur = crot(cur);
      }
      cur = cmir(SHAPES[s]);
    }
    ORS[s] = list;

    PRO[s] = [];
    for (let oi = 0; oi < list.length; oi++) {
      const cells = list[oi];
      const cols = {};
      let mx = 99, xx = -99;
      for (const [x, y] of cells) {
        if (x < mx) mx = x;
        if (x > xx) xx = x;
        if (cols[x] === undefined || y > cols[x]) cols[x] = y;
      }
      const flat = [];
      for (let x = mx; x <= xx; x++) flat.push([x, cols[x]]);
      PRO[s][oi] = { minx: mx, maxx: xx, flat };
    }
  }
}
buildTables();

// Game State
const state = {
  bd: new Int8Array(81),
  h: new Int8Array(9),
  inv: [[2,2,2,2,2,2,2], [2,2,2,2,2,2,2]],
  selw: [0, 0],
  oiw: [0, 0],
  turn: 0, // 0: P1 (who=1), 1: P2/CPU (who=2)
  col: 4,
  mode: 'title', // title | play | over
  twoP: false,
  first: 0,
  over: 0,
  winPath: [],
  winAxis: ''
};

function cget(c, r) {
  if (c < 0 || c > 8 || r < 0 || r > 8) return -1;
  return state.bd[r * NCOL + c];
}
function cset(c, r, v) {
  state.bd[r * NCOL + c] = v;
}

function fit(s, o, a) {
  const p = PRO[s][o];
  if (a + p.minx < 0 || a + p.maxx > 8) return null;
  let K = null;
  for (const [dx, bot] of p.flat) {
    const k = state.h[a + dx] + bot;
    if (K === null) K = k;
    else if (k !== K) return null;
  }
  if (K > 8) return null;
  return 8 - K;
}

function place(s, o, a, r, who) {
  for (const [dx, dy] of ORS[s][o]) {
    const c = a + dx, y = r + dy;
    cset(c, y, who);
    state.h[c]++;
  }
  state.inv[who - 1][s]--;
}

function unplace(s, o, a, r, who) {
  for (const [dx, dy] of ORS[s][o]) {
    const c = a + dx, y = r + dy;
    cset(c, y, 0);
    state.h[c]--;
  }
  state.inv[who - 1][s]++;
}

function hasMove(who) {
  const inv = state.inv[who - 1];
  for (let s = 0; s < 7; s++) {
    if (inv[s] > 0) {
      for (let o = 0; o < ORS[s].length; o++) {
        for (let a = 0; a <= 8; a++) {
          if (fit(s, o, a) !== null) return true;
        }
      }
    }
  }
  return false;
}

function groups(who) {
  const seen = new Uint8Array(81);
  const out = [];
  for (let i = 0; i < 81; i++) {
    if (state.bd[i] === who && !seen[i]) {
      const stack = [i];
      const g = [];
      seen[i] = 1;
      while (stack.length > 0) {
        const idx = stack.pop();
        g.push(idx);
        const r = Math.floor(idx / NCOL);
        const c = idx % NCOL;
        for (let dy = -1; dy <= 1; dy++) {
          for (let dx = -1; dx <= 1; dx++) {
            if (dx === 0 && dy === 0) continue;
            const nr = r + dy, nc = c + dx;
            if (nr >= 0 && nr < NROW && nc >= 0 && nc < NCOL) {
              const j = nr * NCOL + nc;
              if (state.bd[j] === who && !seen[j]) {
                seen[j] = 1;
                stack.push(j);
              }
            }
          }
        }
      }
      out.push(g);
    }
  }
  return out;
}

function bigGroup(who) {
  let best = 0;
  for (const g of groups(who)) {
    if (g.length > best) best = g.length;
  }
  return best;
}

function checkWins(who) {
  for (const g of groups(who)) {
    let l = 9, r = -1, t = 9, b = -1;
    for (const idx of g) {
      const row = Math.floor(idx / NCOL);
      const c = idx % NCOL;
      if (c < l) l = c;
      if (c > r) r = c;
      if (row < t) t = row;
      if (row > b) b = row;
    }
    if (l === 0 && r === 8) return { axis: 'lr', group: g };
    if (t === 0 && b === 8) return { axis: 'tb', group: g };
  }
  return null;
}

// --- AI Evaluation & 2-Ply Search ---
function evalFor(who) {
  let best = 0;
  for (const g of groups(who)) {
    let l = 9, r = -1, t = 9, b = -1;
    for (const idx of g) {
      const row = Math.floor(idx / NCOL);
      const c = idx % NCOL;
      if (c < l) l = c;
      if (c > r) r = c;
      if (row < t) t = row;
      if (row > b) b = row;
    }
    const span = Math.max(r - l, b - t) + 1;
    let v = span * 6 + g.length;
    if (l === 0 || r === 8) v += 4;
    if (t === 0 || b === 8) v += 4;
    if (v > best) best = v;
  }
  return best;
}

function bdist(who, vert) {
  const cost = new Int8Array(81);
  const dist = new Int16Array(81).fill(99);
  const bk = Array.from({ length: 85 }, () => []);
  for (let i = 0; i < 81; i++) {
    const v = state.bd[i];
    cost[i] = v === 0 ? 1 : (v === who ? 0 : -1);
  }
  const seed = (i) => {
    const c = cost[i];
    if (c >= 0 && c < dist[i]) {
      dist[i] = c;
      bk[c].push(i);
    }
  };
  for (let k = 0; k < 9; k++) seed(vert ? k : k * 9);

  for (let d = 0; d < 85; d++) {
    const b = bk[d];
    for (let bi = 0; bi < b.length; bi++) {
      const idx = b[bi];
      if (dist[idx] !== d) continue;
      const r = Math.floor(idx / 9), c = idx % 9;
      for (let dy = -1; dy <= 1; dy++) {
        for (let dx = -1; dx <= 1; dx++) {
          if (dx === 0 && dy === 0) continue;
          const nr = r + dy, nc = c + dx;
          if (nr >= 0 && nr < 9 && nc >= 0 && nc < 9) {
            const j = nr * 9 + nc;
            const w = cost[j];
            if (w >= 0 && d + w < dist[j]) {
              dist[j] = d + w;
              bk[d + w].push(j);
            }
          }
        }
      }
    }
  }
  let best = 99;
  for (let k = 0; k < 9; k++) {
    const idx = vert ? (72 + k) : (k * 9 + 8);
    if (dist[idx] < best) best = dist[idx];
  }
  return best;
}

function threat(who) {
  return Math.min(bdist(who, false), bdist(who, true));
}

function winningMoves(who) {
  const out = [];
  const inv = state.inv[who - 1];
  for (let s = 0; s < 7; s++) {
    if (inv[s] <= 0) continue;
    for (let o = 0; o < ORS[s].length; o++) {
      const cells = ORS[s][o];
      let minx = 99, maxx = -99, miny = 99;
      for (const [x, y] of cells) {
        if (x < minx) minx = x;
        if (x > maxx) maxx = x;
        if (y < miny) miny = y;
      }
      for (let a = 0; a <= 8; a++) {
        const r = fit(s, o, a);
        if (r !== null) {
          const maybeTb = (r + miny === 0);
          const maybeLr = (a + minx === 0 && a + maxx === 8);
          if (maybeTb || maybeLr) {
            place(s, o, a, r, who);
            const w = checkWins(who);
            unplace(s, o, a, r, who);
            if (w) {
              const keys = cells.map(([dx, dy]) => (a + dx) * 10 + (r + dy));
              out.push({ s, o, a, r, keys });
            }
          }
        }
      }
    }
  }
  return out;
}

function blocks(movekeys, theirs) {
  let n = 0;
  for (const t of theirs) {
    if (t.keys.some(tk => movekeys.includes(tk))) n++;
  }
  return n;
}

function allMoves(who) {
  const out = [];
  const inv = state.inv[who - 1];
  for (let s = 0; s < 7; s++) {
    if (inv[s] <= 0) continue;
    for (let o = 0; o < ORS[s].length; o++) {
      for (let a = 0; a <= 8; a++) {
        const r = fit(s, o, a);
        if (r !== null) out.push({ s, o, a, r });
      }
    }
  }
  return out;
}

function replyValue(opp, me) {
  const ms = allMoves(opp);
  if (ms.length === 0) return -1e6;
  for (const m of ms) {
    place(m.s, m.o, m.a, m.r, opp);
    if (checkWins(opp)) {
      unplace(m.s, m.o, m.a, m.r, opp);
      return 1e6;
    }
    m.g = evalFor(opp) - evalFor(me) * 0.9 + Math.random() * 0.5;
    unplace(m.s, m.o, m.a, m.r, opp);
  }
  ms.sort((x, y) => y.g - x.g);
  let best = -1e6;
  const n = Math.min(ms.length, 5);
  for (let i = 0; i < n; i++) {
    const m = ms[i];
    place(m.s, m.o, m.a, m.r, opp);
    const v = threat(me) - threat(opp);
    unplace(m.s, m.o, m.a, m.r, opp);
    if (v > best) best = v;
  }
  return best;
}

function aiPick(who) {
  const opp = 3 - who;
  const mine = winningMoves(who);
  if (mine.length > 0) return mine[0];

  const theirs = winningMoves(opp);
  const ms = allMoves(who);
  if (ms.length === 0) return null;

  const cand = [];
  const seen = new Set();
  for (const m of ms) {
    const cells = ORS[m.s][m.o];
    const keys = cells.map(([dx, dy]) => (m.a + dx) * 10 + (m.r + dy)).sort((a,b) => a - b);
    const kk = keys.join(',');
    if (!seen.has(kk)) {
      seen.add(kk);
      place(m.s, m.o, m.a, m.r, who);
      m.g = evalFor(who) - evalFor(opp) * 0.9 + Math.random() * 0.6;
      unplace(m.s, m.o, m.a, m.r, who);
      m.blk = blocks(keys, theirs);
      cand.push(m);
    }
  }

  if (theirs.length > 0) {
    cand.sort((x, y) => (y.blk !== x.blk) ? (y.blk - x.blk) : (y.g - x.g));
  } else {
    cand.sort((x, y) => y.g - x.g);
  }

  let best = null, bv = -1e9;
  const n = Math.min(cand.length, 8);
  for (let i = 0; i < n; i++) {
    const m = cand[i];
    place(m.s, m.o, m.a, m.r, who);
    let v = checkWins(who) ? 1e9 : (-replyValue(opp, who) + (threat(opp) - threat(who)) * 0.5);
    unplace(m.s, m.o, m.a, m.r, who);
    if (v > bv) { bv = v; best = m; }
  }
  return best;
}

// ============================================================================
// 3. VISUAL ANIMATIONS, PARTICLES & RENDERING
// ============================================================================

const fs = require('fs');
const scenarios = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
function reset() {
  state.bd = new Int8Array(81);
  state.h = new Int8Array(9);
  state.inv = [[2,2,2,2,2,2,2],[2,2,2,2,2,2,2]];
  state.turn = 0; state.col = 4;
}
const res = {ors: ORS.map(s => s.map(cells => cells.map(([x,y]) => [x,y]))), games: []};
for (const sc of scenarios) {
  reset();
  const fits = [], states = [];
  for (const mv of sc) {
    const [s,o,a,who] = mv;
    const r = fit(s,o,a);
    fits.push(r);
    if (r !== null) place(s,o,a,r,who);
    const all = [];
    for (let ss=0; ss<7; ss++)
      for (let oo=0; oo<ORS[ss].length; oo++)
        for (let aa=0; aa<9; aa++) all.push(fit(ss,oo,aa));
    states.push(all);
  }
  const w1 = checkWins(1), w2 = checkWins(2);
  res.games.push({fits, states, bd: Array.from(state.bd), h: Array.from(state.h),
    inv: state.inv.map(x => x.slice()), g1: bigGroup(1), g2: bigGroup(2),
    w1: w1 ? {axis: w1.axis, group: w1.group.slice().sort((a,b)=>a-b)} : null,
    w2: w2 ? {axis: w2.axis, group: w2.group.slice().sort((a,b)=>a-b)} : null});
}
fs.writeFileSync(process.argv[3], JSON.stringify(res));
console.log('games', res.games.length);
