// Objective measures of a clip for the motion tools (tools/motion.js stats): what it does when the player plays it (240 Hz), and the
// animation-principle checks of docs/handoffs/prompt-to-motion.md, with warnings in plain words. Adds tools/clip_check.js's lints.
//   const S = clipStats(lab, clip);   // { info, moves, channels, findings: [{ level, check, text }], lint }
// Pure Node, no packages.
'use strict';
const { recordClip } = require('./record.js');
const { lintClip } = require('../clip_check.js');
const U = 240, MOVE_W = 60;
const fmt = (x, d = 2) => (+x).toFixed(d);
// Segment masses (share of the body, Winter's anthropometric table) for the centre of mass, from joint to joint
const MASS = [['headBase', 'head', 0.081], ['hip', 'neck', 0.497], ['arm.shoulder', 'arm.elbow', 0.028], ['arm.elbow', 'arm.wrist', 0.016], ['arm.wrist', 'arm.hand', 0.006],
  ['hip', 'leg.knee', 0.1], ['leg.knee', 'leg.ankle', 0.0465]];

function clipStats(L, clip, opts) {
  const o = Object.assign({ clips: null }, opts || {});
  const { R, MT, ART, WALKS } = L;
  const clips = o.clips || L.setWith(clip);
  const parsed = {};
  for (const [k, v] of Object.entries(clips)) parsed[k] = R.parseClip(v);
  const c = parsed[clip.name], fps = c.fps, D = c.duration;
  const rec = recordClip(R, ART, WALKS, clips, clip.name, { step: 1 });
  const F = rec.frames.slice(rec.start, rec.end + 1), K = rec.player.rig.kin, C = rec.player.rig.consts;
  const findings = [];
  const add = (level, check, text) => findings.push({ level, check, text });
  const owned = new Set(Object.keys(c.bones).filter(b => c.layer.mask[b] > 0));

  // ---------- Channels: the keyed range, the played range, the peak speed and acceleration (played) ----------
  const channels = [];
  const every = (step, fn) => { const out = []; for (let i = step; i < F.length - step; i += step) out.push(fn(i)); return out; };
  for (const ch of R.RIG_CHANNELS) {
    if (ch.startsWith('root.')) continue;
    const b = ch.slice(0, ch.indexOf('.')), rotCh = ch.endsWith('.rot'), k = rotCh ? 1 : U;   // translations in PSD px
    const keys = c.bones[b] && c.bones[b][ch.slice(ch.indexOf('.') + 1)];
    // Played angles come wrapped to [-180, 180); unwrap them frame to frame from the clip's first key (an arm overhead passes 180)
    let prevV = keys ? keys[0].v : F[0].P[ch];
    const vals = F.map(f => { let v = f.P[ch]; if (rotCh) { v = prevV + K.wrapD(v - prevV); prevV = v; } return v * k; });
    const lo = Math.min(...vals), hi = Math.max(...vals);
    const keyed = keys && owned.has(b) ? [Math.min(...keys.map(q => q.v)) * k, Math.max(...keys.map(q => q.v)) * k] : null;
    // speed at 120 Hz (central differences over 2 substeps), acceleration at 60 Hz from those speeds
    const vel = every(2, i => ({ t: F[i].t, v: (vals[i + 2] - vals[i - 2]) / (4 / 240) }));
    const acc = vel.slice(2, -2).map((q, j) => ({ t: q.t, a: (vel[j + 4].v - vel[j].v) / (vel[j + 4].t - vel[j].t || 1) }));
    const pv = vel.reduce((m, q) => Math.abs(q.v) > Math.abs(m.v) ? q : m, { v: 0, t: 0 }), pa = acc.reduce((m, q) => Math.abs(q.a) > Math.abs(m.a) ? q : m, { a: 0, t: 0 });
    if (hi - lo < (rotCh ? 1 : 1) && !keyed) continue;
    channels.push({ ch, unit: rotCh ? 'deg' : 'px', keyed, played: [lo, hi], peakSpeed: pv, peakAccel: pa, owned: owned.has(b) });
    // Joint limits as played (after IK). An elbow solved with fold: back reads as a negative forearm angle by design (FORMAT.md); a
    // thigh's limit is the hip's, the thigh against the pelvis (rig.js rigJointAngle)
    const lim = R.JOINT_LIMITS[ch], eff = /^farm[01]/.test(ch) ? c.ik[`hand${ch[4]}`] : null, lo2 = eff && eff.fold === 'back' ? -180 : lim && lim[0];
    const hip = /^thigh[01]\.rot$/.test(ch), jv = hip ? F.map((f, j) => vals[j] + f.P['pelvis.rot']) : vals, jlo = hip ? Math.min(...jv) : lo, jhi = hip ? Math.max(...jv) : hi;
    if (lim && (jlo < lo2 - 2 || jhi > lim[1] + 2)) {
      const j = jv.findIndex(v => v < lo2 - 2 || v > lim[1] + 2);
      add('warning', 'joint limits', `${ch}${hip ? ' (the hip: the thigh against the pelvis)' : ''} plays to ${fmt(jlo < lo2 - 2 ? jlo : jhi, 1)}° after IK, past its limit ${lim[0]}..${lim[1]}° (first at ${fmt(F[j].t)} s): the joint bends further than a body does`);
    }
  }

  // ---------- Moves (keyed curves, the same detection as the operations use) ----------
  const moves = MT.findMoves(clip, 'body');
  const boneMoves = {};
  for (const b of owned) if (b !== 'root') boneMoves[b] = MT.findMoves(clip, b);
  moves.forEach((m, k) => {
    const starts = [], ends = [];
    for (const [b, ms] of Object.entries(boneMoves)) for (const bm of ms) if (bm.start < m.end - 1e-9 && bm.end > m.start + 1e-9 && bm.size >= 0.15 * m.size / Math.max(1, Object.keys(boneMoves).length) && bm.size > 2) { starts.push([b, bm.start]); ends.push([b, bm.end]); break; }
    m.bones = starts.map(s => s[0]);
    if (starts.length >= 3) {
      const ss = starts.map(s => s[1]), es = ends.map(s => s[1]), sSpread = Math.round((Math.max(...ss) - Math.min(...ss)) * fps), eSpread = Math.round((Math.max(...es) - Math.min(...es)) * fps);
      m.startSpread = sSpread; m.endSpread = eSpread;
      // (a move from the clip's first frame starts under the fade-in, which hides a shared start)
      if (sSpread <= 1 && m.start > 1e-9) add('warning', 'overlap', `move ${k + 1} (${fmt(m.start)}–${fmt(m.end)} s): ${starts.length} bones (${m.bones.join(', ')}) start within ${sSpread} frame of each other; real bodies lead with one part (try delay on the head or the arms by 2–3 frames)`);
      if (eSpread <= 1) add('warning', 'follow-through', `move ${k + 1}: ${ends.length} bones stop within ${eSpread} frame of each other; let the head, hands or forearms settle a few frames later (delay, overshoot)`);
    }
  });

  // ---------- Holds: keyed motion that stops dead ----------
  const tracks = MT.numericTracks(clip).filter(tr => (tr.kind === 'bone' && owned.has(tr.bone) && tr.bone !== 'root') || (tr.kind === 'ik' && tr.ch !== 'weight'));
  const n = Math.round(D * fps), still = [];
  for (let i = 0; i <= n; i++) {
    const t0 = Math.max(0, (i - 0.5) / fps), t1 = Math.min(D, (i + 0.5) / fps);
    let m = 0;
    for (const tr of tracks) { const d = Math.abs(R.sampleKeys(tr.keys, t1) - R.sampleKeys(tr.keys, t0)) / (t1 - t0) * (tr.ch === 'rot' || tr.ch === 'roll' ? 1 : MOVE_W); m = Math.max(m, d); }
    still.push(m < 2);
  }
  const holds = [];
  for (let i = 0; i <= n; i++) if (still[i]) { let j = i; while (j + 1 <= n && still[j + 1]) j++; if ((j - i) / fps >= 0.3 && i > 0 && j < n) holds.push({ start: i / fps, end: j / fps }); i = j; }
  for (const h of holds) add('warning', 'moving holds', `${fmt(h.start)}–${fmt(h.end)} s: nothing the clip keys moves for ${fmt(h.end - h.start)} s (only the player's breathing); a held pose should keep drifting a little (micro, or hold with drift)`);

  // ---------- Repeats that are too regular ----------
  for (const tr of tracks) {
    const ks = tr.keys, turns = ks.map((q, j) => j > 0 && j < ks.length - 1 && (q.v - ks[j - 1].v) * (ks[j + 1].v - q.v) < 0 ? j : -1).filter(j => j >= 0);
    let best = null;
    for (let a = 0; a < turns.length; a++) {
      let b = a;
      while (b + 1 < turns.length && turns[b + 1] === turns[b] + 1) b++;
      if (b - a + 1 >= 5 && (!best || b - a > best[1] - best[0])) best = [a, b];
      a = b;
    }
    if (!best) continue;
    const idx = turns.slice(best[0], best[1] + 1), gaps = idx.slice(1).map((j, q) => ks[j].t - ks[idx[q]].t), amps = idx.slice(1).map((j, q) => Math.abs(ks[j].v - ks[idx[q]].v));
    const cv = xs => { const m = xs.reduce((s, x) => s + x, 0) / xs.length; return Math.sqrt(xs.reduce((s, x) => s + (x - m) * (x - m), 0) / xs.length) / (m || 1); };
    const cg = cv(gaps), ca = cv(amps);
    const tremble = Math.max(...gaps) * fps <= 2.5;   // every frame or two: a tremble, a texture rather than a gesture
    if (cg < 0.15 || ca < 0.12) add(tremble ? 'note' : 'warning', 'asymmetry', `${tr.path.slice(1).join('.')}: ${idx.length} back-and-forth keys ${fmt(ks[idx[0]].t)}–${fmt(ks[idx[idx.length - 1]].t)} s ${tremble ? '(a tremble) ' : ''}with ${cg < 0.15 ? `even timing (every ${Math.round(gaps[0] * fps)} frames)` : ''}${cg < 0.15 && ca < 0.12 ? ' and ' : ''}${ca < 0.12 ? 'the same size each time' : ''}: reads mechanical (vary)`);
  }

  // ---------- Both arms in unison ----------
  const uarm = i => c.bones[`uarm${i}`] && c.bones[`uarm${i}`].rot;
  if (uarm(0) && uarm(1)) {
    const vs = i => Array.from({ length: n }, (_, k) => R.sampleKeys(uarm(i), (k + 1) / fps) - R.sampleKeys(uarm(i), k / fps));
    const a = vs(0), b = vs(1), corr = lag => { let s = 0, sa = 0, sb = 0; for (let k = 0; k < n; k++) { const x = a[k], y = b[k + lag] || 0; s += x * y; sa += x * x; sb += y * y; } return s / Math.sqrt(sa * sb || 1); };
    let best = 0; for (let lag = -6; lag <= 6; lag++) if (corr(lag) > corr(best)) best = lag;
    if (corr(0) > 0.95 && best === 0) add('warning', 'asymmetry', 'the two upper arms move in exact unison (same timing, same shape): let one lead by 2–4 frames (delay arm1) or differ in size');
  }

  // ---------- Played: paths, kinks, feet, weight ----------
  const PTS = [['hip', J => J.hip], ['head', J => J.head], ['near hand', J => J.arm[0].hand], ['far hand', J => J.arm[1].hand], ['near ankle', J => J.leg[0].ankle], ['far ankle', J => J.leg[1].ankle]];
  const at = t => F.reduce((best, f, i) => Math.abs(f.t - t) < Math.abs(F[best].t - t) ? i : best, 0);
  for (const m of moves) {
    const i0 = at(m.start), i1 = at(m.end);
    for (const [name, get] of PTS) {
      let len = 0; for (let i = i0 + 1; i <= i1; i++) { const p = get(F[i].J), q = get(F[i - 1].J); len += Math.hypot(p.x - q.x, p.y - q.y); }
      const p0 = get(F[i0].J), p1 = get(F[i1].J), chord = Math.hypot(p1.x - p0.x, p1.y - p0.y);
      if (len * U > 60 && chord / len > 0.99) add('note', 'arcs', `the ${name} moves in a straight line ${fmt(m.start)}–${fmt(m.end)} s (${Math.round(len * U)} px); limbs swing on arcs (a breakdown key off the line, or FK instead of a linear IK target)`);
    }
  }
  let prev = null, prevV = null;
  const kinks = PTS.map(() => ({ d: 0, t: 0 }));
  for (const f of F) {
    const P = PTS.map(([, g]) => g(f.J));
    if (prev) { const V = P.map((p, k) => ({ x: (p.x - prev[k].x) * 240, y: (p.y - prev[k].y) * 240 })); if (prevV) V.forEach((v, k) => { const d = Math.hypot(v.x - prevV[k].x, v.y - prevV[k].y) * U; if (d > kinks[k].d) kinks[k] = { d, t: f.t }; }); prevV = V; }
    prev = P;
  }
  kinks.forEach((k, j) => { if (k.d > 600) add('warning', 'slow in and out', `the ${PTS[j][0]}'s speed jumps by ${Math.round(k.d)} px/s in one 1/240 s step at ${fmt(k.t)} s: a jerk (smooth the keys there, or ease)`); });
  // Speeds at life size: the figure as a 1.7 m adult (FIG_H, sole to crown). An everyday hand gesture stays under about 4 m/s
  const mps = 1.7 / C.FIG_H;
  for (const [name, get] of PTS.slice(1, 4)) {
    let top = { v: 0, t: 0 };
    for (let i = 8; i < F.length; i += 8) { const p = get(F[i].J), q = get(F[i - 8].J), v = Math.hypot(p.x - q.x, p.y - q.y) * 30; if (v > top.v) top = { v, t: F[i].t }; }
    if (top.v * mps > 4) add('note', 'timing', `the ${name} reaches ${Math.round(top.v * U)} px/s at ${fmt(top.t)} s (about ${fmt(top.v * mps, 1)} m/s for a 1.7 m person): very fast for an everyday gesture (retime that move, or ease)`);
  }
  // Feet: the heel and toe tip below the ground; a planted foot (lowest point within 1.5 px of the ground) sliding
  const tan = Math.tan(rec.slope * Math.PI / 180), gY = x => x * tan;
  const rot = (v, a) => { a *= Math.PI / 180; return { x: v.x * Math.cos(a) - v.y * Math.sin(a), y: v.x * Math.sin(a) + v.y * Math.cos(a) }; };
  const footPts = Lg => { const hv = rot({ x: C.HEEL, y: C.ANK }, Lg.pitch), bv = rot({ x: C.BALL, y: -C.ANK }, Lg.pitch), heel = { x: Lg.ankle.x - hv.x, y: Lg.ankle.y - hv.y }, ball = { x: Lg.ankle.x + bv.x, y: Lg.ankle.y + bv.y }; const tv = rot({ x: C.TOE, y: 0 }, Lg.pitch + (Lg.toe || 0)); return { heel, ball, toe: { x: ball.x + tv.x, y: ball.y + tv.y } }; };
  // (each point of the sole on its own: rising onto the ball lifts the heel, it does not slide the foot)
  const slide = [0, 0], plantAt = [{}, {}];
  let below = 0, belowAt = null;
  for (const f of F) for (const i of [0, 1]) for (const [k, p] of Object.entries(footPts(f.J.leg[i]))) {
    const h = (p.y - gY(p.x)) * U;
    if (-h > below) { below = -h; belowAt = f.t; }
    if (h < 1.5) { if (plantAt[i][k] === undefined || plantAt[i][k] === null) plantAt[i][k] = p.x; else slide[i] = Math.max(slide[i], Math.abs(p.x - plantAt[i][k]) * U); }
    else plantAt[i][k] = null;
  }
  if (below > 1) add('warning', 'weight', `a foot goes ${fmt(below, 1)} px into the ground (first deepest at ${fmt(belowAt)} s)`);
  slide.forEach((s, i) => { if (s > 1) add('warning', 'weight', `the ${i ? 'far' : 'near'} foot slides ${fmt(s, 1)} px while on the ground: feet in contact stay put (a foot pin)`); });
  // Weight over the feet while standing (not seated): the centre of mass against the span of the feet on the ground. Seated on the
  // seat, or on the ground (the hips within 0.06 units of resting on it, the pose maker's buttocks contact: the hip 0.31 above the
  // ground at its own x), the weight is on the seat; a hand whose drawn fingertips touch the ground supports it too
  let worst = null;
  for (const f of F) {
    const J = f.J, seat = rec.seat, seated = (seat && J.hip.x <= seat.x + 0.1 && J.hip.x >= seat.x - seat.depth - 0.1 && J.hip.y < gY(seat.x) + seat.height + 0.6)
      || J.hip.y - gY(J.hip.x) < 0.31 + 0.06;
    if (seated) continue;
    const get = (p, i) => { const [a, b] = p.split('.'); return b ? J[a][i][b] : J[a]; };
    let mx = 0, m = 0;
    for (const [a, b, w] of MASS) for (const i of a.includes('.') || b.includes('.') ? [0, 1] : [0]) { const p = get(a, i), q = get(b, i); mx += w * (p.x + q.x) / 2; m += w; }
    mx /= m;
    const xs = [];
    for (const i of [0, 1]) for (const p of Object.values(footPts(J.leg[i]))) if ((p.y - gY(p.x)) * U < 3) xs.push(p.x);
    for (const i of [0, 1]) { const tip = rec.player.rig.kin.handTip(J, i); if ((tip.y - gY(tip.x)) * U < 6) xs.push(tip.x); }
    if (!xs.length) continue;
    const out = mx < Math.min(...xs) ? mx - Math.min(...xs) : mx > Math.max(...xs) ? mx - Math.max(...xs) : 0;
    if (Math.abs(out) * U > 12 && (!worst || Math.abs(out) > Math.abs(worst.out))) worst = { out, t: f.t };
  }
  if (worst) add('warning', 'weight', `at ${fmt(worst.t)} s the weight (centre of mass) is ${Math.round(Math.abs(worst.out) * U)} px ${worst.out > 0 ? 'ahead of the frontmost' : 'behind the rearmost'} point of the feet on the ground: the figure would tip ${worst.out > 0 ? 'forward' : 'back'}; shift the hip ${worst.out > 0 ? 'back' : 'forward'} over the feet (on tiptoe: over the balls)`);

  // ---------- Side view: poses whose joints are each within limits but read broken from the side ----------
  for (const f of sideView(L, rec, F)) add(f.level, f.check, f.text);

  // ---------- The format's lints (tools/clip_check.js), on the same clip set ----------
  let lint = { errors: [], warnings: [] };
  try { lint = lintClip(clip.name, parsed, ART, WALKS); } catch (e) { lint = { errors: [`lint failed: ${e.message}`], warnings: [] }; }
  const info = { name: clip.name, title: c.title || '', duration: D, fps, track: c.layer.track, mode: c.layer.mode, version: clip.version, chain: rec.chain,
    next: c.exit.next, loop: c.loop, keys: tracks.reduce((s, tr) => s + tr.keys.length, 0), events: c.events.map(e => `${e.name}@${fmt(e.t)}`) };
  return { info, moves, holds, channels, findings, lint };
}

