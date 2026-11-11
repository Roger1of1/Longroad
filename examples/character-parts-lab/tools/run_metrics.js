// The run's motion spec and checks (9 November 2026; README, "The run"), measured on the rig (lab/rig.js) for the run in
// walk-variants.json `runs`. Pure Node, no browser.
//   node examples/character-parts-lab/tools/run_metrics.js [--json] [--slope 5] [--body 0] [--spirit 1] [--matrix] [--change] [--frames] [--arms [--posture walking]]
// Prints the gait (cycle, cadence, duty factor, flight, stride, speed as a person with a 0.85 m leg, bob), the joints (hip, knee,
// ankle, trunk lean, arm swing, elbow) and the checks: contacts (a planted heel or ball does not slide: skate, px), the ground (no
// sole point under it: penetration, px), flight (both feet off the ground in the flight phase: clearance, px), joint limits (no knee
// or elbow bent backwards or past the rig's limits), the loop's seam (the pose a cycle later, px) and the foot miss. --matrix: every
// body x spirit x slope, the worst of each check. --change: the walk changing into the run and back (the change of gait): the
// contacts through it, the step's length, and the largest velocity change of any joint in one 1/240 s step (px/s) against the
// steady walk's and run's own.
// Units: the rig's unit is 240 PSD px (about the thigh); body height H is sole to crown in the art (1,168 PSD px = 4.87 units).
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');
const { createRig } = require(path.join(ROOT, 'lab', 'rig.js'));

const U = 240, HZ = 240, dt = 1 / HZ, D2R = Math.PI / 180, deg = r => r / D2R;
const fromDown = (a, b) => deg(Math.atan2(b.x - a.x, a.y - b.y));
const LEG_M = 0.85, G = 9.81;
const r1 = x => Math.round(x * 10) / 10, r2 = x => Math.round(x * 100) / 100, r3 = x => Math.round(x * 1000) / 1000;

function loadRig(walks, init) {
  const parts = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'parts.json'), 'utf8')).parts;
  const landmarks = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'landmarks.json'), 'utf8'));
  const W = walks || JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
  return createRig({ parts, landmarks }, W, Object.assign({ walk: W.chosen }, init || {}));
}

// The sole's points of a leg (heel, ball, toe tip), as the smoothness measure takes them (tools/motion/smoothness.js)
function solePoints(C, Lg) {
  const rot = (v, a) => { a *= D2R; const c = Math.cos(a), s = Math.sin(a); return { x: v.x * c - v.y * s, y: v.x * s + v.y * c }; };
  const hv = rot({ x: C.HEEL, y: C.ANK }, Lg.pitch), heel = { x: Lg.ankle.x - hv.x, y: Lg.ankle.y - hv.y };
  const bv = rot({ x: C.BALL, y: -C.ANK }, Lg.pitch), ball = { x: Lg.ankle.x + bv.x, y: Lg.ankle.y + bv.y };
  const tv = rot({ x: C.TOE, y: 0 }, Lg.pitch + (Lg.toe || 0)), toe = { x: ball.x + tv.x, y: ball.y + tv.y };
  return { heel, ball, toe };
}
// Knee flexion (0 straight, + bent the natural way; negative: bent backwards) and elbow flexion, degrees
const kneeFlex = (J, i) => { const l = J.leg[i]; return fromDown(J.hip, l.knee) - fromDown(l.knee, l.ankle); };
const elbowFlex = (J, i) => { const a = J.arm[i]; return fromDown(a.elbow, a.wrist) - fromDown(a.shoulder, a.elbow); };

