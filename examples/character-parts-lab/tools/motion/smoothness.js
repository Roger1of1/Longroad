// The smoothness measure (tools/motion.js smooth): an objective baseline of how smoothly the action player (lab/rig.js, and its
// Swift port Sources/FigureRig, which matches it within 0.0007 px) moves the figure, so that a change to the player or the clips can
// be compared against it (--compare). It measures; it never changes the player. Pure Node, no packages.
//
//   const S = require('./smoothness.js');
//   const r = S.measureLibrary(L, { names, ablation: true });   // every clip in context, the baselines, the swaps and eyes
//   S.formatText(r) / S.formatMarkdown(r) / S.toJSON(r) / S.compare(oldJSON, S.toJSON(r))
//   S.pacing(L)                                                 // the frame-pacing model (30 fps on a 60 and a 120 Hz display)
//
// Scenes (played at 240 Hz as the app's player steps, decisions on the 30 fps grid): every clip in the contexts of the transition
// audit (tools/motion/transitions.js scenesFor, with its timings: walk in, stop on a foot plant, act, stand 0.45 s, walk on; a
// gesture over the walk; a seated clip after its sit chain's sit down and 1.5 s of its rest loop, then the loop and the stand up; the
// sit chains, on the stone and on the ground), except
// that a held loop is released only after it has wrapped twice (so every loop seam is crossed twice); and three baselines: the
// walk (4.5 s), the stand (6.5 s), and the walk stopping on a foot plant, standing 1.45 s and starting again, with no clip; and
// since 9 November 2026 two scenes of the rig itself (lab/rig.js, the scene's running posture): the run (4.5 s) and the walk
// changing into the run at 1.5 s and back at 3.5 s (5.5 s; each change of gait a transition, 'walk -> run' and 'run -> walk').
//
// Points (PSD px, 240 a rig unit; the figure is 1168 px tall, 1 px about 1.5 mm at life size): every joint (hip, waist, neck, head
// base, head, shoulders, elbows, wrists, knees, ankles), the hand's palm and fingertips, the heel, ball and toe tip, the eye and
// the scarf's tip. At 240 Hz and at the app's 30 fps (every 8th substep), per point: speed, acceleration and jerk (first, second
// and third finite differences), and the step from one 30 fps frame to the next as the screen shows it (the app's stage draws the
// walk in place: there the root's travel is taken out); a step over T.fast strobes. In the clip scenes the leg points are left out
// while the figure walks (the walk's own heel strikes are measured in the walk baseline).
//
// Measures:
// - pops: a substep whose velocity change |p(k) - 2 p(k-1) + p(k-2)| x 240 (px/s) is at least T.popFloor and at least T.popRatio
//   times its local median (the substeps within T.window either side, leaving out the substep and its two neighbours each side).
//   Substeps of one point within T.merge are one pop; points popping within T.merge of each other are one event, reported by its
//   worst point. Its kind (classify): a 'jump' (a C0 step: the point moves in one substep and carries on), a 'kink' (a C1 break:
//   one substep alone), a 'snap' (a step in acceleration: the change per substep stays high after it, as when an IK weight's ease
//   starts over a large gap) or a 'burst' (a sharp turn over a few substeps). Each event gets its candidate causes from what happens within
//   T.causeWindow substeps: a loop seam, a clip starting or ending, a covered clip leaving the track, an IK effector or the look-at
//   switching on or off, the walk's stop or start (its pins and steps), a foot plant or other event, a key of the clip, a fade in
//   progress; and, by ablation (the same scene with the follow-through springs off), whether the springs make most of it.
// - C1 breaks: the velocity change at each key of a playing clip, at each fade's start and end, at each loop seam and at each
//   locomotion change (stop and start), in excess of the local median: reported from T.c1Floor px/s and T.c1Ratio times the median.
// - feet: a heel or ball within T.planted px of the ground for at least T.plantedMin substeps is planted; its skate is how far it
//   moves from where it was planted (px), its slide the fastest it moves while planted (px/s).
// - jitter: the hip's and the root's high-frequency part, the fourth difference over sqrt(70) (px; white noise of s px reads s, a
//   smooth path up to a cubic reads 0), RMS and peak.
// - swaps and draw-order changes (instant art changes): each change of a slot's attachment, its source (a clip, a blink, the
//   look-at), how far the drawn art jumps (the centroid of the image's alpha moves, and the share of its painted pixels that
//   change; the lab's v2 stand-ins, from which the app's bundled attachments are cut), and how fast the part moves then.
// - eyes at 30 fps: blinks and how many frames show the half-closed eye; the look-at's eye ('up') switching, and flicker.
// Scores per clip (over the frames its instance is on the track) and per transition (each boundary of transitions.js's
// boundariesOf, its window and T.margin either side): the worst 30 fps jerk, the pop count and worst pop, the C1 break count and
// worst, the skate and the hip jitter.
'use strict';
const fs = require('fs'), path = require('path');
const TR = require('./transitions.js');
const { readPNG } = require('../pose/png.js');
const U = 240, RATE = 240, FPS = 30, STEP = RATE / FPS;
const AT = TR.THRESHOLDS;
const fmt = (x, d = 1) => (x === null || x === undefined || !Number.isFinite(+x) ? '-' : (+x).toFixed(d));
// Thresholds (PSD px, seconds; substeps are 1/240 s)
const T = {
  popFloor: 300,      // px/s: the least velocity change in one substep that is a pop (transitions.js scans from 300 and calls 600
                      // "reads as a pop"; 300 px/s is a point stepping 1.25 px off its path in one substep)
  popRatio: 4,        // ... and at least this many times the local median velocity change (on the library, 4 to 8 find the same
                      // pops but one: an IK blend starting over a 600 px gap inside a fast arm move, 4.3 times its median)
  window: 24,         // substeps either side for the local median (0.1 s)
  skip: 2,            // substeps either side of the one judged, left out of its median
  merge: 3,           // substeps: changes of one point this close are one pop, and points popping this close one event
  c1Floor: 60,        // px/s: a velocity break at a key, a fade's edge, a seam or a stop/start edge worth recording (0.25 px off the path)
  c1Ratio: 4,         // ... and at least this many times the local median
  planted: 0.1,       // px: a heel or ball this near the ground is planted (pins and the walk's stance hold it at 0; a landing
                      // foot passes the last 0.1 px within a substep or two) ...
  plantedMin: 12,     // ... for at least this many substeps (0.05 s)
  margin: AT.margin,  // s around a boundary's window (transitions.js)
  causeWindow: 6,     // substeps either side of a pop where an event is a candidate cause (0.025 s)
  springShare: 0.5,   // a pop that falls below this share of its size with the springs off is mostly the springs'
  straight: 0.985,    // a limb this share of its length from root to end is near full reach (a candidate cause for its joints)
  fast: 60,           // px: a point stepping further than this from one 30 fps frame to the next (1800 px/s; 5.7 pt on Home's
                      // 402 pt layout, about the hand's width at that size) strobes: the eye sees separate positions, not a move
  vis: 600,           // px/s: transitions.js's "reads as a pop" (a pop's vis is its size over this)
};
const LEGS = new Set(['knee', 'ankle', 'heel', 'ball', 'toe tip']);
const SIDES = ['near', 'far'];

// ---------- Points ----------
function pointList(rig) {
  const K = rig.kin, C = rig.consts, D2R = Math.PI / 180;
  const rot = (v, a) => { a *= D2R; const c = Math.cos(a), s = Math.sin(a); return { x: v.x * c - v.y * s, y: v.x * s + v.y * c }; };
  const heel = Lg => { const v = rot({ x: C.HEEL, y: C.ANK }, Lg.pitch); return { x: Lg.ankle.x - v.x, y: Lg.ankle.y - v.y }; };
  const ball = Lg => { const v = rot({ x: C.BALL, y: -C.ANK }, Lg.pitch); return { x: Lg.ankle.x + v.x, y: Lg.ankle.y + v.y }; };
  const toe = Lg => { const b = ball(Lg), v = rot({ x: C.TOE, y: 0 }, Lg.pitch + (Lg.toe || 0)); return { x: b.x + v.x, y: b.y + v.y }; };
  const P = [['hip', 'trunk', J => J.hip], ['waist', 'trunk', J => J.spineMid], ['neck', 'trunk', J => J.neck],
    ['head base', 'head', J => J.headBase], ['head', 'head', J => J.head], ['eye', 'head', J => K.eyeAt(J.headBase, J.headAngle)]];
  for (const i of [0, 1]) {
    const s = SIDES[i];
    P.push([`${s} shoulder`, 'arm', J => J.arm[i].shoulder], [`${s} elbow`, 'arm', J => J.arm[i].elbow], [`${s} wrist`, 'arm', J => J.arm[i].wrist],
      [`${s} hand`, 'arm', J => J.arm[i].hand], [`${s} fingertips`, 'arm', J => K.handTip(J, i)]);
  }
  for (const i of [0, 1]) {
    const s = SIDES[i];
    P.push([`${s} knee`, 'leg', J => J.leg[i].knee], [`${s} ankle`, 'leg', J => J.leg[i].ankle], [`${s} heel`, 'leg', J => heel(J.leg[i])],
      [`${s} ball`, 'leg', J => ball(J.leg[i])], [`${s} toe tip`, 'leg', J => toe(J.leg[i])]);
  }
  P.push(['scarf tip', 'scarf', J => (J.tail ? J.tail[J.tail.length - 1] : J.neck)]);
  return P.map(([name, group, get]) => ({ name, group, get }));
}

