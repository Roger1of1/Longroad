// The preview: one phone, four views, every tap answered. The picture is painted by scene.js, the words are words.js.
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
// mode: first (the first screen), looking (the sample as Home), waiting (one's own day is on its way), own, how ("How it works" in Settings)
const S = { part: 'hill', tab: 'first', day: 'rested', mode: 'first', moved: false, touched: false, old: false, taps: 0, focus: null, sitAt: null, reminded: false, feel: null, energy: null, said: null, unwell: false, age: true, pm: false };
const D = () => S.pm ? { ...DAYS[S.day], ...PM[S.day] } : DAYS[S.day], ic = n => `<i class="ic" style="--m:url(icons/${n}.svg)"></i>`;
const SKY_ICON = { clear: 'weather-clear', cloudy: 'weather-cloudy', rain: 'weather-rain' };
const TIER_ICON = { good: 'tier-downhill', normal: 'tier-flat', low: 'tier-uphill', vlow: 'tier-steep' };
const WHO = { sleptMore: 'child', usual: 'middle', sleptLess: 'old' };
// A sentence of two clauses: one line if it fits, else broken after the clause if both parts fit, else wrapped as it falls.
const ruler = document.createElement('canvas').getContext('2d');
function wide(x) { ruler.font = '500 30px Aleg, sans-serif'; return ruler.measureText(x).width; }
function clause(x) {
  if (wide(x) <= 356) return x;
  for (const k of ['. ', ', ']) { const at = x.indexOf(k); if (at > 0) { const a = x.slice(0, at + k.length).trimEnd(), b = x.slice(at + k.length); if (wide(a) <= 356 && wide(b) <= 356) return a + '<br>' + b; } }
  return x;
}
// The marks in Details are the picture's own parts: its sky and his head (the road is painted: paintTiles).
const MARK = {
  sky: d => `<i class="mk s-${d.sky}"></i>`,
  you: d => `<canvas class="mk" width="84" height="84" data-head="${WHO[d.cause]}"></canvas>`,
};
const clock = () => S.pm ? '3:10 PM' : W.now;
// A day's own stretch and the walk after it (the app's walk rhythm table), and the clock when the stretch ends.
const RHYTHM = { good: [50, 5], normal: [40, 5], low: [30, 10], vlow: [25, 10] };
const until = m => { const t = (S.pm ? 15 * 60 + 10 : 10 * 60 + 30) + m, h = Math.floor(t / 60); return `${(h + 11) % 12 + 1}:${String(t % 60).padStart(2, '0')} ${h < 12 ? 'AM' : 'PM'}`; };
let L = null, now = 0, waitAt = -99;
const phone = $('#phone'), still = $('#still').getContext('2d'), live = $('#live').getContext('2d'), veil = $('#veil');
[still, live, veil.getContext('2d')].forEach(c => c.scale(2, 2));