// Contacts over a series of frames: a heel or ball within `planted` px of the ground for at least `minRun` steps is planted; its skate is
// how far it moves along the ground from where it was planted (px). Penetration: the deepest sole point under the ground (px, > 0 is
// under). rows: [{ J, tan }]
function contacts(C, rows, o) {
  const planted = (o && o.planted) || 0.1, minRun = (o && o.minRun) || 12;
  let skate = 0, skateAt = null, deepest = 0, runs = 0;
  for (const i of [0, 1]) for (const which of ['heel', 'ball']) {
    let start = -1;
    const close = k => {
      if (start >= 0 && k - start >= minRun) {
        runs++;
        const p0 = solePoints(C, rows[start].J.leg[i])[which];
        for (let q = start; q < k; q++) {
          const p = solePoints(C, rows[q].J.leg[i])[which], d = Math.hypot(p.x - p0.x, p.y - p0.y) * U;
          if (d > skate) { skate = d; skateAt = { foot: `${i ? 'far' : 'near'} ${which}`, step: q }; }
        }
      }
      start = -1;
    };
    rows.forEach((r, k) => {
      const p = solePoints(C, r.J.leg[i])[which], h = (p.y - p.x * r.tan) * U;
      if (h <= planted) { if (start < 0) start = k; } else close(k);
    });
    close(rows.length);
  }
  for (const r of rows) for (const i of [0, 1]) for (const p of Object.values(solePoints(C, r.J.leg[i]))) deepest = Math.max(deepest, -(p.y - p.x * r.tan) * U);
  return { skatePx: r3(skate), skateAt, plantedRuns: runs, penetrationPx: r3(deepest) };
}

// The joints' largest velocity change in one step (px/s) over rows, every joint of the skeleton (figure space: about the hip's
// ground point, as the app draws the figure in place)
function velocityJumps(rows) {
  const pts = J => [J.hip, J.spineMid, J.neck, J.headBase, J.head, ...J.leg.flatMap(l => [l.knee, l.ankle]),
    ...J.arm.flatMap(a => [a.shoulder, a.elbow, a.wrist, a.hand]), J.tail[J.tail.length - 1]];
  const rel = r => pts(r.J).map(p => ({ x: (p.x - r.J.hip.x) * U, y: (p.y - r.J.hip.x * r.tan) * U }));
  let worst = 0, at = null;
  for (let k = 2; k < rows.length; k++) {
    const a = rel(rows[k - 2]), b = rel(rows[k - 1]), c = rel(rows[k]);
    for (let j = 0; j < a.length; j++) {
      const dv = Math.hypot(c[j].x - 2 * b[j].x + a[j].x, c[j].y - 2 * b[j].y + a[j].y) * HZ;
      if (dv > worst) { worst = dv; at = { step: k, joint: j }; }
    }
  }
  return { worst: r1(worst), at };
}