// ---------- Scenes ----------
// The time of the walk-in: midway between two foot plants around transitions.js's walkIn, as its audit takes it
let walkInCached = null;
function walkInTime(L) {
  if (walkInCached !== null) return walkInCached;
  const p = L.R.createActionPlayer(L.ART, L.WALKS, { slope: 5, seed: 7, clips: {}, parts: 'v2' });
  p.startWalking(0); p.update(1 / RATE);
  const plants = []; let t = 0;
  while (t < AT.walkIn + 1.5) { t += 1 / FPS; for (const e of p.update(1 / FPS).events) if (e.name === 'footPlant') plants.push(t); }
  const before = plants.filter(x => x <= AT.walkIn).pop(), after = plants.find(x => x > AT.walkIn);
  walkInCached = before !== undefined && after !== undefined ? (before + after) / 2 : AT.walkIn;
  return walkInCached;
}
const BASELINES = [
  { kind: 'baseWalk', name: null, label: 'the walk, 4.5 s' },
  { kind: 'baseStand', name: null, label: 'the stand, 6.5 s' },
  { kind: 'baseStopStart', name: null, label: 'the walk stopping on a foot plant, standing 1.45 s, starting again' },
  { kind: 'baseRun', name: null, label: 'the run, 4.5 s' },
  { kind: 'baseWalkRun', name: null, label: 'the walk changing into the run and back, 5.5 s' },
];
// The rig's own scenes (the run): [seconds, [[at, posture], ...]] from a settled walk or run (walk set C, young, Steady, 5°)
const RIG_SCENES = { baseRun: [4.5, [[0, 'running']]], baseWalkRun: [5.5, [[0, 'walking'], [1.5, 'running'], [3.5, 'walking']]] };
// One rig scene at 240 Hz, as playScene records the player's: the frames' root is the hip's travel (the app draws the run in place,
// as the walk), and each change of gait a boundary over GAIT_CHANGE seconds from its step
function playRigScene(L, scene, o) {
  const [seconds, changes] = RIG_SCENES[scene.kind];
  const rig = L.R.createRig(L.ART, L.WALKS, { walk: L.WALKS.chosen, parts: 'v2', posture: changes[0][1], body: 0, spirit: 1, secondary: !o || o.secondary !== false });
  rig.setSlope(5); rig.reset(); rig.step(RATE * 6, 1 / RATE);
  const frames = [], bounds = [];
  const n = Math.round(seconds * RATE);
  for (let k = 0; k < n; k++) {
    for (const [at, posture] of changes.slice(1)) if (k === Math.round(at * RATE)) {
      bounds.push({ kind: 'gait', i0: k, i1: k + Math.round(0.7 * RATE), T0: k / RATE, T1: k / RATE + 0.7, where: `${rig.state.posture === 'walking' ? 'walk' : 'run'} -> ${posture === 'walking' ? 'walk' : 'run'}` });
      rig.state.posture = posture;
    }
    const J = rig.step(1, 1 / RATE);
    frames.push({ T: k / RATE, J, root: rig.getGait().hipX, loco: 'walk', order: null, swaps: {}, look: null, walkW: 1, tr: {} });
  }
  return { player: { rig }, frames, events: [], walkIn: 0, clips: {}, slope: 5, scene, rigBounds: bounds };
}
// One scene at 240 Hz, every substep kept: { T, J, root, loco, order, swaps, look, walkW, tr }; transitions.js's playScene, with a
// held loop released after `loops` wraps (and at least transitions.js's hold), the baselines, and o.secondary (false: the
// follow-through springs off, for the ablation). Events carry k, the index of the frame their update produced.
function playScene(L, clips, scene, o) {
  if (RIG_SCENES[scene.kind]) return playRigScene(L, scene, o);
  const R = L.R, parsed = {};
  for (const [k, v] of Object.entries(clips)) parsed[k] = v.layer ? v : R.parseClip(v);
  // L.playerOptions: more player options (motion.js --player)
  const player = R.createActionPlayer(L.ART, L.WALKS, Object.assign({ slope: 5, seed: 7, clips: parsed, parts: 'v2' }, L.playerOptions || {}, { secondary: !o || o.secondary !== false }));
  const walkIn = walkInTime(L), frames = [], events = [], loops = (o && o.loops) || 2, name = scene.name, kind = scene.kind;
  if (kind === 'baseStand') player.startStanding(0); else player.startWalking(0);
  let phase = 'walkIn', played = false, pauseAt = null, walkingAt = null, clipGoneAt = null, stoodAt = null;
  const heldSince = {}, wraps = {};
  const tick = () => {
    const now = player.time, tr = player.tracks(), top = Object.values(tr).flat().filter(i => i.held);
    for (const i of top) if (heldSince[i.name] === undefined) { heldSince[i.name] = now; wraps[i.name] = 0; }
    for (const k of Object.keys(heldSince)) if (!top.some(i => i.name === k)) { delete heldSince[k]; delete wraps[k]; }
    if (kind === 'baseWalk') return now < 4.5;
    if (kind === 'baseStand') return now < 6.5;
    if (phase === 'walkIn' && now >= walkIn) {
      phase = 'act';
      if (kind === 'seat' || kind === 'seated') player.play((scene.chain || TR.SEAT_CHAINS.seat)[0]);
      else if (kind === 'standGesture' || kind === 'baseStopStart') player.stop();
      else { player.play(name); played = true; }
    }
    if (phase === 'act') {
      if ((kind === 'standGesture' || kind === 'baseStopStart') && !played && player.loco === 'stand') {
        if (stoodAt === null) stoodAt = now;
        if (now - stoodAt >= (kind === 'standGesture' ? 0.3 : 1.0)) { if (kind === 'standGesture') player.play(name); played = true; }
      }
      for (const i of top) {
        const c = parsed[i.name], held = now - heldSince[i.name];
        if (kind === 'seated' && i.name === (scene.chain || TR.SEAT_CHAINS.seat)[1] && !played) { if (held >= AT.sitBefore) { player.play(name); played = true; delete heldSince[i.name]; delete wraps[i.name]; } }
        else if (wraps[i.name] >= loops && held >= AT.hold) { player.release(c.layer.track); delete heldSince[i.name]; delete wraps[i.name]; }
      }
      if (kind === 'walk') {
        if (played && !player.busy() && clipGoneAt === null) clipGoneAt = now;
        if (clipGoneAt !== null && now - clipGoneAt >= 1.0) return false;
      } else if (player.loco === 'stand' && !player.busy() && (played || kind === 'seat')) {
        if (pauseAt === null) pauseAt = now + AT.pause;
        else if (now >= pauseAt) { player.walk(); phase = 'walkOut'; }
      }
    }
    if (phase === 'walkOut') { if (player.loco === 'walk' && walkingAt === null) walkingAt = now; if (walkingAt !== null && now - walkingAt >= 1.0) return false; }
    return true;
  };
  for (let step = 0; step < RATE * 90; step++) {
    if (step % STEP === 0 && !tick()) break;
    const F = player.update(1 / RATE);
    for (const e of F.events) { events.push({ ...e, T: player.time, k: frames.length }); if (e.name === 'loopStart' && wraps[e.source] !== undefined) wraps[e.source]++; }
    frames.push({ T: player.time, J: F.J, root: player.root, loco: F.loco, order: F.order, swaps: F.swaps, look: F.look, walkW: F.walkW, tr: player.tracks() });
  }
  return { player, frames, events, walkIn, clips: parsed, slope: player.slope, scene };
}
// The scenes of one clip: transitions.js's contexts (the sit chain's three clips share one scene)
function scenesOf(L, clip) {
  // (the stone's sit chain shares the scene 'seat', the ground's 'seat:ground')
  return TR.scenesFor(L.R.parseClip(clip)).map(s => ({ ...s, name: clip.name, key: s.kind === 'seat' ? (s.chain === TR.SEAT_CHAINS.ground ? 'seat:ground' : 'seat') : `${s.kind}:${clip.name}` }));
}

// ---------- Small helpers ----------
function median(a, k, W, skip) {
  const v = [];
  for (let j = Math.max(0, k - W); j <= Math.min(a.length - 1, k + W); j++) if (Math.abs(j - k) > skip) v.push(a[j]);
  v.sort((p, q) => p - q);
  return v.length ? v[v.length >> 1] : 0;
}
const r3 = x => (x === null || x === undefined || !Number.isFinite(x) ? x : Math.abs(x) >= 100 ? Math.round(x) : Math.round(x * 1000) / 1000);
const instOn = (f, name) => Object.values(f.tr).flat().find(i => i.name === name);
const WHERE = b => b.kind === 'in' ? `fade in of ${b.clip} from ${b.from}` : b.kind === 'chain' ? `hand-over ${b.from} -> ${b.clip}` : b.kind === 'out' ? `fade out of ${b.clip} to ${b.to}` :
  b.kind === 'loop' ? `loop seam of ${b.clip}` : b.kind === 'stop' ? 'the walk stopping on a foot plant' : 'the walk starting';
// Key times of a clip (bones it masks in, IK channels), sorted, unique
function keyTimes(c) {
  const ts = new Set();
  for (const [b, chans] of Object.entries(c.bones)) if (c.layer.mask[b] > 0) for (const keys of Object.values(chans)) for (const k of keys) ts.add(Math.round(k.t * 1e6) / 1e6);
  for (const spec of Object.values(c.ik)) for (const [ch, keys] of Object.entries(spec)) if (Array.isArray(keys)) for (const k of keys) if (k && typeof k.t === 'number') ts.add(Math.round(k.t * 1e6) / 1e6);
  return [...ts].sort((a, b) => a - b);
}