// ---------- the words over and under the picture
const pageOf = (about, d) => about === 'day' ? (easy(d) ? 'hill' : 'steps') : about;
const FOOT = 767;                          // the top of the card with the two buttons
function drawHome() {
  const d = D(), m = S.mode, own = m === 'own', how = m === 'how', day = W.days[d.say]; let title, sub = '', why = '';
  const quiet = own && S.focus == null;     // an ordinary day says nothing: date, one mark, the picture, the bar, the notebook
  if (S.focus != null) { title = W.focusing.say(until(RHYTHM[d.tier][0])); sub = W.focusing.sub(RHYTHM[d.tier][1]); if (!S.reminded) why = `<button data-remind>${W.focusing.remind}${ic('chevron')}</button>`; }
  else if (m === 'waiting') title = W.drawing;
  else if (how && S.moved) { title = clause(day.say); sub = day.sub; }
  else if (how || m === 'first') [title, sub] = W.first;
  else if (!quiet) title = d.day;
  const row = S.focus != null
    ? `<div class="cells session" role="group"><span><small>${W.focusing.name}</small><b>${W.focusing.since(clock())}</b></span>${PAGE}</div>`
    : how ? `<p class="prompt">${W.prompt}</p><div class="cells pickday" role="group">${['rested', 'usual', 'worn'].map(k => `<button data-day="${k}" aria-pressed="${S.day === k}">${W.days[k].cell}</button>`).join('')}</div>` : '';
  const wait = m === 'waiting', two = S.focus != null ? `<button class="main wide" data-focus><i class="stop"></i>${W.focusing.end}</button>`
    : how ? `<button class="wide" data-go="home">${W.close}</button>`
    : `<button class="fill${m === 'first' ? '' : ' wide'}" data-go="health">${W.use}</button>${m === 'first' ? `<button data-go="look">${W.look}</button>` : ''}`;
  const r = skyRect(L, d.u), y0 = L.line[0][1], y1 = L.line.at(-1)[1], top = L.hillTop, low = Math.max(y0, y1), bare = quiet || wait, floor = bare ? 874 : FOOT, mid = bare ? 812 : (low + FOOT) / 2, tip = !S.touched && !how && !wait && S.focus == null, grip = m !== 'first' && !how && !wait;
  $('#home').innerHTML = `
    ${how ? '' : `<button class="hit" data-ask="hill" aria-label="${W.names.hill}" style="inset:${top}px 0 auto;height:${floor - top}px;clip-path:polygon(0 ${y0 - top + 4}px,100% ${y1 - top + 4}px,100% 100%,0 100%)"></button>
    <button class="hit" data-ask="sky" aria-label="${W.names.sky}" style="left:${r[0] - 14}px;top:${r[1] - 14}px;width:${r[2] + 28}px;height:${r[3] + 28}px"></button>
    <button class="hit" data-ask="you" aria-label="${W.names.you}" style="${box(figureRect(L, d))}"></button>`}
    <div class="head"><span class="date">${own ? d.date : `<span class="stamp">${W.sample}</span>`}</span>
      ${grip ? `<button data-go="details" aria-label="${W.details}">${ic('page')}</button>` : ''}</div>
    ${quiet ? `<button class="note" data-open="feel" aria-label="${W.feel}">${ic('check-in')}</button>` : `<div class="say"><h2>${title}</h2>${sub ? `<p>${sub}</p>` : ''}${why}${m === 'waiting' ? '<div class="prog"><i></i></div>' : ''}</div>`}
    ${grip ? `<button class="grab" data-go="details" aria-label="${W.details}" style="top:${mid - (tip && !bare ? 30 : 18)}px"><i></i></button>` : ''}
    ${tip ? `<p class="tip${grip ? '' : ' big'}" style="top:${bare ? mid - 42 : grip ? mid - 3 : mid - 9}px">${W.tip}</p>` : ''}
    ${bare ? '' : `<div class="foot">${row}<div class="two">${two}</div></div>`}`;
  phone.className = 'phone' + (S.old && S.tab !== 'widget' ? ' old' : '');
  phone.dataset.tab = S.tab; phone.classList.toggle('quiet', bare);
}
const box = ([x, y, w, h]) => `left:${x + w * .12}px;top:${y}px;width:${w * .76}px;height:${h}px`;

