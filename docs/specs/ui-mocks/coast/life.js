// Somebody lives in the widget (the plan of 26 December 2026, section 4). This page plays the app's own table: life.json holds every clip as
// the app's baker writes it, what he does by himself, and what a finger gets (tools/widget-bake/drawn-minutes/life.json explains each field).
// Everything he does begins and ends on a picture its neighbour draws too, and the widget changes ten times a second.
let LIFE = null, him = null;
const whose = d => d.clip.split('-')[0], mood = d => d.level === 'low' ? 'tired' : 'fine', own = d => d.blink ? 'seat' : 'walk';
const clipOf = (d, n) => LIFE && LIFE.clips[whose(d) + '.' + n], sheetOf = (d, n) => `life-${whose(d)}-${n}`;
const drawn = (d, n) => { const i = clipOf(d, n) && img[sheetOf(d, n)]; return !!i && i.complete && i.naturalWidth > 0; };                                    // made, and loaded
const lives = d => drawn(d, own(d)) && drawn(d, 'stand');
const plays = (d, row) => row.on === him.post && row.ages.includes(whose(d)) && row.steps.every(s => typeof s !== 'string' || drawn(d, s));
const BACK = { 'stand>walk': ['start'], 'stand>seat': ['sit'], 'seat>walk': ['rise', 'start'] };
const roll = (a, b) => { him.seed = him.seed * 16807 % 2147483647; return a + Math.floor(him.seed / 2147483647 * (b - a + 1)); };
const lid = () => { const r = LIFE.rests[him.post]; him.lid = r ? roll(...r.every) : 0; };
function born(d, at) { him = { d, at, post: own(d), name: own(d), act: null, f: 0, way: 0, todo: [], hold: 0, after: null, touches: 0, heard: 0, last: -9e9, next: at + 70, been: {}, said: '', did: [], seed: 11 + at % 997 }; lid(); }
function begin(d, name) { him.name = name; him.act = clipOf(d, name); him.f = 0; him.did.push(name); if (him.did.length > 40) him.did.shift(); }
function decide(d) {                     // at a join: a finger first, then what he had begun, then back to what he was doing, then something of his own
  const h = him;
  if (h.touches > h.heard && h.at - h.last >= LIFE.touch.soonest) {
    const n = Math.min(h.touches, 4); let row = null; for (let c = n; c && !row; c--) row = LIFE.answers.find(r => r.touch === c && plays(d, r)); h.heard = h.touches;
    if (row) { h.todo = row.steps.slice(); h.hold = 0; h.after = n < 4 ? LIFE.touch.wait : 0; h.said = row.what; }
  }
  if (h.hold > 0) return;
  while (h.todo.length) { const s = h.todo.shift(); if (typeof s === 'string') return begin(d, s); h.hold = Array.isArray(s) ? roll(...s) : s; if (h.hold > 0) return; }
  if (h.after != null) {
    if (h.post !== own(d) && h.after > 0) { h.hold = h.after; h.after = 0; return; }
    h.after = null; h.next = Math.max(h.next, h.at + 120); const way = BACK[h.post + '>' + own(d)]; if (way && way.every(n => drawn(d, n))) { h.todo = way.slice(); return decide(d); }
  }
  if (h.at < h.next) return;
  h.next = h.at + roll(240, 320); const hour = S.pm ? 15 : 10;                                      // about twice a minute, as in the app
  const may = LIFE.scenes.filter(r => plays(d, r) && r.days.includes(mood(d)) && hour >= r.hours[0] && hour < r.hours[1] && r.name !== h.scene && !(h.at - (h.been[r.name] ?? -9e9) < r.cooldown * 600));
  if (!may.length) return; let k = roll(1, may.reduce((a, r) => a + r.weight, 0)); const row = may.find(r => (k -= r.weight) <= 0); h.scene = row.name; h.been[row.name] = h.at; h.todo = row.steps.slice(); decide(d);
}
function tick(d) {
  const h = him, c = h.act || clipOf(d, h.post); if (h.hold > 0) h.hold--;
  if (h.act) { h.way += c.road[h.f] || 0; if (++h.f >= c.N) { h.act = null; h.name = h.post = c.to; h.f = 0; lid(); decide(d); } return; }
  if (c.kind === 'loop') { h.way += c.road[h.f] || 0; h.f = (h.f + 1) % c.N; if (!h.f) decide(d); return; }
  decide(d); if (!h.act && --h.lid <= 0) { const r = LIFE.rests[h.post]; if (r && drawn(d, r.blink)) begin(d, r.blink); else lid(); }
}
function live10(d, t) {                  // where he is at time t: the picture, and how far he has come (in the drawings' own px)
  const at = Math.floor(t * 10 + 1e-6); if (!him || him.d !== d || at < him.at || at - him.at > 60) born(d, at);
  while (him.at < at) { him.at++; tick(d); }
  const h = him, c = h.act || clipOf(d, h.post), half = h.f > c.N / 2, low = h.act ? (c.to === 'seat' && (c.frm === 'seat' || half)) || (c.frm === 'seat' && c.to === 'stand' && !half) : h.post === 'seat' || h.post === 'sleep';
  return { key: sheetOf(d, h.name), c, f: h.f, way: h.way, low };
}
function touchHim(t) { if (!him) return; const at = Math.floor(t * 10 + 1e-6); if (at - him.last > LIFE.touch.peace) him.touches = him.heard = 0; him.touches++; him.last = at; him.felt = t; }
// The answer that comes with the finger: three short pencil strokes over his hair.
function strokes(c, l, d, t) {
  const age = him ? t - him.felt : 9; if (!(age <= .7)) return;
  const k = him.act || clipOf(d, him.post), s = l.k, dx = k.head[2 * him.f] * s, [gx, gy] = l.stand, cx = gx + dx, top = gy + k.head[2 * him.f + 1] * s - dx * l.tan - 5, u = s / .19;
  c.save(); c.strokeStyle = d.sky === 'rain' ? '#39425a' : '#4a3a2e'; c.lineWidth = 1.7 * u; c.lineCap = 'round'; c.globalAlpha = age > .5 ? (0.7 - age) / .2 : 1;
  for (const [a, r] of [[-38, 0], [0, 3], [38, 0]]) { const s = Math.sin(a * Math.PI / 180), q = Math.cos(a * Math.PI / 180), n = (3 + r) * u, m = (9.5 + r) * u; c.beginPath(); c.moveTo(cx + s * n, top - q * n + 5 * u); c.lineTo(cx + s * m, top - q * m + 5 * u); c.stroke(); }
  c.restore();
}
// His drawings, one person at a time: first what he needs to live, then all he can do.
const met = {};
function meet(d) {
  const w = whose(d); if (!LIFE || met[w]) return met[w]; const all = Object.keys(LIFE.clips).filter(n => n.startsWith(w + '.')).map(n => 'life-' + n.replace('.', '-')), first = ['walk', 'seat', 'stand', 'stop', 'start', 'blink', 'seatBlink', 'waveWalk'].map(n => `life-${w}-${n}`).filter(n => all.includes(n));
  return met[w] = load(first).then(() => load(all.filter(n => !first.includes(n))));
}