// ---------- One scene's analysis ----------
// rec: playScene's; rec0: the same scene with the springs off (or null). o.walkLegs: keep the leg points in the walk (the walk baseline)
function analyse(L, rec, rec0, o) {
  const opts = o || {}, frames = rec.frames, n = frames.length, rig = rec.player.rig, P = pointList(rig);
  const tan = Math.tan(rec.slope * Math.PI / 180);
  // Positions (px) per point
  const X = P.map(() => new Float64Array(n)), Y = P.map(() => new Float64Array(n));
  frames.forEach((f, k) => P.forEach((p, j) => { const q = p.get(f.J); X[j][k] = q.x * U; Y[j][k] = q.y * U; }));
  let X0 = null, Y0 = null;
  if (rec0 && rec0.frames.length === n) {
    X0 = P.map(() => new Float64Array(n)); Y0 = P.map(() => new Float64Array(n));
    rec0.frames.forEach((f, k) => P.forEach((p, j) => { const q = p.get(f.J); X0[j][k] = q.x * U; Y0[j][k] = q.y * U; }));
  }
  const walking = new Uint8Array(n);
  for (let k = 0; k < n; k++) walking[k] = frames[k].loco === 'walk' ? 1 : 0;
  const legOut = (j, k) => !opts.walkLegs && LEGS.has(P[j].name.replace(/^(near|far) /, '')) && (walking[k] || (k > 0 && walking[k - 1]) || (k > 1 && walking[k - 2]) || (k + 1 < n && walking[k + 1]));
  // 240 Hz: velocity change per substep (px/s), speed, acceleration, jerk
  const dv = P.map((p, j) => velocityChanges(X[j], Y[j], k => legOut(j, k)));
  const dvAt = (XX, YY, j, k) => k < 2 ? 0 : Math.hypot(XX[j][k] - 2 * XX[j][k - 1] + XX[j][k - 2], YY[j][k] - 2 * YY[j][k - 1] + YY[j][k - 2]) * RATE;
  // 30 fps: frames 8m + 7 (the end of each 1/30 s); jerk at the frame of the third difference's last sample; the step a point
  // makes from one drawn frame to the next (px), as the screen shows it: the app's stage draws the walk, its stop and its start in
  // place (FigureActionStage.track), so there the root's travel along the ground is taken out; standing, the figure is placed
  // where its root is
  const j30 = P.map(() => new Float64Array(n)), st30 = P.map(() => new Float64Array(n)), kin = {};
  const inPlace = k => frames[k].loco !== 'stand';
  P.forEach((p, j) => {
    for (let k = 2 * STEP - 1; k < n; k += STEP) {
      if (legOut(j, k) || legOut(j, k - STEP)) continue;
      const a = k - STEP, both = inPlace(k) || inPlace(a), dx = both ? frames[k].root * U - frames[a].root * U : 0;
      st30[j][k] = Math.hypot(X[j][k] - X[j][a] - dx, Y[j][k] - Y[j][a] - dx * tan);
    }
  });
  P.forEach((p, j) => {
    const out = k => legOut(j, k);
    const k2 = kinematics(X[j], Y[j], 1, 0, out), k3 = kinematics(X[j], Y[j], STEP, STEP - 1, out, (k, jj) => { j30[j][k] = jj; });
    kin[p.name] = { v240: k2.speed, a240: k2.acceleration, j240: k2.jerk, v30: k3.speed, a30: k3.acceleration, j30: k3.jerk };
  });

  // ---------- Pops ----------
  const hits = [];
  P.forEach((p, j) => { for (const h of pointPops(dv[j])) hits.push({ ...h, j, point: p.name }); });
  hits.sort((a, b) => a.k - b.k);
  const pops = [];
  for (const h of hits) {
    const ev = pops.length ? pops[pops.length - 1] : null;
    if (ev && h.k - ev.lastK <= T.merge) { ev.points.push(h.point); ev.lastK = Math.max(ev.lastK, h.k); if (h.dv > ev.dv) Object.assign(ev, { k: h.k, j: h.j, point: h.point, dv: h.dv, med: h.med }); }
    else pops.push({ k: h.k, j: h.j, point: h.point, dv: h.dv, med: h.med, points: [h.point], lastK: h.k });
  }
  for (const e of pops) {
    const j = e.j, k = e.k;
    e.kind = classify(X[j], Y[j], dv[j], k);
    e.px = e.dv / RATE;   // the displacement off the path in that substep (px)
    e.T = frames[k].T;
    e.whole = e.points.includes('hip') && e.points.length >= 8;
    // The springs' share (ablation): the same point's change with the follow-through springs off
    if (X0) { let d0 = 0; for (let i = Math.max(2, k - 1); i <= Math.min(n - 1, k + 1); i++) d0 = Math.max(d0, dvAt(X0, Y0, j, i)); e.springOff = d0; }
    e.causes = causesAt(L, rec, k, e);
  }

  // ---------- C1 breaks at instants: keys, fades' edges, seams, stop and start ----------
  const instants = [];
  const seen = {};
  for (let k = 1; k < n; k++) {
    const f = frames[k], g = frames[k - 1];
    for (const tr of Object.keys(f.tr)) for (const i of f.tr[tr]) {
      const c = rec.clips[i.name], was = (g.tr[tr] || []).find(x => x.name === i.name);
      if (!seen[i.name]) seen[i.name] = keyTimes(c);
      if (!was) { instants.push({ k, kind: 'fade', what: `fade-in start of ${i.name}` }); continue; }
      if (was.w < 0.9999 && i.w >= 0.9999 && was.w <= i.w) instants.push({ k, kind: 'fade', what: `fade-in end of ${i.name}` });
      if (i.t < was.t - 1e-9) instants.push({ k, kind: 'seam', what: `loop seam of ${i.name}` });
      else if (i.w > 0.05) for (const tk of seen[i.name]) if (tk > was.t + 1e-9 && tk <= i.t + 1e-9 && tk > 1e-9 && tk < c.duration - 1e-9) instants.push({ k, kind: 'key', what: `key of ${i.name} at ${fmt(tk, 3)} s` });
    }
    for (const tr of Object.keys(g.tr)) for (const i of g.tr[tr]) if (!(f.tr[tr] || []).some(x => x.name === i.name)) instants.push({ k, kind: 'fade', what: i.w > 0.99 ? `covered ${i.name} leaves the track` : `fade-out end of ${i.name}` });
    if (f.loco !== g.loco) instants.push({ k, kind: 'transition', what: `${g.loco} -> ${f.loco}` });
  }
  for (const e of rec.events) if (e.name === 'clipEnd') instants.push({ k: e.k, kind: 'fade', what: `${e.data && e.data.cut ? 'cut' : 'fade-out start'} of ${e.source}` });
  const c1 = [];
  for (const ins of instants) {
    let best = null;
    for (let j = 0; j < P.length; j++) for (let k = Math.max(2, ins.k - 1); k <= Math.min(n - 1, ins.k + 2); k++) {
      const d = dv[j][k];
      if (d < T.c1Floor) continue;
      const med = median(dv[j], k, T.window, T.skip), ex = d - med;
      if (ex < T.c1Floor || d < T.c1Ratio * med) continue;
      if (!best || ex > best.excess) best = { ...ins, at: k, j, T: frames[k].T, point: P[j].name, dv: d, med, excess: ex };
    }
    if (best) { best.type = classify(X[best.j], Y[best.j], dv[best.j], best.at); c1.push(best); }
  }

  // ---------- Feet: planted heels and balls ----------
  // (skate and slide along the ground: the planted point's height may still settle by up to T.planted)
  const feet = [];
  for (const i of [0, 1]) for (const which of ['heel', 'ball']) {
    const j = P.findIndex(p => p.name === `${SIDES[i]} ${which}`);
    for (const r of plantedRuns(X[j], Y[j], tan)) {
      let walk = 0;
      for (let k = r.k0; k <= r.k1; k++) walk += walking[k];
      feet.push({ foot: `${SIDES[i]} ${which}`, ...r, T0: frames[r.k0].T, T1: frames[r.k1].T, walk: walk > (r.k1 - r.k0 + 1) / 2 });
    }
  }

  // ---------- Jitter: hip and root ----------
  const hj = P.findIndex(p => p.name === 'hip'), roots = new Float64Array(n);
  for (let k = 0; k < n; k++) roots[k] = frames[k].root * U;
  const jit = jitter(X[hj], Y[hj]), rootJit = jitter(roots, null);

  // ---------- Swaps, draw order, eyes ----------
  const swaps = [], orders = [];
  const slotPoint = { hand_near: 'near hand', hand_far: 'far hand', eye: 'eye', mouth: 'head', scarf_tail: 'scarf tip' };
  const speedOf = (name, k) => { const j = P.findIndex(p => p.name === name); if (j < 0) return null; const a = Math.max(0, k - 4), b = Math.min(n - 1, k + 4); return Math.hypot(X[j][b] - X[j][a], Y[j][b] - Y[j][a]) / ((b - a) / RATE); };
  const defaults = {};
  for (const s of rig.slots || []) defaults[s.slot] = s.default;
  const stateOf = (sw, slot) => (sw && sw[slot] !== undefined ? sw[slot] : defaults[slot] === undefined ? null : defaults[slot]);
  for (let k = 1; k < n; k++) {
    const a = frames[k - 1].swaps || {}, b = frames[k].swaps || {};
    for (const slot of new Set([...Object.keys(a), ...Object.keys(b)])) {
      const from = stateOf(a, slot), to = stateOf(b, slot);
      if (from === to) continue;
      swaps.push({ k, T: frames[k].T, slot, from, to, source: swapSource(L, rec, k, slot, from, to), speed: speedOf(slotPoint[slot] || 'head', k) });
    }
    const oa = JSON.stringify(frames[k - 1].order || null), ob = JSON.stringify(frames[k].order || null);
    if (oa !== ob) orders.push({ k, T: frames[k].T, from: frames[k - 1].order || null, to: frames[k].order || null, speed: { near: speedOf('near hand', k), far: speedOf('far hand', k) } });
  }
  const eyes = eyeTrack(frames, defaults.eye || 'open');
  return { rec, P, n, X, Y, dv, j30, st30, kin, pops, c1, feet, jit, rootJit, swaps, orders, eyes, walking, legOut };
}

// ---------- The measures on one point's path (px, 240 Hz; pure, for the tests too) ----------
// Its velocity change per substep, |p(k) - 2 p(k-1) + p(k-2)| x 240 (px/s); 0 where out(k) leaves it out and at k < 2
function velocityChanges(X, Y, out) {
  const n = X.length, dv = new Float64Array(n);
  for (let k = 2; k < n; k++) if (!(out && out(k))) dv[k] = Math.hypot(X[k] - 2 * X[k - 1] + X[k - 2], Y[k] - 2 * Y[k - 1] + Y[k - 2]) * RATE;
  return dv;
}
// Its pops: substeps whose change is at least T.popFloor and T.popRatio times the local median, runs within T.merge kept as their
// worst substep: [{ k, dv, med }]
function pointPops(dv) {
  const out = [];
  let run = null;
  for (let k = 2; k < dv.length; k++) {
    const d = dv[k];
    if (d < T.popFloor) continue;
    const med = median(dv, k, T.window, T.skip);
    if (d < T.popRatio * med) continue;
    if (run && k - run.last <= T.merge) { run.last = k; if (d > run.dv) Object.assign(run, { k, dv: d, med }); }
    else { run = { k, dv: d, med, last: k }; out.push(run); }
  }
  return out.map(({ k, dv: d, med }) => ({ k, dv: d, med }));
}
// What kind of break the velocity change at substep k is: 'jump', the point moved in one substep and carried on (the change
// reverses the next or the last substep: a C0 step); 'snap', the change per substep stays at least half as large for the 2nd to
// 5th substeps after it or before it (a step in acceleration, as an IK weight's ease starting over a large gap); 'burst', it
// spreads over the neighbouring substeps and dies within a few (a brief, sharp turn); 'kink', one substep alone (a C1 break)
function classify(X, Y, dv, k) {
  const n = X.length, d2 = i => ({ x: X[i] - 2 * X[i - 1] + X[i - 2], y: Y[i] - 2 * Y[i - 1] + Y[i - 2] });
  const a = d2(k), la = Math.hypot(a.x, a.y);
  for (const i of [k + 1, k - 1]) {
    if (i < 2 || i >= n) continue;
    const q = d2(i);
    if (Math.hypot(q.x, q.y) > 0.5 * la && Math.hypot(a.x + q.x, a.y + q.y) < 0.5 * la) return 'jump';
  }
  const mean = (s, e) => { let t = 0, m = 0; for (let i = Math.max(2, s); i <= Math.min(n - 1, e); i++) { t += dv[i]; m++; } return m ? t / m : 0; };
  if (mean(k + 2, k + 5) >= 0.5 * dv[k] || mean(k - 5, k - 2) >= 0.5 * dv[k]) return 'snap';
  if (Math.max(k + 1 < n ? dv[k + 1] : 0, dv[k - 1] || 0) >= 0.35 * dv[k]) return 'burst';
  return 'kink';
}
// A contact point's planted runs: within T.planted px of the ground (y = x tan(slope), y up) for at least T.plantedMin substeps;
// each with how far it moves along the ground from where it was planted (drift, px) and its fastest move while planted (slide, px/s)
function plantedRuns(X, Y, tan) {
  const n = X.length, out = [], gx = Math.cos(Math.atan(tan)), gy = Math.sin(Math.atan(tan));
  let a = -1;
  const close = (s, e) => {
    if (e - s + 1 < T.plantedMin) return;
    let drift = 0, slide = 0;
    for (let k = s; k <= e; k++) {
      drift = Math.max(drift, Math.abs((X[k] - X[s]) * gx + (Y[k] - Y[s]) * gy));
      if (k > s) slide = Math.max(slide, Math.abs((X[k] - X[k - 1]) * gx + (Y[k] - Y[k - 1]) * gy) * RATE);
    }
    out.push({ k0: s, k1: e, drift, slide });
  };
  for (let k = 0; k < n; k++) {
    const h = Y[k] - X[k] * tan, down = h < T.planted && h > -50;
    if (down && a < 0) a = k;
    if (!down && a >= 0) { close(a, k - 1); a = -1; }
  }
  if (a >= 0) close(a, n - 1);
  return out;
}
// The high-frequency part of a path: the fourth difference over sqrt(70) at each substep (px; Y null for a scalar): white noise of
// s px reads s on average, a smooth path up to a cubic reads 0
function jitter(X, Y) {
  const n = X.length, out = new Float64Array(n), S70 = Math.sqrt(70);
  const d4 = (A, k) => A[k - 2] - 4 * A[k - 1] + 6 * A[k] - 4 * A[k + 1] + A[k + 2];
  for (let k = 2; k < n - 2; k++) out[k] = (Y ? Math.hypot(d4(X, k), d4(Y, k)) : Math.abs(d4(X, k))) / S70;
  return out;
}
// Speed, acceleration and jerk of a path sampled every `every` substeps (1: 240 Hz, 8: 30 fps, from substep `from`), by first,
// second and third differences: their peaks (px/s, px/s², px/s³); a difference that reaches a substep out(k) leaves out is skipped;
// onJerk(k, jerk) sees each third difference at its last sample
function kinematics(X, Y, every, from, out, onJerk) {
  const h = every / RATE, idx = [], skip = k => !!(out && out(k));
  for (let k = from || 0; k < X.length; k += every) idx.push(k);
  let v = 0, a = 0, j = 0;
  for (let m = 1; m < idx.length; m++) {
    const [p0, p1, p2, p3] = [idx[m - 3], idx[m - 2], idx[m - 1], idx[m]];
    if (skip(p3) || skip(p2)) continue;
    v = Math.max(v, Math.hypot(X[p3] - X[p2], Y[p3] - Y[p2]) / h);
    if (m < 2 || skip(p1)) continue;
    a = Math.max(a, Math.hypot(X[p3] - 2 * X[p2] + X[p1], Y[p3] - 2 * Y[p2] + Y[p1]) / (h * h));
    if (m < 3 || skip(p0)) continue;
    const jj = Math.hypot(X[p3] - 3 * X[p2] + 3 * X[p1] - X[p0], Y[p3] - 3 * Y[p2] + 3 * Y[p1] - Y[p0]) / (h * h * h);
    j = Math.max(j, jj);
    if (onJerk) onJerk(p3, jj);
  }
  return { speed: v, acceleration: a, jerk: j };
}

