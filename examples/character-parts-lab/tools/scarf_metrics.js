// The scarf's and the hair's motion (9 November 2026; docs/research/2026-11-09-scarf-hair.md), measured on the lab's rig (lab/rig.js)
// through every path that draws the figure: the walk and the run (createRig, as FigureRig plays them), the change between them, the
// action player's stand and its stops and starts, the ground seat (resting and reading, as the app's postures play them), the stool
// seat, the library's clips from the stand, and the stills (evalStatic). Pure Node, no packages.
//   node examples/character-parts-lab/tools/scarf_metrics.js [--json] [--quick]
// Angles: each tail segment's direction as a trail angle, degrees from straight down, + towards the back (the figure faces +x).
// Rates: its angular speed (deg/s) and acceleration (deg/s^2) at 240 Hz, taken over a 1/60 s stencil (the app draws at 30 fps).
// Settling: after the hip stops, the time until every segment stays within 1 degree of where it ends against the chest's axis (a
// tail resting on the back moves with the breath). Relative sway: the span of the trail angles less the chest's lean. Clearance: how far the tail's
// centre line (knot, joints, tip) and the ribbon's edges keep behind the chest's axis (px; the face and the book are in front of it).
// The hair: the hair's turn against the head (deg) and the tufts' (rigid with the head: 0).
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const { loadArt } = require('./load_art.js');

const U = 240, HZ = 240, DT = 1 / HZ, D2R = Math.PI / 180;
const ART = loadArt();
const WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
const CLIPS = {};
for (const f of fs.readdirSync(path.join(ROOT, 'clips'))) {
  if (!f.endsWith('.json') || ['clip.schema.json', 'states.json', 'poses.json'].includes(f)) continue;
  const c = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', f), 'utf8'));
  if (c.format === 'longroad-clip') CLIPS[c.name] = c;
}
const SLOPES = [0, 5, 11, 18];
const BODIES = [0, 4];   // the young body and the oldest one the app draws (body tiers 0 and 4)
const r1 = x => Math.round(x * 10) / 10, r2 = x => Math.round(x * 100) / 100;

// A tail segment's trail angle (degrees from straight down, + backward) from its direction angle (radians, y up)
const trail = a => { let d = -a / D2R - 90; d = ((d % 360) + 540) % 360 - 180; return d; };
const trails = J => J.tailAng.map(trail);
// The chest's lean (spineMid -> neck from straight up, degrees, + forward): the back's line hangs this far back plus 8.6 degrees
const chestLean = J => Math.atan2(J.neck.x - J.spineMid.x, J.neck.y - J.spineMid.y) / D2R;
const relTrails = J => { const c = chestLean(J); return trails(J).map(d => d - c); };
const wrap = d => ((d % 360) + 540) % 360 - 180;
// How far a point lies behind the chest's axis (spineMid -> neck), px: + behind (the back's side), - in front
function behind(J, p) {
  const e = { x: J.neck.x - J.spineMid.x, y: J.neck.y - J.spineMid.y }, n = Math.hypot(e.x, e.y);
  return ((p.x - J.spineMid.x) * e.y - (p.y - J.spineMid.y) * e.x) / n * -U;
}
// The ribbon's half width (rig units): the painted tail's widest cross-section is about 52 PSD px; its edges lie this far either side
const HALF = 26 / U;
function clearance(J) {
  let worst = Infinity;
  for (let i = 0; i < J.tail.length; i++) {
    const p = J.tail[i];
    worst = Math.min(worst, behind(J, p));
    if (i > 0) {   // the ribbon's two edges at this joint
      const a = J.tailAng[i - 1], nx = -Math.sin(a), ny = Math.cos(a);
      for (const s of [-1, 1]) worst = Math.min(worst, behind(J, { x: p.x + s * HALF * nx, y: p.y + s * HALF * ny }));
    }
  }
  return worst;
}

