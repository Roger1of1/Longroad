// The walk's motion spec, measured on the rig (lab/rig.js) for every parameter set in walk-variants.json. Pure Node, no browser.
//   node examples/character-parts-lab/tools/walk_metrics.js [--json] [--slope 5] [--body 0] [--spirit 1] [variant ...]
// Prints, per variant: cycle and cadence, stride, speed, pelvis bob, hip / knee / ankle ranges with the key gait events, arm swing,
// head and trunk, phase checks (far side half a cycle behind the near side; each arm against its own leg) and stance foot slip.
// Units: the rig's unit is 240 PSD px (about the thigh); body height H is sole to crown in the art (1,168 PSD px = 4.87 units).
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');
const { createRig } = require(path.join(ROOT, 'lab', 'rig.js'));

const args = process.argv.slice(2);
const opt = (k, d) => { const i = args.indexOf(k); if (i < 0) return d; const v = args[i + 1]; args.splice(i, 2); return v; };
const asJSON = args.includes('--json'); if (asJSON) args.splice(args.indexOf('--json'), 1);
const slope = +opt('--slope', 5), body = +opt('--body', 0), spirit = +opt('--spirit', 1);
const walksPath = opt('--walks', path.join(ROOT, 'walk-variants.json'));

function loadRig(walks) {
  const parts = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'parts.json'), 'utf8')).parts;
  const landmarks = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'landmarks.json'), 'utf8'));
  return createRig({ parts, landmarks }, walks);
}

const D2R = Math.PI / 180, deg = r => r / D2R;
// Angle of a -> b from straight down, positive forward (the way the figure walks)
const fromDown = (a, b) => deg(Math.atan2(b.x - a.x, a.y - b.y));

// Human reference for a person whose hip height (leg length) is 0.85 m, about 1.60-1.65 m tall
const LEG_M = 0.85, G = 9.81;