// The attachment change's source: a playing clip that swaps the slot, a blink, the look-at's eye
function swapSource(L, rec, k, slot, from, to) {
  const f = rec.frames[k], g = rec.frames[k - 1];
  for (const fr of [f, g]) for (const i of Object.values(fr.tr).flat()) {
    const c = rec.clips[i.name];
    if (!c || !c.swaps) continue;
    for (const key of Object.keys(c.swaps)) if (slot in L.R.swapsFor({ [key]: 'x' }, 'v2') || key === slot) return `clip ${i.name}`;
  }
  const blink = new Set(['open', 'half', 'closed']);
  if (slot === 'eye' && blink.has(from) && blink.has(to)) return 'blink';
  if (slot === 'eye' && (from === 'up' || to === 'up')) return 'look-at';
  return 'player';
}
// The eye at 30 fps: its changes, blinks (frames shown half and closed), the look-at's 'up' switching, and one-frame flicker
function eyeTrack(frames, def) {
  const seq = [];
  for (let k = STEP - 1; k < frames.length; k += STEP) seq.push((frames[k].swaps && frames[k].swaps.eye) || def);
  const blinks = [], blinkSet = new Set(['half', 'closed']);
  let run = null, changes = 0, up = 0, flicker = 0;
  for (let m = 0; m < seq.length; m++) {
    if (m && seq[m] !== seq[m - 1]) { changes++; if (seq[m] === 'up' || seq[m - 1] === 'up') up++; }
    if (m >= 2 && seq[m] === seq[m - 2] && seq[m - 1] !== seq[m] && !blinkSet.has(seq[m - 1]) && !blinkSet.has(seq[m])) flicker++;
    if (blinkSet.has(seq[m])) { if (!run) { run = { m, half: 0, closed: 0 }; blinks.push(run); } run[seq[m]]++; } else run = null;
  }
  // 240 Hz: the look-at's eye switching on and off within a frame (chatter the 30 fps sampling may or may not catch)
  let chatter = 0, last = null, lastK = -1e9;
  for (let k = 0; k < frames.length; k++) {
    const u = ((frames[k].swaps && frames[k].swaps.eye) || def) === 'up';
    if (last !== null && u !== last) { if (k - lastK < STEP) chatter++; lastK = k; }
    last = u;
  }
  // (a run of half or closed eyes longer than 0.3 s is a clip's, not a blink)
  return { frames: seq.length, changes, blinks: blinks.filter(b => b.half + b.closed <= 9).map(b => ({ half: b.half, closed: b.closed })), held: blinks.filter(b => b.half + b.closed > 9).length, up, flicker, chatter };
}

// ---------- Causes ----------
// What happens within T.causeWindow substeps of a pop at frame k, most specific first
function causesAt(L, rec, k, e) {
  const frames = rec.frames, n = frames.length, W = T.causeWindow, a = Math.max(1, k - W), b = Math.min(n - 1, k + W), out = [];
  const add = (rank, kind, text) => { if (!out.some(c => c.text === text)) out.push({ rank, kind, text }); };
  for (const ev of rec.events) {
    if (ev.k < a - 1 || ev.k > b) continue;
    if (ev.name === 'loopStart') add(1, 'loop seam', `loop seam of ${ev.source}`);
    else if (ev.name === 'clipStart') add(2, 'clip start', `start of ${ev.source}`);
    else if (ev.name === 'clipEnd') add(2, 'clip end', `${ev.data && ev.data.cut ? 'cut' : 'fade-out start'} of ${ev.source}`);
    else if (ev.name === 'footPlant') add(5, 'foot plant', `foot plant (${ev.source === 'walk' ? 'the walk' : ev.source})`);
    else if (ev.name === 'stopped') add(4, 'stop/start', 'the stop ends: the stand takes the feet');
    else if (ev.name === 'walking') add(4, 'stop/start', 'the start ends: the walk takes over');
    else add(5, 'event', `${ev.name} of ${ev.source}`);
  }
  for (let i = a; i <= b; i++) {
    const f = frames[i], g = frames[i - 1];
    if (f.loco !== g.loco) add(4, 'stop/start', { 'walk>toStand': 'the stop begins (a foot pinned, the other steps)', 'toStand>stand': 'the stop ends: the stand takes the feet',
      'stand>toWalk': 'the start begins (a foot pinned, the other steps)', 'toWalk>walk': 'the start ends: the walk takes over' }[`${g.loco}>${f.loco}`] || `${g.loco} -> ${f.loco}`);
    for (const tr of Object.keys(g.tr)) for (const x of g.tr[tr]) if (!(f.tr[tr] || []).some(y => y.name === x.name)) add(2, 'clip end', x.w > 0.99 ? `covered ${x.name} leaves the track (its IK goes with it)` : `fade-out end of ${x.name}`);
    const la = g.look ? g.look.weight : 0, lb = f.look ? f.look.weight : 0;
    if ((la <= 1e-6) !== (lb <= 1e-6)) add(3, 'IK switch', `look-at ${lb > la ? 'on' : 'off'}`);
  }
  // IK effectors switching on or off (their weight times the instance's leaving or reaching zero)
  const effW = (f, name) => { const out2 = {}; for (const i of Object.values(f.tr).flat()) { const c = rec.clips[i.name]; if (!c) continue; for (const [eff, spec] of Object.entries(c.ik)) out2[`${eff} of ${i.name}`] = L.R.sampleKeys(spec.weight, i.t) * i.w; if (c.pins) for (const [ft, keys] of Object.entries(c.pins)) out2[`pin ${ft} of ${i.name}`] = L.R.sampleKeys(keys, i.t) * i.w; } return out2; };
  const w0 = effW(frames[a - 1], null), w1 = effW(frames[b], null);
  for (const key of new Set([...Object.keys(w0), ...Object.keys(w1)])) {
    const p = w0[key] || 0, q = w1[key] || 0;
    if ((p <= 1e-6) !== (q <= 1e-6)) add(3, 'IK switch', `IK ${key} ${q > p ? 'on' : 'off'}`);
  }
  // A key of a playing clip, a fade in progress, the stop or the start in progress (its share u, as locoPose has it)
  const f = frames[k];
  if (f.loco === 'toStand' || f.loco === 'toWalk') {
    let s = k, e = k;
    while (s > 0 && frames[s - 1].loco === f.loco) s--;
    while (e < n - 1 && frames[e + 1].loco === f.loco) e++;
    add(4.5, 'stop/start', `inside the ${f.loco === 'toStand' ? 'stop' : 'start'} (u = ${fmt((k - s + 1) / (e - s + 2), 2)} of ${fmt((e - s + 2) / RATE, 2)} s)`);
  }
  for (const i of Object.values(f.tr).flat()) {
    const c = rec.clips[i.name];
    if (!c) continue;
    if (i.w > 0.001 && i.w < 0.999) add(7, 'fade', `fade of ${i.name} (weight ${fmt(i.w, 2)})`);
    if (i.w > 0.05) for (const tk of keyTimes(c)) if (Math.abs(tk - i.t) <= 2.5 / RATE) add(6, 'key', `key of ${i.name} at ${fmt(tk, 3)} s`);
  }
  // A foot changing its pivot: footFromContact and contactOf turn the foot about the heel for roll >= 0 and about the ball below
  // it, so the ankle's path is continuous but its velocity is not when the roll crosses 0 while it is changing
  if (e && /knee|ankle|heel|ball|toe/.test(e.point)) {
    const i = /^far/.test(e.point) ? 1 : 0, roll = q => frames[q].J.leg[i].pitch - rec.slope;
    for (let q = a; q <= b; q++) if ((roll(q - 1) >= 0) !== (roll(q) >= 0)) {
      add(3.4, 'foot pivot', `the ${SIDES[i]} foot's pivot switches ${roll(q) >= 0 ? 'ball -> heel' : 'heel -> ball'} (its roll crosses 0 at ${fmt(Math.abs(roll(q) - roll(q - 1)) * RATE, 0)} deg/s)`);
      break;
    }
  }
  // A limb near full reach: two-bone IK turns its middle joint ever faster as the limb straightens (acos near 1)
  if (e && /knee|ankle|heel|ball|toe|elbow|wrist|hand|fingertips/.test(e.point)) {
    const i = /^far/.test(e.point) ? 1 : 0, J = f.J, C = rec.player.rig.consts, A = rec.player.rig.kin.ARM;
    const legX = Math.hypot(J.leg[i].ankle.x - J.hip.x, J.leg[i].ankle.y - J.hip.y) / (C.THIGH + C.SHIN);
    const armX = Math.hypot(J.arm[i].wrist.x - J.arm[i].shoulder.x, J.arm[i].wrist.y - J.arm[i].shoulder.y) / (A[i].UARM + A[i].FARM);
    const x = /knee|ankle|heel|ball|toe/.test(e.point) ? legX : armX;
    if (x >= T.straight) add(3.5, 'IK reach', `the ${SIDES[i]} ${/knee|ankle|heel|ball|toe/.test(e.point) ? 'leg' : 'arm'} at ${fmt(100 * x, 1)} % of its length (IK near full reach)`);
  }
  if (e && e.springOff !== undefined && e.springOff < T.springShare * e.dv) add(out.length ? 8 : 0, 'springs', `follow-through springs (${fmt(100 * (1 - e.springOff / e.dv), 0)} % of it)`);
  if (!out.length) {
    const on = Object.values(f.tr).flat().filter(i => i.w > 0.5).pop();
    add(9, 'inside', on ? `inside ${on.name} (${fmt(on.t, 2)} s into it)` : f.loco === 'walk' ? 'inside the walk' : `the ${f.loco}`);
  }
  return out.sort((p, q) => p.rank - q.rank);
}