// A run of frames: rows [{ t, J, still? }] at 240 Hz; windows name spans of it ({ name, from, to } in seconds)
function rates(rows, from, to) {
  // angular speed and acceleration of each segment over a 1/60 s stencil (4 steps), the worst in [from, to)
  // (and the chest's own turn, spineMid -> neck, for reference: a tail resting on the back turns with it)
  const h = 4, out = { speed: [0, 0, 0], accel: [0, 0, 0] }, chest = { speed: 0, accel: 0 };
  const chestAng = J => Math.atan2(J.neck.x - J.spineMid.x, J.neck.y - J.spineMid.y) / D2R;
  for (let k = 2 * h; k < rows.length; k++) {
    const t = rows[k - h].t;
    if (t < from || t >= to) continue;
    const a = trails(rows[k - 2 * h].J), b = trails(rows[k - h].J), c = trails(rows[k].J);
    for (let i = 0; i < 3; i++) {
      const w = wrap(c[i] - a[i]) / (2 * h * DT), al = wrap(c[i] - 2 * b[i] + a[i]) / ((h * DT) ** 2);
      out.speed[i] = Math.max(out.speed[i], Math.abs(w)); out.accel[i] = Math.max(out.accel[i], Math.abs(al));
    }
    const ca = chestAng(rows[k - 2 * h].J), cb = chestAng(rows[k - h].J), cc = chestAng(rows[k].J);
    chest.speed = Math.max(chest.speed, Math.abs(wrap(cc - ca)) / (2 * h * DT)); chest.accel = Math.max(chest.accel, Math.abs(wrap(cc - 2 * cb + ca)) / ((h * DT) ** 2));
  }
  return { speed: out.speed.map(r1), accel: out.accel.map(x => Math.round(x)), chestSpeed: r1(chest.speed), chestAccel: Math.round(chest.accel) };
}
// The span of trail angles in [from, to): [min, max] per segment (rel: less the chest's lean)
function span(rows, from, to, rel) {
  const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity], f = rel ? relTrails : trails;
  for (const r of rows) if (r.t >= from && r.t < to) f(r.J).forEach((d, i) => { lo[i] = Math.min(lo[i], d); hi[i] = Math.max(hi[i], d); });
  return lo.map((l, i) => [r1(l), r1(hi[i])]);
}
// Seconds after `from` until every segment stays within `tol` degrees of its angle at `to`, against the chest's axis
function settle(rows, from, to, tol) {
  const end = rows.filter(r => r.t < to).pop(), fin = relTrails(end.J);
  let last = from;
  for (const r of rows) if (r.t >= from && r.t < to && relTrails(r.J).some((d, i) => Math.abs(wrap(d - fin[i])) > tol)) last = r.t;
  return r2(last - from);
}
const minClear = (rows, from, to) => r1(Math.min(...rows.filter(r => r.t >= from && r.t < to).map(r => clearance(r.J))));
// The largest joint angle between neighbouring segments (a kink), degrees
const kink = (rows, from, to) => r1(Math.max(...rows.filter(r => r.t >= from && r.t < to).map(r => {
  const d = trails(r.J); return Math.max(Math.abs(wrap(d[1] - d[0])), Math.abs(wrap(d[2] - d[1])));
})));
// The hair against the head: its turn and the tufts' (degrees)
const hairTurn = rows => r2(Math.max(0, ...rows.map(r => Math.max(Math.abs(r.J.hairRot || 0), ...(r.J.tuftRot || [0, 0]).map(Math.abs)))));

