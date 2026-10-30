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
    // Joint limits as played (after IK). An elbow solved with fold: back reads as a negative forearm angle by design (FORMAT.md)
    const lim = R.JOINT_LIMITS[ch], eff = /^farm[01]/.test(ch) ? c.ik[`hand${ch[4]}`] : null, lo2 = eff && eff.fold === 'back' ? -180 : lim && lim[0];
    if (lim && (lo < lo2 - 2 || hi > lim[1] + 2)) {
      const j = vals.findIndex(v => v < lo2 - 2 || v > lim[1] + 2);
      add('warning', 'joint limits', `${ch} plays to ${fmt(lo < lo2 - 2 ? lo : hi, 1)}° after IK, past its limit ${lim[0]}..${lim[1]}° (first at ${fmt(F[j].t)} s): the joint bends further than a body does`);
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
  // Weight over the feet while standing (not seated): the centre of mass against the span of the feet on the ground
  let worst = null;
  for (const f of F) {
    const J = f.J, seat = rec.seat, seated = seat && J.hip.x <= seat.x + 0.1 && J.hip.x >= seat.x - seat.depth - 0.1 && J.hip.y < gY(seat.x) + seat.height + 0.6;
    if (seated) continue;
    const get = (p, i) => { const [a, b] = p.split('.'); return b ? J[a][i][b] : J[a]; };
    let mx = 0, m = 0;
    for (const [a, b, w] of MASS) for (const i of a.includes('.') || b.includes('.') ? [0, 1] : [0]) { const p = get(a, i), q = get(b, i); mx += w * (p.x + q.x) / 2; m += w; }
    mx /= m;
    const xs = [];
    for (const i of [0, 1]) for (const p of Object.values(footPts(J.leg[i]))) if ((p.y - gY(p.x)) * U < 3) xs.push(p.x);
    if (!xs.length) continue;
    const out = mx < Math.min(...xs) ? mx - Math.min(...xs) : mx > Math.max(...xs) ? mx - Math.max(...xs) : 0;
    if (Math.abs(out) * U > 12 && (!worst || Math.abs(out) > Math.abs(worst.out))) worst = { out, t: f.t };
  }
  if (worst) add('warning', 'weight', `at ${fmt(worst.t)} s the weight (centre of mass) is ${Math.round(Math.abs(worst.out) * U)} px ${worst.out > 0 ? 'ahead of the frontmost' : 'behind the rearmost'} point of the feet on the ground: the figure would tip ${worst.out > 0 ? 'forward' : 'back'}; shift the hip ${worst.out > 0 ? 'back' : 'forward'} over the feet (on tiptoe: over the balls)`);

  // ---------- The format's lints (tools/clip_check.js), on the same clip set ----------
  let lint = { errors: [], warnings: [] };
  try { lint = lintClip(clip.name, parsed, ART, WALKS); } catch (e) { lint = { errors: [`lint failed: ${e.message}`], warnings: [] }; }
  const info = { name: clip.name, title: c.title || '', duration: D, fps, track: c.layer.track, mode: c.layer.mode, version: clip.version, chain: rec.chain,
    next: c.exit.next, loop: c.loop, keys: tracks.reduce((s, tr) => s + tr.keys.length, 0), events: c.events.map(e => `${e.name}@${fmt(e.t)}`) };
  return { info, moves, holds, channels, findings, lint };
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
module.exports = { clipStats, formatStats };
