// The transition audit (tools/motion.js audit --transitions): every clip played in context, as the app plays it, and its
// boundaries measured. Roger, 31 October 2026: "动作库里有很多衔接都不自然" (many hand-overs in the action library look unnatural):
// how an action starts out of the walk or the stand, how it hands over to the next, how chained seated actions connect, how it
// returns to the stand or the walk, and limbs that pop, slide, cut through the head or appear from behind it. Pure Node.
//
//   const { auditTransitions, formatTransitions } = require('./transitions.js');
//   const r = auditTransitions(L, clip, { clips });   // { name, scenes: [{ label, boundaries, findings }], findings, score }
//
// Contexts (scenesFor): a body clip, or a gesture that needs the stand: walk in, stop on a foot plant, act, stand 0.45 s, walk on
// (the review GIFs' script, tools/motion/page.js); a gesture that may start anywhere: over the walk, and from the stand; a seated
// clip: walk in, sit down, rest 1.5 s, act, rest, stand up, walk on (as FigureActionStage's clip program); the sit chain itself:
// sit down, rest 2.5 s, stand up. Held loops are released after one turn, at least 2.5 s (FigureActionStage.minimumHold).
//
// Boundaries: each clip's fade in (from the walk, the stand or the clip before it: a chain hand-over), its fade out to the stand,
// a held loop's wrap, the walk's stop on a foot plant and its start. At each, over the window and 0.15 s either side:
// - speed jumps: the largest change of a point's velocity in one 1/240 s step (head, hands, elbows, hip, ankles; px/s), and the
//   largest third difference of its path at 30 fps (a snap the eye sees, px; the arms and head against the hip), judged against the
//   clips on either side of the boundary;
// - the crossfade: the pose gap the fade covers (the clip's own pose against the figure's when it starts, neck-relative for the
//   arms and head) and the peak speed that implies (1.875 x gap / fade, the smoother's steepest slope);
// - feet: a foot that slides, sinks or jumps while it is on the ground (outside the walk);
// - the side view: the near arm cutting through the head (drawn behind it while crossing it), a draw-order flip while a hand is on
//   the head (a pop), a hand drawn over the head while its forearm is hidden behind it (a floating hand), the far hand drawn over the
//   face or the body;
// - holds: the time a clip stands still after it starts and before it ends; the arms moving before the body (no weight shift).
// Each finding has a visibility score (1: about the threshold of being noticed in the Home picture), so the report ranks them.
'use strict';
const U = 240, D2R = Math.PI / 180;
const fmt = (x, d = 2) => (+x).toFixed(d);
// Thresholds. Speeds in PSD px/s (240 px = 1 rig unit; the figure is 1168 px tall, so 1 px is about 1.5 mm at life size)
const T = {
  pause: 0.45,          // s the figure stands before it walks on (the review GIFs)
  walkIn: 2.0,          // s of walking before the action (moved to midway between two foot plants)
  sitBefore: 1.5,       // s seated before a seated clip (FigureActionStage.sitBeforeClip)
  hold: 2.5,            // s a held loop is held at least (FigureActionStage.minimumHold)
  margin: 0.15,         // s around a boundary's window
  jump: 600,            // px/s: a velocity change in one 1/240 s step that reads as a pop (tools/motion/stats.js, clip_check.js)
  snap: 12,             // px: the least 30 fps third difference (arms and head against the hip) a boundary is judged against; it
                        // counts when it is 1.25 times the largest inside the clips on either side (the walk's own: about 2)
  gap: 30,              // px: a crossfade gap worth reporting
  fadeSpeed: 2.0,       // m/s at life size: a crossfade covering its gap faster than this reads as a swoop
  slide: 1.5, sink: 2, footJump: 0.75,   // px
  still: 15,            // px/s: below this every point is still (the breath moves the head about 2 px/s)
  deadHold: 0.4,        // s still at a clip's start or end before it is reported
};
// The points measured: [name, getter]
const POINTS = [['head', J => J.head], ['near hand', J => J.arm[0].hand], ['far hand', J => J.arm[1].hand], ['near elbow', J => J.arm[0].elbow],
  ['far elbow', J => J.arm[1].elbow], ['hip', J => J.hip], ['near ankle', J => J.leg[0].ankle], ['far ankle', J => J.leg[1].ankle]];