// The page that fills (Sources/AppPresentation/Focus/ReadingPage.swift: 270 x 62, four lines, seed 11).
const WORDS = (() => {
  let s = 11; const next = () => ((s = s * 16807 % 2147483647) - 1) / 2147483646, out = [];
  for (let l = 0; l < 4; l++) { let x = l ? 0 : 12; const end = l === 3 ? 248 * .62 : 248; while (x < end - 4) { let w = 4 + Math.round(next() * 20); if (x + w > end) w = end - x; if (w > 2) out.push([l, x, w]); x += w + 3.5; } }
  return out;
})();
const PAGE = `<svg class="pg" viewBox="0 0 270 62" aria-hidden="true"><path d="M.5 .5H257.5L269.5 12.5V61.5H.5ZM257.5 .5V12.5H269.5" fill="none" stroke="#d9cfb6" stroke-width="1.4"/><path d="M11 18.5H259M11 30.5H259M11 42.5H259M11 54.5H259" stroke="#d9cfb6" stroke-width="1.4"/><path id="ink" stroke="#4d5566" stroke-opacity=".55" stroke-width="3.4" stroke-linecap="round" fill="none"/><path id="pen" stroke="#34498a" stroke-width="2.4" stroke-linecap="round"/></svg>`;
function write(part) {                     // `part` of the page is written, 0 to 1
  const ink = $('#ink'); if (!ink) return; let left = WORDS.reduce((a, w) => a + w[2], 0) * Math.min(part, 1), d = '', pen = [0, 12];
  for (const [l, x, w] of WORDS) { if (left <= 0) break; const k = Math.min(w, left); left -= w; const y = 14.4 + l * 12; d += `M${12.7 + x} ${y}h${Math.max(k - 3.4, .1)}`; pen = [l, x + k]; }
  ink.setAttribute('d', d); $('#pen').setAttribute('d', `M${13 + pen[1]} ${9.5 + pen[0] * 12}v10`);
}

// ---------- the days: the picture dissolves in 0.35 s, the sky's piece grows in
function setDay(key, soft = true) {
  if (soft) {
    const v = veil.getContext('2d'); v.clearRect(0, 0, 402, 874);
    v.drawImage($('#still'), 0, 0, 402, 874); v.drawImage($('#live'), 0, 0, 402, 874);
    veil.style.transition = 'none'; veil.style.opacity = 1; veil.offsetWidth; veil.style.transition = 'opacity .35s'; veil.style.opacity = 0;
  }
  const way = L ? come() : 0; S.focus = S.sitAt = null; S.day = key; S.dayAt = now; L = HOME(402, 874, D().deg); L.stand = ground(L, D().u); L.coast = true; S.way = way - trip(L, D(), now); paintCoast(still, L, D(), way); painted = way;
}
// How far he has come, all days together: the coast goes on where it was when the day changes.
let painted = null;
const come = () => (S.way || 0) + trip(L, D(), now, S.sitAt);
function ask(about) { S.touched = true; drawHome(); open(pageOf(about, D())); }   // one touch opens the page
document.addEventListener('click', e => {
  const b = e.target.closest('button'); if (!b) return;
  const d = b.dataset;
  if (d.tab) go(d.tab);
  else if (d.show !== undefined) { document.body.classList.toggle('show'); fit(); go(S.tab); scrollTo(0, 0); }   // the phone alone, from its start, to hand to somebody
  else if (d.flip !== undefined) { S.old = !S.old; render(); }
  else if (d.part) { S.part = d.part; S.old = false; go('page'); }
  else if (d.hour) { S.pm = d.hour === '1'; S.taps = 0; S.old = false; render(); }
  else if (d.pick) { setDay(d.pick); S.taps = 0; closeSheet(); S.old = false; render(); }
  else if (d.day) { S.moved = true; setDay(d.day); drawHome(); }
  else if (d.ask) ask(d.ask);
  else if (d.focus !== undefined) { closeSheet(); toggleFocus(); }
  else if (d.remind !== undefined) { S.reminded = true; drawHome(); }
  else if (d.feel) { S.feel = +d.feel; sheetFeel(); setTimeout(closeSheet, 420); }
  else if (d.level) { S.energy = S.energy === +d.level ? null : +d.level; sheetFeel(); }
  else if (d.unwell !== undefined) { S.unwell = !S.unwell; sheetFeel(); }
  else if (d.save !== undefined) { S.said = S.energy; closeSheet(); drawHome(); }
  else if (d.age !== undefined) { S.age = !S.age; open('settings'); }
  else if (d.fold !== undefined) b.setAttribute('aria-expanded', b.parentNode.classList.toggle('open'));
  else if (d.choose) { S.chosen = S.chosen === +d.choose ? null : +d.choose; const at = $('.scroll').scrollTop; open('you'); $('.scroll').scrollTop = at; }
  else if (d.open) open(d.open);
  else if (d.close !== undefined) closeSheet();
  else if (d.wid) touchWidget();
  else if (d.app) { const day = S.day; go('home'); setDay(day, false); render(); }
  else if (d.go === 'health') open('health');
  else if (d.go === 'look') { S.mode = 'looking'; drawHome(); }
  else if (d.go === 'how') { closeSheet(); S.back = [S.mode, S.day]; Object.assign(S, { mode: 'how', moved: false }); setDay('rested'); drawHome(); }
  else if (d.go === 'home') { S.mode = S.back[0]; setDay(S.back[1]); drawHome(); }
  else if (d.go === 'details') open('hub');
  else if (d.go === 'mine') { closeSheet(); S.mode = 'waiting'; waitAt = performance.now(); drawHome(); setTimeout(arrive, 5000); }
});
async function toggleFocus() {
  if (S.mode !== 'own') return;
  S.touched = true;
  if (S.focus != null) S.focus = null;     // he keeps his seat until the day changes; the app stands him up first
  else { S.focus = now; await seats; if (S.focus == null) return; const w = CLIPS[D().clip]; if (S.sitAt == null) S.sitAt = Math.ceil(now * w.fps / w.n) * w.n / w.fps; }
  drawHome();
}
function arrive() { if (S.mode !== 'waiting' || performance.now() - waitAt < 4900) return; Object.assign(S, { mode: 'own', touched: false }); setDay('less'); drawHome(); }
let seats = null;