// The steady run: settled for 8 s, then two cycles at 240 Hz
function measure(rig, o) {
  const st = rig.state, C = rig.consts, H = C.FIG_H, sl = o.slope;
  Object.assign(st, { posture: 'running', body: o.body, spirit: o.spirit, secondary: true, loopT: null });
  if (o.run) st.run = o.run;
  rig.setSlope(sl); rig.reset();
  let J = rig.step(HZ * 8, dt);
  const T = J.T, per = Math.round(T * HZ), n = per * 2, tan = Math.tan(sl * D2R);
  const rows = [];
  for (let i = 0; i < n; i++) { J = rig.step(1, dt); rows.push({ J, tan, phase: J.phase, hipX: J.hip.x }); }
  const W = rig.RUN_SETS[st.run], cfg = rig.gaitCfg(), beta = W.beta;
  const phase = rows.map(r => r.phase);
  const hipH = rows.map(r => r.J.hip.y - r.J.hip.x * tan);
  const near = rows.map(r => ({ thigh: fromDown(r.J.hip, r.J.leg[0].knee), knee: kneeFlex(r.J, 0), pitch: r.J.leg[0].pitch - sl,
    ankle: r.J.leg[0].pitch - fromDown(r.J.leg[0].knee, r.J.leg[0].ankle) }));
  const at = (arr, p) => { let best = 0, bd = 9; phase.forEach((q, i) => { const d = Math.abs(((q - p + 1.5) % 1) - 0.5); if (d < bd) { bd = d; best = i; } }); return arr[best]; };
  const rng = a => [Math.min(...a), Math.max(...a)];
  // Duty factor and flight: the share of the cycle a foot has a sole point on the ground (within 0.1 px), and the share neither has
  const onGround = (r, i) => Object.values(solePoints(C, r.J.leg[i])).some(p => (p.y - p.x * tan) * U <= 0.1);
  const down = [0, 1].map(i => rows.filter(r => onGround(r, i)).length / n), flight = rows.filter(r => !onGround(r, 0) && !onGround(r, 1)).length / n;
  // Flight clearance: at the middle of each flight (both feet off the ground), the lowest sole point of either foot above the ground
  // (px; the least over the flights): both feet clearly in the air, not one skimming the ground
  let clearance = Infinity;
  // (a stretch under 6 steps, 0.025 s, is not a flight: a standing foot's sole lifting a fraction of a pixel as its leg straightens)
  // (and a stretch cut by the series' ends is not measured)
  { let s = -1; const close = k => { if (s > 0 && k < n && k - s >= 6) { const q = (s + k - 1) >> 1;
      for (const i of [0, 1]) for (const p of Object.values(solePoints(C, rows[q].J.leg[i]))) clearance = Math.min(clearance, (p.y - p.x * tan) * U); } s = -1; };
    rows.forEach((r, k) => { const air = !onGround(r, 0) && !onGround(r, 1); if (air) { if (s < 0) s = k; } else close(k); }); close(n); }
  // Joint limits: knee flexion (0 straight, the rig's shin range [-5, 155]) and elbow flexion (the forearm's [-50, 155]); a knee or an
  // elbow bent backwards reads negative
  const knees = rows.flatMap(r => [kneeFlex(r.J, 0), kneeFlex(r.J, 1)]), elbows = rows.flatMap(r => [elbowFlex(r.J, 0), elbowFlex(r.J, 1)]);
  // The seam: in the widget loop's mode (state.loopT, here the run's own cycle: no breathing, the scarf's flutter once a cycle), the
  // pose one cycle later, every joint and the scarf (px), after 8 s; and in the app's mode the legs alone (the breath and the scarf's
  // flutter run on their own clocks there, as in the walk)
  const seamOf = (A, B, all) => {
    const pts = J => all ? [J.hip, J.neck, J.head, ...J.leg.flatMap(l => [l.knee, l.ankle]), ...J.arm.flatMap(x => [x.elbow, x.wrist, x.hand]), ...J.tail]
      : [J.hip, ...J.leg.flatMap(l => [l.knee, l.ankle])];
    const dx = B.hip.x - A.hip.x, pa = pts(A), pb = pts(B);
    let w = 0; for (let j = 0; j < pa.length; j++) w = Math.max(w, Math.hypot(pb[j].x - pa[j].x - dx, pb[j].y - pa[j].y - dx * tan) * U); return w;
  };
  // (a cycle that is not a whole number of steps: the pose a cycle later read between the two steps around it)
  const fr = T * HZ - Math.floor(T * HZ), whole = Math.floor(T * HZ);
  const between = (A, B) => { const L = (p, q) => ({ x: p.x + (q.x - p.x) * fr, y: p.y + (q.y - p.y) * fr });
    return { hip: L(A.hip, B.hip), leg: A.leg.map((l, i) => ({ knee: L(l.knee, B.leg[i].knee), ankle: L(l.ankle, B.leg[i].ankle) })) }; };
  let gaitSeam = 0; for (let k = 0; k + whole + 1 < n; k++) gaitSeam = Math.max(gaitSeam, seamOf(rows[k].J, between(rows[k + whole].J, rows[k + whole + 1].J), false));
  let seam = 0;
  { st.loopT = per / HZ; rig.reset(); rig.step(HZ * 8, dt); const L = []; for (let k = 0; k < 2 * per; k++) L.push(rig.step(1, dt)); st.loopT = null;
    for (let k = 0; k < per; k++) seam = Math.max(seam, seamOf(L[k], L[k + per], true)); }
  const D = J.D, v = D / T;
  const hipMid = at(hipH, beta * 0.5) - (rows[0].J.hip.x * 0);   // the hip's height over the ground at mid-stance
  const vm = v / (C.LEG) * LEG_M, Fr = vm * vm / (G * LEG_M);
  const armN = rows.map(r => fromDown(r.J.arm[0].shoulder, r.J.arm[0].elbow));
  const trunk = rows.map(r => deg(Math.atan2(r.J.neck.x - r.J.hip.x, r.J.neck.y - r.J.hip.y)));
  const swing = near.filter((x, i) => phase[i] > beta);
  // the foot miss: a foot on the ground its leg does not reach (it would hover); one in the air the leg carries, short of its swing's
  // path (airReach lets the hip rise through the flight), is `carry`
  const miss = Math.max(...rows.flatMap(r => r.J.leg.map(l => (l.air === undefined ? l.miss || 0 : 0))));
  const carry = Math.max(...rows.flatMap(r => r.J.leg.map(l => (l.air !== undefined ? l.miss || 0 : 0))));
  const c = contacts(C, rows);
  let lows = []; for (let i = 1; i < hipH.length - 1; i++) if (hipH[i] < hipH[i - 1] && hipH[i] <= hipH[i + 1]) lows.push(r2(phase[i]));
  return {
    run: st.run, slope: sl, body: o.body, spirit: o.spirit,
    cycleSeconds: r3(T), cadenceStepsPerMin: Math.round(120 / T),
    dutyFactor: r3((down[0] + down[1]) / 2), flightShare: r3(flight), flightSecondsPerStep: r3(flight * T / 2),
    stride: { units: r3(D), overLeg: r2(D / C.LEG), overBodyHeight: r3(D / H), stepLandsAheadOfHip: r3(cfg.c0) },
    speed: { bodyHeightsPerSecond: r2(v / H), metresPerSecondAt085mLeg: r2(vm), froude: r2(Fr) },
    pelvisBob: { peakToPeakPctBodyHeight: r2((Math.max(...hipH) - Math.min(...hipH)) / H * 100), peakToPeakPctLeg: r2((Math.max(...hipH) - Math.min(...hipH)) / C.LEG * 100),
      lowsAtPhase: lows.slice(0, 4), hipOverLegAtMidStance: r3(hipMid / C.LEG) },
    hipThighDeg: { range: rng(near.map(x => x.thigh)).map(r1), atStrike: r1(at(near, 0).thigh), atToeOff: r1(at(near, beta).thigh) },
    kneeDeg: { range: rng(near.map(x => x.knee)).map(r1), atStrike: r1(at(near, 0).knee), stancePeak: r1(Math.max(...near.filter((x, i) => phase[i] < beta).map(x => x.knee))),
      atToeOff: r1(at(near, beta).knee), swingPeak: r1(Math.max(...swing.map(x => x.knee))) },
    footPitchDeg: { range: rng(near.map(x => x.pitch)).map(r1), atStrike: r1(at(near, 0).pitch) },
    trunkLeanDeg: { range: rng(trunk).map(r1) },
    armDeg: { upperArmRange: rng(armN).map(r1), swingTotal: r1(Math.max(...armN) - Math.min(...armN)), elbowRange: rng(elbows).map(r1) },
    checks: { ...c, flightClearancePx: r1(clearance === Infinity ? 0 : clearance), kneeFlexRange: rng(knees).map(r1), elbowFlexRange: rng(elbows).map(r1),
      seamPx: r3(seam), gaitSeamPx: r3(gaitSeam), footMissPx: r1(miss * U), airCarryPx: r1(carry * U), jump: velocityJumps(rows).worst },
  };
}