// ---------- The head's silhouette in the side view ----------
// An ellipse inside the hair and face boxes of the art, in the rest head frame (origin at the head base, y along the head's axis,
// x forward); the face's front (eye, nose, mouth) as stats.js has it; the torso as a box in the chest's frame.
function headGeometry(L, C) {
  const ART = L.ART, lm = ART.landmarks, hb = lm.headBase || [928, 495];
  const box = name => (ART.parts && ART.parts[name] && ART.parts[name].bbox) || (ART.images && ART.images[name] && ART.images[name].bbox) || null;
  const fb = box('face') || [871, 362, 1054, 528], hr = box('hair') || [821, 288, 1060, 512];
  const toLoc = (px, py) => ({ x: (px - hb[0]) / U, y: -(py - hb[1]) / U });
  const a = toLoc(Math.min(fb[0], hr[0]), Math.max(fb[3], hr[3])), b = toLoc(Math.max(fb[2], hr[2]), Math.min(fb[1], hr[1]));
  // (inset a little: the boxes include the hair's tips and the chin's corner)
  const head = { cx: (a.x + b.x) / 2, cy: (a.y + b.y) / 2, rx: 0.46 * (b.x - a.x), ry: 0.46 * (b.y - a.y) };
  const eye = lm.eye ? toLoc(lm.eye[0], lm.eye[1]) : toLoc(1000, 441);
  const face = { x0: toLoc((fb[0] + fb[2]) / 2, 0).x, x1: toLoc(fb[2], 0).x, y0: eye.y - 0.15, y1: Math.min(toLoc(0, fb[1]).y, eye.y + 0.18) };
  const hair = { x1: toLoc((hr[0] + hr[2]) / 2 + 0.25 * (hr[2] - hr[0]), 0).x, y0: eye.y + 0.18 };   // the hair: above the brow, or behind the face
  const frameOf = J => { const d = (Math.atan2(J.head.x - J.headBase.x, J.head.y - J.headBase.y) / D2R - C.REST_HEAD) * D2R; return { o: J.headBase, c: Math.cos(d), s: Math.sin(d) }; };
  const local = (H, p) => { const x = p.x - H.o.x, y = p.y - H.o.y; return { x: x * H.c - y * H.s, y: x * H.s + y * H.c }; };
  // How deep a point is inside the head's ellipse (units, + inside; about the distance to the outline)
  const depth = q => { const u = (q.x - head.cx) / head.rx, v = (q.y - head.cy) / head.ry, r = Math.hypot(u, v); return (1 - r) * Math.min(head.rx, head.ry); };
  const inFace = q => q.x > face.x0 && q.x < face.x1 + 0.05 && q.y > face.y0 && q.y < face.y1;
  const onHair = q => depth(q) > 0 && (q.y > hair.y0 || q.x < hair.x1);
  return { head, face, frameOf, local, depth, inFace, onHair };
}
// Draw order: is a hand, or the near arm, drawn in front of the head in this frame (the rig's order puts both arms behind it)
const orderText = order => JSON.stringify(order || null);
const handFront = (i, order) => { const s = orderText(order); return i ? /farHandFront|hand_far/.test(s) : /nearHandFront|nearArmFront|hand_near/.test(s); };
const armFront = (i, order) => { const s = orderText(order); return i ? /farm_far/.test(s) : /nearArmFront|farm_near/.test(s); };

// ---------- Contexts ----------
// The sit chains (clip_check.js SEAT_CHAINS): a scene of a seated clip sits down with its chain's first clip and rests on its loop
const { SEAT_CHAINS, seatChainOf } = require('../clip_check.js');
function scenesFor(c) {
  if (SEAT_CHAINS.seat.includes(c.name)) return [{ kind: 'seat', chain: SEAT_CHAINS.seat, label: 'walk in, sit down, rest, stand up, walk on', zh: '走来，坐下，歇一会，站起来，走开' }];
  if (SEAT_CHAINS.ground.includes(c.name)) return [{ kind: 'seat', chain: SEAT_CHAINS.ground, label: 'walk in, sit down on the ground, rest, stand up, walk on', zh: '走来，坐到地上，歇一会，站起来，走开' }];
  if (c.entry.posture === 'seated') return [{ kind: 'seated', chain: seatChainOf(c), label: 'walk in, sit down, rest, act, rest, stand up, walk on', zh: '走来坐下，坐着做，再站起来走开' }];
  if (c.entry.locomotion === 'any') return [
    { kind: 'walk', label: 'over the walk', zh: '边走边做' },
    { kind: 'standGesture', label: 'walk in, stop, act, walk on', zh: '走来停下，做完再走' }];
  return [{ kind: 'stand', label: 'walk in, stop, act, walk on', zh: '走来停下，做完再走' }];
}
// The time of the walk-in: midway between two foot plants around T.walkIn, so frame timing never changes the plant the stop takes
function walkInTime(L, clips) {
  const p = L.R.createActionPlayer(L.ART, L.WALKS, { slope: 5, seed: 7, clips: {}, parts: 'v2' });
  p.startWalking(0); p.update(1 / 240);
  const plants = []; let t = 0;
  while (t < T.walkIn + 1.5) { t += 1 / 30; for (const e of p.update(1 / 30).events) if (e.name === 'footPlant') plants.push(t); }
  const before = plants.filter(x => x <= T.walkIn).pop(), after = plants.find(x => x > T.walkIn);
  return before !== undefined && after !== undefined ? (before + after) / 2 : T.walkIn;
}