// ---------- the pages
const top_ = (icon, name, stamp) => `<div class="top"><b>${name}<small>${stamp || ''}</small></b><button data-close aria-label="${W.close}">${ic('close')}</button></div>`;
function open(what) {
  const d = D(), h = W.hub; let html = '';
  if (what === 'health') {
    const x = W.health;
    $('#sheet').innerHTML = `<div class="health"><button class="bk" data-close aria-label="${W.back}">${ic('back')}</button><h2>${x.title}</h2><p>${x.lead}</p><div class="fold"><button class="row" data-fold>${x.row}${ic('chevron')}</button><p>${x.reads}</p></div><p class="fine">${x.fine}</p><button class="go" data-go="mine">${x.go}</button></div>`;
    return $('#sheet').classList.add('up');
  }
  if (what === 'feel') { sheetFeel(); return $('#sheet').classList.add('up'); }
  if (what === 'settings') {
    const s = W.set, row = (n, a = '') => `<button class="line" ${a}>${n}${ic('chevron')}</button>`;
    html = `<div class="top"><b>${W.settings}</b><button data-close aria-label="${W.close}">${ic('close')}</button></div><div class="in"><div class="card lines">${row(s.how, 'data-go="how"')}</div><div class="card lines"><button class="line" data-age role="switch" aria-checked="${S.age}">${s.age}<i class="tick ${S.age ? 'on' : ''}"></i></button></div></div>`;
  } else if (what === 'age') {
    const a = W.age, pts = [42.6, 42.1, 42.4, 41.4, 41.0, 41.2, 40.1, 39.5, 39.6, 38.4, 37.9, 37.1], y = v => 12 + (43.5 - v) * 12, x = i => 6 + i * 26.5;
    const chart = `<div class="r sub">${a.weeks}</div><svg viewBox="0 0 318 112" width="100%" role="img" aria-label="${a.weeks}"><line x1="0" x2="318" y1="${y(40)}" y2="${y(40)}" stroke="#4d5566" stroke-width="1.3" stroke-dasharray="4 4"/><text x="0" y="${y(40) + 15}" font-size="13" fill="#4d5566">${a.real} 40</text><path d="M${pts.map((v, i) => x(i) + ' ' + y(v)).join('L')}" fill="none" stroke="#34498a" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round"/><circle cx="${x(11)}" cy="${y(37.1)}" r="4.6" fill="#34498a"/></svg><div class="r ends"><span>${a.from}</span><span>${a.to}</span></div>`;
    html = top_('heart', a.name, a.stamp) + `<div class="in"><div class="card hero">${a.lead}<strong>37<small>${a.unit}</small></strong><span>${a.line}</span></div>${is(a.is)}${fold(a.how, `<div class="r sub">${a.what}</div>` + a.rows.map(r => row(...r)).join('') + chart)}</div>`;
  } else if (what === 'hub') {
    const card = (mark, name, time, title, sub, go) => `<button class="card part" data-open="${go}">${mark}<span><small>${name}${time ? ', ' + time : ''}</small><b>${title}</b><small>${sub}</small></span>${ic('chevron')}</button>`;
    const tile = (kind, inner = '') => `<i class="tl t-${kind}">${inner}</i>`;
    html = `<div class="top dated"><span class="date">${S.mode === 'own' ? d.date : `<span class="stamp">${W.sample}</span>`}</span><button data-open="settings" aria-label="${W.settings}">${ic('settings')}</button><button data-close aria-label="${W.close}">${ic('close')}</button></div><h3 class="today">${clause(d.day)}</h3><div class="in">` +
      card(tile('sky', MARK.sky(d)), W.names.sky, h.now, W.level[d.level], h.next(W.level[spans(d)[1][0]], d.until), 'sky') + card(tile('road', '<canvas width="168" height="168" data-mini></canvas>'), W.names.hill, h.week, W.tier[d.tier], h.against[d.tier], 'hill') +
      card(tile('you', `<canvas width="168" height="168" data-head="${WHO[d.cause]}"></canvas>`), W.night, '', `${d.slept} asleep`, h.asleep[d.cause], 'you') + card(tile('steps', ic('steps')), h.steps, h.day, d.steps[0], h.pace(d.steps[1]), 'steps') +
      (S.age ? card(tile('age', ic('heart')), W.age.name, h.weekly, '37', W.age.line, 'age') : '') + `<button class="line timer" data-focus>${ic('timer')}<span>${W.timer}</span>${ic('chevron')}</button></div>`;
  } else html = PAGES[what](d);
  $('#sheet').innerHTML = `<div class="paper ${what === 'hub' || what === 'settings' ? 'hub' : ''}"><div class="scroll">${html}</div></div>`;
  $$('#sheet canvas[data-head]').forEach(c => head(c, c.dataset.head));
  paintTiles(); paintBodies(); mountView(what); S.page = what;
  $('#sheet').classList.add('up');
}
function sheetFeel() {                     // five faces: a touch keeps the note and closes
  const f = W.feeling;
  $('#sheet').innerHTML = `<button class="dim" data-close aria-label="${W.close}"></button><div class="paper slip"><div class="slip-in"><b>${W.feel}</b>
    <div class="five" role="radiogroup">${f.words.map((w, i) => `<button data-feel="${i + 1}" role="radio" aria-checked="${S.feel === i + 1}">${ic('figure-rate-' + f.marks[i])}<span>${w}</span></button>`).join('')}</div>
    <button class="line quietline" data-unwell role="switch" aria-checked="${S.unwell}">${f.unwell}<i class="tick ${S.unwell ? 'on' : ''}"></i></button></div></div>`;
}
function closeSheet() { $('#sheet').classList.remove('up'); S.chosen = null; const was = V; setTimeout(() => { if (V === was) V = null; }, 420); if (S.tab === 'age' || S.tab === 'page') { const day = S.day; setTimeout(() => (S.tab === 'age' || S.tab === 'page') && !$('#sheet').classList.contains('up') && go('home', day), 420); } }
function head(c, who) {                    // a head from the app's own frames
  const key = { child: 'child-walk-0', middle: 'middle-walk-0', old: 'old-walk-0' }[who], x = c.getContext('2d'), [a, b, w] = { child: [84, 0, 84], middle: [58, 0, 84], old: [58, 0, 84] }[who];
  x.drawImage(img[key], a, b, w, w * c.height / c.width, 0, 0, c.width, c.height);
}

