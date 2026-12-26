// The pages behind the picture. Each one opens on the part that was touched, close up and alive; then the answer in one sentence, a short
// line, what to do with it, at most one picture (the four roads, the seven nights, the way to the goal) and what the reading is. Every
// number, unit and chart stands behind one closed row, "See the numbers".
const NOW = '10:30 AM';
const GO = {
  hill: { say: { good: 'Your body is well rested', normal: 'Your body is rested as usual', low: 'Your body needs more rest', vlow: 'Your body needs a real rest' },
    line: { good: 'Last 7 nights', normal: 'Last 7 nights', low: 'Last 7 nights', vlow: 'Last 7 nights' },
    todo: { good: 'A good day for a hard workout or a big task.', normal: 'A normal day. Do what you planned.', low: 'Take it easy today. Leave hard exercise for another day.', vlow: 'Rest today, and take it easy tomorrow.', off: 'But today may not be your best day, so take it easy.' },
    title: 'How rested your body is', is: 'The steeper the road, the more rest your body needs. Short nights, stress and hard exercise make it steeper.',
    how: 'Recovery is how well your body rests while you sleep. Through the night your watch measures the small changes in time between heartbeats (heart rate variability). A relaxed heart changes more. We compare your last 7 nights with your own past 4 weeks. The road only changes after a clear, lasting shift, so it won’t flip day to day. It isn’t a health check.',
    rows: ['Heart rate variability, last 7 nights', 'Your usual range', 'Against your 4-week average'], nights: 'Night by night', last: 'Last night', usual: 'Your usual' },
  sky: { is: (t, w) => `This is our best guess for your energy. You slept ${t} and have been awake since ${w}.`, woke: '6:40 AM', at: t => `From ${t}`,
    todo: { high: t => `Do the hardest thing before ${t}.`, rises: t => `Do the hardest thing after ${t}.`, drops: t => `Do what matters before ${t}, then take it easy.`, easy: t => `Your body still needs rest today. If something matters, do it before ${t}.`, low: t => `Keep to easy tasks until about ${t}, or rest.` },
    how: 'We work it out from how long you’ve been awake, last night’s sleep, your body clock’s afternoon dip, recent exercise and the sleep you’ve missed lately. It learns from your answers.', rows: ['Slept', 'Awake since'] },
  you: { line: (t, u) => `${t} asleep, usually ${u}`, usually: x => `usually ${x}`, usual: 'Your usual', nights: 'How long you slept',
    is: 'The person is you: a kid after a good night, old after a bad one.', day: { child: 'more than usual', old: 'less than usual', middle: 'about as usual' }, names: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Last night'],
    todo: { sleptMore: 'A good day for a hard workout or a big task.', usual: 'Sleep a little longer tonight, and tomorrow you may feel like a kid.', sleptLess: 'Go to bed earlier tonight.' },
    how: 'Your heart while you slept counts most, then how long you slept, then yesterday’s steps. Each is compared with what’s normal for you, never with your birthday or other people. It’s set each morning and kept all day. Body age is something else: it moves over months.',
    beat: { child: '52 bpm', middle: '54 bpm', old: '58 bpm' }, rows: ['Heart rate asleep', 'Slept', 'Steps yesterday'] },
  steps: { say: n => `${n} steps so far`, easy: 'Your body needs rest today. A short walk is plenty.', line: n => `About ${n} by bedtime. Your goal is 8,000`, now: 'Now', bed: 'By bedtime', goal: 'Goal', how: 'The dashed line shows where you’d be by bedtime at today’s pace. In the picture, you move along the road as you walk.' },
};
const HRV = { good: ['58 ms', '9% above'], normal: ['53 ms', 'About the same'], low: ['47 ms', '12% below'], vlow: ['42 ms', '21% below'] };
const NIGHTS = { good: [3, 6, 8, 10, 11, 12, 13], normal: [2, -3, 4, -1, 1, -4, 1], low: [-4, -7, -10, -13, -15, -17, -18], vlow: [-12, -15, -20, -22, -24, -26, -28] };
const LATER = { high: ['high', 'mid', 'low'], mid: ['mid', 'high', 'low'], low: ['low', 'mid'] }, LEVEL_SKY = { high: 'clear', mid: 'cloudy', low: 'rain' };
const spans = d => { const s = d.drops ? ['mid', 'low'] : LATER[d.level], t = ['Now', GO.sky.at(d.until), GO.sky.at('8:30 PM')]; return s.map((k, i) => [k, t[i]]); };