// Plays one context at 240 Hz and keeps every substep: { T, J, root, loco, order, swaps, tr (the tracks' instances) }; decisions are
// taken on a 30 fps grid, as the stage and the review GIFs take them
function playScene(L, clips, name, scene, opts) {
  const R = L.R, parsed = {};
  for (const [k, v] of Object.entries(clips)) parsed[k] = v.layer ? v : R.parseClip(v);
  // L.playerOptions: more player options (motion.js --player)
  const player = R.createActionPlayer(L.ART, L.WALKS, Object.assign({ slope: (opts && opts.slope) === undefined ? 5 : opts.slope, seed: 7, clips: parsed, parts: 'v2' }, L.playerOptions || {}));
  const walkIn = walkInTime(L, parsed), frames = [], events = [];
  player.startWalking(0);
  let step = 0, phase = 'walkIn', played = false, heldSince = {}, pauseAt = null, walkingAt = null, clipGoneAt = null, stoodAt = null;
  const tick = () => {
    const now = player.time, tr = player.tracks();
    const top = Object.values(tr).flat().filter(i => i.held);
    for (const i of top) { if (heldSince[i.name] === undefined) heldSince[i.name] = now; }
    for (const k of Object.keys(heldSince)) if (!top.some(i => i.name === k)) delete heldSince[k];
    if (phase === 'walkIn' && now >= walkIn) {
      phase = 'act';
      if (scene.kind === 'seat' || scene.kind === 'seated') player.play((scene.chain || SEAT_CHAINS.seat)[0]);
      else if (scene.kind === 'standGesture') player.stop();
      else { player.play(name); played = true; }
    }
    if (phase === 'act') {
      if (scene.kind === 'standGesture' && !played && player.loco === 'stand') {
        if (stoodAt === null) stoodAt = now;
        if (now - stoodAt >= 0.3) { player.play(name); played = true; }
      }
      for (const i of top) {
        const c = parsed[i.name], held = now - heldSince[i.name], turn = c.loop.end - c.loop.start;
        if (scene.kind === 'seated' && i.name === (scene.chain || SEAT_CHAINS.seat)[1] && !played) { if (held >= T.sitBefore) { player.play(name); played = true; delete heldSince[i.name]; } }
        else if (held >= Math.max(T.hold, turn)) { player.release(c.layer.track); delete heldSince[i.name]; }
      }
      if (scene.kind === 'walk') {
        if (played && !player.busy() && clipGoneAt === null) clipGoneAt = now;
        if (clipGoneAt !== null && now - clipGoneAt >= 1.0) return false;
      } else if (player.loco === 'stand' && !player.busy() && (played || scene.kind === 'seat')) {
        if (pauseAt === null) pauseAt = now + T.pause;
        else if (now >= pauseAt) { player.walk(); phase = 'walkOut'; }
      }
    }
    if (phase === 'walkOut') { if (player.loco === 'walk' && walkingAt === null) walkingAt = now; if (walkingAt !== null && now - walkingAt >= 1.0) return false; }
    return true;
  };
  const K = player.rig.kin;
  for (; step < 240 * 60; step++) {
    if (step % 8 === 0 && !tick()) break;
    const F = player.update(1 / 240);
    for (const e of F.events) events.push({ ...e, T: player.time });
    frames.push({ T: player.time, J: F.J, root: player.root, loco: F.loco, order: F.order, swaps: F.swaps, tr: player.tracks() });
  }
  return { player, frames, events, walkIn, K, slope: player.slope, clips: parsed };
}

// ---------- Boundaries ----------
function boundariesOf(rec, name) {
  const { frames, events, clips } = rec, out = [];
  const idx = t => { let lo = 0, hi = frames.length - 1; while (lo < hi) { const m = (lo + hi) >> 1; if (frames[m].T < t - 1e-9) lo = m + 1; else hi = m; } return lo; };
  const instIn = (f, n) => Object.values(f.tr).flat().find(i => i.name === n);
  for (const e of events) {
    if (e.name === 'clipStart') {
      const c = clips[e.source], i0 = idx(e.T), track = c.layer.track;
      // the end of its fade in: the first frame where its weight reaches 1 (or it is gone)
      let i1 = i0; while (i1 < frames.length - 1 && (instIn(frames[i1], e.source) || { w: 1 }).w < 0.9999) i1++;
      const before = frames[Math.max(0, i0 - 1)], prev = (before.tr[track] || []).filter(i => i.name !== e.source && i.w > 0.01).pop();
      const from = prev ? prev.name : track === 'gesture' && (before.tr.body || []).length ? before.tr.body[before.tr.body.length - 1].name : before.loco === 'walk' ? 'the walk' : before.loco === 'stand' ? 'the stand' : `the ${before.loco}`;
      out.push({ kind: prev ? 'chain' : 'in', clip: e.source, from, i0, i1, T0: e.T, T1: frames[i1].T, inst: instIn(frames[Math.min(i0 + 1, frames.length - 1)], e.source) });
    } else if (e.name === 'clipEnd' && !(e.data && e.data.cut)) {
      const i0 = idx(e.T); let i1 = i0; while (i1 < frames.length - 1 && instIn(frames[i1], e.source)) i1++;
      out.push({ kind: 'out', clip: e.source, to: frames[i1].loco === 'stand' ? 'the stand' : frames[i1].loco === 'walk' ? 'the walk' : `the ${frames[i1].loco}`, i0, i1, T0: e.T, T1: frames[i1].T });
    } else if (e.name === 'loopStart' && e.source && clips[e.source]) {
      const i0 = idx(e.T); out.push({ kind: 'loop', clip: e.source, i0, i1: i0, T0: e.T, T1: e.T });
    }
  }
  // The walk's stop and start
  for (let k = 1; k < frames.length; k++) {
    const a = frames[k - 1].loco, b = frames[k].loco;
    if (a === b) continue;
    if (b === 'toStand' || b === 'toWalk') { let j = k; while (j < frames.length - 1 && frames[j].loco === b) j++; out.push({ kind: b === 'toStand' ? 'stop' : 'start', clip: null, i0: k, i1: j, T0: frames[k].T, T1: frames[j].T }); }
  }
  return out.sort((p, q) => p.T0 - q.T0);
}

