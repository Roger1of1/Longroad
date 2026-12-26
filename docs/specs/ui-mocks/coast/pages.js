// The pages behind the picture. Each one opens on the part that was touched, close up and alive; then the answer in a sentence, what to
// do with it, the picture's own scale (the four roads, the three ages, the day's skies), what it comes from, and the method, folded.
const NOW = '10:30 AM';
const GO = {                                 // the words of the pages; Home's answers without their first clause where they are the same
  hill: { say: { good: 'Your body is well rested', normal: 'Your body is rested as usual', low: 'Your body needs more rest', vlow: 'Your body needs a real rest' },
    todo: { good: 'A good day for something demanding.', normal: 'A normal day. Do what you planned.', low: 'Take it easy today. Leave hard exercise for another day.', vlow: 'Rest today, and keep tomorrow light.' },
    nights: 'Recovery, night by night', last: 'Last night', usual: 'Your usual', moves: 'Recovery is how rested your heart is while you sleep. Short nights, stress and hard exercise pull it down. It isn’t a health check.',
    how: 'While you sleep, your watch measures the small changes in time between heartbeats (heart rate variability). A relaxed heart changes more. We compare your last 7 nights with your own past 4 weeks. The road only changes after a clear, lasting shift, so it won’t flip day to day.' },
  sky: { from: 'What it comes from', slept: 'Slept', awake: 'Awake since', at: t => `From ${t}`,
    todo: { high: t => `Do the hardest thing before ${t}.`, rises: t => `Save the hardest thing for after ${t}.`, drops: t => `Do what matters before ${t}, then keep it light.`, low: t => `Keep to easy tasks until about ${t}, or rest.` },
    how: 'A forecast from how long you’ve been awake, last night’s sleep, your body clock’s afternoon dip, recent exercise and the sleep you’ve missed lately. It learns from your answers to “And your energy?”.' },
  you: { line: (t, u) => `${t} asleep, usually ${u}`, usually: x => `usually ${x}`, usual: 'Your usual', nights: 'How long you slept',
    rule: 'A long night makes you a kid. A short one makes you old.', day: { child: 'you slept longer', old: 'you slept less', middle: 'you slept as usual' }, names: ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Today'],
    how: 'Your heart while you slept counts most, then how long you slept, then yesterday’s steps. Each is compared with your own usual, never with your birthday or other people. It’s set each morning and kept all day. Body age is something else: it moves over months.',
    beat: { child: 52, middle: 54, old: 58 }, parts: ['Heart rate asleep', 'Slept', 'Steps yesterday'] },
  steps: { say: n => `${n} steps so far`, line: n => `On pace for about ${n}, goal 8,000`, goal: 'Goal 8,000', pace: 'at today’s pace', how: 'The dashed line is where today’s pace leads by bedtime.' },
};
const NIGHTS = { good: [3, 6, 8, 10, 11, 12, 13], normal: [2, -3, 4, -1, 1, -4, 1], low: [-4, -7, -10, -13, -15, -17, -18], vlow: [-12, -15, -20, -22, -24, -26, -28] };
const LATER = { high: ['high', 'mid', 'low'], mid: ['mid', 'high', 'low'], low: ['low', 'mid'] }, LEVEL_SKY = { high: 'clear', mid: 'cloudy', low: 'rain' };
const spans = d => { const s = d.drops ? ['mid', 'low'] : LATER[d.level], t = ['Now', GO.sky.at(d.until), GO.sky.at('8:30 PM')]; return s.map((k, i) => [k, t[i]]); };