// The run's arms (9 November 2026, docs/research/2026-11-09-run-arms.md; Roger: "跑步姿势的手臂摆动很不自然"), over one settled cycle
// at 240 Hz (o.posture 'walking': the walk's, for comparison), per arm (0 near, 1 far; each arm's own foot lands at phase 0 near, 0.5 far):
// - opposition: the correlation of the upper arm's swing (its angle from straight down) with how far its own side's foot is ahead
//   of the hip and with how far the other side's is (a runner's arm swings against its own leg: near -1 and +1), and where in the
//   cycle the arm is furthest back and furthest forward, against its own foot's landing (cycles, in [-0.5, 0.5): 0 and 0.5 when
//   the swing turns as the feet land, the near arm back as the near foot lands);
// - the hand (the palm, `hand`) as a share of the height from the hip (0) to the shoulder (1), at the back and the front of the
//   swing and its highest; at the back its distance behind the shoulder (px, > 0 behind); the fingertips' (handTip) height under
//   the neck's base at their highest (px, > 0 below: never across the face);
// - the elbow's flexion range, and how much more it bends at the front of the swing than at the back; the forearm's angle above
//   horizontal at the front;
// - smoothness: the hand's path as a loop (the widest vertical gap, px, between its forward and its return pass at the same
//   distance ahead of the shoulder: a hand that rises at the front and comes back high paddles), its slowest speed against the
//   shoulder over its fastest (a pendulum turns nearly at rest at each end; a hand going round a loop never slows), and the
//   arm's points' (elbow, wrist, hand) largest velocity change in one 1/240 s step (px/s; tools/motion/smoothness.js reads
//   300 px/s and over as a pop).
function armSwing(rig, o) {
  const st = rig.state, C = rig.consts, sl = o.slope, K = rig.kin;
  Object.assign(st, { posture: o.posture || 'running', body: o.body, spirit: o.spirit, secondary: true, loopT: null });
  if (o.run) st.run = o.run;
  rig.setSlope(sl); rig.reset();
  let J = rig.step(HZ * 8, dt);
  const per = Math.round(J.T * HZ), rows = [];
  for (let k = 0; k < per + 2; k++) { J = rig.step(1, dt); rows.push(J); }
  const cyc = rows.slice(1, per + 1);   // one cycle, a step either side kept for the velocities
  const wrap = x => ((x % 1) + 1.5) % 1 - 0.5;
  const corr = (a, b) => { const ma = a.reduce((s, x) => s + x, 0) / a.length, mb = b.reduce((s, x) => s + x, 0) / b.length;
    let ab = 0, aa = 0, bb = 0; for (let i = 0; i < a.length; i++) { ab += (a[i] - ma) * (b[i] - mb); aa += (a[i] - ma) ** 2; bb += (b[i] - mb) ** 2; }
    return ab / Math.sqrt(aa * bb); };
  const reach = i => cyc.map(r => r.leg[i].ankle.x - r.hip.x);
  return [0, 1].map(i => {
    const ua = cyc.map(r => fromDown(r.arm[i].shoulder, r.arm[i].elbow));
    let kb = 0, kf = 0; ua.forEach((a, k) => { if (a < ua[kb]) kb = k; if (a > ua[kf]) kf = k; });
    const strike = i ? 0.5 : 0;
    const share = r => (r.arm[i].hand.y - r.hip.y) / (r.arm[i].shoulder.y - r.hip.y);
    const elbow = cyc.map(r => fromDown(r.arm[i].elbow, r.arm[i].wrist) - fromDown(r.arm[i].shoulder, r.arm[i].elbow));
    const forearm = r => fromDown(r.arm[i].elbow, r.arm[i].wrist) - 90;
    const tipBelowNeck = Math.min(...cyc.map(r => (r.neck.y - K.handTip(r, i).y) * U));
    // the loop: the hand against the shoulder, from its back-most to its front-most point and back
    const pts = cyc.map(r => ({ x: (r.arm[i].hand.x - r.arm[i].shoulder.x) * U, y: (r.arm[i].hand.y - r.arm[i].shoulder.y) * U }));
    let iMin = 0, iMax = 0; pts.forEach((q, k) => { if (q.x < pts[iMin].x) iMin = k; if (q.x > pts[iMax].x) iMax = k; });
    const pass = (a, b) => { const out = []; for (let k = a; k !== b; k = (k + 1) % pts.length) out.push(pts[k]); out.push(pts[b]); return out; };
    const yAt = (P, x) => { for (let k = 1; k < P.length; k++) { const a = P[k - 1], b = P[k]; if ((a.x - x) * (b.x - x) <= 0 && a.x !== b.x) return a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x); } return null; };
    const fwd = pass(iMin, iMax), ret = pass(iMax, iMin);
    let loop = 0; for (let x = pts[iMin].x + 1; x < pts[iMax].x - 1; x += 1) { const a = yAt(fwd, x), b = yAt(ret, x); if (a !== null && b !== null) loop = Math.max(loop, Math.abs(a - b)); }
    const rel = q => ({ x: rows[q].arm[i].hand.x - rows[q].arm[i].shoulder.x, y: rows[q].arm[i].hand.y - rows[q].arm[i].shoulder.y });
    const speed = cyc.map((r, k) => { const a = rel(k), b = rel(k + 2); return Math.hypot(b.x - a.x, b.y - a.y) * U * HZ / 2; });
    let jump = 0;
    for (let k = 1; k < rows.length - 1; k++) for (const pt of ['elbow', 'wrist', 'hand']) {
      const P = q => ({ x: (rows[q].arm[i][pt].x - rows[q].hip.x) * U, y: (rows[q].arm[i][pt].y - rows[q].hip.y) * U });
      const a = P(k - 1), b = P(k), c = P(k + 1);
      jump = Math.max(jump, Math.hypot(c.x - 2 * b.x + a.x, c.y - 2 * b.y + a.y) * HZ);
    }
    return {
      arm: i ? 'far' : 'near',
      opposition: { ownLeg: r3(corr(ua, reach(i))), otherLeg: r3(corr(ua, reach(1 - i))),
        backAt: r3(wrap(cyc[kb].phase - strike)), frontAt: r3(wrap(cyc[kf].phase - strike)) },
      upperArmDeg: [r1(ua[kb]), r1(ua[kf])],
      hand: { back: r2(share(cyc[kb])), front: r2(share(cyc[kf])), highest: r2(Math.max(...cyc.map(share))),
        backBehindShoulderPx: r1((cyc[kb].arm[i].shoulder.x - cyc[kb].arm[i].hand.x) * U), tipBelowNeckPx: r1(tipBelowNeck) },
      elbowDeg: { range: [r1(Math.min(...elbow)), r1(Math.max(...elbow))], frontMinusBack: r1(elbow[kf] - elbow[kb]) },
      forearmAtFrontDeg: r1(forearm(cyc[kf])),
      smooth: { loopPx: r1(loop), slowestShare: r3(Math.min(...speed) / Math.max(...speed)), jumpPxPerS: r1(jump) },
    };
  });
}