// ---------- Scores ----------
// The score set over frames a..b of a scene's analysis A (points: all, or the given names)
function spanScore(A, a, b, label) {
  a = Math.max(0, a); b = Math.min(A.n - 1, b);
  let worstJerk = 0, jerkAt = null, step30 = 0, stepAt = null, fastFrames = 0;
  for (let j = 0; j < A.P.length; j++) for (let k = a; k <= b; k++) {
    if (A.j30[j][k] > worstJerk) { worstJerk = A.j30[j][k]; jerkAt = { point: A.P[j].name, T: A.rec.frames[k].T }; }
    if (A.st30[j][k] > step30) { step30 = A.st30[j][k]; stepAt = { point: A.P[j].name, T: A.rec.frames[k].T }; }
  }
  for (let k = a; k <= b; k++) if ((k + 1) % STEP === 0 && A.P.some((p, j) => A.st30[j][k] > T.fast)) fastFrames++;
  const pops = A.pops.filter(e => e.k >= a && e.k <= b), c1 = A.c1.filter(e => e.at >= a && e.at <= b);
  const worst = pops.reduce((m, e) => (!m || e.dv > m.dv ? e : m), null), worstC1 = c1.reduce((m, e) => (!m || e.excess > m.excess ? e : m), null);
  const feet = A.feet.filter(r => !r.walk && r.k1 >= a && r.k0 <= b), walkFeet = A.feet.filter(r => r.walk && r.k1 >= a && r.k0 <= b);
  const skate = feet.reduce((m, r) => (!m || r.drift > m.drift ? r : m), null), walkSkate = walkFeet.reduce((m, r) => (!m || r.drift > m.drift ? r : m), null);
  let s2 = 0, m = 0, peak = 0, rs2 = 0, rpeak = 0;
  for (let k = Math.max(2, a); k <= Math.min(A.n - 3, b); k++) { s2 += A.jit[k] ** 2; m++; peak = Math.max(peak, A.jit[k]); rs2 += A.rootJit[k] ** 2; rpeak = Math.max(rpeak, A.rootJit[k]); }
  return {
    label, T0: A.rec.frames[a].T, T1: A.rec.frames[b].T,
    worstJerk, jerkAt, step30, stepAt, fastFrames, pops: pops.length, worstPop: worst ? worst.dv : 0, worstPopAt: worst ? { point: worst.point, T: worst.T, kind: worst.kind, cause: worst.causes[0].text } : null,
    c1: c1.length, worstC1: worstC1 ? worstC1.excess : 0, worstC1At: worstC1 ? { point: worstC1.point, T: worstC1.T, what: worstC1.what } : null,
    skate: skate ? skate.drift : 0, skateAt: skate ? { foot: skate.foot, T: skate.T0 } : null, slide: skate ? skate.slide : 0, walkSkate: walkSkate ? walkSkate.drift : 0,
    jitter: m ? Math.sqrt(s2 / m) : 0, jitterPeak: peak, rootJitter: m ? Math.sqrt(rs2 / m) : 0, rootJitterPeak: rpeak,
  };
}
// The worse of two score sets, key by key (the worst of a clip over its scenes, of a transition over the scenes it appears in)
const SCORE_KEYS = ['worstJerk', 'step30', 'fastFrames', 'pops', 'worstPop', 'c1', 'worstC1', 'skate', 'slide', 'walkSkate', 'jitter', 'jitterPeak', 'rootJitter', 'rootJitterPeak'];
function worse(a, b) {
  if (!a) return { ...b };
  const out = { ...a };
  for (const k of SCORE_KEYS) if ((b[k] || 0) > (a[k] || 0)) { out[k] = b[k]; const at = { worstJerk: 'jerkAt', step30: 'stepAt', worstPop: 'worstPopAt', worstC1: 'worstC1At', skate: 'skateAt' }[k]; if (at) out[at] = b[at]; }
  // (the scenes it was measured in, each once: the sit chain's scene serves its three clips)
  out.sceneKeys = new Set([...(a.sceneKeys || []), ...(b.sceneKeys || [])]);
  out.scenes = out.sceneKeys.size || (a.scenes || 1) + (b.scenes || 1);
  return out;
}

// ---------- Art: how far a swap's drawn art jumps ----------
const artCache = {};
function artStats(L, rig, slot, attachment) {
  const S = (rig.slots || []).find(s => s.slot === slot);
  if (!S || attachment === 'none') return null;
  const key = S.images[attachment === null ? '' : attachment] || S.images[S.default] || S.images[''];
  if (!key) return null;
  if (artCache[key] !== undefined) return artCache[key];
  // (as rig.js's imageOf: a v2 image, else the first PSD's part of that name)
  const im = (L.ART.images && L.ART.images[key]) || (L.ART.parts && L.ART.parts[key]), file = path.join(L.ROOT, 'art', im && im.standIn ? 'standins' : '', `${key}.png`);
  if (!im || !fs.existsSync(file)) return (artCache[key] = null);
  const png = readPNG(fs.readFileSync(file)), [x0, y0] = im.bbox, mask = new Uint8Array(png.width * png.height);
  let sx = 0, sy = 0, sa = 0, painted = 0;
  for (let y = 0; y < png.height; y++) for (let x = 0; x < png.width; x++) {
    const al = png.rgba[(y * png.width + x) * 4 + 3] / 255;
    sx += al * (x0 + x + 0.5); sy += al * (y0 + y + 0.5); sa += al;
    if (al >= 0.5) { mask[y * png.width + x] = 1; painted++; }
  }
  return (artCache[key] = { key, x0, y0, w: png.width, h: png.height, cx: sx / sa, cy: sy / sa, area: sa, painted, mask });
}
// The drawn change of a swap: the art's centroid moving (px) and the share of the painted pixels (either image's) that change
function artJump(L, rig, slot, from, to) {
  const A = artStats(L, rig, slot, from), B = artStats(L, rig, slot, to);
  if (!A && !B) return null;
  if (!A || !B) return { shift: null, changed: 1, area: (A || B).painted, hidden: true };
  if (A === B) return { shift: 0, changed: 0, area: 0, hidden: false, same: true };   // no image of its own: the default is drawn
  const at = (S, x, y) => { const i = x - S.x0, j = y - S.y0; return i >= 0 && j >= 0 && i < S.w && j < S.h ? S.mask[j * S.w + i] : 0; };
  let both = 0, either = 0;
  for (let y = Math.min(A.y0, B.y0); y < Math.max(A.y0 + A.h, B.y0 + B.h); y++) for (let x = Math.min(A.x0, B.x0); x < Math.max(A.x0 + A.w, B.x0 + B.w); x++) {
    const p = at(A, x, y), q = at(B, x, y);
    if (p || q) either++;
    if (p && q) both++;
  }
  return { shift: Math.hypot(B.cx - A.cx, B.cy - A.cy), changed: either ? 1 - both / either : 0, area: either - both, hidden: false };
}

// ---------- Analytic key breaks of the clips' curves ----------
// Every interior key of every channel a clip plays (masked bones, IK channels): the slope leaving it against the slope arriving
// (channel units per second: degrees, px for lengths, weight), and a step in value (a 'hold' segment ends in a jump)
function keyBreaks(R, clip) {
  const c = R.parseClip(clip), out = [];
  const scan = (label, keys, unit) => {
    if (!Array.isArray(keys) || keys.length < 3 || typeof keys[0].v !== 'number') return;
    // one-sided slopes with Richardson's step (2 D(h/2) - D(h)), so a curve's own bend does not read as a break
    const h = 1e-4, at = t => R.sampleKeys(keys, t);
    for (let j = 1; j < keys.length - 1; j++) {
      const t = keys[j].t, v = at(t), D = (s, g) => s * (at(t + s * g) - v) / g;
      const l = 2 * D(-1, h / 2) - D(-1, h), r = 2 * D(1, h / 2) - D(1, h);
      const eps = 1e-7, step = Math.abs(at(t + eps) - at(t - eps) - (l + r) * eps) > 1e-5 ? Math.abs(at(t + eps) - at(t - eps)) : 0;
      const ease = e => (e === undefined ? 'smooth' : Array.isArray(e) ? 'bezier' : e);
      const brk = step ? 0 : Math.abs(r - l) * unit;   // (across a step the slopes mean nothing)
      // (what is left of a smooth curve's own bend after Richardson's step is far below 1 % of its slope)
      if (brk > 0.01 * Math.max(5, Math.abs(l * unit), Math.abs(r * unit)) || step * unit > 1e-6) out.push({ channel: label, t, slopeBreak: brk, step: step * unit, eases: `${ease(keys[j - 1].ease)} -> ${ease(keys[j].ease)}` });
    }
  };
  for (const [b, chans] of Object.entries(c.bones)) if (c.layer.mask[b] > 0) for (const [k, keys] of Object.entries(chans)) scan(`${b}.${k}`, keys, k === 'rot' ? 1 : U);
  for (const [e, spec] of Object.entries(c.ik)) for (const [k, keys] of Object.entries(spec)) if (Array.isArray(keys)) scan(`ik ${e}.${k}`, keys, k === 'weight' || k === 'roll' || k === 'rot' ? 1 : U);
  return out.sort((p, q) => q.slopeBreak - p.slopeBreak);
}

// ---------- The library ----------
// opts: { names: [clip names] (default all), ablation: true, clips: the clip set (default the canonical ones), log: fn }
function measureLibrary(L, opts) {
  const o = Object.assign({ ablation: true, log: () => {} }, opts || {});
  const clips = o.clips || L.clips, names = o.names || Object.keys(clips);
  const sceneCache = {}, result = { scenes: [], clips: {}, transitions: {}, baselines: {}, pops: [], c1: [], swaps: [], orders: [], eyes: [], keyBreaks: {} };
  const run = (scene) => {
    if (sceneCache[scene.key]) return sceneCache[scene.key];
    const rec = playScene(L, clips, scene, {}), rec0 = o.ablation ? playScene(L, clips, scene, { secondary: false }) : null;
    const A = analyse(L, rec, rec0, { walkLegs: scene.kind === 'baseWalk' || !!RIG_SCENES[scene.kind] });
    A.scene = scene;
    A.bounds = rec.rigBounds ? rec.rigBounds : scene.kind === 'baseWalk' || scene.kind === 'baseStand' ? [] : TR.boundariesOf(rec, scene.name).map(b => ({ ...b, where: WHERE(b) }));
    sceneCache[scene.key] = A;
    result.scenes.push(A);
    o.log(`${scene.key}: ${A.n} substeps, ${A.pops.length} pops, ${A.c1.length} C1 breaks`);
    return A;
  };
  // Baselines
  for (const b of BASELINES) {
    const A = run({ ...b, key: b.kind });
    result.baselines[b.label] = spanScore(A, 0, A.n - 1, b.label);
    for (const bd of A.bounds) result.transitions[bd.where] = worse(result.transitions[bd.where], { ...spanScore(A, bd.i0 - Math.round(T.margin * RATE), bd.i1 + Math.round(T.margin * RATE), bd.where), kind: bd.kind, player: true, sceneKeys: new Set([A.scene.key]) });
  }
  // Clips in their contexts
  for (const name of names) {
    const clip = clips[name];
    for (const scene of scenesOf(L, clip)) {
      const A = run(scene);
      // the clip: the frames its instance is on the track (each stay; the worst over them)
      let a = -1;
      const stays = [];
      for (let k = 0; k < A.n; k++) { const on = !!instOn(A.rec.frames[k], name); if (on && a < 0) a = k; if (!on && a >= 0) { stays.push([a, k - 1]); a = -1; } }
      if (a >= 0) stays.push([a, A.n - 1]);
      for (const [s, e] of stays) result.clips[name] = worse(result.clips[name], spanScore(A, s, e, name));
      // its transitions: each boundary of the clip (the whole chain in a seated scene), the stop and start as the player's own
      for (const b of A.bounds) {
        const mine = b.clip === name || ['seat', 'seated'].includes(scene.kind) || b.kind === 'stop' || b.kind === 'start';
        if (!mine) continue;
        const M = Math.round(T.margin * RATE);
        result.transitions[b.where] = worse(result.transitions[b.where], { ...spanScore(A, b.i0 - M, b.i1 + M, b.where), kind: b.kind, player: b.kind === 'stop' || b.kind === 'start', sceneKeys: new Set([A.scene.key]) });
      }
    }
    result.keyBreaks[name] = keyBreaks(L.R, clip);
  }
  for (const k of Object.keys(result.clips)) delete result.clips[k].scenes;
  for (const name of names) if (!result.clips[name]) throw new Error(`smoothness: clip "${name}" never played`);
  // Pops, C1 breaks, swaps, orders and eyes over every scene, each with where it happens
  const M = T.margin;
  const ownerOf = (A, Tq) => {
    let best = null, bd = Infinity;
    for (const b of A.bounds) {
      if (Tq < b.T0 - M - 1e-9 || Tq > b.T1 + M + 1e-9) continue;
      const d = Tq < b.T0 ? b.T0 - Tq : Tq > b.T1 ? Tq - b.T1 : 0;
      if (d < bd) { bd = d; best = b; }
    }
    return best;
  };
  for (const A of result.scenes) {
    const sceneLabel = A.scene.name ? `${A.scene.name}: ${A.scene.label}` : A.scene.label;
    for (const e of A.pops) {
      const b = ownerOf(A, e.T), f = A.rec.frames[e.k], on = Object.values(f.tr).flat().filter(i => i.w > 0.01);
      result.pops.push({ scene: sceneLabel, sceneKey: A.scene.key, T: e.T, point: e.point, points: e.points.length, whole: e.whole, dv: e.dv, med: e.med, px: e.px, kind: e.kind,
        vis: e.dv / T.vis, where: b ? b.where : on.length ? `inside ${on.map(i => `${i.name} (${fmt(i.t, 2)} s)`).join(', ')}` : f.loco === 'walk' ? 'inside the walk' : `the ${f.loco}`,
        boundary: b ? b.kind : 'inside', causes: e.causes.map(c => c.text), causeKinds: e.causes.map(c => c.kind), springOff: e.springOff, clipT: on.length ? on[on.length - 1].t : null });
    }
    for (const e of A.c1) { const b = ownerOf(A, e.T); result.c1.push({ scene: sceneLabel, T: e.T, kind: e.kind, type: e.type, what: e.what, point: e.point, dv: e.dv, med: e.med, excess: e.excess, where: b ? b.where : 'inside' }); }
    for (const s of A.swaps) result.swaps.push({ scene: sceneLabel, ...s, jump: artJump(L, A.rec.player.rig, s.slot, s.from, s.to) });
    for (const s of A.orders) result.orders.push({ scene: sceneLabel, ...s });
    result.eyes.push({ scene: sceneLabel, ...A.eyes });
  }
  return result;
}