// ---------- the pictures
const VW = 402, VH = 196;
function near(deg, child, x, y, o = {}) {    // the same painter, closer: a child `child` points tall, standing at (x, y)
  const u = child / 196 * .874, l = road({ w: o.w || VW, h: o.h || VH, deg, child, base: y, x0: x, x1: x, top: 0, sky: o.sky || [-200, 0], size: o.size || 30, turn: 1e4, k: child / 196 * UNIT, u, bay: y - 737 * u, tower: o.tower ?? .87 });
  l.stand = [x, y]; l.coast = true; l.seed = o.seed || 0; return l;
}
const FACE = { child: 226, middle: 262, old: 252 };
const VIEWS = {
  hill: d => near(d.deg, 104, d.deg > 12 ? 92 : 112, { '-6': 138, 0: 152, 11: 168, 18: 176 }[d.deg], { sky: [322, 40], size: 21, tower: .64 }),
  you: d => d.blink ? near(d.deg, 170, 186, 186) : near(d.deg, 196, 196, FACE[WHO[d.cause]]),
  sky: d => near(0, 112, -400, 268, { tower: .9 }),
  steps: d => VIEWS.hill(d),
};
let V = null;
function mountView(what) {
  const c = $('#view'); V = null; if (!c || !VIEWS[what]) return;
  const x = c.getContext('2d'); x.setTransform(2, 0, 0, 2, 0, 0); V = { what, d: D(), l: VIEWS[what](D()), x }; paintView(true);
}
function paintView(first) {
  if (!V) return; const { what, d, l, x } = V;
  if (what === 'sky') paintDay(x, l, d, first);
  else { const w = trip(l, d, now); paintCoast(x, l, d, w); if (what !== 'you') paintSky(x, l, d, d.u, 1, now); paintFigure(x, l, d, now); paintGrass(x, l, d, w); }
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
function paintTiles() {                      // the scale: the four roads in today's light, painted once
  $$('#sheet canvas[data-tile]').forEach(c => {
    const key = c.dataset.tile, d = D(), w = c.width / 3, h = c.height / 3, x = c.getContext('2d', { willReadFrequently: true }); x.setTransform(3, 0, 0, 3, 0, 0);
    const l = near(DEGS[key], 48, w * .5, h * .5, { w, h, tower: 3 }), air = x.createLinearGradient(0, 0, 0, h); air.addColorStop(0, '#dfe6ee'); air.addColorStop(1, '#f1efe6');
    x.fillStyle = air; x.fillRect(0, 0, w, h); strip(x, l, 'path', d.sky, 60); paintGrass(x, l, d, 60);   // the road alone against the air: its lean is all there is to see
    if (!c.parentNode.classList.contains('on')) { x.fillStyle = 'rgba(252,249,241,.2)'; x.fillRect(0, 0, w, h); }
  });
}

const BODY = { child: ['child-walk-0', 6, 31], middle: ['middle-walk-0', 20, 41], old: ['old-walk-0', 24, 39] };
function paintBodies() {                     // the person of each day, whole, on that night's bar: the kid small, the old one with a cane
  $$('#sheet canvas[data-body]').forEach(c => {
    const [key, n, tall] = BODY[c.dataset.body], k = CLIPS[key], x = c.getContext('2d'), s = tall * 3 / (k.oy + 6); x.imageSmoothingQuality = 'high';
    x.drawImage(img[key], (n % k.cols) * k.w, Math.floor(n / k.cols) * k.h, k.w, k.h, 63 - k.ox * s, 123 - k.oy * s, k.w * s, k.h * s);
  });
}

// ---------- the pieces of a page
const view = (name, over = '') => `<div class="view"><canvas id="view" width="${VW * 2}" height="${VH * 2}"></canvas><div class="vt"><b>${name}</b><button data-close aria-label="${W.close}">${ic('close')}</button></div>${over}</div>`;
const say = (x, y) => `<h3>${clause(x)}</h3>${y ? `<p class="lead">${y}</p>` : ''}`;
const todo = x => `<p class="do">${x}</p>`;
const fold = (x, parts = '') => `<div class="card fold"><button class="r how" data-fold>${W.page.how}${ic('chevron')}</button><p>${x}</p>${parts && `<div class="parts">${parts}</div>`}</div>`;
const scale = (keys, words, on, w, h) => `<div class="scale n${keys.length}">${keys.map(k => `<span class="${k === on ? 'on' : ''}"><canvas data-tile="${k}" width="${w * 3}" height="${h * 3}"></canvas><b>${words[k]}<small>${W.lean[k]}</small></b></span>`).join('')}</div>`;
function meter(value, usual, a, b) {         // the bar is his, the mark is his usual
  const top = Math.max(a, b) * 1.12; return `<i class="meter"><u style="width:${(a / top * 100).toFixed(1)}%"></u><s style="left:${(b / top * 100).toFixed(1)}%"></s></i>`;
}
const row = (name, value, usual, a, b) => `<div class="vs"><span>${name}</span><b>${value}${usual ? `<small>${GO.you.usually(usual)}</small>` : ''}</b>${a == null ? '' : meter(value, usual, a, b)}</div>`;
const hours = x => { const [a, b] = x.split(' h '); return +a + (+b || 0) / 60; }, count = x => +x.replace(',', '');

const PAGES = {
  hill(d) {
    const g = GO.hill, n = NIGHTS[d.tier], hi = Math.max(8, ...n) + 2, lo = Math.min(-8, ...n) - 2, y = v => 10 + (hi - v) / (hi - lo) * 82, x = i => 26 + i * 45, days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return view(W.names.hill) + say(g.say[d.tier], W.week[d.tier]) + `<div class="in">${todo(g.todo[d.tier])}
      <div class="card">${scale(['good', 'normal', 'low', 'vlow'], W.tier, d.tier, 72, 54)}</div>
      <div class="card"><div class="r">${g.nights}</div><svg viewBox="0 0 318 122" width="100%" role="img" aria-label="${g.nights}"><rect x="0" y="${y(6.5)}" width="318" height="${y(-6.5) - y(6.5)}" rx="4" fill="#dfe6f3"/><text x="312" y="${y(0) + 4.5}" text-anchor="end" font-size="13" fill="#4d5566">${g.usual}</text>
        <path d="M${n.map((v, i) => x(i) + ' ' + y(v)).join('L')}" fill="none" stroke="#34498a" stroke-width="2" stroke-linejoin="round" opacity=".45"/>${n.map((v, i) => `<circle cx="${x(i)}" cy="${y(v)}" r="${i === 6 ? 5.2 : 3.8}" fill="#34498a"/>`).join('')}${days.map((k, i) => i === 6 ? `<text x="318" y="119" text-anchor="end" font-size="12.5" fill="#34498a">${g.last}</text>` : `<text x="${x(i)}" y="119" text-anchor="middle" font-size="12.5" fill="#4d5566">${k}</text>`).join('')}</svg><p class="fine">${g.moves}</p></div>${fold(g.how)}</div>`;
  },
  sky(d) {
    const g = GO.sky, s = spans(d), next = s[1], key = d.level === 'high' ? 'high' : d.level === 'low' ? 'low' : next[0] === 'high' ? 'rises' : 'drops';
    const over = `<div class="day n${s.length}">${s.map(([k, t]) => `<span><small>${t}</small><b>${W.level[k]}</b></span>`).join('')}</div>`;
    return view(W.names.sky, over) + say(`${W.hub.energy[d.level]} now`, W.hub.until(d.until)) + `<div class="in">${todo(g.todo[key](d.until))}
      <div class="card"><div class="r">${g.from}</div>${row(g.slept, d.slept, W.hub.usual, hours(d.slept), hours(W.hub.usual))}${row(g.awake, '6:40 AM')}</div>${fold(g.how)}</div>`;
  },
  you(d) {
    const g = GO.you, who = ['middle', 'middle', 'child', 'old', 'middle', 'middle', WHO[d.cause]], slept = ['7 h 40', '7 h 20', '8 h 45', '5 h 40', '7 h 35', '7 h 10', d.slept], c = S.chosen, h = W.hub, u = hours(h.usual), px = v => v * 11;
    return view(W.names.you) + say(W.you[d.cause], g.line(d.slept, h.usual)) + `<div class="in">${todo(W.page.advice[d.cause])}
      <div class="card"><div class="r">${g.nights}<span class="key"><i></i>${g.usual}</span></div><div class="nights"><i class="mean" style="bottom:${px(u) + 22}px"></i>${who.map((k, i) => `<button data-choose="${i}" aria-pressed="${c === i}" aria-label="${g.names[i]}: ${slept[i]}, ${g.day[k]}"><canvas width="126" height="126" data-body="${k}"></canvas><b style="height:${px(hours(slept[i]))}px">${slept[i].replace(' h ', 'h')}</b>${i === 6 ? h.today : h.wk[i]}</button>`).join('')}</div><p class="fine why">${c != null ? `${g.names[c]}: ${g.day[who[c]]}` : g.rule}</p></div>${fold(g.how, row(g.parts[0], g.beat[WHO[d.cause]], 54) + row(g.parts[1], d.slept, h.usual) + row(g.parts[2], d.steps[2], '5,800'))}</div>`;
  },
  steps(d) {
    const g = GO.steps, a = count(d.steps[0]), b = count(d.steps[1]), y = v => 128 - v / 9000 * 112, walk = d.day.includes('walk');
    return view(W.hub.steps) + say(g.say(d.steps[0]), g.line(d.steps[1])) + `<div class="in">${walk ? todo(`${d.day}. ${d.more}.`) : ''}<div class="card"><svg viewBox="0 0 318 150" width="100%" role="img" aria-label="${W.hub.steps}">
      <path d="M0 ${y(8000)}H318" stroke="#4d5566" stroke-width="1.3" stroke-dasharray="4 4"/><text x="0" y="${y(8000) + 15}" font-size="13" fill="#4d5566">${g.goal}</text><path d="M0 128H318" stroke="#d9cfb6"/>
      <path d="M0 128C30 126 34 ${y(a * .55)} 62 ${y(a * .62)}S88 ${y(a)} 104 ${y(a)}V128Z" fill="#dfe6f3"/><path d="M0 128C30 126 34 ${y(a * .55)} 62 ${y(a * .62)}S88 ${y(a)} 104 ${y(a)}" fill="none" stroke="#34498a" stroke-width="2.6" stroke-linecap="round"/><path d="M104 ${y(a)}L306 ${y(b)}" stroke="#34498a" stroke-width="2" stroke-dasharray="1 6" stroke-linecap="round"/><circle cx="104" cy="${y(a)}" r="5" fill="#34498a"/>
      <text x="312" y="${y(b) - 9}" text-anchor="end" font-size="15" fill="#34498a">${d.steps[1]}</text><text x="312" y="${y(b) + 37}" text-anchor="end" font-size="13" fill="#4d5566">${g.pace}</text><text x="104" y="146" text-anchor="middle" font-size="12.5" fill="#4d5566">Now</text><text x="318" y="146" text-anchor="end" font-size="12.5" fill="#4d5566">Bedtime</text></svg></div>${fold(g.how)}</div>`;
  },
};