// The walk changing into the run and back, as a 30 fps screen shows it (the app probe's `checkRun` measures the same on Release's pose
// source): from a settled walk (or run) at ten moments of the cycle, the change a tenth of a second in, 1.5 s sampled every 1/30 s;
// the largest move of an arm's point (elbow, wrist, hand) and of a leg's (knee, ankle) from one frame to the next (px, about the
// hip's ground point), against the steady walk's and run's largest move of any of them. Before the arms read the change ahead
// (lab/rig.js `armGait`), a hand folding into the run's bend as the run's swing came in moved 86 px a frame on 5° (the run's own 66).
function frameSteps(rig, o) {
  const st = rig.state, sl = o.slope, tan = Math.tan(sl * D2R), every = HZ / 30;
  const pts = J => [...J.leg.flatMap(l => [l.knee, l.ankle]), ...J.arm.flatMap(a => [a.elbow, a.wrist, a.hand])]
    .map(p => ({ x: (p.x - J.hip.x) * U, y: (p.y - J.hip.x * tan) * U }));
  const run = (from, to, phase) => {
    Object.assign(st, { posture: from, body: o.body, spirit: o.spirit, secondary: true, loopT: null });
    rig.setSlope(sl); rig.reset(); rig.step(HZ * 4, dt);
    for (let guard = 0; guard < HZ * 2 && Math.abs(((rig.getGait().phase - phase) % 1 + 1.5) % 1 - 0.5) > 0.003; guard++) rig.step(1, dt);
    const frames = [];
    for (let f = 0; f < 45; f++) { if (f === 3) st.posture = to; frames.push(pts(rig.step(every, dt))); }
    let legs = 0, arms = 0;
    for (let f = 1; f < frames.length; f++) frames[f].forEach((p, i) => {
      const d = Math.hypot(p.x - frames[f - 1][i].x, p.y - frames[f - 1][i].y);
      if (i < 4) legs = Math.max(legs, d); else arms = Math.max(arms, d);
    });
    return { legs, arms };
  };
  const w = { armsThroughChange: 0, legsThroughChange: 0, steady: 0 };
  for (let m = 0; m < 10; m++) {
    for (const [a, b] of [['walking', 'running'], ['running', 'walking']]) {
      const c = run(a, b, m / 10); w.armsThroughChange = Math.max(w.armsThroughChange, c.arms); w.legsThroughChange = Math.max(w.legsThroughChange, c.legs);
    }
    for (const g of ['walking', 'running']) { const c = run(g, g, m / 10); w.steady = Math.max(w.steady, c.legs, c.arms); }
  }
  return { armsThroughChange: r1(w.armsThroughChange), legsThroughChange: r1(w.legsThroughChange), steady: r1(w.steady) };
}

