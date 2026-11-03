// Test sketches made honestly from what we have (tools/keypose.js testsketch; docs/research/2026-11-02-keypose-from-sketch.md): her
// figure in a known pose, optionally changed the way a drawing would change it (the skeleton: an elbow bent further; her shapes: a
// sleeve bunched, a hand turned, done as a warp of the posed parts in the image, which is not the lattice the fit uses), then traced
// to pencil lines (the outlines a person draws: the figure's silhouette and the lines between parts that are not one surface), drawn
// with a wobbly, broken, doubled pencil on uneven paper, and "photographed": turned, scaled, lit unevenly, noisy. With it, the true
// pose, the true lines and the points a person would click (with their own small errors). Deterministic for a seed.
// Nothing here makes art: the lines are traced from her painted parts' outlines.
'use strict';
const path = require('path');
const R = require(path.join(__dirname, '..', '..', 'lab', 'rig.js'));
const I = require('./image.js');
const { groupOf } = require('./figure.js');

const D2R = Math.PI / 180;
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
// A smooth noise field: four sinusoids of random direction and phase, about `scale` px across, in -1..1
function noiseField(rng, scale) {
  const waves = Array.from({ length: 4 }, () => { const a = rng() * 2 * Math.PI, k = (0.6 + 0.8 * rng()) * 2 * Math.PI / scale; return [Math.cos(a) * k, Math.sin(a) * k, rng() * 2 * Math.PI]; });
  return (x, y) => waves.reduce((s, [kx, ky, p]) => s + Math.sin(kx * x + ky * y + p), 0) / 2.2;
}
const gauss = rng => { const u = Math.max(1e-12, rng()), v = rng(); return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v); };
// A joint or a point along a bone of J: { joint: 'elbow1' } (shoulder, elbow, wrist, hand, knee, ankle with the side 0/1; hip, neck,
// headBase, head) or { bone: 'farm1', u: 0.4 } (from the bone's start to its end)
function pointOf(J, at) {
  if (at.joint) {
    const m = /^(shoulder|elbow|wrist|hand|knee|ankle)([01])$/.exec(at.joint);
    if (m) return (/knee|ankle/.test(m[1]) ? J.leg[+m[2]] : J.arm[+m[2]])[m[1]];
    if (J[at.joint] && J[at.joint].x !== undefined) return J[at.joint];
    throw new Error(`no joint "${at.joint}"`);
  }
  const ends = { uarm: (J, i) => [J.arm[i].shoulder, J.arm[i].elbow], farm: (J, i) => [J.arm[i].elbow, J.arm[i].wrist], hand: (J, i) => [J.arm[i].wrist, J.arm[i].hand],
    thigh: (J, i) => [J.hip, J.leg[i].knee], shin: (J, i) => [J.leg[i].knee, J.leg[i].ankle] };
  const m = /^(uarm|farm|hand|thigh|shin)([01])$/.exec(at.bone || '');
  if (!m) throw new Error(`no bone "${at.bone}"`);
  const [a, b] = ends[m[1]](J, +m[2]), u = at.u === undefined ? 0.5 : at.u;
  return { x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u, dir: { x: b.x - a.x, y: b.y - a.y } };
}
// The warps a test applies to her posed parts (image px): bulge (the part widens across its bone around a point, by amp PSD px each
// side, over a Gaussian of sigma PSD px along the bone: a sleeve bunching) and turn (the part turns about a joint by deg: a hand drawn
// at another angle)
function warpsFor(J, view, warps) {
  const k = view.s / 240, toImg = p => [view.ox + view.s * p.x, view.oy - view.s * p.y], out = {};
  for (const wp of warps || []) {
    let f;
    if (wp.type === 'bulge') {
      const p = pointOf(J, wp.at), c = toImg(p), dir = p.dir ? [p.dir.x, -p.dir.y] : wp.dir, l = Math.hypot(dir[0], dir[1]), t = [dir[0] / l, dir[1] / l], n = [-t[1], t[0]];
      const amp = wp.amp * k, sig = wp.sigma * k, a0 = (wp.core || 12) * k;
      f = (x, y) => { const dx = x - c[0], dy = y - c[1], al = dx * t[0] + dy * t[1], ac = dx * n[0] + dy * n[1], g = Math.exp(-al * al / (2 * sig * sig)) * clamp(ac / a0, -1, 1) * amp; return [x + g * n[0], y + g * n[1]]; };
    } else if (wp.type === 'turn') {
      const c = toImg(pointOf(J, wp.about)), cs = Math.cos(-wp.deg * D2R), sn = Math.sin(-wp.deg * D2R);   // deg counter-clockwise on screen
      f = (x, y) => { const dx = x - c[0], dy = y - c[1]; return [c[0] + cs * dx - sn * dy, c[1] + sn * dx + cs * dy]; };
    } else throw new Error(`unknown warp "${wp.type}"`);
    for (const s of wp.parts) { const g = out[s]; out[s] = g ? (x, y) => { const q = g(x, y); return f(q[0], q[1]); } : f; }
  }
  return out;
}
// Make a test sketch. spec: { J, swaps, order, warps, scale (px per unit), photo: { rotate (deg), zoom, light, grain, noise },
// pencil: { jitter, gaps, double }, seed, deformed (slots whose true lines to keep) }. F: figure.js's createFigure().
// Returns { rgba, w, h, truth: { lines: [[x, y, slotA, slotB]], view, transform, landmarks }, landmarks (a longroad-pose-landmarks doc) }
function makeTestSketch(F, pm, spec) {
  const rng = R.mulberry32(spec.seed || 7), s = spec.scale || 230, photo = Object.assign({ rotate: 4, zoom: 0.85, light: 0.3, grain: 0.035, noise: 0.012 }, spec.photo || {});
  const pen = Object.assign({ jitter: 0.9, gaps: 0.09, double: 0.3, dark: 0.6 }, spec.pencil || {});
  // The figure's extent, then the canvas with margins
  const J = spec.J;
  F.rig.pose(J);
  let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
  for (const m of F.rig.meshes) for (let k = 0; k < m.n; k++) { x0 = Math.min(x0, m.pos[2 * k]); x1 = Math.max(x1, m.pos[2 * k]); y0 = Math.min(y0, m.pos[2 * k + 1]); y1 = Math.max(y1, m.pos[2 * k + 1]); }
  y0 = Math.min(0, y0);
  const W = Math.ceil((x1 - x0) * s + 2 * 0.6 * s), H = Math.ceil((y1 - y0) * s + 2 * 0.45 * s);
  const view = { s, ox: 0.6 * s - x0 * s, oy: 0.45 * s + y1 * s };
  const P = F.pose(J, { view, swaps: spec.swaps, order: spec.order });
  const warp = warpsFor(J, view, spec.warps);
  const lab = F.labels(P, W, H, warp);
  const grp = i => i < 0 ? '' : P.drawn[i].group, slotOf = i => i < 0 ? null : P.drawn[i].slot;
  // The lines a person draws: between pixels of different surfaces (the background too); each is the outline of the part in front
  // there (the one drawn later), kept as [x, y, front slot, back slot or null]
  const lines = [];
  const line = (x, y, a, b) => { if (grp(a) !== grp(b)) lines.push(a > b ? [x, y, slotOf(a), slotOf(b)] : [x, y, slotOf(b), slotOf(a)]); };
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const a = lab[y * W + x];
    if (x + 1 < W) line(x + 1, y + 0.5, a, lab[y * W + x + 1]);
    if (y + 1 < H) line(x + 0.5, y + 1, a, lab[(y + 1) * W + x]);
  }
  // The ground line, a little wavy, under the figure
  const gy = view.oy, ground = [];
  const wave = noiseField(rng, 300);
  for (let x = view.ox + (x0 - 0.35) * s; x <= view.ox + (x1 + 0.35) * s; x += 0.7) ground.push([x, gy + 1.5 * wave(x, 0)]);
  // Pencil: soft dots along the lines, jittered, broken and here and there doubled
  const dark = new Float32Array(W * H);
  const nj1 = noiseField(rng, 40), nj2 = noiseField(rng, 40), ngap = noiseField(rng, 60), ndark = noiseField(rng, 90), ndbl = noiseField(rng, 120), nang = noiseField(rng, 200);
  const dot = (x, y, d, r) => {
    const sg = 0.6 * r, X0 = Math.floor(x - 2 * r), X1 = Math.ceil(x + 2 * r), Y0 = Math.floor(y - 2 * r), Y1 = Math.ceil(y + 2 * r);
    for (let Y = Math.max(0, Y0); Y <= Math.min(H - 1, Y1); Y++) for (let X = Math.max(0, X0); X <= Math.min(W - 1, X1); X++) {
      const dd = (X + 0.5 - x) ** 2 + (Y + 0.5 - y) ** 2, v = d * Math.exp(-dd / (2 * sg * sg));
      if (v > dark[Y * W + X]) dark[Y * W + X] = v;
    }
  };
  const gapCut = 1 - 2 * pen.gaps;
  for (const [x, y] of [...lines, ...ground]) {
    if (ngap(x, y) > gapCut) continue;
    const jx = x + pen.jitter * nj1(x, y), jy = y + pen.jitter * nj2(x, y), d = clamp(pen.dark + 0.18 * ndark(x, y), 0.3, 0.9);
    dot(jx, jy, d, 1.25);
    if (ndbl(x, y) > 1 - 2 * pen.double) { const a = nang(x, y) * Math.PI; dot(jx + 1.8 * Math.cos(a), jy + 1.8 * Math.sin(a), 0.5 * d, 1.0); }
  }
  // Paper, unevenly lit, with grain; then the photo: turned and scaled about the centre, sensor noise
  const W2 = Math.round(W * photo.zoom), H2 = Math.round(H * photo.zoom), out = new Uint8Array(W2 * H2 * 4);
  const paper = [238, 232, 218], ink = [52, 52, 60];
  const light = (x, y) => 1 - photo.light * (0.55 * x / W2 + 0.45 * y / H2) + 0.06 * Math.cos(Math.PI * (x / W2 - 0.3));
  const rot = photo.rotate * D2R, cs = Math.cos(rot), sn = Math.sin(rot), c1 = [W / 2, H / 2], c2 = [W2 / 2, H2 / 2];
  // final = c2 + zoom R (p - c1); p = c1 + R^-1 (final - c2) / zoom
  const T = p => [c2[0] + photo.zoom * (cs * (p[0] - c1[0]) - sn * (p[1] - c1[1])), c2[1] + photo.zoom * (sn * (p[0] - c1[0]) + cs * (p[1] - c1[1]))];
  const Ti = q => { const dx = (q[0] - c2[0]) / photo.zoom, dy = (q[1] - c2[1]) / photo.zoom; return [c1[0] + cs * dx + sn * dy, c1[1] - sn * dx + cs * dy]; };
  const darkImg = { w: W, h: H, g: dark };
  for (let y = 0; y < H2; y++) for (let x = 0; x < W2; x++) {
    const p = Ti([x + 0.5, y + 0.5]), d = I.sample(darkImg, p[0], p[1], 0), L = light(x, y), gr = 1 + photo.grain * gauss(rng);
    for (let c = 0; c < 3; c++) {
      const v = (paper[c] * gr * (1 - d) + ink[c] * d) * L + 255 * photo.noise * gauss(rng);
      out[4 * (y * W2 + x) + c] = clamp(Math.round(v), 0, 255);
    }
    out[4 * (y * W2 + x) + 3] = 255;
  }
  // The points a person would click (their own errors: `click` px), the ground line's two ends, and the true lines, in the photo
  const M = pm.landmarksOf(J), toImg = p => [view.ox + view.s * p.x, view.oy - view.s * p.y];
  const hidden = new Set(spec.hide || []);
  const points = {};
  for (const [k, p] of Object.entries(M)) {
    if (!['head_top', 'chin', 'neck', 'shoulder_near', 'elbow_near', 'wrist_near', 'hand_near', 'shoulder_far', 'elbow_far', 'wrist_far', 'hand_far', 'hip',
      'knee_near', 'ankle_near', 'toe_near', 'knee_far', 'ankle_far', 'toe_far'].includes(k) || hidden.has(k)) continue;
    let q = toImg(p);
    // a turned part's points turn with it (the drawing shows the hand where it is drawn)
    if (k === 'hand_far' && warp.hand_far) q = warp.hand_far(q[0], q[1]);
    if (k === 'hand_near' && warp.hand_near) q = warp.hand_near(q[0], q[1]);
    // a joint the drawing hides but a person places by eye (spec.guess: { name: px }) gets a larger error
    const f = T(q), e = spec.guess && spec.guess[k] !== undefined ? spec.guess[k] : spec.click === undefined ? 1.5 : spec.click;
    points[k] = [+(f[0] + e * gauss(rng)).toFixed(1), +(f[1] + e * gauss(rng)).toFixed(1)];
  }
  const ge = [T(ground[Math.floor(ground.length * 0.08)]), T(ground[Math.floor(ground.length * 0.92)])].map(p => [+(p[0] + gauss(rng)).toFixed(1), +(p[1] + gauss(rng)).toFixed(1)]);
  const keep = new Set(spec.deformed || []);
  // (by surface, either side: a line of the trouser leg is the thigh's or the shin's, and a line where the leg meets the forearm in
  // front of it is where the leg's visible edge ends too)
  const keepGroups = new Set([...keep].map(groupOf));
  const truthLines = lines.filter(l => (l[2] && keepGroups.has(groupOf(l[2]))) || (l[3] && keepGroups.has(groupOf(l[3])))).map(l => { const q = T([l[0], l[1]]); return [+q[0].toFixed(2), +q[1].toFixed(2), l[2], l[3]]; });
  const doc = { format: 'longroad-pose-landmarks', version: 1, image: spec.image || 'sketch.png', note: spec.note || 'a test sketch traced from her painted parts (tools/keypose.js testsketch)', ground_line: ge, points };
  if (spec.swaps && Object.keys(spec.swaps).length) doc.swaps = spec.swaps;
  // Outline hints: points on the true changed outline of a part, as a person would click them (spec.hints: { slot: count })
  if (spec.hints) {
    doc.outline = {};
    for (const [slot, n] of Object.entries(spec.hints)) {
      const own = lines.filter(l => l[2] === slot);   // the part's own outline, where it is in front
      if (!own.length) continue;
      // spread along the line: sort by angle about its centre, take n evenly
      const cx = own.reduce((a, l) => a + l[0], 0) / own.length, cy = own.reduce((a, l) => a + l[1], 0) / own.length;
      own.sort((a, b) => Math.atan2(a[1] - cy, a[0] - cx) - Math.atan2(b[1] - cy, b[0] - cx));
      doc.outline[slot] = Array.from({ length: n }, (_, i) => { const l = own[Math.floor((i + 0.5) * own.length / n)], q = T([l[0], l[1]]); return [+(q[0] + gauss(rng)).toFixed(1), +(q[1] + gauss(rng)).toFixed(1)]; });
    }
  }
  return { rgba: out, w: W2, h: H2, landmarks: doc, truth: { lines: truthLines, view, photo, transform: { W, H, W2, H2 }, size: [W2, H2] } };
}
module.exports = { makeTestSketch, warpsFor, pointOf, noiseField };