// ---------- Measures ----------
// Speed jumps over the whole scene: substeps where a point's velocity changes by more than half the threshold in one 1/240 s step (a
// pop), each run of them kept as its worst substep; the ankles only outside the walk (its heel strikes are contacts). Points that jump
// together with the hip are one finding: the whole body
function scanJumps(frames) {
  const hits = [];
  for (const [name, get] of POINTS) {
    let run = null;
    for (let k = 2; k < frames.length; k++) {
      if (/ankle/.test(name) && [k, k - 1, k - 2].some(j => frames[j].loco === 'walk')) { run = null; continue; }
      const p0 = get(frames[k - 2].J), p1 = get(frames[k - 1].J), p2 = get(frames[k].J);
      const d = Math.hypot(p2.x - 2 * p1.x + p0.x, p2.y - 2 * p1.y + p0.y) * 240 * U;
      if (d <= T.jump / 2) continue;
      if (!run || k - run.last > 12) { run = { point: name, k, T: frames[k].T, value: d, last: k }; hits.push(run); }
      else { run.last = k; if (d > run.value) { run.value = d; run.k = k; run.T = frames[k].T; } }
    }
  }
  for (const h of hits.filter(x => x.point === 'hip')) {
    const together = hits.filter(x => x !== h && !/ankle/.test(x.point) && Math.abs(x.k - h.k) <= 2 && Math.abs(x.value - h.value) < 0.15 * h.value);
    if (together.length >= 3) { h.point = 'whole body'; for (const x of together) x.merged = true; }
  }
  return hits.filter(h => !h.merged);
}
// The largest 30 fps third difference of a point's path over frames a..b (the arms and head relative to the hip, so the walk's bob
// and the root's travel do not count; the hip itself outside the walk): how abruptly it changes course, as the eye sees it
function snaps(frames, a, b) {
  const out = {};
  for (const [name, get] of POINTS) {
    if (/ankle/.test(name)) continue;
    let sn = 0, st = null;
    for (let k = Math.max(24, a); k <= Math.min(frames.length - 1, b); k++) {
      if (name === 'hip' && [k - 24, k - 16, k - 8, k].some(j => frames[j].loco === 'walk')) continue;
      const q = [k - 24, k - 16, k - 8, k].map(j => { const p = get(frames[j].J), h = frames[j].J.hip; return name === 'hip' ? p : { x: p.x - h.x, y: p.y - h.y }; });
      const s = Math.hypot(q[3].x - 3 * q[2].x + 3 * q[1].x - q[0].x, q[3].y - 3 * q[2].y + 3 * q[1].y - q[0].y) * U;
      if (s > sn) { sn = s; st = frames[k - 8].T; }
    }
    out[name] = { snap: sn, at: st };
  }
  return out;
}
// A point relative to the neck (arms and head) or to the root on the ground (hip, ankles), in units
function relPoint(J, name, root, groundY) {
  const p = POINTS.find(q => q[0] === name)[1](J);
  if (/hip|ankle/.test(name)) return { x: p.x - root, y: p.y - groundY(root) };
  return { x: p.x - J.neck.x, y: p.y - J.neck.y };
}
// The crossfade's gap: the clip's own pose (evalStatic) against the figure's at the boundary's other side
const STILL = { format: 'longroad-clip', version: 1, name: 'still_stand', duration: 1 };
function crossfadeGap(L, rec, b) {
  const pl = rec.player, groundY = x => pl.rig.groundY(x), c = rec.clips[b.clip];
  if (!c) return null;
  const front = b.inst && b.inst.front !== null && b.inst.front !== undefined ? b.inst.front : 0;
  let own, other, dur;
  try {
    if (b.kind === 'out') { own = pl.evalStatic(c, c.duration, { front }); other = rec.frames[b.i1]; dur = b.T1 - b.T0; }
    else { own = pl.evalStatic(c, 0, { front }); other = rec.frames[Math.max(0, b.i0 - 1)]; dur = b.T1 - b.T0; }
    // an additive clip adds its difference from its reference: its gap is against the still stand
    if (c.layer.mode === 'additive') other = { ...pl.evalStatic(STILL, 0, { front }), root: 0 };
  } catch (e) { return null; }
  if (!(dur > 1e-6)) return null;
  // Only the points the clip moves: the head with the spine or neck, an arm's hand and elbow with that arm (or its hand target), the hip
  const m = c.layer.mask, has = (...bs) => bs.some(x => m[x] > 0) && bs.some(x => c.bones[x]);
  const owns = name => name === 'head' ? has('chest', 'neck', 'head') || !!c.ik.look : name === 'hip' ? has('hip', 'pelvis') || !!c.ik.hip :
    /near/.test(name) ? has('uarm0', 'farm0', 'hand0') || !!c.ik.hand0 : has('uarm1', 'farm1', 'hand1') || !!c.ik.hand1;
  // (evalStatic stands at root 0 on the player's slope, so both sides are measured from their own root and neck)
  let worst = null;
  for (const [name] of POINTS) {
    if (/ankle/.test(name) || !owns(name)) continue;
    const a = relPoint(own.J, name, own.P['root.x'], groundY), z = relPoint(other.J, name, other.root, groundY);
    const gap = Math.hypot(a.x - z.x, a.y - z.y) * U;
    if (!worst || gap > worst.gap) worst = { point: name, gap };
  }
  if (!worst) return null;
  const mps = 1.7 / pl.rig.consts.FIG_H / U;   // m/s at life size per PSD px/s
  return { ...worst, dur, speed: 1.875 * worst.gap / dur, mps: 1.875 * worst.gap / dur * mps };
}
// Feet on the ground outside the walk: slides, sinks and jumps over frames a..b
function feet(rec, a, b) {
  const { frames } = rec, C = rec.player.rig.consts, slope = rec.slope, tan = Math.tan(slope * D2R), gY = x => x * tan;
  const rot = (v, ang) => { ang *= D2R; return { x: v.x * Math.cos(ang) - v.y * Math.sin(ang), y: v.x * Math.sin(ang) + v.y * Math.cos(ang) }; };
  const pts = Lg => { const hv = rot({ x: C.HEEL, y: C.ANK }, Lg.pitch), bv = rot({ x: C.BALL, y: -C.ANK }, Lg.pitch); return { heel: { x: Lg.ankle.x - hv.x, y: Lg.ankle.y - hv.y }, ball: { x: Lg.ankle.x + bv.x, y: Lg.ankle.y + bv.y } }; };
  const out = { slide: 0, slideAt: null, sink: 0, sinkAt: null, jump: 0, jumpAt: null, foot: null };
  const runs = [{}, {}], prev = [{}, {}];
  for (let k = Math.max(0, a); k <= Math.min(frames.length - 1, b); k++) {
    const f = frames[k];
    if (f.loco === 'walk') { runs[0] = {}; runs[1] = {}; prev[0] = {}; prev[1] = {}; continue; }
    for (const i of [0, 1]) for (const [which, p] of Object.entries(pts(f.J.leg[i]))) {
      const h = (p.y - gY(p.x)) * U;
      if (-h > out.sink) { out.sink = -h; out.sinkAt = f.T; }
      if (h < 1) {
        if (runs[i][which] === undefined) runs[i][which] = p.x;
        else { const d = Math.abs(p.x - runs[i][which]) * U; if (d > out.slide) { out.slide = d; out.slideAt = f.T; out.foot = i; } }
        if (prev[i][which]) { const d = Math.hypot(p.x - prev[i][which].x, p.y - prev[i][which].y) * U; if (d > out.jump) { out.jump = d; out.jumpAt = f.T; } }
        prev[i][which] = p;
      } else { runs[i][which] = undefined; prev[i][which] = null; }
    }
  }
  return out;
}
// The side view over the scene at 30 fps, every run of frames: the near arm cutting through the head, draw-order flips over the head,
// floating hands, the far hand drawn over the face or the body
function sideView(L, rec) {
  const { frames } = rec, G = headGeometry(L, rec.player.rig.consts), out = [];
  const F = []; for (let k = 0; k < frames.length; k += 8) F.push(frames[k]);
  // Runs of frames where test(f) gives a number (the depth): each run of at least `min` frames, with its worst frame
  const runsOf = (test, min) => {
    const list = []; let run = null;
    for (const f of F) {
      const d = test(f);
      if (d === null) { run = null; continue; }
      if (!run) { run = { n: 0, depth: -Infinity, T: f.T, first: f.T }; list.push(run); }
      run.n++; if (d > run.depth) { run.depth = d; run.T = f.T; }
    }
    return list.filter(r => r.n >= min);
  };
  // (1) the near arm drawn behind the head while crossing it: the forearm or the upper arm inside the head's outline
  for (const r of runsOf(f => {
    if (armFront(0, f.order)) return null;
    const J = f.J, A = J.arm[0], H = G.frameOf(J);
    let d = -1;
    for (const [p, q] of [[A.elbow, A.wrist], [A.shoulder, A.elbow]]) for (let s = 0; s <= 10; s++) d = Math.max(d, G.depth(G.local(H, { x: p.x + (q.x - p.x) * s / 10, y: p.y + (q.y - p.y) * s / 10 })));
    return d > 0.06 ? d : null;
  }, 2)) out.push({ check: 'through the head', T: r.T, n: r.n, value: r.depth * U, vis: Math.min(4, r.n / 4) * Math.min(1.5, r.depth * U / 25),
    text: `the near arm passes behind the head for ${r.n} frames (up to ${fmt(r.depth * U, 0)} px inside its outline): drawn behind the face and hair, it reads as cutting through the head` });
  // (2) a draw-order flip while the hand is on the head: it pops in front of it or behind it
  for (let k = 1; k < F.length; k++) for (const i of [0, 1]) {
    const was = handFront(i, F[k - 1].order), now = handFront(i, F[k].order);
    if (was === now) continue;
    const J = F[k].J, H = G.frameOf(J), d = Math.max(G.depth(G.local(H, J.arm[i].hand)), G.depth(G.local(H, J.arm[i].wrist)));
    if (d > -0.02) out.push({ check: 'draw-order pop', T: F[k].T, value: d * U, vis: 1.2 + Math.max(0, d * U) / 30,
      text: `the ${i ? 'far' : 'near'} hand jumps ${now ? 'in front of' : 'behind'} the head in one frame while it is ${d > 0 ? `${fmt(d * U, 0)} px inside its outline` : 'at its edge'}` });
  }
  // (3) a hand drawn over the head while its wrist is inside it and its forearm is hidden behind it: a hand with no arm
  // (the hand's middle 0.08 units inside the outline: on the head, not ahead of the brow as a hand shading the eyes is)
  for (const i of [0, 1]) for (const r of runsOf(f => {
    if (!handFront(i, f.order) || armFront(i, f.order)) return null;
    const J = f.J, A = J.arm[i], H = G.frameOf(J), w = G.depth(G.local(H, A.wrist)), h = G.depth(G.local(H, { x: (A.wrist.x + A.hand.x) / 2, y: (A.wrist.y + A.hand.y) / 2 }));
    return w > 0.02 && h > 0.08 ? w : null;
  }, 2)) out.push({ check: 'floating hand', T: r.first, n: r.n, value: r.depth * U, vis: Math.min(3, r.n / 10),
    text: `the ${i ? 'far' : 'near'} hand is drawn over the head while its forearm is hidden behind it for ${r.n} frames: a hand with no arm, sitting on the head` });
  // (4) the far hand drawn in front while over the face or below the neck (the face and the body should hide it)
  for (const r of runsOf(f => {
    if (!handFront(1, f.order)) return null;
    const J = f.J, H = G.frameOf(J), q = G.local(H, J.arm[1].hand);
    return G.inFace(q) || (G.depth(q) < -0.05 && J.arm[1].hand.y < J.neck.y) ? 1 : null;
  }, 2)) out.push({ check: 'far hand in front', T: r.first, n: r.n, vis: Math.min(3, r.n / 8), text: `the far hand is drawn in front of the face or the body for ${r.n} frames, where the body should hide it` });
  // (5) a hand hidden behind the head that comes out over it: it appears from behind the head (the far hand rising behind the head,
  // the near hand lost in it); counted when it was inside for at least 3 frames and is outside within 0.3 s
  for (const i of [0, 1]) {
    let inside = 0;
    for (let k = 0; k < F.length; k++) {
      const f = F[k], J = f.J, H = G.frameOf(J), d = G.depth(G.local(H, J.arm[i].hand)), hidden = d > 0.04 && !handFront(i, f.order);
      if (hidden) { inside++; continue; }
      if (inside >= 3 && d < 0.04) out.push({ check: 'appears from behind the head', T: f.T, n: inside, vis: i ? 0.9 : 1.4,
        text: `the ${i ? 'far' : 'near'} hand comes out from behind the head after ${inside} frames hidden in it${handFront(i, f.order) ? ', drawn in front of it at once' : ''}` });
      inside = 0;
    }
  }
  return out;
}
// Holds: how long a clip stays still after it starts and before it ends; whether the arms move before the body
function holds(rec, name, b0, b1) {
  const { frames } = rec, out = [];
  const pts = POINTS.filter(p => !/ankle/.test(p[0]));
  const speedAt = k => k < 1 ? 0 : Math.max(...pts.map(([, g]) => { const p = g(frames[k].J), q = g(frames[k - 1].J); return Math.hypot(p.x - q.x, p.y - q.y) * 240 * U; }));
  // from the end of the stop (or the clip's start) to its first motion, and from its last motion to its end
  let first = null, last = null;
  for (let k = b0; k <= b1; k++) if (frames[k].loco !== 'walk' && frames[k].loco !== 'toStand' && speedAt(k) > T.still) { if (first === null) first = k; last = k; }
  const start = (() => { let k = b0; while (k < b1 && (frames[k].loco === 'toStand' || frames[k].loco === 'walk')) k++; return k; })();
  if (first !== null && frames[first].T - frames[start].T >= T.deadHold) out.push({ check: 'dead hold', T: frames[start].T, value: frames[first].T - frames[start].T, vis: (frames[first].T - frames[start].T) / 0.6,
    text: `nothing moves for ${fmt(frames[first].T - frames[start].T)} s at the start (only the breath)` });
  if (last !== null && frames[b1].T - frames[last].T >= T.deadHold) out.push({ check: 'dead hold', T: frames[last].T, value: frames[b1].T - frames[last].T, vis: (frames[b1].T - frames[last].T) / 0.6,
    text: `nothing moves for ${fmt(frames[b1].T - frames[last].T)} s at the end before the clip lets go` });
  return out;
}
// Did the body shift before the arms moved (a body clip from the stand)? The hip's first 3 px against a hand's first 12 px
function weightShift(rec, b) {
  const { frames } = rec, k0 = b.i0, J0 = frames[k0].J;
  const moved = (get, px) => { for (let k = k0; k < Math.min(frames.length, k0 + 240 * 1.5); k++) { const p = get(frames[k].J), q = get(J0); if (Math.hypot(p.x - q.x, p.y - q.y) * U > px) return frames[k].T; } return null; };
  const hip = moved(J => ({ x: J.hip.x - J.neck.x * 0, y: J.hip.y }), 3), chest = moved(J => J.neck, 4);
  const hand = [moved(J => J.arm[0].hand, 12), moved(J => J.arm[1].hand, 12)].filter(x => x !== null);
  const body = [hip, chest].filter(x => x !== null);
  if (!hand.length) return null;
  const h = Math.min(...hand), bt = body.length ? Math.min(...body) : null;
  if (bt === null || h < bt - 0.1) return { check: 'weight shift', T: h, vis: 0.6,
    text: `the arms move ${bt === null ? 'without the body moving at all' : `${fmt(bt - h)} s before the body`}: no weight shift or settle before the gesture` };
  return null;
}