// ---------- the pictures
const VW = 402, VH = 196;
function near(deg, child, x, y, o = {}) {    // the same painter, closer: a child `child` points tall, standing at (x, y)
  const u = child / 196 * .874, l = road({ w: o.w || VW, h: o.h || VH, deg, child, base: y, x0: x, x1: x, top: 0, sky: o.sky || [-200, 0], size: o.size || 30, turn: 1e4, k: child / 196 * UNIT, u, bay: y - 737 * u + (o.lower || 0), tower: o.tower ?? .87 });
  l.stand = [x, y]; l.coast = true; l.seed = o.seed || 0; return l;
}
const FACE = { child: 226, middle: 262, old: 252 };
const VIEWS = {
  hill: d => near(d.deg, 104, d.deg > 12 ? 92 : 112, { '-6': 138, 0: 152, 11: 168, 18: 176 }[d.deg], { sky: [322, 40], size: 21, tower: .64 }),
  you: d => d.blink ? near(d.deg, 170, 186, 186, { lower: 46 }) : near(d.deg, 196, 196, FACE[WHO[d.cause]], { lower: { child: 40, middle: 8, old: 16 }[WHO[d.cause]] }),
  sky: d => near(0, 112, -400, 268, { tower: .9 }),
  steps: d => VIEWS.hill(d),
};
let V = null;
function mountView(what) {
  const c = $('#view'); V = null; if (!c || !VIEWS[what]) return;
  const x = c.getContext('2d'); x.setTransform(2, 0, 0, 2, 0, 0); V = { what, d: D(), l: VIEWS[what](D()), x }; V.from = what === 'sky' ? 0 : trip(V.l, V.d, now); paintView(true);   // the walk begins where the lighthouse stands
}
function paintView(first) {
  if (!V) return; const { what, d, l, x } = V;
  if (what === 'sky') paintDay(x, l, d, first);
  else { const w = trip(l, d, now) - V.from; paintCoast(x, l, d, w); paintFigure(x, l, d, now); paintGrass(x, l, d, w); }
  const g = x.createLinearGradient(0, l.h - 30, 0, l.h); g.addColorStop(0, 'rgba(0,0,0,0)'); g.addColorStop(1, '#000');   // it runs out into the paper
  x.globalCompositeOperation = 'destination-out'; x.fillStyle = g; x.fillRect(0, l.h - 30, l.w, 30); x.globalCompositeOperation = 'source-over';
}
let DAY = null;
function paintDay(x, l, d, first) {          // the rest of the day as one sky: each stretch in its own light, its piece over the sea
  const s = spans(d), n = s.length, w = l.w / n;
  if (first) {
    DAY = document.createElement('canvas'); DAY.width = l.w * 2; DAY.height = l.h * 2; const g = DAY.getContext('2d'); g.scale(2, 2);
    s.forEach(([k], i) => {
      const one = document.createElement('canvas'); one.width = DAY.width; one.height = DAY.height; const c = one.getContext('2d'); c.scale(2, 2);
      paintCoast(c, l, { ...d, sky: LEVEL_SKY[k] }, 0); c.globalCompositeOperation = 'destination-in';
      const m = c.createLinearGradient(0, 0, l.w, 0), a = i * w / l.w, soft = .075; if (i) { m.addColorStop(Math.max(a - soft, 0), 'rgba(0,0,0,0)'); m.addColorStop(a + soft, '#000'); } else m.addColorStop(0, '#000'); m.addColorStop(1, '#000');
      c.fillStyle = m; c.fillRect(0, 0, l.w, l.h); g.drawImage(one, 0, 0, l.w, l.h);
    });
  }
  x.clearRect(0, 0, l.w, l.h); x.drawImage(DAY, 0, 0, l.w, l.h);
  s.forEach(([k], i) => paintSky(x, { ...l, sky: [(i + .5) * w - (LEVEL_SKY[k] === 'cloudy' ? 7 : 0), 84], size: 38, turn: 1e4 }, { sky: LEVEL_SKY[k] }, d.u, 1, now));
}
const DEGS = { good: -6, normal: 0, low: 11, vlow: 18 };
// The scale: one road that steepens from left to right, and today's person where today stands. In a box of 298 x 104.
const SLOPES = ['good', 'normal', 'low', 'vlow'], SCALE = [298, 104, [[0, 62], [74, 76], [149, 76], [223, 58], [298, 18]]], TINY = { child: 27, middle: 33, old: 31 };
const bend = X => { const pts = SCALE[2], at = v => { v = Math.min(Math.max(v, 0), SCALE[0]); const i = Math.max(1, pts.findIndex(q => v <= q[0])), [a, ya] = pts[i - 1], [b, yb] = pts[i]; return ya + (yb - ya) * (v - a) / (b - a); }; let t = 0; for (let k = -10; k <= 10; k++) t += at(X + k); return t / 21; };
function small(x, who, tall, px, py) { const [key, n] = BODY[who], k = CLIPS[key], s = tall / (k.oy + 6); x.drawImage(img[key], (n % k.cols) * k.w, Math.floor(n / k.cols) * k.h, k.w, k.h, px - k.ox * s, py - k.oy * s, k.w * s, k.h * s); }
function sky0(x, w, h) { const air = x.createLinearGradient(0, 0, 0, h); air.addColorStop(0, '#e6edf3'); air.addColorStop(1, '#f6f2e6'); x.fillStyle = air; x.fillRect(0, 0, w, h); x.imageSmoothingQuality = 'high'; }
// The same place behind the little pictures: the far shore and the sea, pale, without the lighthouse.
function shore(x, w, h, at) { const i = img.bay, k = i.width / 2571, tall = 420 * k, wide = tall * w / h; x.globalAlpha = .8; x.drawImage(i, 330 * k, 723 * k * .86 - tall * at, wide, tall, 0, 0, w, h); x.globalAlpha = 1; }
function paintTiles() {                      // painted once, in clear light
  const d = D(), who = WHO[d.cause];
  $$('#sheet canvas[data-road]').forEach(c => {
    const [w, h] = SCALE, x = c.getContext('2d'); x.setTransform(3, 0, 0, 3, 0, 0); sky0(x, w, h); shore(x, w, h, .64);
    const flat = document.createElement('canvas'); flat.width = w * 3; flat.height = 390; const f = flat.getContext('2d', { willReadFrequently: true }), l = near(0, 22, w / 2, 30, { w, h: 130, tower: 3 });
    const lay = draw => { f.setTransform(3, 0, 0, 3, 0, 0); f.clearRect(0, 0, w, 130); draw(); for (let X = 0; X < w * 3; X++) x.drawImage(flat, X, 0, 1, 390, X / 3, bend(X / 3) - 30, .4, 130); };
    lay(() => strip(f, l, 'path', 'clear', 60)); const px = (SLOPES.indexOf(d.tier) + .5) * w / 4; small(x, who, TINY[who], px, bend(px));
    f.setTransform(3, 0, 0, 3, 0, 0); f.clearRect(0, 0, w, 130); paintGrass(f, l, { sky: 'clear' }, 60); let low = 389; const px4 = y => f.getImageData(w * 1.5, y, 1, 1).data; while (low > 0 && px4(low)[3] < 250) low--; const deep = f.getImageData(0, low - 12, w * 3, 8).data, sum = [0, 0, 0]; for (let i = 0; i < deep.length; i += 4) for (let j = 0; j < 3; j++) sum[j] += deep[i + j];
    x.fillStyle = `rgb(${sum.map(v => Math.round(v / (deep.length / 4))).join()})`; x.beginPath(); x.moveTo(0, h); for (let X = 0; X <= w; X++) x.lineTo(X, bend(X) + low / 3 - 34); x.lineTo(w, h); x.fill();
    lay(() => paintGrass(f, l, { sky: 'clear' }, 60));
  });
  $$('#sheet canvas[data-mini]').forEach(c => {   // Details: Home in miniature
    const w = c.width / 3, h = c.height / 3, x = c.getContext('2d', { willReadFrequently: true }); x.setTransform(3, 0, 0, 3, 0, 0); sky0(x, w, h); shore(x, w, h, .72); const l = near(DEGS[d.tier], 21, w / 2, h * .74, { w, h, tower: 3 });
    strip(x, l, 'path', 'clear', 60); small(x, who, TINY[who] * .84, ...l.stand); paintGrass(x, l, { sky: 'clear' }, 60);
  });
}