// ---------- the widget
// A picture without a word: he lives in it (life.js). A touch on him is answered by him, a touch beside him opens the app on that day.
const easy = d => d.day.startsWith('Take it easy');
function touchWidget() { S.taps++; touchHim(now); }
let WL = null;
function board() {
  const d = D(), k = S.old ? WIDGET_OLD : WIDGET; WL = { small: k.small(d.deg), medium: k.medium(d.deg) };
  const w = n => { const l = WL[n], b = figureRect(l, d); return `<div class="wid" style="width:${l.w}px;height:${l.h}px"><canvas data-w="${n}" width="${l.w * 3}" height="${l.h * 3}"></canvas>${S.old ? '' : `<button data-app="1" aria-label="Longroad"></button><button data-wid="1" aria-label="${W.names.you}" style="left:${b[0]}px;width:${b[2]}px"></button>`}</div>`; };
  const app = i => `<span class="app"><i></i>${W.apps[i]}</span>`;
  $('#board').innerHTML = `<div class="tile"><div>${w('small')}<div class="under">Longroad</div></div><div class="apps">${[0, 1, 2, 3].map(app).join('')}</div><div class="big">${w('medium')}<div class="under">Longroad</div></div></div><div class="apps last">${[4, 5, 6, 7].map(app).join('')}</div>`;
  $$('#board canvas').forEach(c => {
    const l = WL[c.dataset.w], x = c.getContext('2d'); x.scale(3, 3); const s = document.createElement('canvas'); s.width = c.width; s.height = c.height; const y = s.getContext('2d'); y.scale(3, 3);
    l.stand = ground(l, d.u); l.coast = !S.old; if (S.old) paintStill(y, l, d); c.still = s;
  });
}
function paintWidgets() {
  const d = D(), t = Math.floor(now * 10) / 10, alive = !S.old && (meet(d), lives(d)), one = alive ? live10(d, t) : null;   // a widget changes ten times a second
  $$('#board canvas').forEach(c => {
    const l = WL[c.dataset.w], x = c.getContext('2d'), way = one ? one.way * l.k : trip(l, d, t);
    if (S.old) { x.clearRect(0, 0, l.w, l.h); x.drawImage(c.still, 0, 0, l.w, l.h); } else paintCoast(x, l, d, way);
    paintSky(x, l, d, d.u, 1, now); if (one) drawHim(x, l, d, one.key, one.c, one.f, one.low); else paintFigure(x, l, d, S.old ? 0 : t);
    if (!S.old) { paintGrass(x, l, d, way); strokes(x, l, d, now); }
  });
}