// The side-view checks (30 October 2026: the stretch whose arms stood 30 degrees past vertical with the wrists bent back read as a
// broken arm to Roger, though every joint was within its limits). On the played frames (F: recordClip's frames while the clip plays),
// sampled at 30 fps. Returns findings [{ level, check, text, t, value }]; SIDE holds the thresholds.
const SIDE = {
  pastVertical: 17,     // degrees: an arm (shoulder -> wrist) this far behind straight up ...
  wristBack: 15,        // ... with the wrist bent back this far (hand.rot below -15) reads as an arm folding against its joints
  behindHead: 25,       // degrees past vertical with a straight wrist: a note (the arm swings behind the head)
  elbowBack: [-30, -8], // a forearm angle in this window reads as an elbow bent backwards (below it: an elbow pointing back by design)
  elbowFrames: 4,       // ... for at least this many frames
  raisedReversed: 90,   // degrees: the near upper arm above horizontal with its elbow bent back past elbowBack[0] reads as a reversed
                        // joint (Roger, 31 October 2026: "这个挠头还是反关节不合理"); the far arm, drawn behind, is not checked
  faceCover: 0.08,      // units (19 PSD px): how far the near upper arm or forearm may cover the front of the face (nose to brow) ...
  faceFrames: 10,       // ... for this many frames (an arm sweeping past the face on its way up is fine; a held one is not)
  handInHead: 0.3,      // units from the head's middle: a hand this deep inside the head, drawn behind it, disappears into it
  frames: 2,            // a finding needs this many frames in a row (30 fps)
};
function sideView(L, rec, frames) {
  const C = rec.player.rig.consts, ART = L.ART, U = 240, D2R = Math.PI / 180, out = [];
  const dt = frames.length > 1 ? frames[1].T - frames[0].T : 1 / 30, step = Math.max(1, Math.round(1 / 30 / dt));
  const F = frames.filter((f, i) => i % step === 0);
  const fmt2 = (x, d = 0) => (+x).toFixed(d);
  const angUp = (a, b) => Math.atan2(b.x - a.x, b.y - a.y) / D2R;
  const wrapD = d => ((d % 360) + 540) % 360 - 180;
  // The face's front half and the head's middle, in the rest head frame (origin: the head base; y along the head's axis, x forward), from
  // the art: the face part's box from its middle to its front edge (the eye, nose and mouth), the hair's box for the head's middle
  const lm = ART.landmarks, hb = lm.headBase || [928, 495];
  const box = name => (ART.parts && ART.parts[name] && ART.parts[name].bbox) || (ART.images && ART.images[name] && ART.images[name].bbox) || null;
  const fb = box('face') || [871, 362, 1054, 528], hr = box('hair') || [821, 288, 1060, 512];
  const toLoc = (px, py) => ({ x: (px - hb[0]) / U, y: -(py - hb[1]) / U });
  // (the band from the nose to the brow: an arm in front of the chin or the neck, as in a wave, reads fine)
  const eye = lm.eye ? toLoc(lm.eye[0], lm.eye[1]) : toLoc(1000, 441);
  const face = { x0: toLoc((fb[0] + fb[2]) / 2, 0).x, x1: toLoc(fb[2], 0).x, y0: eye.y - 0.15, y1: Math.min(toLoc(0, fb[1]).y, eye.y + 0.18) };
  const mid = toLoc((hr[0] + hr[2]) / 2, (hr[1] + hr[3]) / 2);
  const frameOf = J => { const d = (angUp(J.headBase, J.head) - C.REST_HEAD) * D2R; return { o: J.headBase, c: Math.cos(d), s: Math.sin(d) }; };
  // world -> rest head frame (the frame turns clockwise, forward, by d)
  const local = (H, p) => { const x = p.x - H.o.x, y = p.y - H.o.y; return { x: x * H.c - y * H.s, y: x * H.s + y * H.c }; };
  const boxDist = (q, b) => { const dx = Math.max(b.x0 - q.x, 0, q.x - b.x1), dy = Math.max(b.y0 - q.y, 0, q.y - b.y1); if (dx || dy) return Math.hypot(dx, dy); return -Math.min(q.x - b.x0, b.x1 - q.x, q.y - b.y0, b.y1 - q.y); };
  const inFront = (i, order) => { const s = JSON.stringify(order || null); return i ? /farHandFront|hand_far/.test(s) : /nearHandFront|nearArmFront|hand_near/.test(s); };
  const armFront = order => /nearArmFront|uarm_near/.test(JSON.stringify(order || null));
  // Runs of frames where a test holds: the worst frame of the longest qualifying run
  function runs(test, minLen) {
    let best = null, cur = null;
    F.forEach(f => {
      const v = test(f);
      if (v === null || v === undefined) { cur = null; return; }
      if (!cur) cur = { n: 0, worst: null };
      cur.n++; if (!cur.worst || v.score > cur.worst.score) cur.worst = { ...v, t: f.t };
      if (cur.n >= minLen && (!best || cur.n > best.n || (cur.n === best.n && cur.worst.score > best.worst.score))) best = { n: cur.n, worst: cur.worst };
    });
    return best;
  }
  const NAME = ['near', 'far'];
  for (const i of [0, 1]) {
    const pastOf = J => { const A = J.arm[i]; return A.wrist.y > A.shoulder.y ? -angUp(A.shoulder, A.wrist) : null; };
    const broken = runs(f => { const p = pastOf(f.J), back = -f.P[`hand${i}.rot`]; return p !== null && p > SIDE.pastVertical && back > SIDE.wristBack ? { score: Math.min(p - SIDE.pastVertical, back - SIDE.wristBack), p, back } : null; }, SIDE.frames);
    if (broken) out.push({ level: 'warning', check: 'side view', t: broken.worst.t, value: broken.worst.p,
      text: `at ${fmt2(broken.worst.t, 2)} s the ${NAME[i]} arm stands ${fmt2(broken.worst.p)}° past vertical, behind the head, with the wrist bent back ${fmt2(broken.worst.back)}°: from the side this reads as an arm folding the wrong way (a broken arm), though each joint is within its limits; keep raised arms within about ${SIDE.pastVertical}° of vertical and the wrists nearly straight` });
    else {
      const behind = runs(f => { const p = pastOf(f.J); return p !== null && p > SIDE.behindHead ? { score: p, p } : null; }, SIDE.frames);
      if (behind) out.push({ level: 'note', check: 'side view', t: behind.worst.t, value: behind.worst.p, text: `at ${fmt2(behind.worst.t, 2)} s the ${NAME[i]} arm swings ${fmt2(behind.worst.p)}° past vertical, behind the head; look at the raised frames large` });
    }
    const elbow = runs(f => { const a = f.P[`farm${i}.rot`]; return a > SIDE.elbowBack[0] && a < SIDE.elbowBack[1] ? { score: -a, a } : null; }, SIDE.elbowFrames);
    if (elbow) out.push({ level: 'warning', check: 'side view', t: elbow.worst.t, value: elbow.worst.a,
      text: `at ${fmt2(elbow.worst.t, 2)} s the ${NAME[i]} elbow bends ${fmt2(-elbow.worst.a)}° backwards for ${elbow.n} frames: a hyperextended elbow reads as broken; keep it straight or bent forward (or clearly pointing back, past ${-SIDE.elbowBack[0]}°, with fold: back)` });
    if (i === 0) {
      const K = rec.player.rig.kin;
      const rev = runs(f => {
        const A = f.J.arm[0], up = (K.angDown(A.shoulder, A.elbow) + 360) % 360, a = f.P['farm0.rot'];   // 0 hanging, 180 straight up
        return up > SIDE.raisedReversed && up < 300 && a <= SIDE.elbowBack[0] ? { score: -a, a, up } : null;
      }, SIDE.elbowFrames);
      if (rev) out.push({ level: 'warning', check: 'side view', t: rev.worst.t, value: rev.worst.a,
        text: `at ${fmt2(rev.worst.t, 2)} s the near arm is raised (${fmt2(rev.worst.up)}° from hanging) with its elbow bent ${fmt2(-rev.worst.a)}° backwards for ${rev.n} frames: from the side a raised near arm folding back reads as a reversed joint; bend the elbow forward (fold: forward), or do it with the far hand, which is drawn behind the head` });
    }
  }
  // The near upper arm or forearm over the front half of the face (the eye, nose, mouth): hidden behind the face by the draw order, or
  // covering it with nearArmFront. A hand at the face (a touch) is fine and not checked here.
  const cover = runs(f => {
    const J = f.J, A = J.arm[0], H = frameOf(J);
    let worst = 0;
    for (const [a, b, half] of [[A.shoulder, A.elbow, 0.15], [A.elbow, A.wrist, 0.11]]) for (let k = 0; k <= 10; k++) {
      const q = local(H, { x: a.x + (b.x - a.x) * k / 10, y: a.y + (b.y - a.y) * k / 10 });
      worst = Math.max(worst, half - boxDist(q, face));
    }
    return worst > SIDE.faceCover ? { score: worst, front: armFront(f.order) } : null;
  }, SIDE.faceFrames);
  if (cover) out.push({ level: 'warning', check: 'side view', t: cover.worst.t, value: cover.worst.score * U,
    text: `at ${fmt2(cover.worst.t, 2)} s the near arm ${cover.worst.front ? 'covers' : 'runs behind'} the front of the face by ${fmt2(cover.worst.score * U)} px (eye, nose, mouth) for ${cover.n} frames${cover.worst.front ? '' : ', so the face cuts through it'}: move the arm beside the head (shoulder back, upper arm lower) or in front of the forehead only` });
  // A hand inside the head while drawn behind it: it disappears into the head. A far hand whose target is the head itself (a
  // far-hand scratch, Roger's pick of 31 October 2026) belongs on the head's far side, so it is not flagged
  const clip = rec.clip || {}, ik = clip.ik || {};
  for (const i of [0, 1]) {
    if (i === 1 && ik.hand1 && ik.hand1.space === 'head') continue;
    const inside = runs(f => {
      if (inFront(i, f.order)) return null;
      const A = f.J.arm[i], H = frameOf(f.J), q = local(H, { x: (A.wrist.x + A.hand.x) / 2, y: (A.wrist.y + A.hand.y) / 2 }), d = Math.hypot(q.x - mid.x, q.y - mid.y);
      return d < SIDE.handInHead ? { score: SIDE.handInHead - d, d } : null;
    }, SIDE.frames);
    if (inside) out.push({ level: 'warning', check: 'side view', t: inside.worst.t, value: inside.worst.d * U,
      text: `at ${fmt2(inside.worst.t, 2)} s the ${NAME[i]} hand is ${fmt2(inside.worst.d * U)} px from the middle of the head and drawn behind it: it disappears into the head (draw it in front: order ${i ? 'farHandFront' : 'nearHandFront'}, or keep it outside the head)` });
  }
  return out;
}

