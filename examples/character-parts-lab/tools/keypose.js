// A key pose from the illustrator's sketch (docs/research/2026-11-02-keypose-from-sketch.md): she draws the strongest moment of an
// action in pencil, a person clicks the joints (and, where it helps, a few points on a part's outline) on the annotation page
// (build/pose-fit.html), and this fits her figure to it: the skeleton (the pose maker's fitter, clips/POSES.md "From a drawing"), then
// small corrective deformations of the parts whose painted outline the rig alone cannot bring onto her lines (tools/keypose/fit.js).
// The deformation goes into a clip as a version 5 `deform` track (clips/FORMAT.md, "Version 5"), keyed like any channel; the player
// draws the in-betweens. Every frame stays her painted parts: nothing is drawn or generated, her pixels only move.
// Run from the lab (examples/character-parts-lab). Pictures need Playwright with Chromium; a JPEG needs ffmpeg.
//
//   node tools/keypose.js testsketch <preset> [--out dir] [--jpeg]      a test sketch traced from her own figure (presets below):
//        <preset>.png (or .jpg), <preset>.landmarks.json (the clicks), <preset>.truth.json (the true pose and lines)
//   node tools/keypose.js prep <image> <landmarks.json> [--out dir]    the sketch levelled by its ground line, its ink found: <name>-ink.png
//   node tools/keypose.js fit <image> <landmarks.json> [--skeleton fit|clip] [--clip c --at t] [--parts a,b] [--no-hints]
//        [--adopt ch,ch | advised] [--truth truth.json] [--name n] [--out dir] [--picture] [--jpeg]
//        the skeleton (fit: from the clicked joints; clip: the clip's own pose at t, placed on the sketch by the clicks) and the
//        deformation: <name>.keypose.json, with --picture <name>-fit.png (the sketch, the rig alone, the rig with the deformation);
//        --adopt (clip skeleton): channels where the sketch's skeleton replaces the clip's before the deformation is fitted (keyed
//        by `key` on the deformation's curve), e.g. hand1.rot; `advised`: every channel 8° or more off that the clip can key
//   node tools/keypose.js key <clip> <keypose.json> --at t [--from t0] [--to t1] [--hold t2] [--name n] [--title 中文] [--out file]
//        the clip with the deformation keyed at t (weight 0 at t0, 1 at t, held to t2, 0 at t1), as a version 5 variant
//   node tools/keypose.js smooth <clip> [--against clip] [--parts a,b]   the deformed parts' vertices played at 240 Hz: speed,
//        acceleration and pops (tools/motion/smoothness.js's rule), against another clip
//   node tools/keypose.js presets                                         the test sketches' recipes
'use strict';
const fs = require('fs'), path = require('path');
const { createFigure } = require('./keypose/figure.js');
const I = require('./keypose/image.js');
const FIT = require('./keypose/fit.js');
const { makeTestSketch } = require('./keypose/testsketch.js');
const ROOT = path.resolve(__dirname, '..');
const REPO = path.resolve(ROOT, '..', '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const PM = require(path.join(ROOT, 'lab', 'pose-maker.js'));
const KEYPOSE_FORMAT = 'longroad-keypose';

// The test sketches (testsketch): her figure at a moment of a clip, changed as a drawing would change it
const PRESETS = {
  scratch_null: { title: '挠头 · 原样', note: 'the scratch at 1.0 s as the clip plays it, traced: nothing for a deformation to correct',
    clip: 'scratch_head', at: 1.0, warps: [], deformed: ['uarm_far', 'farm_far', 'hand_far'], hide: ['elbow_far', 'shoulder_far'], seed: 11 },
  scratch_peak: { title: '挠头 · 袖子堆起、手更弯', note: 'the scratch at 1.0 s drawn with the sleeve bunched on the raised forearm and the hand curled further over the head',
    clip: 'scratch_head', at: 1.0, deformed: ['uarm_far', 'farm_far', 'hand_far'], hide: ['elbow_far', 'shoulder_far'], seed: 12,
    warps: [{ type: 'bulge', parts: ['farm_far', 'uarm_far'], at: { bone: 'farm1', u: 0.4 }, amp: 15, sigma: 32 }, { type: 'turn', parts: ['hand_far'], about: { joint: 'wrist1' }, deg: 14 }],
    hints: { farm_far: 3 } },
  scratch_elbow: { title: '挠头 · 肘再弯一点', note: 'the scratch at 1.0 s with the far elbow bent 20° further and the upper arm 8° lower, and the sleeve bunched; the far elbow, behind the head, placed by eye',
    clip: 'scratch_head', at: 1.0, bones: { 'farm1.rot': 20, 'uarm1.rot': -8 }, deformed: ['uarm_far', 'farm_far', 'hand_far'], hide: ['shoulder_far'], guess: { elbow_far: 6 }, seed: 13,
    warps: [{ type: 'bulge', parts: ['farm_far', 'uarm_far'], at: { bone: 'farm1', u: 0.4 }, amp: 11, sigma: 30 }] },
  crouch_knee: { title: '蹲下系鞋带 · 裤腿在膝盖堆起', note: 'crouch_tie_shoe at 2.0 s, the near trouser leg bunched at the knee',
    clip: 'crouch_tie_shoe', at: 2.0, deformed: ['thigh_near', 'shin_near'], seed: 14,
    warps: [{ type: 'bulge', parts: ['thigh_near', 'shin_near'], at: { bone: 'shin0', u: 0.15 }, amp: 10, sigma: 36 }] },
};

const readJSON = f => JSON.parse(fs.readFileSync(f, 'utf8'));
const writeJSON = (f, o) => { fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, JSON.stringify(o, null, 1) + '\n'); };
const rel = p => path.relative(process.cwd(), p) || '.';
// The lab's clips (clips/), and a clip argument: a canonical clip's name or a path to a clip file
function clipsOf() {
  const out = {};
  for (const f of fs.readdirSync(path.join(ROOT, 'clips')).sort()) {
    if (!f.endsWith('.json') || ['clip.schema.json', 'states.json', 'poses.json'].includes(f)) continue;
    const c = readJSON(path.join(ROOT, 'clips', f)); if (c.format === R.CLIP_FORMAT) out[c.name] = c;
  }
  return out;
}
function resolveClip(arg, clips) {
  if (arg && (arg.endsWith('.json') || arg.includes('/')) && fs.existsSync(arg)) return readJSON(arg);
  if (clips[arg]) return clips[arg];
  throw new Error(`no clip "${arg}"`);
}
// A clip's frame at its own time t as the player plays it from the stand (the joints, swaps, order and deformation then)
function clipFrame(F, clips, name, t) {
  const pl = R.createActionPlayer(F.ART, F.WALKS, { clips, parts: 'v2', seed: 1 });
  pl.startStanding(0); pl.play(name);
  const track = R.parseClip(clips[name]).layer.track;
  let fr = null;
  for (let i = 0; i < 240 * 30; i++) {
    fr = pl.update(1 / 240);
    const inst = pl.tracks()[track].find(x => x.name === name);
    if (inst && inst.t >= t - 1e-9) return { J: fr.J, swaps: fr.swaps, order: fr.order, deform: fr.deform || null, t: inst.t, w: inst.w, player: pl };
  }
  throw new Error(`clip "${name}" never reached ${t} s`);
}
let PMC = null;
const poseMaker = F => PMC || (PMC = PM.createPoseMaker(F.ART, F.WALKS, {}));
// The view that lays a pose's landmarks on clicked points best (scale and offset, no turn: the sketch is levelled)
function placeOn(pm, J, points) {
  const M = pm.landmarksOf(J), ks = Object.keys(points).filter(k => M[k]);
  if (ks.length < 3) throw new Error('placing the clip on the sketch needs at least three clicked points');
  // (ox + s x - px)^2 + (oy - s y - py)^2: normal equations in (s, ox, oy)
  let Sxx = 0, Sx = 0, Sy = 0, Spx = 0, Spy = 0, Sxp = 0, n = 0;
  for (const k of ks) { const m = M[k], p = points[k]; Sxx += m.x * m.x + m.y * m.y; Sx += m.x; Sy += m.y; Spx += p[0]; Spy += p[1]; Sxp += m.x * p[0] - m.y * p[1]; n++; }
  const s = (Sxp - (Sx * Spx - Sy * Spy) / n) / (Sxx - (Sx * Sx + Sy * Sy) / n), ox = (Spx - s * Sx) / n, oy = (Spy + s * Sy) / n;
  const res = ks.map(k => Math.hypot(ox + s * M[k].x - points[k][0], oy - s * M[k].y - points[k][1]));
  return { view: { s, ox, oy }, rms: Math.sqrt(res.reduce((a, b) => a + b * b, 0) / res.length) };
}
// The sketch levelled: the ground line's two clicked ends give its slope (the image is turned about its centre by minus that), else
// --rotate; a drawing that faces left (the annotation page's mirror: true) is mirrored, its clicks being already in the mirrored
// picture's coordinates. Returns the prepared sketch and the clicks moved with it.
function levelled(img, doc, o) {
  let deg = 0;
  if (o.rotate !== undefined) deg = +o.rotate;
  else if (doc.ground_line) { const [a, b] = doc.ground_line; deg = -Math.atan2(b[1] - a[1], b[0] - a[0]) / Math.PI * 180; }
  const mirror = !!doc.mirror;
  const S = I.prepSketch(img, { rotate: deg, mirror });
  const rot = I.rotation(img.w, img.h, deg), mv = p => rot.fwd(p);
  const points = Object.fromEntries(Object.entries(doc.points || {}).map(([k, p]) => [k, mv(p)]));
  const hints = Object.fromEntries(Object.entries(doc.outline || {}).map(([k, ps]) => [k, ps.map(mv)]));
  let ground = doc.ground !== undefined ? mv([0, doc.ground])[1] : undefined;
  if (doc.ground_line) ground = (mv(doc.ground_line[0])[1] + mv(doc.ground_line[1])[1]) / 2;
  return { S, deg, mirror, points, hints, ground, move: mv };
}
// A clip's channels a key can change at time t: in its mask and not taken over by an IK target or the look-at at t (an arm's upper
// arm and forearm under its hand target; its hand too when the target sets `rot`; the neck and head under the look; a leg under its
// foot target; the hip under a hip target)
function freeChannels(clip, t) {
  const c = R.parseClip(clip), smp = R.sampleClip(c, t), taken = new Set();
  for (const [e, sp] of Object.entries(smp.ik)) {
    if (!(sp.weight > 0.01)) continue;
    if (/^hand[01]$/.test(e)) { const i = e[4]; taken.add(`uarm${i}`); taken.add(`farm${i}`); if (sp.rot !== undefined) taken.add(`hand${i}`); }
    else if (e === 'look') { taken.add('neck'); taken.add('head'); }
    else if (e === 'hip') taken.add('hip');
    else { const i = e === 'foot0' || e === 'foot1' ? e[4] : null; for (const b of ['thigh', 'shin', 'foot']) { if (i !== null) taken.add(b + i); else { taken.add(b + '0'); taken.add(b + '1'); } } }
  }
  return ch => { const b = ch.slice(0, ch.indexOf('.')); return c.layer.mask[b] > 0 && !taken.has(b) ? null : c.layer.mask[b] > 0 ? 'taken over by an IK target there' : 'outside the clip\'s mask'; };
}
// The joints of a pose with some channels changed (the springs' and the scarf's state kept as they were)
function withChannels(F, J, delta) {
  const P = F.K.decompose(J, 0);
  for (const [c, d] of Object.entries(delta)) P[c] += d;
  const J2 = F.K.fk(P);
  J2.hairRot = J.hairRot; J2.tuftRot = J.tuftRot;
  J2.arm.forEach((a, i) => { a.bow = J.arm[i].bow; });
  F.K.scarf(J2, J2.chestF, 0, false, { tail: { x: 0, v: 0 }, lastChest: null, chestVel: { x: 0, y: 0 }, chestAcc: { x: 0, y: 0 } }, 0);
  return J2;
}
// The whole fit. o: { skeleton: 'fit' | 'clip', clip, at, clips, parts, hints (default true), truth (a truth doc), swaps, adopt }
// adopt (clip skeleton): channels whose difference from the sketch's skeleton is taken into the clip's pose (and keyed by `key`
// with the deformation's weight curve) before the deformation is fitted: ['hand1.rot'], or 'advised' for every advised channel the
// clip can key there (freeChannels)
function runFit(F, img, doc, o) {
  o = o || {};
  const clips = o.clips || clipsOf(), pm = poseMaker(F);
  const L = levelled(img, doc, o);
  const fitted = pm.fit(L.points, { ground: L.ground });
  let frame, skeleton = o.skeleton || (o.clip ? 'clip' : 'fit'), clipInfo = null, advice = [];
  const cf = o.clip ? clipFrame(F, clips, o.clip, o.at) : null;
  const swaps = o.swaps || doc.swaps || (cf ? cf.swaps : {}), order = cf ? cf.order : null;
  if (skeleton === 'clip') {
    if (!cf) throw new Error('--skeleton clip needs --clip and --at');
    // Where the drawing's skeleton differs from the clip's at t (8° or more): advice for the clip's keys; adopted channels go into
    // the pose the deformation is fitted on
    const Pc = F.K.decompose(cf.J, 0), Pd = fitted.P, free = freeChannels(clips[o.clip], o.at), adopted = {};
    for (const c of ['pelvis.rot', 'chest.rot', 'neck.rot', 'head.rot', 'uarm0.rot', 'farm0.rot', 'hand0.rot', 'uarm1.rot', 'farm1.rot', 'hand1.rot', 'thigh0.rot', 'shin0.rot', 'thigh1.rot', 'shin1.rot']) {
      const d = ((Pd[c] - Pc[c]) % 360 + 540) % 360 - 180, why = free(c);
      const want = o.adopt === 'advised' ? Math.abs(d) >= 8 : (o.adopt || []).includes(c);
      if (Math.abs(d) >= 8) advice.push({ channel: c, clip: +Pc[c].toFixed(1), sketch: +Pd[c].toFixed(1), difference: +d.toFixed(1), ...(why ? { keyable: why } : {}), ...(want && !why ? { adopted: true } : {}) });
      if (want && !why) adopted[c] = +d.toFixed(2);
      else if (want && o.adopt !== 'advised') throw new Error(`cannot adopt ${c}: ${why}`);
    }
    const J = Object.keys(adopted).length ? withChannels(F, cf.J, adopted) : cf.J;
    const pl = placeOn(pm, J, L.points);
    frame = { J, view: pl.view, swaps, order };
    clipInfo = { name: o.clip, t: o.at, placeRms: +pl.rms.toFixed(2), adopted };
  } else {
    const J = F.jointsFrom(fitted.P);
    frame = { J, view: { s: fitted.scale, ox: fitted.origin.x, oy: fitted.origin.y }, swaps, order };
  }
  // Truth (a test sketch): its true lines moved into the levelled sketch, as a distance map
  let truthDist = null;
  if (o.truth) {
    const mask = new Uint8Array(L.S.w * L.S.h);
    for (const l of o.truth.lines) { const q = L.move([l[0], l[1]]), X = Math.floor(q[0]), Y = Math.floor(q[1]); if (X >= 0 && Y >= 0 && X < L.S.w && Y < L.S.h) mask[Y * L.S.w + X] = 1; }
    truthDist = I.distanceTo(mask, L.S.w, L.S.h);
  }
  // The whole figure laid on the sketch's lines (scale and place) before any part is deformed, by the parts that are not deformed
  const reg = o.register === false ? null : FIT.register(F, L.S, frame, o.parts || []);
  if (reg) frame.view = reg.view;
  const res = FIT.fitDeform(F, L.S, frame, Object.assign({ slots: o.parts, hints: o.hints === false ? null : L.hints, truthDist, shape: o.shape || 'sketch' }, o.fit || {}));
  const f = frame.view.s / F.U;
  const report = { skeleton, level: +L.deg.toFixed(2), scale: +frame.view.s.toFixed(2), landmarkRms: +(fitted.rms / f).toFixed(2), landmarkRmsSketchPx: +fitted.rms.toFixed(2),
    clip: clipInfo, advice, register: reg && { before: reg.before, after: reg.after, points: reg.points }, deform: res.report, sketch: { w: L.S.w, h: L.S.h, threshold: +L.S.threshold.toFixed(3), inkShare: +L.S.inkShare.toFixed(4), paper: L.S.paper } };
  return { L, fitted, frame, res, report, swaps, order, truthDist };
}
// The truth's own measures for a test sketch: the fitted skeleton against the true pose (joints with the hips laid over each other,
// PSD px; the main angles)
function skeletonError(pm, Ptrue, Pfit) {
  const A = pm.landmarks(Ptrue), B = pm.landmarks(Pfit), ks = PM.LANDMARKS;
  const d = ks.map(k => Math.hypot((A[k].x - A.hip.x) - (B[k].x - B.hip.x), (A[k].y - A.hip.y) - (B[k].y - B.hip.y)) * 240);
  const ang = {};
  for (const c of ['pelvis.rot', 'chest.rot', 'uarm0.rot', 'farm0.rot', 'uarm1.rot', 'farm1.rot', 'hand1.rot', 'thigh0.rot', 'shin0.rot', 'thigh1.rot', 'shin1.rot']) ang[c] = +(((Pfit[c] - Ptrue[c]) % 360 + 540) % 360 - 180).toFixed(1);
  return { jointMean: +(d.reduce((a, b) => a + b, 0) / d.length).toFixed(2), jointMax: +Math.max(...d).toFixed(1), angles: ang };
}
// A test sketch from a preset (or a recipe of the same shape), traced from `clips` (default: the lab's)
function testSketch(F, name, recipe, clipSet) {
  const p = recipe || PRESETS[name];
  if (!p) throw new Error(`no preset "${name}" (${Object.keys(PRESETS).join(', ')})`);
  const clips = clipSet || clipsOf(), pm = poseMaker(F);
  const cf = clipFrame(F, clips, p.clip, p.at);
  let J = cf.J;
  if (p.bones) {
    const P = F.K.decompose(cf.J, 0);
    for (const [c, d] of Object.entries(p.bones)) P[c] += d;
    const J2 = F.K.fk(P);
    J2.hairRot = cf.J.hairRot; J2.tuftRot = cf.J.tuftRot;
    J2.arm.forEach((a, i) => { a.bow = cf.J.arm[i].bow; });
    F.K.scarf(J2, J2.chestF, 0, false, { tail: { x: 0, v: 0 }, lastChest: null, chestVel: { x: 0, y: 0 }, chestAcc: { x: 0, y: 0 } }, 0);
    J = J2;
  }
  const out = makeTestSketch(F, pm, Object.assign({ J, swaps: cf.swaps, order: cf.order, image: `${name}.png`, note: `test sketch "${name}": ${p.note} (tools/keypose.js testsketch)` }, p));
  const Ptrue = (() => { const D = F.K.decompose(J, 0), o = {}; for (const c of R.RIG_CHANNELS) if (!c.startsWith('root.')) o[c] = D[c]; return o; })();
  out.truth.P = Ptrue; out.truth.preset = name; out.truth.recipe = p; out.truth.clipFrame = { swaps: cf.swaps, order: cf.order };
  return out;
}
// The deformation keyed into a clip: weight 0 at t0, 1 at t (held to t2), 0 at t1, on the clip's frame grid
function keyClip(clip, kp, o) {
  // (times on the clip's frame grid, written to 4 decimals as the library's keys are)
  const c = JSON.parse(JSON.stringify(clip)), fps = c.fps || 30, snap = t => +(Math.round(t * fps) / fps).toFixed(4);
  const t = snap(o.at), t0 = snap(o.from !== undefined ? o.from : Math.max(0, o.at - 0.4)), t1 = snap(o.to !== undefined ? o.to : Math.min(c.duration, o.at + 0.6)), t2 = o.hold !== undefined ? snap(o.hold) : null;
  if (!(t0 < t && t < t1 && t1 <= c.duration + 1e-9) || (t2 !== null && !(t < t2 && t2 < t1))) throw new Error(`key times must be from < at${t2 !== null ? ' < hold' : ''} < to <= duration (${t0}, ${t}${t2 !== null ? ', ' + t2 : ''}, ${t1})`);
  const keys = [{ t: t0, v: 0 }, { t, v: 1 }, ...(t2 !== null ? [{ t: t2, v: 1 }] : []), { t: t1, v: 0 }];
  // Adopted skeleton changes (keypose clip.adopted): each channel offset by its difference times the same weight curve; the channel's
  // keys move by it, keys are added at the curve's own times, and given slopes take the curve's slope too
  const wcurve = R.parseClip({ format: R.CLIP_FORMAT, version: 1, name: 'w', duration: c.duration, bones: { hip: { x: keys } } }).bones.hip.x;
  const wAt = tt => R.sampleKeys(wcurve, tt), wSlope = tt => (wAt(tt + 1e-4) - wAt(tt - 1e-4)) / 2e-4;
  for (const [ch, d] of Object.entries((kp.clip && kp.clip.adopted) || {})) {
    const [bone, chan] = ch.split('.'), orig = c.bones[bone] && c.bones[bone][chan];
    if (!orig) throw new Error(`${clip.name} has no keys for ${ch} to adopt the sketch's ${d}° into`);
    const base = JSON.parse(JSON.stringify(orig)), out = base.map(k => { const n = { ...k, v: +(k.v + d * wAt(k.t)).toFixed(4) }; if (n.tin !== undefined) n.tin = +(n.tin + d * wSlope(k.t)).toFixed(4); if (n.tout !== undefined) n.tout = +(n.tout + d * wSlope(k.t)).toFixed(4); return n; });
    for (const k of keys) if (!out.some(x => Math.abs(x.t - k.t) < 1e-3)) out.push({ t: k.t, v: +(R.sampleKeys(orig, k.t) + d * k.v).toFixed(4) });
    out.sort((a, b) => a.t - b.t);
    c.bones[bone][chan] = out;
  }
  c.deform = c.deform || {};
  for (const [slot, d] of Object.entries(kp.deform)) {
    const shapes = Object.keys(d.shapes);
    c.deform[slot] = { box: d.box, lattice: d.lattice, shapes: d.shapes, weight: Object.fromEntries(shapes.map(s => [s, keys.map(k => ({ ...k }))])) };
  }
  c.version = Math.max(c.version, 5);
  if (o.name) c.name = o.name;
  if (o.title) c.title = o.title;
  const ad = Object.entries((kp.clip && kp.clip.adopted) || {}).map(([k, v]) => `${k} ${v > 0 ? '+' : ''}${v}°`);
  c.note = `${o.note ? o.note + ' ' : ''}From ${clip.name}: the deformation fitted to a sketch (${kp.name || 'keypose'}) keyed at ${t} s (weight 0 at ${t0} s, 1 at ${t}${t2 !== null ? `, held to ${t2}` : ''}, 0 at ${t1} s)${ad.length ? `, with the sketch's ${ad.join(', ')} on the same curve` : ''}; every other key as in ${clip.name}. ${clip.note || ''}`.trim();
  return R.parseClip(c) && c;
}
// The deformed parts' drawn vertices over a clip at 240 Hz: per part the largest speed (px/s), acceleration (px/s^2) and pops (a
// substep whose velocity change is at least 300 px/s, or `floor`, and 4 times its local median, as tools/motion/smoothness.js counts
// them); change: each substep's largest velocity change (px/s; index k is the substep at (k + 2) / 240 s)
function vertexMotion(F, clips, name, parts, floor) {
  const c = R.parseClip(clips[name]), pl = R.createActionPlayer(F.ART, F.WALKS, { clips, parts: 'v2', seed: 1 }), rig = pl.rig;
  pl.startStanding(0); pl.play(name);
  const track = c.layer.track, series = {};
  let started = false;
  for (let i = 0; i < 240 * 30; i++) {
    const fr = pl.update(1 / 240), inst = pl.tracks()[track].find(x => x.name === name);
    if (inst) started = true;
    if (started && !inst && !pl.busy()) break;
    rig.pose(fr.J, fr.deform || null);
    for (const s of parts) {
      const m = rig.meshes.find(x => x.name === s), mm = fr.swaps[s] && m.attachments && m.attachments[fr.swaps[s]] ? m.attachments[fr.swaps[s]] : m;
      (series[s] = series[s] || []).push({ mesh: mm.image, pos: Float64Array.from(mm.pos) });
    }
  }
  const out = {};
  for (const [s, fr] of Object.entries(series)) {
    let vmax = 0, amax = 0, pops = 0;
    const popsAt = [];
    const acc = [];
    for (let k = 2; k < fr.length; k++) {
      if (fr[k].mesh !== fr[k - 1].mesh || fr[k - 1].mesh !== fr[k - 2].mesh) { acc.push(0); continue; }   // an attachment swap
      let a = 0, v = 0;
      for (let j = 0; j < fr[k].pos.length; j += 2) {
        const vx = (fr[k].pos[j] - fr[k - 1].pos[j]) * 240 * 240, vy = (fr[k].pos[j + 1] - fr[k - 1].pos[j + 1]) * 240 * 240;
        const ax = (fr[k].pos[j] - 2 * fr[k - 1].pos[j] + fr[k - 2].pos[j]) * 240 * 240 * 240, ay = (fr[k].pos[j + 1] - 2 * fr[k - 1].pos[j + 1] + fr[k - 2].pos[j + 1]) * 240 * 240 * 240;
        v = Math.max(v, Math.hypot(vx, vy)); a = Math.max(a, Math.hypot(ax, ay));
      }
      vmax = Math.max(vmax, v); amax = Math.max(amax, a); acc.push(a / 240);   // velocity change per substep, px/s (PSD px: x 240 units)
    }
    for (let k = 0; k < acc.length; k++) {
      const win = acc.slice(Math.max(0, k - 24), Math.max(0, k - 2)).concat(acc.slice(k + 3, k + 27)).sort((a, b) => a - b);
      const med = win.length ? win[win.length >> 1] : 0;
      if (acc[k] >= (floor || 300) && acc[k] >= 4 * med) { pops++; popsAt.push({ t: +((k + 2) / 240).toFixed(3), change: +acc[k].toFixed(0), median: +med.toFixed(0) }); k += 3; }
    }
    out[s] = { frames: fr.length, speedMax: +vmax.toFixed(0), accelMax: +amax.toFixed(0), pops, popsAt, change: acc };
  }
  return out;
}
// The picture: the sketch, the rig alone, the rig with the deformation, and close-ups (Chromium)
async function picture(F, run, file, o) {
  const { chromium } = require('playwright');
  const { labScript } = require('./rig_page.js');
  const { loadArt } = require('./load_art.js');
  const { writePNG } = require('./pose/png.js');
  const S = run.L.S, w = S.w, h = S.h;
  const gray = { w, h, g: S.g }, ink = new Uint8Array(w * h * 4);
  for (let i = 0; i < w * h; i++) { if (!S.ink[i]) continue; ink[4 * i] = 30; ink[4 * i + 1] = 44; ink[4 * i + 2] = 110; ink[4 * i + 3] = 230; }
  const url = buf => 'data:image/png;base64,' + Buffer.from(buf).toString('base64');
  const before = FIT.measure(F, S, run.frame, run.res.report.slots, run.res.lats, null), after = FIT.measure(F, S, run.frame, run.res.report.slots, run.res.lats, run.res.D);
  const dotsOf = m => { const out = []; for (const s of run.res.report.slots) { const d = m.pose.drawn.find(x => x.slot === s); if (d) for (const p of F.outlineIn(m.pose, d, m.labels, w, h)) if (p.visible) out.push([+p.x.toFixed(1), +p.y.toFixed(1)]); } return out; };
  const bd = dotsOf(before), ad = dotsOf(after), all = bd.concat(ad);
  let zx0 = Math.min(...all.map(p => p[0])), zx1 = Math.max(...all.map(p => p[0])), zy0 = Math.min(...all.map(p => p[1])), zy1 = Math.max(...all.map(p => p[1]));
  const m = 0.12 * run.frame.view.s; zx0 = Math.max(0, zx0 - m); zy0 = Math.max(0, zy0 - m); zx1 = Math.min(w, zx1 + m); zy1 = Math.min(h, zy1 + m);
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  try {
    const page = await browser.newPage({ viewport: { width: 1400, height: 1000 } });
    await page.setContent('<!doctype html><html><head><meta charset="utf-8"></head><body></body></html>');
    await page.addScriptTag({ content: `${labScript('rig.js')}\n${labScript('figure-gl.js')}\n${fs.readFileSync(path.join(__dirname, 'keypose', 'page.js'), 'utf8')}` });
    await page.evaluate(([A, W]) => installKeyposePage(A, W), [loadArt({ src: 'data' }), F.WALKS]);
    await page.waitForFunction(() => window.__keypose.ready(), null, { timeout: 60000 });
    const fmt = (x, k) => x === null || x === undefined ? '-' : x.toFixed(k === undefined ? 1 : k);
    const rep = run.report.deform, sum = which => run.res.report.slots.map(s => `${s} ${fmt(rep[which][s] && rep[which][s].ink.median)}`).join(', ');
    const spec = { sketch: url(writePNG(w, h, I.toRGBA(gray))), ink: url(writePNG(w, h, ink)), w, h, J: run.frame.J, view: run.frame.view, swaps: run.frame.swaps, order: run.frame.order,
      deform: FIT.asDeform(run.res.lats, run.res.D), before: bd, after: ad, zoom: [zx0, zy0, zx1, zy1].map(Math.round),
      title: o.title || `key pose from a sketch: ${o.name}`, subtitle: o.subtitle || `outline to the sketch's lines, median PSD px: rig alone ${sum('before')}; with the deformation ${sum('after')}`,
      zoomLabels: o.zoomLabels || ['草图', '只用骨架（红点：她的轮廓）', '骨架 + 变形（绿点）'], panelW: o.panelW || 400 };
    const data = await page.evaluate(s => window.__keypose.sheet(s), spec), buf = Buffer.from(data.split(',')[1], 'base64');
    fs.mkdirSync(path.dirname(file), { recursive: true });
    if (/\.jpe?g$/i.test(file)) { const { readPNG } = require('./pose/png.js'), p = readPNG(buf); I.saveJPEG(file, p.width, p.height, p.rgba, 3); }
    else fs.writeFileSync(file, buf);
  } finally { await browser.close(); }
}

