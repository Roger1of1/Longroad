// The app's picture, laid out as SceneLayoutMetrics / PlaceholderLayout / WatercolorSky do it, painted on two canvases:
// `still` (sky, hill, pencil line) and `live` (sky piece, ground shadow, figure). Sizes are the app's points.
const img = {};
function load(names) {
  return Promise.all(names.map(n => new Promise(done => {
    const i = new Image(); i.onload = i.onerror = done; i.src = 'img/' + n + '.webp'; img[n] = i;
  })));
}
const UNIT = 0.581;                       // points per sheet pixel of the figure on Home (child 196 pt)
const SHEET = { sun: [418, 418], cloud: [383, 181], raincloud: [397, 196], rain: [302, 147] };

const HOME = (w, h, deg) => {             // SceneLayoutMetrics.FullScreen
  const child = Math.min(220 / 874 * h, 220 / 402 * w), base = Math.min(h * .765, h - 150);
  return road({ w, h, deg, child, base, x0: 86 / 402 * w, x1: 316 / 402 * w, top: h * .29 + child * 1.49,
    sky: [.79 * w, .32 * h], size: Math.min(92 / 402 * w, 2 * .074 * h) / 1.9, turn: .48 * w, k: child / 196 * UNIT, u: child / 196 * .874, bay: 0, tower: .84 });
};
const WIDGET_OLD = { small: d => wid(170, 170, d, .12, .72, .84, .08, .30, [.84, .17], .20, 1), medium: d => wid(364, 170, d, .08, .80, .84, .06, .30, [.91, .20], .22, 1) };
const WIDGET = {                          // the picture alone: the grown-up is 0.6 of the height (102 pt of 170)
  small: d => wid(170, 170, d, .10, .66, .86, .10, .401, [.765, .23], .165),
  medium: d => wid(364, 170, d, .08, .78, .86, .10, .401, [.82, .26], .19),
};
function wid(w, h, deg, a, b, base, top, fig, sky, size, ramp) {
  const s = Math.min(w, h), box = s * fig, child = box * 1.2;
  return road({ w, h, deg, child, base: h * base, x0: Math.max(w * a, box / 2), x1: Math.min(w * b, w - box / 2), top: h * top + child * 1.29,
    sky: [w * sky[0], h * sky[1]], size: s * size, turn: w / 2, k: child / 196 * UNIT, ramp, u: child / 196 * .874, bay: h * base - 737 * child / 196 * .874, tower: w > 200 ? (deg > 15 ? .3 : .6) : 1.12, far: true });   // as in the app's widget: only the road and its grass move   // on the far shore between him and the sky's piece; the small one has no room for it
}
function road(l) {                        // he walks from a to b; the line itself runs from edge to edge
  const tan = Math.tan(l.deg * Math.PI / 180), rise = Math.max(l.base - l.top, 0);
  const span = Math.min(l.x1 - l.x0, tan ? rise / Math.abs(tan) : 1e9);
  l.tan = tan; l.a = [l.x0, l.base - (tan < 0 ? -tan * span : 0)]; l.b = [l.x0 + span, l.base - (tan > 0 ? tan * span : 0)];
  const y = x => l.a[1] - (x - l.x0) * tan;
  l.line = l.ramp ? [[0, l.a[1]], l.a, l.b, [l.w, l.b[1]]] : [[0, y(0)], [l.w, y(l.w)]];
  l.hillTop = Math.min(...l.line.map(p => p[1]));
  l.at = u => [l.a[0] + (l.b[0] - l.a[0]) * u, l.a[1] + (l.b[1] - l.a[1]) * u];
  if (!l.ramp && tan > 0) l.sky = [Math.min(l.sky[0], (y(0) - l.sky[1] - .95 * l.size - 4) / tan - 1.2 * l.size), l.sky[1]];   // the cloud's corner and the rain's foot keep clear of the road
  return l;
}
const ground = (l, u) => [l.a[0] + (l.b[0] - l.a[0]) * u, l.a[1] + (l.b[1] - l.a[1]) * u];
const line = l => l.line;