// The walk changing into the run at `at` s and back at `back` s, from a settled walk (`seconds` in all); the contacts through it, the
// joints' largest velocity change against the steady gaits', and the hip's speed
function change(rig, o) {
  const st = rig.state, C = rig.consts, sl = o.slope, tan = Math.tan(sl * D2R);
  Object.assign(st, { posture: 'walking', body: o.body, spirit: o.spirit, secondary: true, loopT: null });
  rig.setSlope(sl); rig.reset();
  rig.step(HZ * 6, dt);
  const rows = [], marks = [];
  const total = Math.round((o.seconds || 4) * HZ), runAt = Math.round((o.at ?? 1) * HZ), walkAt = Math.round((o.back ?? 2.5) * HZ);
  for (let k = 0; k < total; k++) {
    if (k === runAt) { st.posture = 'running'; marks.push(['run', k]); }
    if (k === walkAt) { st.posture = 'walking'; marks.push(['walk', k]); }
    const J = rig.step(1, dt);
    rows.push({ J, tan, g: rig.getGait() });
  }
  const c = contacts(C, rows);
  const jumps = velocityJumps(rows);
  const steady = posture => { Object.assign(st, { posture }); rig.reset(); rig.step(HZ * 6, dt); const r = []; for (let k = 0; k < HZ * 2; k++) r.push({ J: rig.step(1, dt), tan });
    return { jump: velocityJumps(r).worst, penetration: contacts(C, r).penetrationPx }; };
  const sw = steady('walking'), sr = steady('running');
  const speeds = []; for (let k = 1; k < rows.length; k++) speeds.push((rows[k].J.hip.x - rows[k - 1].J.hip.x) * U * HZ);
  // The largest change of the hip's speed in one step (px/s per step): a speed jump at the change would show here
  let accel = 0; for (let k = 1; k < speeds.length; k++) accel = Math.max(accel, Math.abs(speeds[k] - speeds[k - 1]));
  const anchoredSteps = rows.filter(r => r.g.anchored).length;
  const miss = Math.max(...rows.flatMap(r => r.J.leg.map(l => (l.air === undefined ? l.miss || 0 : 0))));
  const knees = rows.flatMap(r => [kneeFlex(r.J, 0), kneeFlex(r.J, 1)]), elbows = rows.flatMap(r => [elbowFlex(r.J, 0), elbowFlex(r.J, 1)]);
  return { slope: sl, body: o.body, spirit: o.spirit, marks, ...c, jump: jumps.worst, jumpAt: jumps.at, steadyWalkJump: sw.jump, steadyRunJump: sr.jump,
    steadyPenetrationPx: Math.max(sw.penetration, sr.penetration),
    hipSpeedPxPerS: [r1(Math.min(...speeds)), r1(Math.max(...speeds))], hipSpeedStepPxPerS: r3(accel), anchoredSeconds: r2(anchoredSteps / HZ),
    footMissPx: r1(miss * U), kneeFlexRange: [r1(Math.min(...knees)), r1(Math.max(...knees))], elbowFlexRange: [r1(Math.min(...elbows)), r1(Math.max(...elbows))] };
}