// Pops grouped across scenes: the same pop (where, point, kind, size within 10 %) in several scenes is one row with a count
function groupPops(pops) {
  const groups = [];
  for (const p of pops.slice().sort((a, b) => b.dv - a.dv)) {
    const g = groups.find(x => x.where === p.where && x.point === p.point && x.kind === p.kind && Math.abs(x.dv - p.dv) <= 0.1 * x.dv && x.causes[0] === p.causes[0]);
    if (g) { g.count++; g.scenes.add(p.scene.split(':')[0]); } else groups.push({ ...p, count: 1, scenes: new Set([p.scene.split(':')[0]]) });
  }
  return groups;
}
// Swaps grouped: one row per slot, from, to and source, with the art's jump and the slowest the part moved at one
function groupSwaps(swaps) {
  const out = new Map();
  for (const s of swaps) {
    const key = `${s.slot}|${s.from}|${s.to}|${s.source}`, g = out.get(key) || { slot: s.slot, from: s.from, to: s.to, source: s.source, count: 0, jump: s.jump, minSpeed: Infinity, maxSpeed: 0 };
    g.count++; g.minSpeed = Math.min(g.minSpeed, s.speed); g.maxSpeed = Math.max(g.maxSpeed, s.speed);
    out.set(key, g);
  }
  return [...out.values()].sort((a, b) => ((b.jump && b.jump.shift) || 0) - ((a.jump && a.jump.shift) || 0));
}
// Breaks at instants grouped across scenes (one row per instant, point and size within 10 %), and per kind of instant
function groupBreaks(list) {
  const groups = [];
  for (const b of list.slice().sort((p, q) => q.excess - p.excess)) {
    const what = b.what.replace(/ at [0-9.]+ s$/, ''), g = groups.find(x => x.whatKey === what && x.point === b.point && Math.abs(x.excess - b.excess) <= 0.1 * x.excess);
    if (g) g.count++; else groups.push({ ...b, whatKey: what, count: 1 });
  }
  const kinds = {};
  for (const g of groups) { const k = kinds[g.kind] || (kinds[g.kind] = { kind: g.kind, count: 0, worst: 0, types: {} }); k.count++; k.worst = Math.max(k.worst, g.excess); k.types[g.type] = (k.types[g.type] || 0) + 1; }
  return { groups, kinds: Object.values(kinds).sort((a, b) => b.worst - a.worst) };
}
// Roughness by cause: pops (sum of vis) and C1 breaks per cause kind, over unique pops
function byCause(r) {
  const out = {};
  for (const g of groupPops(r.pops)) {
    const k = g.causeKinds ? g.causeKinds[0] : 'inside';
    const o = out[k] || (out[k] = { kind: k, pops: 0, vis: 0, worst: 0, scenes: 0 });
    o.pops++; o.vis += g.vis; o.worst = Math.max(o.worst, g.dv); o.scenes += g.count;
  }
  return Object.values(out).sort((a, b) => b.vis - a.vis);
}

// ---------- Frame pacing ----------
// The app samples a pose per TimelineView(.animation(minimumInterval: 1/30)) frame, at the frame's Date. A model of where those
// frames land on a 60 Hz and a 120 Hz display, and of which time each frame's pose is for, and what that does to a walking figure
// (its limbs relative to the hip, and its travel). Models (n0 = vsyncs a 30 fps frame should take: 2 at 60 Hz, 4 at 120 Hz):
// - 'late render': every n0 vsyncs, each frame presented one vsync late with probability pLate (the render missed its vsync; the
//   callback, and the Date, on time);
// - 'late update, interval': the update itself runs one vsync late with probability pLate (the main thread was busy) and the
//   minimum interval counts from it, so the cadence shifts by a vsync;
// - 'late update, grid': the same, with the schedule's dates on a fixed 1/30 s grid: the late frame shows its grid date one vsync
//   late and the next frame is on time;
// - 'threshold': the update fires at the first callback whose timestamp is at least 1/30 s after the last update's, timestamps
//   jittered by `jitter` (s, Gaussian): 1/30 s is exactly n0 vsyncs, so the test sits on a knife edge.
// Date sources: 'callback' (the Date is when the update ran, its callback's vsync), 'grid' (the schedule's own date, start + n/30,
// whichever vsync shows it), 'target' (the vsync the frame is shown at: a presentation timestamp, the ideal).
// Visible effects: e(n) = (date - shown) - mean, the pose's time against the time it is on screen: a point moving at v is drawn
// v e(n) away from where the eye expects it ('drawn off'); and the step per frame, v (date(n) - date(n-1)) against v / 30: once a
// frame is held a vsync longer, the next step is a vsync's motion larger whatever the date ('step error', judder).
function pacing(L, o) {
  const opts = Object.assign({ frames: 6000, pLate: 0.02, jitter: 0.0003, seed: 11 }, o || {});
  // The walking figure's speeds (px/s): relative to the hip (the limbs, always on screen) and the hip's travel
  const rec = playScene(L, {}, { kind: 'baseWalk', name: null }, {}), P = pointList(rec.player.rig), F = rec.frames.slice(RATE);   // after 1 s
  const rel = name => { const p = P.find(q => q.name === name); let peak = 0, s2 = 0; for (let k = 1; k < F.length; k++) { const a = p.get(F[k].J), b = p.get(F[k - 1].J), h = F[k].J.hip, g = F[k - 1].J.hip; const v = Math.hypot((a.x - h.x) - (b.x - g.x), (a.y - h.y) - (b.y - g.y)) * U * RATE; peak = Math.max(peak, v); s2 += v * v; } return { peak, rms: Math.sqrt(s2 / (F.length - 1)) }; };
  const hip = (() => { const a = F[0].J.hip, b = F[F.length - 1].J.hip; return Math.hypot(b.x - a.x, b.y - a.y) * U / (F[F.length - 1].T - F[0].T); })();
  const speeds = { 'near toe tip (swing, relative to the hip)': rel('near toe tip'), 'near hand (relative to the hip)': rel('near hand'), 'head (relative to the hip)': rel('head'), 'hip travel': { peak: hip, rms: hip } };
  const rng = L.R.mulberry32(opts.seed), gauss = () => { let u = 0, v = 0; while (u === 0) u = rng(); v = rng(); return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v); };
  const rows = [];
  for (const hz of [60, 120]) {
    const Tv = 1 / hz, n0 = Math.round(hz / FPS);
    for (const model of ['late render', 'late update, interval', 'late update, grid', 'threshold']) {
      // frames: { ts: the update's timestamp, shown: the vsync index it is shown at, grid: the schedule's date }
      const fr = [];
      let v = 0, last = null;
      while (fr.length < opts.frames) {
        const late = model !== 'threshold' && rng() < opts.pLate ? 1 : 0, grid = fr.length / FPS;
        if (model === 'late render') { fr.push({ ts: v * Tv, shown: v + 1 + late, grid }); v += n0; }
        else if (model === 'late update, interval') { v += late; fr.push({ ts: v * Tv, shown: v + 1, grid }); v += n0; }
        else if (model === 'late update, grid') { fr.push({ ts: (v + late) * Tv, shown: v + late + 1, grid }); v += n0; }
        else {
          const ts = v * Tv + opts.jitter * gauss();
          if (last === null || ts - last >= 1 / FPS) { fr.push({ ts, shown: v + 1, grid }); last = ts; }
          v++;
        }
      }
      const shown = fr.map(f => f.shown * Tv), hist = {};
      for (let i = 1; i < fr.length; i++) { const d = fr[i].shown - fr[i - 1].shown; hist[d] = (hist[d] || 0) + 1; }
      const sources = { 'late render': ['callback', 'target'], 'late update, interval': ['callback', 'target'], 'late update, grid': ['grid', 'callback', 'target'], threshold: ['callback', 'target'] }[model];
      for (const src of sources) {
        const date = fr.map((f, i) => src === 'callback' ? f.ts : src === 'grid' ? f.grid + fr[0].ts : shown[i]);
        const sp = []; for (let i = 1; i < fr.length; i++) sp.push(date[i] - date[i - 1]);
        const mean = sp.reduce((s, x) => s + x, 0) / sp.length, sd = Math.sqrt(sp.reduce((s, x) => s + (x - mean) ** 2, 0) / sp.length);
        const lag = date.map((d, i) => d - shown[i]), lm = lag.reduce((s, x) => s + x, 0) / lag.length, err = lag.map(x => x - lm);
        const errMax = Math.max(...err.map(Math.abs)), errRms = Math.sqrt(err.reduce((s, x) => s + x * x, 0) / err.length);
        const stepDev = sp.map(x => Math.abs(x - 1 / FPS)), stepMax = Math.max(...stepDev), stepRms = Math.sqrt(stepDev.reduce((s, x) => s + x * x, 0) / stepDev.length);
        const irregular = sp.filter(x => Math.abs(x - 1 / FPS) > 1e-3).length / sp.length;
        // (times in ms; px for the points moving at their peak speed, the step's RMS at their RMS speed)
        rows.push({ hz, model, date: src, intervals: hist, spacingMeanMs: r3(1000 * mean), spacingSdMs: r3(1000 * sd), irregular: r3(irregular), errMaxMs: r3(1000 * errMax), errRmsMs: r3(1000 * errRms),
          stepMaxMs: r3(1000 * stepMax), stepRmsMs: r3(1000 * stepRms),
          px: Object.fromEntries(Object.entries(speeds).map(([k, s]) => [k, { err: r3(s.peak * errMax), step: r3(s.peak * stepMax), stepRms: r3(s.rms * stepRms) }])) });
      }
    }
  }
  for (const s of Object.values(speeds)) { s.peak = r3(s.peak); s.rms = r3(s.rms); }
  // (homeScale: pt per PSD px on Home's 402 pt layout, tools/figure-rig/app-probe homeScales)
  return { speeds, rows, options: { frames: opts.frames, pLate: opts.pLate, jitter: opts.jitter }, homeScale: Math.round(0.26 * 354 * 1.2 / 1168 * 1e5) / 1e5 };
}