// ---------- Scenarios ----------
// The walk or the run on the rig (FigureRig's paths): `seconds` at 240 Hz from a fresh rig; the first second skipped (the start)
function rigRun(posture, o) {
  const rig = R.createRig(ART, WALKS, { walk: WALKS.chosen, posture, body: o.body, spirit: o.spirit === undefined ? 1 : o.spirit });
  rig.setSlope(o.slope); rig.reset();
  const rows = [];
  for (let k = 1; k <= o.seconds * HZ; k++) rows.push({ t: k * DT, J: rig.step(1, DT) });
  return { rows, rig };
}
// The walk changing into the run and back (the app's walking <-> running): 3 s walking, 4 s running, 4 s walking
function gaitChange(o) {
  const rig = R.createRig(ART, WALKS, { walk: WALKS.chosen, posture: 'walking', body: o.body, spirit: 1 });
  rig.setSlope(o.slope); rig.reset();
  const rows = [];
  let t = 0;
  for (const [posture, s] of [['walking', 3], ['running', 4], ['walking', 4]]) {
    rig.state.posture = posture;
    for (let k = 0; k < s * HZ; k++) { t += DT; rows.push({ t, J: rig.step(1, DT) }); }
  }
  return rows;
}
// The action player through a script: [[seconds, fn(p, F) | null], ...]; fn runs once at the start of its span
function playerRun(o, script) {
  const p = R.createActionPlayer(ART, WALKS, { slope: o.slope, body: o.body, clips: CLIPS, seed: 3, idle: 1 });
  const rows = [], marks = {};
  let t = 0;
  if (o.walking) p.startWalking(0, 0); else p.startStanding(0, 0);
  for (const [seconds, fn, mark] of script) {
    if (fn) fn(p);
    if (mark) marks[mark] = t;
    for (let k = 0; k < seconds * HZ; k++) {
      const F = p.update(DT); t += DT;
      rows.push({ t, J: F.J, loco: F.loco, F });
      if (o.onFrame) o.onFrame(p, F, t, marks);
    }
  }
  return { rows, marks, p };
}
function scenarios(quick) {
  const out = {};
  const slopes = quick ? [5] : SLOPES, bodies = quick ? [0] : BODIES;
  for (const slope of slopes) for (const body of bodies) {
    const tag = `${slope}° body ${body}`;
    // walk -> stop -> stand -> start -> walk (the player's stop and start)
    const w = playerRun({ slope, body, walking: true }, [[3, null], [7, p => p.stop(), 'stop'], [4, p => p.walk(), 'start']]);
    // the hip's stop: the first frame the locomotion is the stand
    const stopAt = w.rows.find(r => r.t > w.marks.stop && r.loco === 'stand').t;
    out[`stop and start, ${tag}`] = { rows: w.rows, windows: { walk: [1.5, 3], stop: [w.marks.stop, w.marks.start], stand: [stopAt + 3, w.marks.start], start: [w.marks.start, w.marks.start + 2], walkAgain: [w.marks.start + 2, 14] }, stopAt };
    // resting on the ground (sit_ground_down, sit_ground_idle held, sit_ground_up), then reading (sit_ground_down, read_ground_idle
    // held, sit_ground_up), as the app's postures play them, from the stand
    const s = playerRun({ slope, body }, [[2, null, 'stand'], [9, p => p.play('sit_ground_down'), 'sitDown'], [6, p => p.release(), 'standUp']]);
    out[`rest on the ground, ${tag}`] = { rows: s.rows, windows: { sitDown: [s.marks.sitDown, s.marks.sitDown + 4.5], seated: [s.marks.sitDown + 5.5, s.marks.standUp], standUp: [s.marks.standUp, s.marks.standUp + 6] } };
    // reading: the app's reading enters with sit_ground_down and holds read_ground_idle; here read_ground_idle crossfades over the
    // seat's sit_ground_idle once seated, then leaves through sit_ground_up
    if (!quick || body === 0) {
      const rd = playerRun({ slope, body }, [[2, null], [5, p => p.play('sit_ground_down'), 'sitDown'], [14, p => p.play('read_ground_idle', { fade: 0.6 }), 'read'], [6, p => p.release(), 'leave']]);
      out[`read on the ground, ${tag}`] = { rows: rd.rows, windows: { sitDown: [rd.marks.sitDown, rd.marks.sitDown + 4.5], reading: [rd.marks.read + 2, rd.marks.leave], standUp: [rd.marks.leave, rd.marks.leave + 6] }, book: true };
    }
    // the stool seat (sit_down, sit_idle held, stand_up)
    const st = playerRun({ slope, body }, [[1, null], [8, p => p.play('sit_down'), 'sitDown'], [6, p => p.release(), 'standUp']]);
    out[`sit on the stool, ${tag}`] = { rows: st.rows, windows: { sitDown: [st.marks.sitDown, st.marks.sitDown + 4], standUp: [st.marks.standUp, st.marks.standUp + 6] } };
    // the run and the walk on the rig (FigureRig), and the change between them
    const run = rigRun('running', { slope, body, seconds: 4 }).rows, walk = rigRun('walking', { slope, body, seconds: 4 }).rows;
    out[`run, ${tag}`] = { rows: run, windows: { run: [1.5, 4] } };
    out[`walk, ${tag}`] = { rows: walk, windows: { walk: [1.5, 4] } };
    out[`walk -> run -> walk, ${tag}`] = { rows: gaitChange({ slope, body }), windows: { change: [2, 11] } };
  }
  // every library clip from the stand (5 degrees, the young body), held loops released after a few seconds
  const lib = Object.keys(CLIPS).filter(n => CLIPS[n].entry && CLIPS[n].entry.posture !== 'seated' && !n.startsWith('sit_ground') && n !== 'read_ground_idle').sort();
  for (const name of quick ? [] : lib) {
    const r = playerRun({ slope: 5, body: 0 }, [[1, null], [7, p => p.play(name), 'clip'], [3, p => p.release()]]);
    out[`clip ${name}`] = { rows: r.rows, windows: { clip: [1, 11] } };
  }
  return out;
}