function measure(rig, variant, o = {}) {
  const st = rig.state, C = rig.consts, H = C.FIG_H;
  Object.assign(st, { posture: 'walking', body: o.body ?? body, spirit: o.spirit ?? spirit, walk: variant, secondary: true, loopT: null });
  const sl = o.slope ?? slope;
  rig.setSlope(sl); rig.reset();
  const HZ = 240, dt = 1 / HZ;
  let J = rig.step(HZ * 8, dt);                          // settle the springs
  const T = J.T, n = Math.round(T * HZ * 2), tan = Math.tan(sl * D2R);
  const rows = [];
  for (let i = 0; i < n; i++) { J = rig.step(1, dt); rows.push(J); }
  // Hip: the thigh from vertical (+ forward). Knee: flexion between thigh and shin (0 = straight). Ankle: the sole (heel to toe)
  // against the line square to the shin (0 = square, + = toes up towards the shin, - = pointed); the drawn near foot reads -13.5.
  const leg = (J, i) => {
    const l = J.leg[i], thigh = fromDown(J.hip, l.knee), shin = fromDown(l.knee, l.ankle);
    return { thigh, knee: thigh - shin, ankle: l.pitch - shin, pitch: l.pitch - sl };
  };
  const near = rows.map(J => leg(J, 0)), far = rows.map(J => leg(J, 1));
  const phase = rows.map(J => J.phase);
  const W = rig.VARIANTS[variant], beta = W.beta;
  const hipH = rows.map(J => J.hip.y - J.hip.x * tan);
  const at = (arr, p) => { let best = 0, bd = 9; phase.forEach((q, i) => { const d = Math.abs(((q - p + 1.5) % 1) - 0.5); if (d < bd) { bd = d; best = i; } }); return arr[best]; };
  const rng = a => [Math.min(...a), Math.max(...a)];
  const r1 = x => Math.round(x * 10) / 10, r2 = x => Math.round(x * 100) / 100, r3 = x => Math.round(x * 1000) / 1000;
  // Pelvis bob: peak to peak of the hip over the ground, and its low points per cycle
  let lows = []; for (let i = 1; i < hipH.length - 1; i++) if (hipH[i] < hipH[i - 1] && hipH[i] <= hipH[i + 1]) lows.push(r2(phase[i]));
  const bobPP = Math.max(...hipH) - Math.min(...hipH);
  // Stance knee: the least flexion over mid-stance (between foot flat and heel rise)
  const midStance = near.filter((x, i) => phase[i] > beta * W.rollIn && phase[i] < beta * W.heelRise).map(x => x.knee);
  const swing = near.filter((x, i) => phase[i] > beta);
  // Knee lift: the swinging knee's highest point over the ground (share of body height); clearance: the swinging ankle's highest point
  // over its height when standing (share of body height)
  const swingRows = rows.filter((J, i) => phase[i] > beta);
  const kneeLift = Math.max(...swingRows.map(J => J.leg[0].knee.y - J.leg[0].knee.x * tan)) / H;
  const clearance = (Math.max(...swingRows.map(J => J.leg[0].ankle.y - J.leg[0].ankle.x * tan)) - C.ANK) / H;
  // Phase checks: the far leg repeats the near leg half a cycle later; each arm swings against its own side's leg
  const lag = (a, b) => { let best = 0, bv = Infinity; const N = a.length / 2 | 0, per = Math.round(T * HZ);
    for (let s = 0; s < per; s++) { let e = 0; for (let i = 0; i < N; i++) e += (a[i] - b[i + s]) ** 2; if (e < bv) { bv = e; best = s; } } return r2(best / per); };
  const armN = rows.map(J => fromDown(J.arm[0].shoulder, J.arm[0].elbow)), armF = rows.map(J => fromDown(J.arm[1].shoulder, J.arm[1].elbow));
  const elbN = rows.map(J => fromDown(J.arm[0].elbow, J.arm[0].wrist) - fromDown(J.arm[0].shoulder, J.arm[0].elbow));
  const corr = (a, b) => { const ma = a.reduce((s, x) => s + x, 0) / a.length, mb = b.reduce((s, x) => s + x, 0) / b.length;
    let sab = 0, saa = 0, sbb = 0; a.forEach((x, i) => { sab += (x - ma) * (b[i] - mb); saa += (x - ma) ** 2; sbb += (b[i] - mb) ** 2; }); return r2(sab / Math.sqrt(saa * sbb)); };
  // Stance foot slip: the ankle's world speed while the foot is flat (should be zero)
  let slip = 0; for (let i = 1; i < rows.length; i++) { const p = phase[i]; if (p > beta * W.rollIn + 0.01 && p < beta * W.heelRise - 0.01) slip = Math.max(slip, Math.hypot(rows[i].leg[0].ankle.x - rows[i - 1].leg[0].ankle.x, rows[i].leg[0].ankle.y - rows[i - 1].leg[0].ankle.y) / dt); }
  const miss = Math.max(...rows.flatMap(J => J.leg.map(l => l.miss || 0)));
  // Velocity kinks, as tools/check_motion.js: the largest jump of velocity between 1/240 s steps over the median jump
  const kink = a => { const v = []; for (let i = 1; i < a.length; i++) v.push((a[i] - a[i - 1]) / dt);
    const d = []; for (let i = 1; i < v.length; i++) d.push(Math.abs(v[i] - v[i - 1]));
    const s = [...d].sort((x, y) => x - y); return r1(s[s.length - 1] / (s[s.length >> 1] + 1e-9)); };
  const kinkRatio = { hipY: kink(rows.map(J => J.hip.y)), kneeX: kink(rows.map(J => J.leg[0].knee.x - J.hip.x)), ankleY: kink(rows.map(J => J.leg[0].ankle.y)) };
  // Speed: stride per cycle; as a person with 0.85 m hip height (Froude number v^2 / g h), and Alexander's stride for that speed
  const hipMid = at(hipH, beta * 0.45);
  const D = rows[0].D, v = D / T;                                  // units per second
  const vm = v / hipMid * LEG_M, Fr = vm * vm / (G * LEG_M);
  const alexander = 2.3 * Math.pow(Fr, 0.3);                        // stride / hip height at that speed (Alexander 1984)
  // Head: its axis against the drawn head (+ = chin down); trunk: hip to neck from vertical (+ = leaning forward)
  const head = rows.map(J => J.headAngle - C.REST_HEAD), trunk = rows.map(J => deg(Math.atan2(J.neck.x - J.hip.x, J.neck.y - J.hip.y)));
  const spread = Math.max(...rows.map(J => J.leg[0].ankle.x - J.leg[1].ankle.x));
  // The contact pose (near heel strike), in the terms of the drawn pose (drawnContact): legs as hip-to-ankle lines from vertical
  const Jc = at(rows, 0), cl = i => fromDown(Jc.hip, Jc.leg[i].ankle);
  const contact = { frontLegDeg: r1(cl(0)), backLegDeg: r1(cl(1)), frontThighDeg: r1(at(near, 0).thigh), frontKneeDeg: r1(at(near, 0).knee),
    backThighDeg: r1(at(far, 0).thigh), backKneeDeg: r1(at(far, 0).knee), frontFootDeg: r1(at(near, 0).pitch), backFootDeg: r1(at(far, 0).pitch),
    ankleSpreadOverBodyHeight: r3((Jc.leg[0].ankle.x - Jc.leg[1].ankle.x) / H) };
  return {
    variant, label: W.label, slope: sl, body: o.body ?? body, spirit: o.spirit ?? spirit,
    cycleSeconds: r2(T), cadenceStepsPerMin: Math.round(120 / T),
    stride: { units: r3(D), overBodyHeight: r3(D / H), overHipHeight: r2(D / hipMid), ankleSpreadAtContact: r3(spread), spreadOverBodyHeight: r3(spread / H) },
    speed: { bodyHeightsPerSecond: r2(v / H), metresPerSecondAt085mLeg: r2(vm), froude: r2(Fr), alexanderStrideOverHip: r2(alexander) },
    pelvisBob: { peakToPeakPctBodyHeight: r2(bobPP / H * 100), lowsAtPhase: lows.slice(0, 4), hipHeightOverLeg: r3(hipMid / C.LEG) },
    hipThighDeg: { range: rng(near.map(x => x.thigh)).map(r1), swingPeak: r1(Math.max(...swing.map(x => x.thigh))), atHeelStrike: r1(at(near, 0).thigh), atToeOff: r1(at(near, beta).thigh) },
    kneeDeg: { range: rng(near.map(x => x.knee)).map(r1), atHeelStrike: r1(at(near, 0).knee), loadingPeak: r1(Math.max(...near.filter((x, i) => phase[i] < 0.2).map(x => x.knee))), midStanceMin: r1(Math.min(...midStance)), atToeOff: r1(at(near, beta).knee), swingPeak: r1(Math.max(...swing.map(x => x.knee))), swingKneeHeightPctH: r1(kneeLift * 100), swingFootClearancePctH: r1(clearance * 100) },
    ankleDeg: { range: rng(near.map(x => x.ankle)).map(r1), atHeelStrike: r1(at(near, 0).ankle), atToeOff: r1(at(near, beta).ankle) },
    footPitchDeg: { range: rng(near.map(x => x.pitch)).map(r1) },
    armDeg: { upperArmRange: rng(armN).map(r1), swingTotal: r1(Math.max(...armN) - Math.min(...armN)), elbowRange: rng(elbN).map(r1) },
    headDeg: { range: rng(head).map(r1) }, trunkLeanDeg: { range: rng(trunk).map(r1) },
    phase: { farLegLagCycles: lag(near.map(x => x.knee), far.map(x => x.knee)), farArmLagCycles: lag(armN, armF), nearArmVsNearThighCorr: corr(armN, near.map(x => x.thigh)) },
    contactPose: contact,
    stanceFootSlipUnitsPerS: r3(slip), footMissArtPx: r1(miss * 240), kinkRatio,
  };
}