// ---------- the coast (examples/coastal-walk, 14 December 2026): the bay almost still, the dunes slow, the road at his feet's own speed,
// the grass in front a little faster. Lengths are the picture's own units, 1000 to a phone's height; `u` points to a unit.
const COAST = { road: 723, bay: [2571, 857, .061], dunes: [967, 148, -168, .29, .4], path: [1380, 132, -61, 1, 1], bank: [1547, 300, -18, 1.18, 1], tower: 1522 / 724 * 857 };
// The day's light on the four layers: how much colour is left, the tint over it, and how far its hue turns to the sky's gray-blue.
const LIGHT = { clear: [1, null], cloudy: [.8, '#eef1f7', '#a9bcd6', .42], rain: [.55, '#ced7e6', '#9db0ca', .45] };
const GRADED = {};
function layer(name, sky) {                 // one layer in one light, made once
  const key = name + '-' + sky; if (GRADED[key]) return GRADED[key];
  const i = img[name], [left, tint, hue, turn] = LIGHT[sky]; if (!tint) return GRADED[key] = i;
  const s = document.createElement('canvas'); s.width = i.width; s.height = i.height; const c = s.getContext('2d');
  c.drawImage(i, 0, 0);
  c.globalCompositeOperation = 'saturation'; c.globalAlpha = 1 - left; c.fillStyle = '#808080'; c.fillRect(0, 0, s.width, s.height);
  c.globalCompositeOperation = 'color'; c.globalAlpha = name === 'bay' ? turn : turn * .35; c.fillStyle = hue; c.fillRect(0, 0, s.width, s.height);
  c.globalCompositeOperation = 'multiply'; c.globalAlpha = 1; c.fillStyle = tint; c.fillRect(0, 0, s.width, s.height);
  c.globalCompositeOperation = 'destination-in'; c.drawImage(i, 0, 0);
  return GRADED[key] = s;
}
const DEEP = {};
function deep(name, sky) {                  // a strip's lowest colours, a few soft patches wide, for the ground below it
  const key = name + '-' + sky; if (DEEP[key]) return DEEP[key];
  const i = layer(name, sky), n = 12, s = document.createElement('canvas'), a = document.createElement('canvas'); a.width = n; a.height = 1; s.width = n + 1; s.height = 1;
  const c = a.getContext('2d'); c.imageSmoothingQuality = 'high'; for (let k = 0; k < n; k++) c.drawImage(i, k * i.width / n, i.height - 8, i.width / n, 5, k, 0, 1, 1);
  const x = s.getContext('2d'); x.drawImage(a, 0, 0); x.drawImage(a, 0, 0, 1, 1, n, 0, 1, 1); return DEEP[key] = s;
}
const mod = (a, b) => ((a % b) + b) % b;
function strip(c, l, name, sky, trip) {     // a layer that repeats, leaned with the road about the place he stands
  const [length, depth, edge, pace, share] = COAST[name], speed = l.far && name === 'dunes' ? 0 : pace, i = layer(name, sky), u = l.u, [gx, gy] = l.stand, w = length * u, tan = l.tan * share;
  c.save(); c.transform(1, -tan, 0, 1, 0, gy + gx * tan);
  for (let x = -mod(trip * speed + (l.seed || 0) * speed, w); x < l.w; x += w) {
    c.drawImage(i, x, edge * u, w + .5, depth * u);
    if (name !== 'path') c.drawImage(deep(name, sky), .5, 0, 12, 1, x, (edge + depth) * u - 1, w + .5, (name === 'bank' ? 420 : 260) * u);   // on down where the road falls away
  }
  c.restore();
}
function paintBay(c, l, sky, trip) {        // level whatever the road does; mirrored where it ends, so it never runs out
  const [length, depth, pace] = COAST.bay, speed = l.far ? 0 : pace, u = l.u, i = layer('bay', sky), w = length * u, top = l.bay, x0 = l.tower * l.w - COAST.tower * u - trip * speed;
  for (let n = Math.floor(-x0 / w); x0 + n * w < l.w; n++) {
    c.save(); if (mod(n, 2)) { c.translate(x0 + (n + 1) * w, 0); c.scale(-1, 1); } else c.translate(x0 + n * w, 0);
    c.drawImage(i, 0, top, w + .5, depth * u); c.restore();
  }
}
function paintCoast(c, l, day, trip, mark = 0) {
  c.clearRect(0, 0, l.w, l.h); paintBay(c, l, day.sky, trip);
  strip(c, l, 'dunes', day.sky, trip); strip(c, l, 'path', day.sky, trip);
  if (mark) {                               // the road answers a touch: it brightens
    const [, , edge] = COAST.path, u = l.u, [gx, gy] = l.stand, tan = l.tan;
    c.save(); c.transform(1, -tan, 0, 1, 0, gy + gx * tan); c.globalAlpha = .5 * mark; c.fillStyle = '#fff6dc'; c.fillRect(0, (edge + 38) * u, l.w, 90 * u); c.restore();
  }
}
function paintGrass(c, l, day, trip) { strip(c, l, 'bank', day.sky, trip); }