if (require.main === module) {
  const args = process.argv.slice(2);
  const opt = (k, d) => { const i = args.indexOf(k); return i < 0 ? d : args[i + 1]; };
  const slope = +opt('--slope', 5), body = +opt('--body', 0), spirit = +opt('--spirit', 1);
  const rig = loadRig();
  if (args.includes('--matrix')) {
    const w = { skatePx: 0, penetrationPx: 0, flightClearancePx: Infinity, kneeFlex: [999, -999], elbowFlex: [999, -999], seamPx: 0, footMissPx: 0, duty: [1, 0], cadence: [999, 0] };
    for (let b = 0; b < 5; b++) for (let s = 0; s < 4; s++) for (const sl of [0, 5, 11, 18]) {
      const m = measure(rig, { body: b, spirit: s, slope: sl }), k = m.checks;
      w.skatePx = Math.max(w.skatePx, k.skatePx); w.penetrationPx = Math.max(w.penetrationPx, k.penetrationPx);
      if (k.flightClearancePx < w.flightClearancePx) w.lowestFlightAt = `body ${b} spirit ${s} ${sl}°`;
      if (k.skatePx > w.skatePx) w.skateAt = `body ${b} spirit ${s} ${sl}°`;
      w.flightClearancePx = Math.min(w.flightClearancePx, k.flightClearancePx); w.seamPx = Math.max(w.seamPx, k.seamPx); w.footMissPx = Math.max(w.footMissPx, k.footMissPx);
      w.kneeFlex = [Math.min(w.kneeFlex[0], k.kneeFlexRange[0]), Math.max(w.kneeFlex[1], k.kneeFlexRange[1])];
      w.elbowFlex = [Math.min(w.elbowFlex[0], k.elbowFlexRange[0]), Math.max(w.elbowFlex[1], k.elbowFlexRange[1])];
      w.duty = [Math.min(w.duty[0], m.dutyFactor), Math.max(w.duty[1], m.dutyFactor)]; w.cadence = [Math.min(w.cadence[0], m.cadenceStepsPerMin), Math.max(w.cadence[1], m.cadenceStepsPerMin)];
    }
    console.log(JSON.stringify(w, null, 1));
    return;
  }
  if (args.includes('--arms')) {
    for (const a of armSwing(rig, { slope, body, spirit, posture: opt('--posture', 'running') })) console.log(JSON.stringify(a));
    return;
  }
  if (args.includes('--frames')) {
    for (const sl of [0, 5, 11, 18]) for (const [b, s] of [[0, 1], [2, 2], [3, 3]]) console.log(JSON.stringify({ slope: sl, body: b, spirit: s, ...frameSteps(rig, { slope: sl, body: b, spirit: s }) }));
    return;
  }
  if (args.includes('--change')) {
    for (const sl of [0, 5, 11, 18]) for (const [b, s] of [[0, 1], [2, 2], [4, 3]]) console.log(JSON.stringify(change(rig, { slope: sl, body: b, spirit: s })));
    return;
  }
  const m = measure(rig, { slope, body, spirit });
  if (args.includes('--json')) { console.log(JSON.stringify(m, null, 1)); return; }
  for (const [k, v] of Object.entries(m)) console.log(k.padEnd(24), JSON.stringify(v));
}
module.exports = { measure, armSwing, frameSteps, change, contacts, velocityJumps, solePoints, kneeFlex, elbowFlex, loadRig };