// The illustrator's drawn pose (art/landmarks.json), measured the same way: the near leg at heel strike, the far leg pushing off
function drawnContact() {
  const L = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'landmarks.json'), 'utf8'));
  const P = k => ({ x: L[k][0] / 240, y: -L[k][1] / 240 }), H = (1456 - 288) / 240, r1 = x => Math.round(x * 10) / 10;
  const hip = P('hip'), foot = (h, t) => deg(Math.atan2(P(t).y - P(h).y, P(t).x - P(h).x));
  const th = k => fromDown(hip, P(k)), kn = (k, a) => fromDown(hip, P(k)) - fromDown(P(k), P(a));
  return { frontLegDeg: r1(fromDown(hip, P('ankleN'))), backLegDeg: r1(fromDown(hip, P('ankleF'))), frontThighDeg: r1(th('kneeN')), frontKneeDeg: r1(kn('kneeN', 'ankleN')),
    backThighDeg: r1(th('kneeF')), backKneeDeg: r1(kn('kneeF', 'ankleF')), frontFootDeg: r1(foot('heelN', 'toeN')), backFootDeg: r1(foot('heelF', 'toeF')),
    ankleSpreadOverBodyHeight: Math.round((P('ankleN').x - P('ankleF').x) / H * 1000) / 1000 };
}