function formatStats(S) {
  const I = S.info, out = [];
  out.push(`${I.name}${I.title ? ` (${I.title})` : ''}: ${fmt(I.duration)} s at ${I.fps} fps, ${I.track} track, ${I.mode}, version ${I.version}; ${I.keys} keys${I.loop ? `; loop ${I.loop.start}–${I.loop.end} s` : ''}${I.next ? `; then ${JSON.stringify(I.next)}` : ''}${I.chain.length > 1 ? `; played after ${I.chain.slice(0, -1).join(' > ')}` : ''}`);
  if (I.events.length) out.push(`events: ${I.events.join(', ')}`);
  out.push('', 'moves (whole body, keyed curves; the operations\' move numbers):');
  S.moves.forEach((m, k) => out.push(`  ${k + 1}. ${fmt(m.start)}–${fmt(m.end)} s, fastest at ${fmt(m.peak)} s (${m.speed}°/s), size ${m.size}${m.bones ? `; ${m.bones.join(', ')}` : ''}${m.startSpread !== undefined ? `; starts spread ${m.startSpread} f, ends ${m.endSpread} f` : ''}`));
  if (!S.moves.length) out.push('  none');
  out.push('', 'channels as played (deg; hip and shoulders in PSD px): keyed range | played range | peak speed /s | peak acceleration /s²');
  for (const c of S.channels) out.push(`  ${c.ch.padEnd(12)} ${c.keyed ? `${fmt(c.keyed[0], 1)}..${fmt(c.keyed[1], 1)}`.padEnd(14) : '(not keyed)   '} ${`${fmt(c.played[0], 1)}..${fmt(c.played[1], 1)}`.padEnd(14)} ${String(Math.round(Math.abs(c.peakSpeed.v))).padStart(5)} at ${fmt(c.peakSpeed.t)} s  ${String(Math.round(Math.abs(c.peakAccel.a))).padStart(6)} at ${fmt(c.peakAccel.t)} s`);
  out.push('', 'checks:');
  const levels = { warning: 'warning', note: 'note' };
  if (!S.findings.length) out.push('  no warnings from the animation checks');
  for (const f of S.findings) out.push(`  ${levels[f.level]} (${f.check}): ${f.text}`);
  out.push('', `clip_check lints: ${S.lint.errors.length} errors, ${S.lint.warnings.length} warnings`);
  for (const e of S.lint.errors) out.push(`  error: ${e}`);
  for (const w of S.lint.warnings) out.push(`  warning: ${w}`);
  return out.join('\n');
}
// The side-view checks alone (tools/motion.js audit): the clip played as stats plays it, at 30 fps
function sideViewOf(L, clip, opts) {
  const clips = (opts && opts.clips) || L.setWith(clip);
  const rec = recordClip(L.R, L.ART, L.WALKS, clips, clip.name, { step: 8 });
  return sideView(L, rec, rec.frames.slice(rec.start, rec.end + 1));
}
module.exports = { clipStats, formatStats, sideView, sideViewOf, SIDE };