// Stills (evalStatic) of the seated and the standing clips: the tail's trail angles and its clearance
function stills() {
  const p = R.createActionPlayer(ART, WALKS, { slope: 5, clips: CLIPS });
  const out = {};
  for (const [name, t] of [['idle_breathe', 0], ['sit_ground_idle', 0], ['read_ground_idle', 2], ['sit_idle', 1]]) {
    const F = p.evalStatic(CLIPS[name], t);
    out[`${name} at ${t} s`] = { trail: trails(F.J).map(r1), clearPx: r1(clearance(F.J)) };
  }
  return out;
}

function measure(quick) {
  const S = scenarios(quick), out = {};
  for (const [name, s] of Object.entries(S)) {
    const m = { hairDeg: hairTurn(s.rows) };
    for (const [w, [a, b]] of Object.entries(s.windows)) {
      m[w] = { ...rates(s.rows, a, b), trail: span(s.rows, a, b), relTrail: span(s.rows, a, b, true), clearPx: minClear(s.rows, a, b), kinkDeg: kink(s.rows, a, b) };
    }
    if (s.stopAt !== undefined) m.settleS = settle(s.rows, s.stopAt, s.windows.start[0], 1);
    out[name] = m;
  }
  return { scenarios: out, stills: stills() };
}

module.exports = { measure, scenarios, rates, span, settle, clearance, trails, relTrails, chestLean, trail, hairTurn, kink, playerRun, rigRun, gaitChange, CLIPS, ART, WALKS };

if (require.main === module) {
  const json = process.argv.includes('--json'), quick = process.argv.includes('--quick');
  const m = measure(quick);
  if (json) { console.log(JSON.stringify(m, null, 1)); return; }
  for (const [name, s] of Object.entries(m.scenarios)) {
    const parts = [];
    for (const [w, v] of Object.entries(s)) {
      if (w === 'hairDeg' || w === 'settleS') continue;
      parts.push(`${w}: speed ${v.speed.join('/')} deg/s, accel ${v.accel.join('/')} deg/s2, trail ${v.trail.map(x => x.join('..')).join(' ')}, clear ${v.clearPx} px, kink ${v.kinkDeg}`);
    }
    console.log(`${name}${s.settleS !== undefined ? ` (settles ${s.settleS} s after the stop)` : ''}; hair ${s.hairDeg} deg\n  ${parts.join('\n  ')}`);
  }
  for (const [name, s] of Object.entries(m.stills)) console.log(`still ${name}: trail ${s.trail.join('/')}, clear ${s.clearPx} px`);
}