function cover(c, i, x, y, w, h) {
  const s = Math.max(w / i.width, h / i.height), sw = w / s, sh = h / s;
  c.drawImage(i, (i.width - sw) / 2, (i.height - sh) / 2, sw, sh, x, y, w, h);
}
function paintStill(c, l, day, mark = 0) {
  c.clearRect(0, 0, l.w, l.h);
  cover(c, img['sky-' + day.sky], 0, 0, l.w, l.h);
  c.save(); c.beginPath(); line(l).forEach((p, i) => c[i ? 'lineTo' : 'moveTo'](...p)); c.lineTo(l.w, l.h); c.lineTo(0, l.h); c.closePath(); c.clip();
  cover(c, img.hill, 0, l.hillTop, l.w, l.h - l.hillTop);
  if (day.sky === 'rain') { c.fillStyle = 'rgba(111,127,166,.2)'; c.fillRect(0, 0, l.w, l.h); }
  c.restore();
  c.beginPath(); line(l).forEach((p, i) => c[i ? 'lineTo' : 'moveTo'](...p));
  c.lineWidth = 1.6 * (1 + .7 * mark); c.strokeStyle = `rgba(43,35,34,${.9 + .1 * mark})`; c.lineJoin = c.lineCap = 'round'; c.stroke();
}
function skySide(l, u) { return ground(l, u)[0] > l.turn + 1e-6 ? -1 : 1; }
function skyRect(l, u) { const s = skySide(l, u), x = s > 0 ? l.sky[0] : l.w - l.sky[0], r = l.size * .95; return [x - r, l.sky[1] - r, 2 * r, 2 * r]; }
function piece(c, name, x, y, w) { const [a, b] = SHEET[name], h = w * b / a; c.drawImage(img[name], x - w / 2, y - h / 2, w, h); }
function paintSky(c, l, day, u, grow, t) {
  const s = skySide(l, u), x = s > 0 ? l.sky[0] : l.w - l.sky[0], y = l.sky[1], z = l.size;
  c.save(); c.translate(x, y); c.scale(grow, grow); c.translate(-x, -y);
  const sway = Math.sin(t / 7 * 2 * Math.PI) * z * .03;       // the pieces painted for the coast (D-UI-32): a pale sun in its light, a white cloud, a gray one with a veil of rain
  if (day.sky !== 'rain') {
    c.globalAlpha = .32 * (1 - Math.cos(t / 16 * 2 * Math.PI)) / 2; piece(c, 'sun', x, y, z * 2.9); c.globalAlpha = 1; piece(c, 'sun', x, y, z * 2.9);
    if (day.sky === 'cloudy') piece(c, 'cloud', x + sway, y + .26 * z, z * 2.66);
  } else {
    const p = (t / 1.2) % 1, w = z * 2.1, step = w * 147 / 302 * .2, rx = x - .02 * z + sway, ry = y + .57 * z;
    c.globalAlpha = 1 - p; piece(c, 'rain', rx, ry + p * step, w); c.globalAlpha = p; piece(c, 'rain', rx, ry + (p - 1) * step, w); c.globalAlpha = 1;
    piece(c, 'raincloud', x + sway, y - .21 * z, z * 2.76);
  }
  c.restore();
}
let CLIPS = {};
// Which drawing of him: his walk; a rest with a blink every few seconds, never a breath; or, once a focus session starts, the app's
// own way down: the stride he is in, the stop, sitting down, the rest.
const SEATS = { 'old-walk-0': ['old-stop-0', 'old-sit-0', 'old-seat-0', 'old-blink-0'], 'middle-walk-0': ['middle-stop-0', 'middle-sit-0', 'middle-seat-0', 'middle-blink-0'], 'middle-walk-11': ['middle-stop-11', 'middle-sit-11', 'middle-seat-11', 'middle-blink-11'], 'child-walk--6': [null, null, 'child-seat--6', null] };
function resting(seat, blink, t) {
  if (!blink) { const k = CLIPS[seat]; return [seat, Math.floor(t * k.fps) % k.n]; }
  const b = CLIPS[blink], f = Math.floor((t % 4.6) * b.fps); return f < b.n * 2 - 1 ? [blink, f < b.n ? f : 2 * b.n - 2 - f] : [seat, 0];
}
function pose(day, t, sitAt) {
  if (day.blink) return [...resting(day.clip, day.blink, t), true];
  const w = CLIPS[day.clip], walk = [day.clip, Math.floor(t * w.fps) % w.n, false], s = SEATS[day.clip];
  if (sitAt == null || !s || t < sitAt) return walk;
  let at = t - sitAt;
  for (const name of s.slice(0, 2)) if (name) { const k = CLIPS[name], f = Math.floor(at * k.fps); if (f < k.n) return [name, f, name.includes('sit') && f > k.n / 2]; at -= k.n / k.fps; }
  return [...resting(s[2], s[3], at), true];
}
// How far he has come by `t`, in points: the ground his own drawings cover (`road`, a number per drawing), so no shoe slides; the
// road slows with his last steps and stands still while he does.
function covered(key, at, l, loops) {
  const k = CLIPS[key]; if (!k || !k.road || at <= 0) return 0;
  if (!k.sum) { let a = 0; k.sum = [0, ...k.road.map(v => a += v)]; }
  const f = Math.floor(at * k.fps + 1e-6), all = k.sum[k.n];
  return l.k * (loops ? Math.floor(f / k.n) * all + k.sum[f % k.n] : k.sum[Math.min(f, k.n)]);
}
function trip(l, day, t, sitAt) {
  if (day.blink) return 0; const s = SEATS[day.clip]; if (sitAt == null || t < sitAt) return covered(day.clip, t, l, true);
  return covered(day.clip, sitAt, l, true) + (s && s[0] ? covered(s[0], t - sitAt, l, false) : 0);
}
function paintFigure(c, l, day, t, sitAt) { const [key, n, low] = pose(day, t, sitAt); drawHim(c, l, day, key, CLIPS[key], n, low); }
function drawHim(c, l, day, key, k, n, low) {
  const [gx, gy] = ground(l, day.u), s = l.k, z = s * (k.z || 1), own = k.z && l.far;      // the widget's own clips are flat drawings at a scale of their own
  c.save(); c.translate(gx, gy); c.rotate(-Math.atan(l.tan)); c.globalAlpha = .85;
  if (l.coast) { const r = (low ? 128 : 82) * s; c.globalAlpha = 1; c.scale(1, .1); c.translate((low ? 4 : 0) * s, 0); const g = c.createRadialGradient(0, 0, 0, 0, 0, r); g.addColorStop(0, 'rgba(72,46,28,.42)'); g.addColorStop(.55, 'rgba(72,46,28,.26)'); g.addColorStop(1, 'rgba(72,46,28,0)'); c.fillStyle = g; c.fillRect(-r, -r, 2 * r, 2 * r); }
  else { const sw = (low ? 190 : 150) * s / UNIT * .66; c.drawImage(img.shadow, -sw / 2 + (low ? 8 : 6) * s, -8 * sw / 384, sw, sw / 4); }
  c.restore();
  c.save(); if (l.far && (own || !low) && l.tan) c.transform(1, -l.tan, 0, 1, 0, gx * l.tan);      // the widget's drawings are flat ones, sheared for the hill, as in the app
  c.drawImage(img[key], (n % k.cols) * k.w, Math.floor(n / k.cols) * k.h, k.w, k.h, gx - k.ox * z, gy - k.oy * z, k.w * z, k.h * z); c.restore();
}
function figureRect(l, day) { const k = CLIPS[day.clip], [x, y] = ground(l, day.u); return [x - k.ox * l.k, y - k.oy * l.k, k.w * l.k, k.h * l.k]; }