const BODY = { child: ['child-walk-0', 6, 42], middle: ['middle-walk-0', 20, 55], old: ['old-walk-0', 24, 52] };
function paintBodies() {                     // the person of each day, whole, on that night's bar: the kid small, the old one with a cane
  $$('#sheet canvas[data-body]').forEach(c => {
    const [key, n, tall] = BODY[c.dataset.body], k = CLIPS[key], x = c.getContext('2d'), s = tall * 3 / (k.oy + 6); x.imageSmoothingQuality = 'high';
    x.drawImage(img[key], (n % k.cols) * k.w, Math.floor(n / k.cols) * k.h, k.w, k.h, 67 - k.ox * s, 171 - k.oy * s, k.w * s, k.h * s);
  });
}

// ---------- the pieces of a page
const view = (name, over = '') => `<div class="view"><canvas id="view" width="${VW * 2}" height="${VH * 2}"></canvas><div class="vt"><b>${name}</b>${S.mode === 'own' ? '' : `<span class="stamp">${W.sample}</span>`}<button data-close aria-label="${W.close}">${ic('close')}</button></div>${over}</div>`;
const say = (x, y) => `<h3>${clause(x)}</h3>${y ? `<p class="lead">${y}</p>` : ''}`;
const todo = x => `<p class="do">${x}</p>`, is = x => `<p class="is">${x}</p>`;
const fold = (x, parts = '') => `<div class="card fold"><button class="r how" data-fold aria-expanded="false">${W.numbers}${ic('chevron')}</button><p>${x}</p>${parts && `<div class="parts">${parts}</div>`}</div>`;
const scale = d => `<div class="scale"><canvas data-road width="894" height="312" role="img" aria-label="${W.tier[d.tier]}"></canvas>${SLOPES.map(k => `<b class="${k === d.tier ? 'on' : ''}">${W.tier[k]}</b>`).join('')}</div>`;
const row = (name, value, usual) => `<div class="vs"><span>${name}</span><b>${value}${usual ? `<small>${GO.you.usually(usual)}</small>` : ''}</b></div>`;
const hours = x => { const [a, b] = x.split('h '); return +a + (parseInt(b) || 0) / 60; }, count = x => +x.replace(',', ''), whole = x => x.replace(' ', '\u00a0');   // a length of time never breaks over two lines