// ---------- Output ----------
function scoreRow(s) {
  return { worstJerk: r3(s.worstJerk), step30: r3(s.step30), fastFrames: s.fastFrames, pops: s.pops, worstPop: r3(s.worstPop), c1: s.c1, worstC1: r3(s.worstC1), skate: r3(s.skate), slide: r3(s.slide), walkSkate: r3(s.walkSkate),
    jitter: r3(s.jitter), jitterPeak: r3(s.jitterPeak), rootJitter: r3(s.rootJitter), rootJitterPeak: r3(s.rootJitterPeak) };
}
function toJSON(r, extra) {
  const groups = groupPops(r.pops);
  const joints = {};
  for (const A of r.scenes) if (A.scene.name) {
    const j = joints[A.scene.name] || (joints[A.scene.name] = {});
    for (const [p, k] of Object.entries(A.kin)) { const o = j[p] || (j[p] = [0, 0, 0, 0, 0, 0]); [k.v240, k.a240, k.j240, k.v30, k.a30, k.j30].forEach((v, i) => { o[i] = Math.max(o[i], r3(v)); }); }
  }
  return Object.assign({
    format: 'longroad-smoothness', version: 1,
    note: 'tools/motion.js smooth: the action player\'s smoothness over the clip library (tools/motion/smoothness.js). Units: PSD px and seconds; jerk in px/s^3 at 30 fps; pops and C1 breaks as a velocity change in one 1/240 s substep (px/s); skate, jitter in px.',
    thresholds: T,
    clips: Object.fromEntries(Object.entries(r.clips).sort().map(([k, s]) => [k, scoreRow(s)])),
    transitions: Object.fromEntries(Object.entries(r.transitions).sort().map(([k, s]) => [k, { kind: s.kind, scenes: s.scenes || 1, ...scoreRow(s) }])),
    baselines: Object.fromEntries(Object.entries(r.baselines).map(([k, s]) => [k, scoreRow(s)])),
    pops: groups.slice(0, 60).map(g => ({ dv: r3(g.dv), px: r3(g.px), kind: g.kind, point: g.point, points: g.points, whole: g.whole, where: g.where, scene: g.scene, T: r3(g.T), count: g.count, causes: g.causes.slice(0, 4), springOff: r3(g.springOff) })),
    swaps: groupSwaps(r.swaps).map(g => ({ slot: g.slot, from: g.from, to: g.to, source: g.source, count: g.count, shift: g.jump ? r3(g.jump.shift) : null, changed: g.jump ? r3(g.jump.changed) : null, minSpeed: r3(g.minSpeed), maxSpeed: r3(g.maxSpeed) })),
    orders: r.orders.map(o2 => ({ scene: o2.scene, T: r3(o2.T), from: o2.from, to: o2.to, nearHand: r3(o2.speed.near), farHand: r3(o2.speed.far) })),
    eyes: eyeSummary(r),
    causes: byCause(r).map(c => ({ ...c, vis: r3(c.vis), worst: r3(c.worst) })),
    breaks: groupBreaks(r.c1).groups.slice(0, 60).map(g => ({ excess: r3(g.excess), med: r3(g.med), type: g.type, kind: g.kind, point: g.point, what: g.what, where: g.where, scene: g.scene, T: r3(g.T), count: g.count })),
    keyBreaks: Object.fromEntries(Object.entries(r.keyBreaks).map(([k, list]) => [k, { count: list.length, worst: list.slice(0, 3).map(b => ({ channel: b.channel, t: r3(b.t), slopeBreak: r3(b.slopeBreak), step: r3(b.step), eases: b.eases })) }])),
    joints: Object.fromEntries(Object.entries(joints).sort()),
    jointColumns: ['speed px/s (240 Hz)', 'acceleration px/s^2 (240 Hz)', 'jerk px/s^3 (240 Hz)', 'speed (30 fps)', 'acceleration (30 fps)', 'jerk (30 fps)'],
  }, extra || {});
}
function eyeSummary(r) {
  const all = r.eyes, blinks = all.flatMap(e => e.blinks);
  return { scenes: all.length, blinks: blinks.length, blinksWithoutHalfFrame: blinks.filter(b => !b.half).length, blinkFrames: r3(blinks.reduce((s, b) => s + b.half + b.closed, 0) / Math.max(1, blinks.length)),
    upChanges: all.reduce((s, e) => s + e.up, 0), flicker: all.reduce((s, e) => s + e.flicker, 0), chatter240: all.reduce((s, e) => s + e.chatter, 0),
    flickerScenes: all.filter(e => e.flicker || e.chatter).map(e => `${e.scene} (${e.flicker} flicker, ${e.chatter} chatter)`) };
}
// Draw-order changes: how many, which, and the speed of the hand the change moves (the faster, the less a flip shows)
function orderSummary(r) {
  const kinds = new Map();
  let minSpeed = Infinity, maxSpeed = 0;
  for (const o2 of r.orders) {
    const k = `${o2.from || 'base'} -> ${o2.to || 'base'}`;
    kinds.set(k, (kinds.get(k) || 0) + 1);
    const moved = /far/i.test(`${o2.from}${o2.to}`) ? o2.speed.far : o2.speed.near;
    minSpeed = Math.min(minSpeed, moved); maxSpeed = Math.max(maxSpeed, moved);
  }
  return { count: r.orders.length, kinds: [...kinds].map(([k, c]) => `${k} x${c}`), minSpeed: r.orders.length ? minSpeed : null, maxSpeed: r.orders.length ? maxSpeed : null };
}
const pad = (s, n) => String(s).padEnd(n);
function formatText(r, opts) {
  const o = Object.assign({ top: 15 }, opts || {}), out = [];
  out.push(`Smoothness of the action player (tools/motion/smoothness.js). Pop: a velocity change in one 1/240 s substep of at least ${T.popFloor} px/s and ${T.popRatio}x its local median; C1 break: at a key, fade edge, seam or stop/start edge, ${T.c1Floor} px/s over the median.`, '');
  out.push(`Worst ${o.top} pops (grouped across scenes; vis 1 = ${T.vis} px/s, transitions.js's "reads as a pop"):`);
  groupPops(r.pops).slice(0, o.top).forEach((g, i) => out.push(`${String(i + 1).padStart(3)}. ${fmt(g.dv, 0).padStart(5)} px/s (${fmt(g.px, 1)} px, ${g.kind}) ${g.whole ? 'whole body' : g.point}${g.points.length > 1 ? ` +${g.points.length - 1}` : ''}  ${g.where} at ${fmt(g.T, 2)} s  [${g.causes.slice(0, 3).join('; ')}]  x${g.count}${g.count > 1 ? '' : ` (${g.scene})`}`));
  out.push('', `Per clip (the frames its instance is on the track; worst over its scenes): jerk at 30 fps (px/s^3), the largest step between two 30 fps frames (px) and the frames stepping over ${T.fast} px, pops, worst pop (px/s), breaks at instants, worst (px/s), skate (px), hip jitter RMS (px)`);
  for (const [k, s] of Object.entries(r.clips).sort()) out.push(`  ${pad(k, 18)} jerk ${fmt(s.worstJerk / 1000, 0).padStart(6)}k${s.jerkAt ? ` (${s.jerkAt.point} ${fmt(s.jerkAt.T, 2)} s)` : ''}  step ${fmt(s.step30, 0).padStart(4)} (${s.fastFrames} fast)  pops ${String(s.pops).padStart(2)}  worst ${fmt(s.worstPop, 0).padStart(5)}  breaks ${String(s.c1).padStart(3)}  worst ${fmt(s.worstC1, 0).padStart(5)}${s.worstC1At ? ` (${s.worstC1At.point}, ${s.worstC1At.what})` : ''}  skate ${fmt(s.skate, 2).padStart(5)}  jitter ${fmt(s.jitter, 4)}`);
  out.push('', 'Per transition (its window and 0.15 s either side; the worst over the scenes it appears in):');
  for (const [k, s] of Object.entries(r.transitions).sort((a, b) => b[1].worstPop - a[1].worstPop || b[1].worstC1 - a[1].worstC1)) out.push(`  ${pad(k, 54)} jerk ${fmt(s.worstJerk / 1000, 0).padStart(6)}k  step ${fmt(s.step30, 0).padStart(4)}  pops ${String(s.pops).padStart(2)}  worst ${fmt(s.worstPop, 0).padStart(5)}  breaks ${String(s.c1).padStart(2)}  worst ${fmt(s.worstC1, 0).padStart(5)}  skate ${fmt(s.skate, 2).padStart(5)}`);
  const B = groupBreaks(r.c1);
  out.push('', `Breaks at instants (${T.c1Floor} px/s over the local median), unique: ${B.kinds.map(k => `${k.kind} ${k.count} (worst ${fmt(k.worst, 0)} px/s; ${Object.entries(k.types).map(([t, c]) => `${t} ${c}`).join(', ')})`).join('; ')}. The largest:`);
  for (const g of B.groups.slice(0, o.top)) out.push(`  ${fmt(g.excess, 0).padStart(5)} px/s over ${fmt(g.med, 0)} (${g.type}) ${pad(g.point, 16)} ${pad(g.what, 44)} ${g.where === 'inside' ? '' : `[${g.where}]`} x${g.count}`);
  out.push('', 'Baselines:');
  for (const [k, s] of Object.entries(r.baselines)) out.push(`  ${pad(k, 70)} jerk ${fmt(s.worstJerk / 1000, 0)}k  pops ${s.pops}  worst ${fmt(s.worstPop, 0)}  skate ${fmt(s.skate, 2)} (walk ${fmt(s.walkSkate, 2)})  jitter ${fmt(s.jitter, 4)}`);
  out.push('', 'Swaps (instant art changes): slot from -> to (source) x count: the art\'s centroid moves (px), share of its painted pixels that change, the part\'s speed then (px/s)');
  for (const g of groupSwaps(r.swaps)) out.push(`  ${pad(`${g.slot} ${g.from} -> ${g.to}`, 30)} ${pad(g.source, 24)} x${String(g.count).padStart(3)}  ${g.jump ? (g.jump.hidden ? `hidden/shown (${g.jump.area} px painted)` : g.jump.same ? 'no image of its own (draws the default)' : `${fmt(g.jump.shift, 1)} px, ${fmt(100 * g.jump.changed, 0)} % changed`) : 'no art'}  speed ${fmt(g.minSpeed, 0)}-${fmt(g.maxSpeed, 0)}`);
  const O = orderSummary(r);
  out.push('', `Draw-order changes: ${O.count} (${O.kinds.join(', ')}); hand speed then ${fmt(O.minSpeed, 0)}-${fmt(O.maxSpeed, 0)} px/s`);
  const E = eyeSummary(r);
  out.push('', `Eyes at 30 fps: ${E.blinks} blinks, ${E.blinksWithoutHalfFrame} with no half-closed frame, ${fmt(E.blinkFrames, 1)} frames each; the look-at's eye switched ${E.upChanges} times; ${E.flicker} one-frame flickers; ${E.chatter240} sub-frame switches at 240 Hz`);
  out.push('', 'Roughness by cause (unique pops; vis summed):');
  for (const c of byCause(r)) out.push(`  ${pad(c.kind, 12)} ${String(c.pops).padStart(3)} pops (in ${c.scenes} scene-instances), vis ${fmt(c.vis, 1)}, worst ${fmt(c.worst, 0)} px/s`);
  return out.join('\n');
}