// ---------- the page around the phone
function go(tab, day) {
  Object.assign(S, { tab, old: false, pm: false, taps: 0, touched: false, said: null }); $('#sheet').classList.remove('up');
  if (tab === 'first') { S.mode = 'first'; setDay('rested', false); }
  else { S.mode = 'own'; setDay(day || (tab === 'page' ? PARTS[S.part].day : tab === 'home' ? 'tired' : 'less'), false); }
  render(); if (tab === 'age') open('age');
}
function render() {
  $('.bar b').textContent = S.pm ? '3:10' : '10:30'; drawHome(); if (S.tab === 'widget') board();
  if (S.tab === 'age' && !S.old && !$('#sheet').classList.contains('up')) open('age');
  if (S.tab === 'page' && !S.old && !$('#sheet').classList.contains('up')) open(S.part);
  $('#tabs').innerHTML = TABS.map(t => `<button role="tab" data-tab="${t.id}" aria-selected="${t.id === S.tab}">${t.name}</button>`).join('');
  const tab = TABS.find(x => x.id === S.tab), t = S.tab === 'page' ? { ...tab, ...PARTS[S.part] } : tab;
  if (t.before) $('#before').src = `img/${t.before}-en.webp`;
  $('#note').innerHTML = `<h2>${S.old ? '以前的样子' : t.head}</h2>` + (S.old ? `<p class="was">${t.was}</p>` : `
    ${S.tab === 'page' ? `<div class="pick">${Object.entries(PARTS).map(([k, x]) => `<button data-part="${k}" aria-pressed="${S.part === k}">${x.name}</button>`).join('')}</div>` : ''}
    ${t.days ? `<div class="pick">${t.days.map(([k, n]) => `<button data-pick="${k}" aria-pressed="${S.day === k}">${n}</button>`).join('')}</div>` : ''}
    ${t.hours ? `<div class="pick">${t.hours.map((n, i) => `<button data-hour="${i}" aria-pressed="${S.pm === !!i}">${n}</button>`).join('')}</div>` : ''}
    <ul>${t.points.map(p => `<li>${p}</li>`).join('')}</ul>
    ${t.table ? `<table><tr><th></th><th>以前</th><th>现在</th></tr>${t.table.map(r => `<tr>${r.map(c => `<td>${c}</td>`).join('')}</tr>`).join('')}</table>` : ''}
    ${t.warn ? `<p class="warn">${t.warn}</p>` : ''}`) + (t.was ? `<button class="flip" data-flip>${S.old ? '回到现在' : '看看以前的样子'}</button>` : '');
}
function fit() {
  const narrow = innerWidth <= 860, s = document.body.classList.contains('show') ? Math.min(narrow ? 1.2 : 1, innerWidth / 402, (innerHeight - (narrow ? 0 : 56)) / 874) : narrow ? Math.min(1, (innerWidth - 50) / 402, (innerHeight - 150) / 874 < .62 ? .74 : 1) : Math.min(1, Math.max(.6, (innerHeight - 190) / 894));
  $('#stage').style.setProperty('--s', s.toFixed(4)); phone.style.setProperty('--s', s.toFixed(4));
}
addEventListener('resize', fit);
const calm = matchMedia('(prefers-reduced-motion: reduce)');
let last = 0;
function frame(ms) {
  requestAnimationFrame(frame); if (ms - last < 31) return; last = ms;
  now = calm.matches ? 0 : ms / 1000; if (document.hidden) return;
  if (S.tab === 'widget') return paintWidgets();
  if (S.old) return;
  const d = D(), g = Math.min((now - (S.dayAt || -9)) / .35, 1);
  if (V) paintView();
  live.clearRect(0, 0, 402, 874);
  const way = come(); if (way !== painted) paintCoast(still, L, d, way); painted = way;
  paintSky(live, L, d, d.u, calm.matches ? 1 : .6 + .4 * (1 - (1 - g) ** 3), now); paintFigure(live, L, d, now, S.sitAt); paintGrass(live, L, d, way);
  if (S.focus != null) write((now - S.focus) / 90 + .02);
}
(async () => {
  CLIPS = await (await fetch('clips.json')).json(); LIFE = await (await fetch('life.json')).json();
  const later = Object.values(SEATS).flat().filter(Boolean);
  await Promise.all([load(['bay', 'dunes', 'path', 'bank', 'sky-clear', 'sky-cloudy', 'sky-rain', 'hill', 'sun', 'cloud', 'raincloud', 'rain', 'shadow', ...Object.keys(CLIPS).filter(k => !later.includes(k))]), document.fonts.load('500 30px Aleg')]);
  fit(); go('home'); requestAnimationFrame(frame); window.ready = 1; seats = load(later);
})();