// --matrix: every body (0-4) x spirit (0-3) x slope (0, 5, 11, 18): the worst foot miss and slip, the bob range and the largest kink
function matrix(rig, name) {
  const w = { miss: 0, slip: 0, kink: 0, bob: [99, 0], kneeMid: [99, 0], flagged: [] };
  for (let b = 0; b < 5; b++) for (let s = 0; s < 4; s++) for (const sl of [0, 5, 11, 18]) {
    const m = measure(rig, name, { body: b, spirit: s, slope: sl });
    const k = Math.max(...Object.values(m.kinkRatio)), bob = m.pelvisBob.peakToPeakPctBodyHeight, km = m.kneeDeg.midStanceMin;
    w.miss = Math.max(w.miss, m.footMissArtPx); w.slip = Math.max(w.slip, m.stanceFootSlipUnitsPerS); w.kink = Math.max(w.kink, k);
    w.bob = [Math.min(w.bob[0], bob), Math.max(w.bob[1], bob)]; w.kneeMid = [Math.min(w.kneeMid[0], km), Math.max(w.kneeMid[1], km)];
    if (m.footMissArtPx > 3 || m.stanceFootSlipUnitsPerS > 0.05 || k > 16) w.flagged.push(`body ${b} spirit ${s} ${sl}°: miss ${m.footMissArtPx} slip ${m.stanceFootSlipUnitsPerS} kink ${JSON.stringify(m.kinkRatio)}`);
  }
  return w;
}

if (require.main === module) {
  const walks = JSON.parse(fs.readFileSync(walksPath, 'utf8'));
  const rig = loadRig(walks);
  const names = args.filter(a => a !== '--matrix').length ? args.filter(a => a !== '--matrix') : Object.keys(walks.variants);
  if (args.includes('--matrix')) { for (const n of names) console.log(n, JSON.stringify(matrix(rig, n), null, 1)); return; }
  const out = names.map(n => measure(rig, n));
  if (asJSON) { console.log(JSON.stringify({ drawnContact: drawnContact(), variants: out }, null, 1)); return; }
  console.log(`drawn pose (contact)     ${JSON.stringify(drawnContact())}`);
  for (const m of out) {
    console.log(`\n${m.variant} (${m.label}) body ${m.body} spirit ${m.spirit} slope ${m.slope}°`);
    for (const [k, v] of Object.entries(m)) if (typeof v === 'object') console.log(`  ${k.padEnd(24)} ${JSON.stringify(v)}`);
      else if (!['variant', 'label', 'slope', 'body', 'spirit'].includes(k)) console.log(`  ${k.padEnd(24)} ${v}`);
  }
}
module.exports = { measure, loadRig, drawnContact };