// The same tables in Markdown (docs/research/2026-11-01-smoothness-baseline.md is written from them); doc: toJSON's, for the pacing
// and shimmer sections when present
function formatMarkdown(r, doc, opts) {
  const o = Object.assign({ top: 15 }, opts || {}), out = [], k0 = x => fmt(x / 1000, 0);
  const row = cells => `| ${cells.join(' | ')} |`;
  out.push(`### Worst ${o.top} pops`, '', row(['#', 'Size (px/s)', 'Kind', 'Joint', 'Where', 'At (s)', 'Cause', 'Scenes']), row(Array(8).fill('---')));
  groupPops(r.pops).slice(0, o.top).forEach((g, i) => out.push(row([i + 1, fmt(g.dv, 0), g.kind, `${g.whole ? 'whole body' : g.point}${g.points.length > 1 ? ` (+${g.points.length - 1})` : ''}`, g.where, fmt(g.T, 2), g.causes.slice(0, 2).join('; '), g.count])));
  out.push('', '### Per clip', '', row(['Clip', 'Jerk, 30 fps (k px/s³)', 'Largest 30 fps step (px)', `Frames > ${T.fast} px`, 'Pops', 'Worst pop (px/s)', 'Breaks', 'Worst break (px/s)', 'Skate (px)', 'Hip jitter (px)']), row(Array(10).fill('---')));
  for (const [k, s] of Object.entries(r.clips).sort()) out.push(row([k, k0(s.worstJerk), `${fmt(s.step30, 0)}${s.stepAt ? ` (${s.stepAt.point})` : ''}`, s.fastFrames, s.pops, s.pops ? fmt(s.worstPop, 0) : '-', s.c1, s.c1 ? `${fmt(s.worstC1, 0)} (${s.worstC1At.point}, ${s.worstC1At.what})` : '-', fmt(s.skate, 2), fmt(s.jitter, 4)]));
  out.push('', '### Per transition', '', row(['Transition', 'Scenes', 'Jerk (k px/s³)', 'Step (px)', 'Pops', 'Worst pop (px/s)', 'Breaks', 'Worst break (px/s)', 'Skate (px)']), row(Array(9).fill('---')));
  for (const [k, s] of Object.entries(r.transitions).sort((a, b) => b[1].worstPop - a[1].worstPop || b[1].worstC1 - a[1].worstC1 || b[1].worstJerk - a[1].worstJerk)) out.push(row([k, s.scenes || 1, k0(s.worstJerk), fmt(s.step30, 0), s.pops, s.pops ? fmt(s.worstPop, 0) : '-', s.c1, s.c1 ? `${fmt(s.worstC1, 0)} (${s.worstC1At.point})` : '-', fmt(s.skate, 2)]));
  const B = groupBreaks(r.c1);
  out.push('', `### Breaks at instants (largest ${o.top}, unique)`, '', `By kind of instant: ${B.kinds.map(k => `${k.kind} ${k.count} (worst ${fmt(k.worst, 0)} px/s; ${Object.entries(k.types).map(([t, c]) => `${t} ${c}`).join(', ')})`).join('; ')}.`, '',
    row(['Excess (px/s)', 'Local median (px/s)', 'Kind', 'Joint', 'Instant', 'Transition', 'Scenes']), row(Array(7).fill('---')));
  for (const g of B.groups.slice(0, o.top)) out.push(row([fmt(g.excess, 0), fmt(g.med, 0), g.type, g.point, g.what, g.where === 'inside' ? '-' : g.where, g.count]));
  out.push('', '### Baselines', '', row(['Scene', 'Jerk (k px/s³)', 'Step (px)', 'Pops', 'Worst pop (px/s)', 'Skate outside the walk (px)', 'Skate in the walk (px)', 'Hip jitter RMS / peak (px)', 'Root jitter RMS / peak (px)']), row(Array(9).fill('---')));
  for (const [k, s] of Object.entries(r.baselines)) out.push(row([k, k0(s.worstJerk), fmt(s.step30, 0), s.pops, s.pops ? fmt(s.worstPop, 0) : '-', fmt(s.skate, 2), fmt(s.walkSkate, 2), `${fmt(s.jitter, 4)} / ${fmt(s.jitterPeak, 3)}`, `${fmt(s.rootJitter, 4)} / ${fmt(s.rootJitterPeak, 3)}`]));
  out.push('', '### Swaps', '', row(['Slot', 'From -> to', 'Source', 'Count', 'Art centroid moves (px)', 'Painted pixels changed', 'Part speed then (px/s)']), row(Array(7).fill('---')));
  for (const g of groupSwaps(r.swaps)) out.push(row([g.slot, `${g.from} -> ${g.to}`, g.source, g.count, g.jump ? (g.jump.hidden ? 'shown/hidden' : g.jump.same ? '0 (no image of its own)' : fmt(g.jump.shift, 1)) : '-', g.jump && !g.jump.same ? `${fmt(100 * g.jump.changed, 0)} %` : '-', `${fmt(g.minSpeed, 0)}–${fmt(g.maxSpeed, 0)}`]));
  const O = orderSummary(r), E = eyeSummary(r);
  out.push('', `Draw-order changes: ${O.count} (${O.kinds.join(', ')}); the moved hand's speed then ${fmt(O.minSpeed, 0)}–${fmt(O.maxSpeed, 0)} px/s.`, '',
    `Eyes at 30 fps: ${E.blinks} blinks over ${E.scenes} scenes, ${E.blinksWithoutHalfFrame} without a half-closed frame, ${fmt(E.blinkFrames, 1)} frames each (half and closed); the look-at's eye switched ${E.upChanges} times; ${E.flicker} one-frame flickers; ${E.chatter240} switches within one frame at 240 Hz.`);
  out.push('', '### Pops by cause', '', row(['Cause', 'Unique pops', 'Scene instances', 'Sum of vis', 'Worst (px/s)']), row(Array(5).fill('---')));
  for (const c of byCause(r)) out.push(row([c.kind, c.pops, c.scenes, fmt(c.vis, 1), fmt(c.worst, 0)]));
  if (doc && doc.pacing) {
    const p = doc.pacing, sp = Object.keys(p.speeds);
    out.push('', '### Frame pacing (model)', '', `Speeds of the walking figure (px/s, peak / RMS): ${sp.map(k => `${k} ${fmt(p.speeds[k].peak, 0)} / ${fmt(p.speeds[k].rms, 0)}`).join('; ')}. Home's 402 pt layout draws ${fmt(p.homeScale, 4)} pt per PSD px.`, '',
      row(['Display', 'Model', 'Date', 'Shown intervals (vsyncs: frames)', 'Sample spacing SD (ms)', 'Irregular frames', 'Pose time vs shown, max (ms)', 'Swing foot: drawn off (px)', 'Swing foot: step error max / RMS (px)', 'Hip travel: drawn off (px)']), row(Array(10).fill('---')));
    for (const x of p.rows) {
      const foot = x.px[sp[0]], hip = x.px[sp[3]];
      out.push(row([`${x.hz} Hz`, x.model, x.date, Object.entries(x.intervals).map(([v, c]) => `${v}: ${c}`).join(', '), fmt(x.spacingSdMs, 2), `${fmt(100 * x.irregular, 1)} %`, fmt(x.errMaxMs, 1), fmt(foot.err, 1), `${fmt(foot.step, 1)} / ${fmt(foot.stepRms, 2)}`, fmt(hip.err, 1)]));
    }
  }
  if (doc && doc.shimmer) {
    const s = doc.shimmer;
    out.push('', '### Strip shimmer (app probe)', '', s.note || '', '', row(['Clip', 'Frames', 'Tolerance switches', 'Coarse frames', 'Strip-count changes (fixed tolerance)', 'Mean change (strips)', 'Drawn change at a switch, max (px)', 'Part', 'Fine vs coarse, any frame: max / median (px)', 'With overlaps, max (px)']), row(Array(10).fill('---')));
    for (const c of s.clips) out.push(row([c.name, c.frames, c.switches, c.coarseFrames, c.countChanges, fmt(c.meanCountChange, 1), c.switches ? fmt(c.switchDrawnMax, 2) : '-', c.switches ? c.switchPart : '-', `${fmt(c.anyDrawnMax, 2)} / ${fmt(c.anyDrawnMedian, 2)}`, fmt(c.withOverlapsMax, 2)]));
  }
  return out.join('\n');
}

// toJSON's document as text a diff reads: one line per clip, transition, pop, swap, row; nested lists of rows one per line too
function stringify(doc) {
  const J = x => JSON.stringify(x), out = [];
  const block = (v, ind, depth) => {
    if (!v || typeof v !== 'object' || depth > 2 || (Array.isArray(v) && !v.some(x => x && typeof x === 'object')) || (!Array.isArray(v) && depth === 2 && !Object.values(v).some(x => Array.isArray(x) && x.some(y => y && typeof y === 'object')))) return J(v);
    const arr = Array.isArray(v), items = arr ? v.map(x => [null, x]) : Object.entries(v);
    const lines = items.map(([k, x], i) => `${ind} ${k === null ? '' : `${J(k)}: `}${block(x, `${ind} `, depth + 1)}${i < items.length - 1 ? ',' : ''}`);
    return `${arr ? '[' : '{'}\n${lines.join('\n')}\n${ind}${arr ? ']' : '}'}`;
  };
  out.push(block(doc, '', 0));
  return out.join('\n') + '\n';
}

// ---------- Compare ----------
// Scores of two runs (toJSON's): each clip, transition and baseline, each score that moved by more than 10 % and an absolute floor
const FLOORS = { worstJerk: 20000, step30: 3, fastFrames: 0.5, pops: 0.5, worstPop: 30, c1: 0.5, worstC1: 15, skate: 0.1, slide: 5, walkSkate: 0.1, jitter: 0.0005, jitterPeak: 0.02, rootJitter: 0.0005, rootJitterPeak: 0.02 };
function compare(a, b) {
  const rows = [];
  for (const sec of ['baselines', 'clips', 'transitions']) {
    for (const key of new Set([...Object.keys(a[sec] || {}), ...Object.keys(b[sec] || {})])) {
      const x = (a[sec] || {})[key], y = (b[sec] || {})[key];
      if (!x || !y) { rows.push({ sec, key, metric: '-', was: x ? 'present' : 'absent', now: y ? 'present' : 'absent', verdict: 'changed set' }); continue; }
      for (const m of Object.keys(FLOORS)) {
        const p = x[m] || 0, q = y[m] || 0, d = q - p;
        if (Math.abs(d) <= FLOORS[m] || Math.abs(d) <= 0.1 * Math.max(Math.abs(p), Math.abs(q))) continue;
        rows.push({ sec, key, metric: m, was: p, now: q, verdict: d > 0 ? 'worse' : 'better' });
      }
    }
  }
  // The app probe's strip shimmer, when both runs carry it (--shimmer)
  if (a.shimmer && b.shimmer) {
    const old = Object.fromEntries(a.shimmer.clips.map(c => [c.name, c]));
    for (const c of b.shimmer.clips) {
      const x = old[c.name];
      if (!x) continue;
      for (const [m, floor] of [['switches', 0.5], ['switchDrawnMax', 0.5], ['anyDrawnMax', 0.5]]) {
        const p = x[m] || 0, q = c[m] || 0, d = q - p;
        if (Math.abs(d) <= floor || Math.abs(d) <= 0.1 * Math.max(p, q)) continue;
        rows.push({ sec: 'shimmer', key: c.name, metric: m, was: p, now: q, verdict: d > 0 ? 'worse' : 'better' });
      }
    }
  }
  return rows;
}
function formatCompare(rows) {
  if (!rows.length) return 'No score moved by more than 10 % and its floor.';
  const worse = rows.filter(r => r.verdict === 'worse').length, better = rows.filter(r => r.verdict === 'better').length;
  return [`${worse} worse, ${better} better, ${rows.length - worse - better} other:`, ...rows.map(r => `  ${pad(r.verdict, 11)} ${pad(r.sec, 11)} ${pad(r.key, 52)} ${pad(r.metric, 14)} ${typeof r.was === 'number' ? fmt(r.was, r.was > 100 ? 0 : 3) : r.was} -> ${typeof r.now === 'number' ? fmt(r.now, r.now > 100 ? 0 : 3) : r.now}`)].join('\n');
}

module.exports = { measureLibrary, analyse, playScene, scenesOf, pointList, keyBreaks, artJump, pacing, toJSON, stringify, formatText, formatMarkdown, compare, formatCompare,
  groupPops, groupSwaps, byCause, eyeSummary, orderSummary, velocityChanges, pointPops, classify, plantedRuns, jitter, kinematics, median, spanScore,
  THRESHOLDS: T, BASELINES };