// ---------- The audit of one clip ----------
const WHERE = b => b.kind === 'in' ? `fade in of ${b.clip} from ${b.from}` : b.kind === 'chain' ? `hand-over ${b.from} -> ${b.clip}` : b.kind === 'out' ? `fade out of ${b.clip} to ${b.to}` :
  b.kind === 'loop' ? `loop wrap of ${b.clip}` : b.kind === 'stop' ? 'the walk stopping on a foot plant' : 'the walk starting';
function auditTransitions(L, clip, opts) {
  const clips = (opts && opts.clips) || L.setWith(clip);
  const parsed = L.R.parseClip(clip), scenes = [], M = Math.round(T.margin * 240);
  for (const scene of (opts && opts.scenes) || scenesFor(parsed)) {
    const rec = playScene(L, clips, clip.name, scene, opts), frames = rec.frames;
    const bounds = boundariesOf(rec, clip.name), findings = [];
    for (const b of bounds) { b.where = WHERE(b); b.findings = []; }
    // A time belongs to the boundary whose window (and margin) holds it, the nearest one; else to the clip playing then ("inside")
    const owner = Tq => {
      let best = null, bd = Infinity;
      for (const b of bounds) {
        if (Tq < b.T0 - T.margin - 1e-9 || Tq > b.T1 + T.margin + 1e-9) continue;
        const d = Tq < b.T0 ? b.T0 - Tq : Tq > b.T1 ? Tq - b.T1 : 0;
        if (d < bd) { bd = d; best = b; }
      }
      return best;
    };
    const add = (f, b) => {
      if (b) { f.where = b.where; f.boundary = b.kind; f.clip = b.clip; b.findings.push(f); }
      else {
        const k = frames.findIndex(x => x.T >= f.T - 1e-9), on = k >= 0 ? Object.values(frames[k].tr).flat().filter(i => i.w > 0.5).pop() : null;
        f.where = on ? `inside ${on.name} (${fmt(on.t)} s into it)` : `the ${k >= 0 ? frames[k].loco : 'scene'}`; f.boundary = 'inside'; f.clip = on ? on.name : null;
        f.vis *= 0.7;   // inside a clip: stats and the side-view audit already see it; a transition matters more here
      }
      findings.push(f);
    };
    // Speed jumps over the whole scene
    for (const j of scanJumps(frames)) add({ check: 'speed jump', T: j.T, value: j.value, point: j.point, vis: j.value / T.jump,
      text: `${j.point === 'whole body' ? 'the whole body' : `the ${j.point}`} ${j.point === 'whole body' ? 'jumps' : 'jumps in speed'} by ${fmt(j.value, 0)} px/s in one 1/240 s step${j.point === 'whole body' ? ` (a ${fmt(j.value / 240, 1)} px hop)` : ''}` }, owner(j.T));
    // Snaps: a boundary changing course more abruptly than the clips on either side of it do inside
    const interior = {};
    for (const b of bounds.filter(x => x.kind === 'in' || x.kind === 'chain')) {
      const end = bounds.find(x => (x.kind === 'out' || (x.kind === 'chain' && x.from === b.clip)) && x.T0 > b.T0);
      if (!end) continue;
      const s = snaps(frames, b.i1 + M, end.i0 - M);
      interior[b.clip] = Math.max(interior[b.clip] || 0, ...Object.values(s).map(x => x.snap));
    }
    const walkK = frames.findIndex(f => f.T >= rec.walkIn - 0.05);
    interior['the walk'] = Math.max(...Object.values(snaps(frames, 24, Math.max(24, walkK))).map(x => x.snap));
    interior['the stand'] = 2;
    for (const b of bounds.filter(x => ['in', 'chain', 'out'].includes(x.kind))) {
      const other = b.kind === 'out' ? b.to : b.from, base = Math.max(interior[b.clip] || 0, interior[other] || 0, T.snap);
      const s = snaps(frames, Math.max(0, b.i0 - M), Math.min(frames.length - 1, b.i1 + M));
      const [point, worst] = Object.entries(s).reduce((m, e) => e[1].snap > m[1].snap ? e : m, ['', { snap: 0 }]);
      if (worst.snap > 1.25 * base) add({ check: 'snap', T: worst.at, value: worst.snap, point, vis: worst.snap / base,
        text: `the ${point} changes course more abruptly here (${fmt(worst.snap, 0)} px at 30 fps) than anywhere inside the clips around it (${fmt(base, 0)})` }, b);
    }
    // Crossfades
    for (const b of bounds.filter(x => ['in', 'chain', 'out'].includes(x.kind))) {
      const g = crossfadeGap(L, rec, b);
      b.gap = g;
      if (g && g.gap > T.gap && g.mps > T.fadeSpeed * 0.75) add({ check: 'crossfade', T: b.T0, value: g.gap, point: g.point, vis: (g.mps / T.fadeSpeed) * Math.min(1, g.gap / 60),
        text: `the crossfade moves the ${g.point} ${fmt(g.gap, 0)} px in ${fmt(g.dur)} s (peak about ${fmt(g.mps, 1)} m/s at life size): a swoop rather than a move` }, b);
    }
    // Feet, at each boundary but the walk's own
    const seenFeet = new Set();
    for (const b of bounds) {
      const ft = feet(rec, Math.max(0, b.i0 - M), Math.min(frames.length - 1, b.i1 + M));
      const put = (key, f) => { const id = `${key}@${fmt(f.T, 2)}`; if (seenFeet.has(id)) return; seenFeet.add(id); add(f, owner(f.T) || b); };
      if (ft.slide > T.slide) put('slide', { check: 'feet', T: ft.slideAt, value: ft.slide, vis: ft.slide / 3, text: `a foot slides ${fmt(ft.slide, 1)} px while it is on the ground` });
      if (ft.sink > T.sink) put('sink', { check: 'feet', T: ft.sinkAt, value: ft.sink, vis: ft.sink / 4, text: `a foot sinks ${fmt(ft.sink, 1)} px into the ground` });
      if (ft.jump > T.footJump) put('jump', { check: 'feet', T: ft.jumpAt, value: ft.jump, vis: ft.jump / 1.5, text: `a planted foot jumps ${fmt(ft.jump, 1)} px in one step` });
    }
    // The side view
    for (const s of sideView(L, rec)) add(s, owner(s.T));
    // The body before the arms, for a body clip out of the stand
    for (const b of bounds.filter(x => x.kind === 'in' && x.clip === clip.name && parsed.layer.track === 'body' && x.from === 'the stand')) { const w = weightShift(rec, b); if (w) add(w, b); }
    // Holds: the clip's whole stay
    const mine = bounds.filter(b => b.clip === clip.name);
    const bIn = mine.find(b => b.kind === 'in' || b.kind === 'chain');
    if (bIn) {
      const nx = bounds.find(b => b.T0 > bIn.T0 && ((b.kind === 'out' && b.clip === clip.name) || (b.kind === 'chain' && b.from === clip.name)));
      for (const h of holds(rec, clip.name, bIn.i0, nx ? nx.i0 : frames.length - 1)) { h.where = `${clip.name} itself`; h.boundary = 'hold'; h.clip = clip.name; findings.push(h); }
    }
    // The player's own: the walk's stop on a foot plant and its start are lab/rig.js's (they hop the whole body and move the feet the
    // same way whatever the clip), so their findings are kept apart, out of the clip's score; a side-view finding there stays the clip's
    for (const f of findings) if ((f.boundary === 'stop' || f.boundary === 'start') && f.check !== 'through the head' && !/hand/.test(f.check)) f.player = true;
    // This clip's findings: its own boundaries and insides, the stop and start around it, the whole chain for a seated scene
    const relevant = f => f.clip === clip.name || f.clip === null || scene.kind === 'seat' || scene.kind === 'seated';
    scenes.push({ kind: scene.kind, label: scene.label, zh: scene.zh, walkIn: rec.walkIn, duration: frames.length / 240,
      boundaries: bounds.map(b => ({ kind: b.kind, clip: b.clip, where: b.where, T0: b.T0, T1: b.T1, gap: b.gap || null, worst: b.findings.reduce((m, f) => Math.max(m, f.vis), 0) })),
      findings: findings.filter(relevant).sort((p, q) => q.vis - p.vis) });
  }
  const every = scenes.flatMap(s => s.findings.map(f => ({ ...f, scene: s.label })));
  every.sort((p, q) => q.vis - p.vis);
  const all = every.filter(f => !f.player), player = every.filter(f => f.player);
  const score = all.length ? all[0].vis + 0.25 * all.slice(1, 4).reduce((s, f) => s + f.vis, 0) : 0;
  return { name: clip.name, title: clip.title || '', scenes, findings: all, player, score };
}