// ---------- Command line ----------
const argv = process.argv.slice(2), cmd = argv[0], flags = {}, pos = [];
for (let i = 1; i < argv.length; i++) {
  const a = argv[i];
  if (a.startsWith('--')) { const k = a.slice(2), v = argv[i + 1]; if (v === undefined || v.startsWith('--')) flags[k] = true; else { flags[k] = v; i++; } }
  else pos.push(a);
}
const OUT = flags.out && flags.out !== true ? path.resolve(flags.out) : path.join(ROOT, 'build', 'keypose');
const die = m => { console.error(`keypose.js: ${m}`); process.exit(2); };
const commands = {
  presets() { for (const [k, p] of Object.entries(PRESETS)) console.log(`${k.padEnd(14)} ${p.title}: ${p.note}`); },
  testsketch() {
    const name = pos[0] || die('testsketch: give a preset'), F = createFigure({ clips: clipsOf() });
    const out = testSketch(F, name);
    const img = path.join(OUT, `${name}.${flags.jpeg ? 'jpg' : 'png'}`);
    if (flags.jpeg) I.saveJPEG(img, out.w, out.h, out.rgba, 4); else I.saveRGBA(img, out.w, out.h, out.rgba);
    out.landmarks.image = path.basename(img);
    writeJSON(path.join(OUT, `${name}.landmarks.json`), out.landmarks);
    writeJSON(path.join(OUT, `${name}.truth.json`), out.truth);
    console.log(`wrote ${rel(img)} (${out.w} x ${out.h}), ${rel(path.join(OUT, `${name}.landmarks.json`))}, ${rel(path.join(OUT, `${name}.truth.json`))}`);
  },
  prep() {
    if (!pos[1]) die('prep: give an image and a landmarks file');
    const img = I.load(pos[0]), doc = readJSON(pos[1]), L = levelled(img, doc, flags);
    const file = path.join(OUT, path.basename(pos[0]).replace(/\.\w+$/, '') + '-ink.png'), rgba = new Uint8Array(L.S.w * L.S.h * 4);
    for (let i = 0; i < L.S.w * L.S.h; i++) { const v = L.S.ink[i] ? 30 : 245; rgba[4 * i] = rgba[4 * i + 1] = rgba[4 * i + 2] = v; rgba[4 * i + 3] = 255; }
    I.saveRGBA(file, L.S.w, L.S.h, rgba);
    console.log(`levelled by ${L.deg.toFixed(2)}°${L.mirror ? ', mirrored' : ''}; paper window ${L.S.paper} px; ink threshold ${L.S.threshold.toFixed(2)}; ink ${(100 * L.S.inkShare).toFixed(2)} % of the image; wrote ${rel(file)}`);
  },
  async fit() {
    if (!pos[1]) die('fit: give an image and a landmarks file');
    const F = createFigure({ clips: clipsOf() }), img = I.load(pos[0]), doc = readJSON(pos[1]);
    const name = flags.name || path.basename(pos[0]).replace(/\.\w+$/, '');
    const truth = flags.truth ? readJSON(flags.truth) : null;
    const run = runFit(F, img, doc, { skeleton: flags.skeleton, clip: flags.clip, at: flags.at !== undefined ? +flags.at : undefined, parts: flags.parts ? String(flags.parts).split(',') : null,
      hints: !flags['no-hints'], truth, swaps: flags.swaps ? JSON.parse(flags.swaps) : null, adopt: flags.adopt === 'advised' ? 'advised' : flags.adopt ? String(flags.adopt).split(',') : null });
    const rep = run.report;
    if (truth && rep.skeleton === 'fit') rep.truth = skeletonError(poseMaker(F), truth.P, run.fitted.P);
    const doc2 = { format: KEYPOSE_FORMAT, version: 1, name, image: path.relative(REPO, path.resolve(pos[0])), landmarks: path.relative(REPO, path.resolve(pos[1])),
      skeleton: rep.skeleton, ...(rep.clip ? { clip: rep.clip } : {}), view: { s: +run.frame.view.s.toFixed(3), ox: +run.frame.view.ox.toFixed(2), oy: +run.frame.view.oy.toFixed(2) }, level: rep.level,
      ...(rep.skeleton === 'fit' ? { P: run.fitted.P } : {}), swaps: run.swaps, deform: run.res.deform, report: rep };
    writeJSON(path.join(OUT, `${name}.keypose.json`), doc2);
    console.log(`fit ${name}: levelled ${rep.level}°, ${rep.scale} px per unit; skeleton ${rep.skeleton}: landmarks rms ${rep.landmarkRms} PSD px${rep.clip ? `, the clip placed within ${(rep.clip.placeRms / (rep.scale / 240)).toFixed(1)} PSD px` : ''}`);
    if (rep.truth) console.log(`  against the true pose: joints within ${rep.truth.jointMean} PSD px on average (worst ${rep.truth.jointMax}); angles ${JSON.stringify(rep.truth.angles)}`);
    for (const a of rep.advice) console.log(`  ${a.adopted ? 'adopted' : 'advice'}: the sketch's ${a.channel} is ${a.sketch}°, the clip's ${a.clip}° (${a.difference > 0 ? '+' : ''}${a.difference}°)${a.keyable ? `; not keyable here: ${a.keyable}` : ''}`);
    const D = rep.deform;
    for (const s of D.slots) {
      const b = D.before[s], a = D.after[s], f = x => x === null || x === undefined ? '-' : x;
      console.log(`  ${s}: ${b ? b.visible : 0} visible outline points; to the sketch's ink median ${f(b && b.ink.median)} -> ${f(a && a.ink.median)} PSD px, p90 ${f(b && b.ink.p90)} -> ${f(a && a.ink.p90)}` +
        (b && b.truth ? `; to the true lines median ${f(b.truth.median)} -> ${f(a.truth.median)}, p90 ${f(b.truth.p90)} -> ${f(a.truth.p90)}` : ''));
    }
    console.log(`  largest vertex offset ${D.maxVertexOffset} PSD px; ${D.rounds.length} rounds${D.refused.length ? `; steps halved: ${D.refused.length}` : ''}`);
    console.log(`wrote ${rel(path.join(OUT, `${name}.keypose.json`))}`);
    if (flags.picture) { const f = path.join(OUT, `${name}-fit.${flags.jpeg ? 'jpg' : 'png'}`); await picture(F, run, f, { name, title: flags.title }); console.log(`wrote ${rel(f)}`); }
  },
  key() {
    if (!pos[1] || flags.at === undefined) die('key: give a clip, a keypose file and --at t');
    const clips = clipsOf(), clip = resolveClip(pos[0], clips), kp = readJSON(pos[1]);
    const c = keyClip(clip, kp, { at: +flags.at, from: flags.from !== undefined ? +flags.from : undefined, to: flags.to !== undefined ? +flags.to : undefined, hold: flags.hold !== undefined ? +flags.hold : undefined,
      name: flags.name || `${clip.name}_keyed`, title: flags.title, note: flags.note });
    const MT = require(path.join(ROOT, 'lab', 'motion-tune.js'));
    const file = flags.out && flags.out !== true && flags.out.endsWith('.json') ? path.resolve(flags.out) : path.join(OUT, `${c.name}.json`);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, MT.clipJSON(c));
    console.log(`wrote ${rel(file)}: ${c.name}, version ${c.version}, deform on ${Object.keys(c.deform).join(', ')}`);
  },
  smooth() {
    const clips = clipsOf(), c = resolveClip(pos[0] || die('smooth: give a clip'), clips), F = createFigure({ clips });
    const set = { ...clips, [c.name]: c };
    const parts = flags.parts ? String(flags.parts).split(',') : Object.keys(c.deform || {});
    if (!parts.length) die('smooth: the clip deforms no part; give --parts');
    const a = vertexMotion(F, set, c.name, parts);
    let b = null;
    if (flags.against) { const c2 = resolveClip(flags.against, clips); b = vertexMotion(F, { ...clips, [c2.name]: c2 }, c2.name, parts); }
    const at = r => r.popsAt.length ? ` (${r.popsAt.map(p => `${p.t} s: ${p.change} px/s, median ${p.median}`).join('; ')})` : '';
    for (const s of parts) console.log(`${s}: ${c.name} speed max ${a[s].speedMax} PSD px/s, acceleration max ${a[s].accelMax} PSD px/s², pops ${a[s].pops}${at(a[s])}` + (b ? `; ${flags.against}: ${b[s].speedMax}, ${b[s].accelMax}, pops ${b[s].pops}${at(b[s])}` : ''));
    return { a, b };
  },
};
if (require.main === module) {
  if (!commands[cmd]) { console.log(fs.readFileSync(__filename, 'utf8').split('\n').filter(l => l.startsWith('//')).map(l => l.slice(3)).join('\n')); process.exit(cmd ? 2 : 0); }
  Promise.resolve().then(() => commands[cmd]()).catch(e => { console.error(`keypose.js ${cmd}: ${flags.verbose ? e.stack : e.message}`); process.exit(1); });
}
module.exports = { PRESETS, runFit, freeChannels, withChannels, testSketch, keyClip, vertexMotion, clipFrame, placeOn, levelled, skeletonError, clipsOf, picture, KEYPOSE_FORMAT };