const off = d => d.cause === 'sleptLess' && (d.tier === 'good' || d.tier === 'normal');   // he looks old today for one short night, and the week says nothing of it: no page asks for a full day
const PAGES = {
  hill(d) {
    const g = GO.hill, n = NIGHTS[d.tier], hi = Math.max(8, ...n) + 2, lo = Math.min(-8, ...n) - 2, y = v => 10 + (hi - v) / (hi - lo) * 82, x = i => 26 + i * 45, days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const chart = `<div class="r sub">${g.nights}<span class="key band"><i></i>${g.usual}</span></div><svg viewBox="0 0 318 122" width="100%" role="img" aria-label="${g.nights}"><rect x="0" y="${y(6.5)}" width="318" height="${y(-6.5) - y(6.5)}" rx="4" fill="#dfe6f3"/>
        <path d="M${n.map((v, i) => x(i) + ' ' + y(v)).join('L')}" fill="none" stroke="#34498a" stroke-width="2" stroke-linejoin="round" opacity=".45"/>${n.map((v, i) => `<circle cx="${x(i)}" cy="${y(v)}" r="${i === 6 ? 5.2 : 3.8}" fill="#34498a"/>`).join('')}${days.map((k, i) => i === 6 ? `<text x="318" y="119" text-anchor="end" font-size="12.5" fill="#34498a">${g.last}</text>` : `<text x="${x(i)}" y="119" text-anchor="middle" font-size="12.5" fill="#4d5566">${k}</text>`).join('')}</svg>`;
    return view(W.names.hill) + say(g.say[d.tier], g.line[d.tier]) + `<div class="in">${todo(g.todo[off(d) ? 'off' : d.tier])}<div class="card"><div class="r">${g.title}</div>${scale(d)}</div>${is(g.is)}${fold(g.how, row(g.rows[0], HRV[d.tier][0]) + row(g.rows[1], '50 to 56 ms') + row(g.rows[2], HRV[d.tier][1]) + chart)}</div>`;
  },
  sky(d) {
    const g = GO.sky, s = spans(d), next = s[1], key = d.level === 'high' ? 'high' : d.level === 'low' ? 'low' : next[0] === 'high' ? 'rises' : off(d) || d.tier === 'low' || d.tier === 'vlow' ? 'easy' : 'drops';
    const over = `<div class="day n${s.length}">${s.map(([k, t]) => `<span><small>${t}</small><b>${W.hub.energy[k]}</b></span>`).join('')}</div>`;
    return view(W.names.sky, over) + say(`${W.hub.energy[d.level]} now`) + `<div class="in">${todo(g.todo[key](d.until))}${is(g.is(whole(d.slept), whole(g.woke)))}${fold(g.how, row(g.rows[0], d.slept, W.hub.usual) + row(g.rows[1], g.woke))}</div>`;
  },
  you(d) {
    const g = GO.you, who = ['middle', 'middle', 'child', 'old', 'middle', 'middle', WHO[d.cause]], slept = ['7h 40m', '7h 20m', '8h 45m', '5h 40m', '7h 35m', '7h 10m', d.slept], c = S.chosen, h = W.hub, u = hours(h.usual), px = v => (v - 4) * 12.5;
    return view(W.names.you) + say(W.you[d.cause], g.line(d.slept, h.usual)) + `<div class="in">${todo(g.todo[d.cause])}
      <div class="card"><div class="r">${g.nights}<span class="key"><i></i>${g.usual}</span></div><div class="nights"><i class="mean" style="bottom:${px(u) + 22}px"></i>${who.map((k, i) => `<button data-choose="${i}" aria-pressed="${c === i}" aria-label="${g.names[i]}: ${slept[i]}, ${g.day[k]}"><canvas width="135" height="174" data-body="${k}"></canvas><b style="height:${px(hours(slept[i]))}px"></b>${i === 6 ? h.today : h.wk[i]}</button>`).join('')}</div><p class="fine why">${c != null ? `${g.names[c]}: ${slept[c]} asleep, ${g.day[who[c]]}` : g.is}</p></div>${fold(g.how, row(g.rows[0], g.beat[WHO[d.cause]], '54 bpm') + row(g.rows[1], d.slept, h.usual) + row(g.rows[2], d.steps[2], '5,800'))}</div>`;
  },
  steps(d) {
    const g = GO.steps, a = count(d.steps[0]), b = count(d.steps[1]), y = v => 128 - v / 9000 * 112, walk = d.day.includes('walk'), at = v => (v / 8000 * 100).toFixed(1);
    const bar = `<div class="way"><i style="width:${at(b)}%"></i><u style="width:${at(a)}%"></u></div><div class="ends3"><span style="left:0">0</span><span style="left:${at(b)}%">${d.steps[1]}<small>${g.bed}</small></span><span style="left:100%">8,000<small>${g.goal}</small></span></div>`;
    const curve = `<svg viewBox="0 0 318 150" width="100%" role="img" aria-label="${W.hub.steps}"><path d="M0 ${y(8000)}H318" stroke="#4d5566" stroke-width="1.3" stroke-dasharray="4 4"/><text x="0" y="${y(8000) + 15}" font-size="13" fill="#4d5566">${g.goal} 8,000</text><path d="M0 128H318" stroke="#d9cfb6"/>
      <path d="M0 128C30 126 34 ${y(a * .55)} 62 ${y(a * .62)}S88 ${y(a)} 104 ${y(a)}V128Z" fill="#dfe6f3"/><path d="M0 128C30 126 34 ${y(a * .55)} 62 ${y(a * .62)}S88 ${y(a)} 104 ${y(a)}" fill="none" stroke="#34498a" stroke-width="2.6" stroke-linecap="round"/><path d="M104 ${y(a)}L306 ${y(b)}" stroke="#34498a" stroke-width="2" stroke-dasharray="1 6" stroke-linecap="round"/><circle cx="104" cy="${y(a)}" r="5" fill="#34498a"/><text x="312" y="${y(b) - 9}" text-anchor="end" font-size="15" fill="#34498a">${d.steps[1]}</text><text x="104" y="146" text-anchor="middle" font-size="12.5" fill="#4d5566">${g.now}</text><text x="318" y="146" text-anchor="end" font-size="12.5" fill="#4d5566">${g.bed}</text></svg>`;
    return view(W.hub.steps) + say(g.say(d.steps[0]), g.line(d.steps[1])) + `<div class="in">${todo(walk ? `${d.day} and you’ll reach your goal.` : g.easy)}<div class="card">${bar}</div>${fold(g.how, curve)}</div>`;
  },
};