// Plain words, ranked: the clips by their worst visible problem, then each clip's findings (the visible ones first)
function formatTransitions(results, opts) {
  const o = Object.assign({ top: 4, min: 1 }, opts || {}), out = [];
  const ranked = results.slice().sort((p, q) => q.score - p.score);
  // The player's own hops, the same under every clip that stops the walk or walks on: once, at the top (lab/rig.js, not a clip's)
  const hops = new Map();
  for (const r of results) for (const f of r.player || []) {
    const k = `${f.where}|${f.check}|${Math.round(f.value / 50)}`, was = hops.get(k), clipsOf = was ? was.clips : new Set();
    clipsOf.add(r.name);
    if (!was || was.vis < f.vis) hops.set(k, { ...f, clips: clipsOf });
  }
  if (hops.size) {
    out.push('The player (lab/rig.js), under every clip that stops the walk or walks on; no clip edit can change these:');
    for (const f of [...hops.values()].sort((p, q) => q.vis - p.vis)) out.push(`      ${fmt(f.vis, 1).padStart(4)}  ${f.where}: ${f.text} (${f.clips.size} clip${f.clips.size > 1 ? 's' : ''})`);
    out.push('');
  }
  out.push('Transitions, ranked by how visible the worst problem is (score: 1 is about where it starts to show in the Home picture):', '');
  ranked.forEach((r, k) => {
    const vis = r.findings.filter(f => f.vis >= o.min);
    out.push(`${String(k + 1).padStart(2)}. ${r.name}${r.title ? ` (${r.title})` : ''}: score ${fmt(r.score, 1)}${vis.length ? '' : ' — nothing clearly visible'}`);
    for (const f of vis.slice(0, o.top)) out.push(`      ${fmt(f.vis, 1).padStart(4)}  ${f.scene}, ${f.where}${f.T !== null && f.T !== undefined ? ` (${fmt(f.T)} s)` : ''}: ${f.text}`);
    const rest = vis.length - o.top;
    if (rest > 0) out.push(`            … and ${rest} more`);
  });
  return out.join('\n');
}
// (render.js inlines this file in its page, up to the next line, for the transition strips: playScene there replays the scenes)
if (typeof module !== 'undefined') module.exports = { auditTransitions, formatTransitions, playScene, boundariesOf, scenesFor, SEAT_CHAINS, seatChainOf, headGeometry, scanJumps, snaps, feet, sideView, crossfadeGap, THRESHOLDS: T, POINTS };
