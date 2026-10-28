// Character parts lab: the rig. Skeleton measured from the art, gait, springs, bones and skinning, as pure JavaScript with no
// DOM, so that one copy serves the lab page and the walk review page (build.py inlines it) and the Node tools (require it).
//
//   const rig = createRig(ART, WALKS);   // ART: { parts: { name: { bbox } }, landmarks }; WALKS: walk-variants.json
//   rig.state.walk = 'B'; rig.setSlope(5); rig.reset();
//   const J = rig.update(1 / 30);         // advance and solve one frame: joints in art units (240 PSD px), y up
//   rig.pose(J);                          // skin every part: rig.meshes[i].pos holds its vertices in art units
//
// The walking pose reads one parameter set, WALKS.variants[state.walk] (README, "Walk variants"); running keeps its own values.
// Code comments name the lab version that introduced a change ("Round 2" = version 2; version 1 was the first build).
'use strict';
function createRig(ART, WALKS, init) {

// ---------- Spec values (10.2), same as the motion lab ----------
const BODY = [
  { name: '年轻二级', k: 0.00, s: 1.15, cane: false },
  { name: '年轻一级', k: 0.05, s: 1.05, cane: false },
  { name: '持平',     k: 0.15, s: 1.00, cane: false },
  { name: '偏老一级', k: 0.35, s: 0.85, cane: false },
  { name: '偏老二级', k: 0.50, s: 0.70, cane: true },
];
const SPIRIT = [
  { name: 'Go', pitch: 8, lift: 1.0, cad: 1.10 }, { name: 'Steady', pitch: 3, lift: 0.85, cad: 1.00 },
  { name: 'Care', pitch: -3, lift: 0.6, cad: 0.90 }, { name: 'Recover', pitch: -8, lift: 0.4, cad: 0.80 },
];
const SLOPE = [ { name: '平地 0°', deg: 0 }, { name: '缓坡 5°', deg: 5 }, { name: '上坡 11°', deg: 11 }, { name: '陡坡 18°', deg: 18 } ];
const POSTURE = [ { id: 'standing', name: '站着看路' }, { id: 'walking', name: '走路' }, { id: 'running', name: '跑' } ];
const SPINE_MAX = 40;
const ART_LEAN = 0;   // Round 2 (Roger: the hunched walk looked furtive): no extra lean on top of the spec's lean
// Round 2: put more of the lean in the hips (whole body tips forward) and less in the neck (no poking head); the head cancels most of it so the gaze stays level
const SPLIT = [0.35, 0.45, 0.20], HEAD_KEEP = 0.15;
const VARIANTS = WALKS.variants;

const state = Object.assign({ loopT: null, bake: false, flex: 0.8, arms: 'v2', walk: 'A', posture: 'walking', body: 2, spirit: 1, slope: 1, speed: 1, secondary: true, joints: false, skin: 'mesh', view: 'anim' }, init || {});

// ---------- Helpers ----------
const D2R = Math.PI / 180;
const lerp = (a, b, t) => a + (b - a) * t;
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const smooth = t => t * t * (3 - 2 * t);
const ramp = (x, a, b) => smooth(clamp((x - a) / (b - a), 0, 1));
const add = (p, q) => ({ x: p.x + q.x, y: p.y + q.y });
const sub = (p, q) => ({ x: p.x - q.x, y: p.y - q.y });
const mul = (p, k) => ({ x: p.x * k, y: p.y * k });
const dot2 = (p, q) => p.x * q.x + p.y * q.y;
const len = p => Math.hypot(p.x, p.y);
const norm = p => mul(p, 1 / (len(p) || 1e-9));
const up = (a, L) => ({ x: L * Math.sin(a * D2R), y: L * Math.cos(a * D2R) });
const down = (a, L) => ({ x: L * Math.sin(a * D2R), y: -L * Math.cos(a * D2R) });
const rot = (v, a) => { const c = Math.cos(a * D2R), s = Math.sin(a * D2R); return { x: v.x * c - v.y * s, y: v.x * s + v.y * c }; };
const hermite = (x0, x1, m0, m1, u) => { const u2 = u * u, u3 = u2 * u; return (2*u3 - 3*u2 + 1) * x0 + (u3 - 2*u2 + u) * m0 + (-2*u3 + 3*u2) * x1 + (u3 - u2) * m1; };
// Round 4: ease off softly near full extension so knees and elbows never snap straight; s = where the easing starts (share of a + b)
function ik2(root, target, a, b, bend, s = 0.965) {
  let d = sub(target, root); let dist = len(d);
  const Lr = a + b;
  if (dist > s * Lr) { const nd = Lr * (s + (1 - s) * (1 - Math.exp(-(dist / Lr - s) / (1 - s)))); d = mul(d, nd / dist); dist = nd; }
  if (dist < 1e-4) dist = 1e-4;
  const cosA = clamp((a*a + dist*dist - b*b) / (2*a*dist), -1, 1);
  const ang = Math.atan2(d.y, d.x) + bend * Math.acos(cosA);
  return { mid: { x: root.x + a * Math.cos(ang), y: root.y + a * Math.sin(ang) }, end: add(root, d) };
}
function spring(s, target, halfLife, dt) {
  const y = (4 * 0.69314718) / (halfLife + 1e-5) / 2;
  const j0 = s.x - target, j1 = s.v + j0 * y, e = Math.exp(-y * dt);
  s.x = e * (j0 + j1 * dt) + target; s.v = e * (s.v - j1 * y * dt);
  return s.x;
}
// The same spring following a moving target: the target's velocity is fed forward, so a steady motion is followed without lag and only
// changes of velocity are smoothed (the plain spring trails a falling hip by about 2v / y, which left the reaching foot short)
function springTrack(s, target, halfLife, dt) {
  const y = (4 * 0.69314718) / (halfLife + 1e-5) / 2;
  const gv = dt > 0 && s.g !== undefined ? (target - s.g) / dt : 0;
  const e0 = s.x - (s.g ?? target), j1 = (s.v - gv) + e0 * y, e = Math.exp(-y * dt);
  s.x = target + e * (e0 + j1 * dt); s.v = gv + e * ((s.v - gv) - j1 * y * dt); s.g = target;
  return s.x;
}

// ---------- Skeleton measured from the art (unit = thigh length U px; y up) ----------
const L = ART.landmarks;
const U = 240;
const R = k => ({ x: L[k][0] / U, y: -L[k][1] / U });
const dist = (a, b) => len(sub(R(a), R(b)));
const THIGH = 1.0;
const SHIN = (dist('kneeN', 'ankleN') + dist('kneeF', 'ankleF')) / 2;
const LEG = THIGH + SHIN;
// Foot: measured on the near shoe (the heel-strike one) in its own sole frame
const footDir = norm(sub(R('toeN'), R('heelN'))), footUp = { x: -footDir.y, y: footDir.x };
const footLen = len(sub(R('toeN'), R('heelN')));
const HEEL = dot2(sub(R('ankleN'), R('heelN')), footDir);
const ANK = dot2(sub(R('ankleN'), R('heelN')), footUp);
const BALL = 0.75 * footLen - HEEL, TOE = 0.25 * footLen;
const restHip = R('hip'), restNeck = R('neckBase'), restHeadBase = R('headBase');
const torsoLen = len(sub(restNeck, restHip));
const PELVIS = 0.47 * torsoLen, CHEST = 0.53 * torsoLen;
const restMid = add(restHip, mul(norm(sub(restNeck, restHip)), PELVIS));
const NECK = len(sub(restHeadBase, restNeck));
const HEADL = 0.25;
const ARM = [
  { s: R('shoulderN'), e: R('elbowN'), w: R('wristN') },
  { s: R('shoulderF'), e: R('elbowF'), w: R('wristF') },
].map(a => ({ ...a, UARM: len(sub(a.e, a.s)), FARM: len(sub(a.w, a.e)) }));
// Attachment points in the chest frame (shoulders, scarf knot)
const frame = (o, tip) => { const e1 = norm(sub(tip, o)); return { o, e1, e2: { x: -e1.y, y: e1.x } }; };
const restChestF = frame(restMid, restNeck);
const toLocal = (F, p) => { const d = sub(p, F.o); return { a: dot2(d, F.e1), b: dot2(d, F.e2) }; };
const fromLocal = (F, l) => add(F.o, add(mul(F.e1, l.a), mul(F.e2, l.b)));
// Round 3: the art draws the far shoulder forward and low (that pose's perspective); in side view both shoulders share one point, otherwise the far hand always seems to reach forward
const shoulderLocal = [toLocal(restChestF, ARM[0].s), (l => ({ a: l.a, b: l.b - 0.04 }))(toLocal(restChestF, ARM[0].s))];
const knotLocal = toLocal(restChestF, R('scarfKnot'));
const restTailDir = norm(sub(R('scarfTip'), R('scarfKnot')));
const tailLen = len(sub(R('scarfTip'), R('scarfKnot')));
// The art's head is the head at 'level body, Steady, walking'
const REST_HEAD = (0.15 * SPINE_MAX + 2 + 5 * 0.3 + ART_LEAN) * HEAD_KEEP - 3;
const FIG_H = (1456 - 288) / U;   // figure height in the art, sole to crown

// ---------- Ground ----------
let slopeDeg = SLOPE[state.slope].deg, slopeShown = slopeDeg;
const groundY = x => x * Math.tan(slopeShown * D2R);

// ---------- Gait (round 4: position, velocity and acceleration continuous at every transition, removing the once-per-step hitch) ----------
const smoother = x => { x = clamp(x, 0, 1); return x * x * x * (x * (6 * x - 15) + 10); };   // quintic ease: zero velocity and acceleration at both ends
const bump = u => 16 * u * u * (1 - u) * (1 - u);   // foot lift: zero height and velocity at both ends
// Running keeps the lab's version-5 values (not reviewed by Roger), in the walk parameter set's keys (README, "Walk variants")
const RUN = { cycle: 0.70, stepLen: 1.25, stride: 1.9, beta: 0.36, bias: 0.10, biasSlope: 0, lift: 0.42, liftBase: 0.03, rollIn: 0.14, heelRise: 0.6, strike: 14, push: -32,
  bobAmp: 0.07, bobPhase: 0.18, hipReach: 0.93, footReach: 0.955, hipSoft: 0.045, hipTrack: false, ikSoft: 0.965, lean: 9, leanSway: 1.5, armAmp: 38 };
// Stance: heel strike rolls onto the flat foot, then the heel rises and the foot pivots on the ball; returns ankle, foot pitch and toe bend
function stance(p, hipX, cfg) {
  const th = slopeShown, { D, beta } = cfg;
  const c0 = 0.5 * D * beta + cfg.bias, fl = HEEL + BALL;
  const along = { x: Math.cos(th * D2R), y: Math.sin(th * D2R) };
  const u = p / beta;
  const hx = hipX + c0 - D * beta * u;
  const heelG = { x: hx, y: groundY(hx) };
  if (u < cfg.heelRise) {
    const pitch = th + cfg.strike * (1 - smoother(u / cfg.rollIn));
    return { ankle: add(heelG, rot({ x: HEEL, y: ANK }, pitch)), pitch, toe: 0 };
  }
  // Heel rise: starts from rest (quadratic) and reaches its fastest turn at toe-off, where swing takes over
  const k = (u - cfg.heelRise) / (1 - cfg.heelRise);
  const lift = cfg.push * k * k;
  const ball = add(heelG, mul(along, fl));
  return { ankle: add(ball, rot({ x: -BALL, y: ANK }, th + lift)), pitch: th + lift, toe: -lift };   // toe stays on the ground
}
function legFoot(p, hipX, cfg) {
  const th = slopeShown, { D, beta, lift } = cfg, tn = Math.tan(th * D2R);
  if (p < beta) return stance(p, hipX, cfg);
  // Swing: ankle position relative to the hip (x) and to the ground (y), and foot pitch, are Hermite curves;
  // they start with the toe-off position and velocity and land with the ankle at rest in the world, so lift-off and landing have no kink
  const u = (p - beta) / (1 - beta), sw = 1 - beta, h = 1e-3;
  const hipAtOff = hipX - D * (p - beta);
  const s0 = stance(beta - 1e-6, hipAtOff, cfg), s1 = stance(beta - 1e-6 - h, hipAtOff, cfg);
  const dAx = (s0.ankle.x - s1.ankle.x) / h, dAy = (s0.ankle.y - s1.ankle.y) / h, dP = (s0.pitch - s1.pitch) / h;
  const start = { x: s0.ankle.x - hipAtOff, y: s0.ankle.y - groundY(s0.ankle.x) };
  const vStart = { x: dAx * sw, y: (dAy - tn * dAx) * sw };   // derivative with the hip fixed = velocity relative to the hip; then per unit u
  const c0 = 0.5 * D * beta + cfg.bias, pE = th + cfg.strike;
  const g = rot({ x: HEEL, y: ANK }, pE);
  const endP = { x: c0 + g.x, y: g.y - tn * g.x };
  const rx = hermite(start.x, endP.x, vStart.x, -D * sw, u);
  const ry = hermite(start.y, endP.y, vStart.y, 0, u) + lift * bump(u);
  const ax = hipX + rx;
  return { ankle: { x: ax, y: groundY(ax) + ry }, pitch: hermite(s0.pitch, pE, dP * sw, 0, u), toe: s0.toe * (1 - smoother(u / 0.35)) };
}

const S = { arm: [{ x: 0, v: 0 }, { x: 0, v: 0 }], elbow: [{ x: 0, v: 0 }, { x: 0, v: 0 }], head: { x: 0, v: 0 },
  wrist: [{ x: 0, v: 0 }, { x: 0, v: 0 }], bow: [{ x: 0, v: 0 }, { x: 0, v: 0 }], tail: { x: 0, v: 0 }, lastChest: null, chestVel: { x: 0, y: 0 }, chestAcc: { x: 0, y: 0 } };
let hipX = 0, phase = 0, simT = 0;

function solve(posture, dt, still) {
  const B = BODY[state.body], P = SPIRIT[state.spirit];
  const th = slopeShown;
  // Widget loop (loopT = 1 s): every period must divide the loop or the seam jumps; breathing is off while walking
  const breath = still || (state.loopT && posture !== 'standing') ? 0 : Math.sin(simT * 2 * Math.PI / 3.6);
  const J = {};
  const kLean = B.k * SPINE_MAX;
  let extraLean = 0, headDown = 0, legs, ikSoft = 0.965;
  if (posture === 'walking' || posture === 'running') {
    const run = posture === 'running';
    const W = run ? RUN : VARIANTS[state.walk];   // the walk parameter set (walk-variants.json)
    const T = state.loopT || W.cycle / P.cad;
    const stepLen = W.stepLen * W.stride * B.s;
    const cfg = { D: 2 * stepLen * Math.cos(th * D2R), beta: W.beta, lift: W.lift * P.lift + W.liftBase, bias: W.bias + W.biasSlope * Math.tan(th * D2R),
      rollIn: W.rollIn, heelRise: W.heelRise, strike: W.strike, push: W.push };
    if (still) phase = 0; else { hipX += cfg.D / T * dt; phase = (phase + dt / T) % 1; }
    const pA = phase, pB = (phase + 0.5) % 1;
    const fA = legFoot(pA, hipX, cfg), fB = legFoot(pB, hipX, cfg);
    const bob = -W.bobAmp * Math.cos(4 * Math.PI * (phase - W.bobPhase));
    // Hip height: the lowest of the wanted height and what both feet can reach, as a smooth minimum (no kink once per step)
    const cands = [groundY(hipX) + ANK + LEG * W.hipReach + bob];
    for (const f of [fA, fB]) { const r = LEG * W.footReach, dx = clamp(f.ankle.x - hipX, -0.97 * r, 0.97 * r); cands.push(f.ankle.y + Math.sqrt(r*r - dx*dx)); }
    const K = W.hipSoft, m = Math.min(...cands);
    let hy = m - K * Math.log(cands.reduce((s, c) => s + Math.exp(-(c - m) / K), 0));
    // A very fast spring removes the small remaining kinks (about 1/30 s); hipTrack: it follows the moving target without lag
    if (still || !S.hipY) S.hipY = { x: hy, v: 0, g: hy }; else hy = (W.hipTrack ? springTrack : spring)(S.hipY, hy, 0.035, dt);
    J.hip = { x: hipX, y: hy }; J.D = cfg.D; J.T = T;
    legs = [fA, fB];
    ikSoft = W.ikSoft;
    extraLean = W.lean + th * 0.3 + W.leanSway * Math.sin(4 * Math.PI * phase);
    const v3 = state.arms === 'v3';   // Round 4 (Roger): the round-3 arm change is withdrawn; the round-2 swing is the default
    const amp = (!run && v3 ? 24 : W.armAmp) * (0.75 + 0.25 * B.s) * (0.8 + 0.2 * P.lift);
    const back = run || !v3 ? 0 : -4;   // round-3 option: the arm swings further back than forward so the hand passes beside the hip
    J._armT = [back - amp * Math.cos(2 * Math.PI * pA), back - amp * Math.cos(2 * Math.PI * pB)];
    J._elbT = run ? [80 + 15 * Math.cos(2*Math.PI*pA), 80 + 15 * Math.cos(2*Math.PI*pB)]
                  : v3 ? [8 + 6 * (1 - Math.cos(2*Math.PI*pA)), 8 + 6 * (1 - Math.cos(2*Math.PI*pB))]
                  : [W.elbow + W.elbowSwing * (1 - Math.cos(2*Math.PI*pA)), W.elbow + W.elbowSwing * (1 - Math.cos(2*Math.PI*pB))];
  } else {
    phase = 0;
    const hx = hipX + (still ? 0 : 0.03 * Math.sin(simT * 2 * Math.PI / 7));
    const mk = x => { const h = { x, y: groundY(x) }; return { ankle: add(h, rot({ x: HEEL, y: ANK }, th)), pitch: th }; };
    const fA = mk(hipX + 0.08), fB = mk(hipX - 0.22);
    let hy = groundY(hx) + ANK + LEG * 0.975 + 0.008 * breath;
    for (const f of [fA, fB]) { const dx = f.ankle.x - hx, r = LEG * 0.995; hy = Math.min(hy, f.ankle.y + Math.sqrt(Math.max(0, r*r - dx*dx))); }
    J.hip = { x: hx, y: hy };
    legs = [fA, fB];
    extraLean = th * 0.3 + 1.5 * breath;
    headDown = still ? 0 : -2 * Math.sin(simT * 2 * Math.PI / 9);
    J._armT = [4 + 2 * breath, -3 + 2 * breath];
    J._elbT = [10, 8];
  }
  J.phase = phase;
  const total = kLean + extraLean + ART_LEAN;
  const lean1 = total * SPLIT[0], lean2 = lean1 + total * SPLIT[1], lean3 = lean2 + total * SPLIT[2];
  J.spineMid = add(J.hip, up(lean1, PELVIS));
  J.neck = add(J.spineMid, up(lean2 + 0.6 * breath, CHEST));
  let headA = lean3 * HEAD_KEEP - P.pitch + headDown;
  if (state.secondary && !still) {
    const hv = J.hip.y - (S._lastHipY ?? J.hip.y); S._lastHipY = J.hip.y;
    headA = spring(S.head, headA - clamp(hv / Math.max(dt, 1e-3), -2, 2) * 1.2, 0.09, dt);
  } else S.head.x = headA;
  J.headBase = add(J.neck, up(lean3, NECK));
  J.head = add(J.headBase, up(headA, HEADL));
  J.headAngle = headA;
  const chestF = frame(J.spineMid, J.neck);
  J.chestF = chestF;
  // Legs: two-bone IK, knee forward
  J.leg = legs.map(f => {
    const s = ik2(J.hip, f.ankle, THIGH, SHIN, 1, ikSoft);
    let knee = s.mid; const alt = ik2(J.hip, f.ankle, THIGH, SHIN, -1, ikSoft).mid; if (alt.x > knee.x) knee = alt;
    return { knee, ankle: s.end, pitch: f.pitch, toe: f.toe || 0, miss: len(sub(s.end, f.ankle)) };
  });
  // Arms: shoulders hang on the chest; 0 = near, 1 = far (opposite to the leg on the same side)
  J.arm = [0, 1].map(i => {
    const A = ARM[i];
    let shoulder = fromLocal(chestF, shoulderLocal[i]);
    if (B.cane && i === 1 && posture !== 'running') {
      const tipX = J.leg[0].ankle.x + 0.5, tip = { x: tipX, y: groundY(tipX) };
      const top = add(tip, up(6, 1.2));
      const s = ik2(shoulder, top, A.UARM, A.FARM, 1);
      let elb = s.mid; const alt = ik2(shoulder, top, A.UARM, A.FARM, -1).mid; if (alt.x < elb.x) elb = alt;
      J.cane = { tip, top: s.end };
      return { shoulder, elbow: elb, wrist: s.end, hand: add(s.end, mul(norm(sub(s.end, elb)), 0.2)) };
    }
    let ua, el;
    if (state.secondary && !still) { ua = spring(S.arm[i], J._armT[i], 0.07, dt); el = spring(S.elbow[i], J._elbT[i], 0.09, dt); }
    else { ua = S.arm[i].x = J._armT[i]; el = S.elbow[i].x = J._elbT[i]; }
    // Round 4: livelier joints: the shoulder follows the arm a little; forearm and wrist trail (follow-through) and flick at the end of the swing
    const av = state.secondary && !still ? S.arm[i].v : 0;
    if (posture !== 'running') shoulder = fromLocal(chestF, { a: shoulderLocal[i].a, b: shoulderLocal[i].b - 0.0012 * ua });
    el = Math.max(2, el - clamp(av * 0.06, -10, 10));
    const wl = state.secondary && !still ? spring(S.wrist[i], clamp(-av * 0.1, -18, 18), 0.05, dt) : 0;
    const a0 = ua + lean2 * 0.2;
    const elbow = add(shoulder, down(a0, A.UARM));
    const wrist = add(elbow, down(a0 + el, A.FARM));
    // Round 5: while swinging, the whole arm bows back into an arc (air drag) and springs back at the end of the swing
    const bow = state.secondary && !still ? spring(S.bow[i], clamp(-av * 0.0006, -0.065, 0.065), 0.06, dt) : 0;
    return { shoulder, elbow, wrist, hand: add(wrist, down(a0 + el + 6 + wl, 0.2)), bow };
  });
  if (!B.cane || posture === 'running') J.cane = null;
  // Scarf tail: knot hangs on the chest; it sways with chest acceleration and a little wind
  const chestMid = mul(add(J.spineMid, J.neck), 0.5);
  if (S.lastChest && dt > 0) { const v = mul(sub(chestMid, S.lastChest), 1 / dt); S.chestAcc = mul(sub(v, S.chestVel), 1 / dt); S.chestVel = v; }
  S.lastChest = chestMid;
  let sway = 0;
  if (state.secondary && !still) sway = spring(S.tail, clamp(S.chestAcc.y * 0.9 - S.chestAcc.x * 0.5, -10, 10), 0.18, dt);
  const chestTurn = Math.atan2(chestF.e1.y, chestF.e1.x) - Math.atan2(restChestF.e1.y, restChestF.e1.x);
  const base = Math.atan2(restTailDir.y, restTailDir.x) + chestTurn;
  const knot = fromLocal(chestF, knotLocal);
  const pts = [knot]; const angs = [];
  for (let i = 0; i < 3; i++) {
    const f = (state.secondary && !still) ? 4 * Math.sin(simT * 2 * Math.PI * (state.loopT ? 1 / state.loopT : 1.4) - i * 0.9) : 0;
    const a = base + ((sway + f) * (i + 1) / 3) * D2R;
    angs.push(a); pts.push(add(pts[i], { x: Math.cos(a) * tailLen / 3, y: Math.sin(a) * tailLen / 3 }));
  }
  J.tail = pts; J.tailAng = angs;
  return J;
}

// ---------- Bones: rest (art) and posed ----------
// Each bone = start, direction, length; art points move by 'art bone -> posed bone' (optionally stretching along the bone)
function boneT(r0s, r0e, p1s, p1e, stretch) {
  const d0 = sub(r0e, r0s), d1 = sub(p1e, p1s);
  const a0 = Math.atan2(d0.y, d0.x), a1 = Math.atan2(d1.y, d1.x);
  const k = stretch ? len(d1) / (len(d0) || 1e-9) : 1;
  const c0 = Math.cos(-a0), s0 = Math.sin(-a0), c1 = Math.cos(a1), s1 = Math.sin(a1);
  return (x, y) => { const vx = x - r0s.x, vy = y - r0s.y; const lx = (vx * c0 - vy * s0) * k, ly = vx * s0 + vy * c0; return [p1s.x + lx * c1 - ly * s1, p1s.y + lx * s1 + ly * c1]; };
}
const dirPt = (o, aDeg, l) => add(o, { x: Math.cos(aDeg * D2R) * l, y: Math.sin(aDeg * D2R) * l });
const upPt = (o, aDeg, l) => add(o, up(aDeg, l));
const restFootAng = side => { const d = sub(R(side ? 'toeF' : 'toeN'), R(side ? 'heelF' : 'heelN')); return Math.atan2(d.y, d.x) / D2R; };
const REST_FOOT = [restFootAng(0), restFootAng(1)];
const restBall = [0, 1].map(i => add(R(i ? 'ankleF' : 'ankleN'), rot({ x: BALL, y: -ANK }, REST_FOOT[i])));
// Shoe: the part beyond the ball bends with the toe (on push-off the toe stays on the ground and the shoe creases)
const shoeMesh = i => q => { const d = dot2(sub(q, restBall[i]), { x: Math.cos(REST_FOOT[i] * D2R), y: Math.sin(REST_FOOT[i] * D2R) }); const w = ramp(d, -0.04, 0.05); return [['foot' + i, 1 - w], ['toe' + i, w]]; };
const restLeg = [{ k: R('kneeN'), a: R('ankleN') }, { k: R('kneeF'), a: R('ankleF') }];
const restTailPts = [0, 1, 2, 3].map(i => add(R('scarfKnot'), mul(restTailDir, tailLen * i / 3)));

function bones(J) {
  const b = {};
  b.pelvis = boneT(restHip, restMid, J.hip, J.spineMid, true);
  b.chest = boneT(restMid, restNeck, J.spineMid, J.neck, true);
  b.torso = boneT(restHip, restNeck, J.hip, J.neck, true);
  b.neck = boneT(restNeck, restHeadBase, J.neck, J.headBase, false);
  b.head = boneT(restHeadBase, upPt(restHeadBase, REST_HEAD, HEADL), J.headBase, J.head, false);
  [0, 1].forEach(i => {
    const l = J.leg[i], r = restLeg[i];
    b['thigh' + i] = boneT(restHip, r.k, J.hip, l.knee, true);
    b['shin' + i] = boneT(r.k, r.a, l.knee, l.ankle, true);
    b['foot' + i] = boneT(r.a, dirPt(r.a, REST_FOOT[i], 0.3), l.ankle, dirPt(l.ankle, l.pitch, 0.3), false);
    const rb = restBall[i], pb = add(l.ankle, rot({ x: BALL, y: -ANK }, l.pitch));
    b['toe' + i] = boneT(rb, dirPt(rb, REST_FOOT[i], 0.2), pb, dirPt(pb, l.pitch + (l.toe || 0), 0.2), false);
    const A = ARM[i], a = J.arm[i];
    b['uarm' + i] = boneT(A.s, A.e, a.shoulder, a.elbow, false);
    b['farm' + i] = boneT(A.e, A.w, a.elbow, a.wrist, false);
    b['hand' + i] = boneT(A.w, add(A.w, sub(A.w, A.e)), a.wrist, add(a.wrist, mul(norm(sub(a.hand, a.wrist)), len(sub(A.w, A.e)))), false);
  });
  for (let i = 0; i < 3; i++) b['tail' + i] = boneT(restTailPts[i], restTailPts[i + 1], J.tail[i], J.tail[i + 1], false);
  b.tailRigid = boneT(restTailPts[0], restTailPts[3], J.tail[0], add(J.tail[0], { x: Math.cos(J.tailAng[1]) * tailLen, y: Math.sin(J.tailAng[1]) * tailLen }), false);
  return b;
}

// ---------- Round 5: whole limbs bend along one smooth curve (not two straight sticks hinged at one point) ----------
// The three joints (root, middle, end) define a smooth curve through them; every point of a part maps onto it by distance along the limb and offset from its centre line
const hermPt = (a, b, ma, mb, u) => ({ x: hermite(a.x, b.x, ma.x, mb.x, u), y: hermite(a.y, b.y, ma.y, mb.y, u) });
const NS = 20;
function makeChain(restPts, P, bow) {
  const mm = mul(sub(P[2], P[0]), 0.5);
  const segs = [[P[0], P[1], sub(P[1], P[0]), mm], [P[1], P[2], mm, sub(P[2], P[1])]];
  let pts = [];
  segs.forEach(([a, b, ma, mb], k) => { for (let i = 0; i <= NS; i++) { if (k === 1 && i === 0) continue; pts.push(hermPt(a, b, ma, mb, i / NS)); } });
  const last = pts.length - 1;
  const tang = ps => ps.map((q, i) => norm(sub(ps[Math.min(last, i + 1)], ps[Math.max(0, i - 1)])));
  if (bow) { const T = tang(pts); pts = pts.map((q, i) => add(q, mul({ x: -T[i].y, y: T[i].x }, bow * Math.sin(Math.PI * i / last)))); }
  const T = tang(pts);
  const cum = [0]; for (let i = 1; i <= last; i++) cum.push(cum[i - 1] + len(sub(pts[i], pts[i - 1])));
  const arc0 = cum[NS], total = cum[last];
  const restL = [len(sub(restPts[1], restPts[0])), len(sub(restPts[2], restPts[1]))];
  return (k, tt, n) => {
    const s = k === 0 ? tt / restL[0] * arc0 : arc0 + tt / restL[1] * (total - arc0);
    let base, tan;
    if (s <= 0) { tan = T[0]; base = add(pts[0], mul(tan, s)); }
    else if (s >= total) { tan = T[last]; base = add(pts[last], mul(tan, s - total)); }
    else {
      let i = Math.min(last - 1, Math.floor(s / total * last)); while (i > 0 && cum[i] > s) i--; while (i < last - 1 && cum[i + 1] < s) i++;
      const f = (s - cum[i]) / ((cum[i + 1] - cum[i]) || 1e-9);
      base = { x: lerp(pts[i].x, pts[i + 1].x, f), y: lerp(pts[i].y, pts[i + 1].y, f) };
      tan = norm({ x: lerp(T[i].x, T[i + 1].x, f), y: lerp(T[i].y, T[i + 1].y, f) });
    }
    return [base.x - tan.y * n, base.y + tan.x * n];
  };
}
const CHAIN_REST = {
  leg0: [restHip, restLeg[0].k, restLeg[0].a], leg1: [restHip, restLeg[1].k, restLeg[1].a],
  arm0: [ARM[0].s, ARM[0].e, ARM[0].w], arm1: [ARM[1].s, ARM[1].e, ARM[1].w],
  torso: [restHip, restMid, restNeck],
};
function chains(J) {
  return {
    leg0: makeChain(CHAIN_REST.leg0, [J.hip, J.leg[0].knee, J.leg[0].ankle], 0),
    leg1: makeChain(CHAIN_REST.leg1, [J.hip, J.leg[1].knee, J.leg[1].ankle], 0),
    arm0: makeChain(CHAIN_REST.arm0, [J.arm[0].shoulder, J.arm[0].elbow, J.arm[0].wrist], (J.arm[0].bow || 0) * state.flex),
    arm1: makeChain(CHAIN_REST.arm1, [J.arm[1].shoulder, J.arm[1].elbow, J.arm[1].wrist], (J.arm[1].bow || 0) * state.flex),
    torso: makeChain(CHAIN_REST.torso, [J.hip, J.spineMid, J.neck], 0),
  };
}
// A part point's rest coordinates: which segment, how far along it, how far from its centre line
function chainParam(chain, k, v) {
  const r = CHAIN_REST[chain], a = r[k], dir = norm(sub(r[k + 1], a)), d = sub(v, a);
  return [k, dot2(d, dir), dir.x * d.y - dir.y * d.x];
}

// ---------- Parts: which bone each part follows; with mesh bending, points near a joint blend two bones ----------
// Suffix 0 = near side, 1 = far side
const along = (p, s, e) => dot2(sub(p, s), norm(sub(e, s)));   // distance along the bone from its start
const Z_KNEE = 0.22, Z_ELB = 0.16, Z_SPINE = 0.45, Z_TAIL = 0.12;
const PARTS = [
  // Draw order: far side first
  ['hand_far', { rigid: 'hand1' }],
  ['farm_far', { curve: ['arm1', 1], rigid: 'farm1', mesh: p => { const d = along(p, ARM[1].e, ARM[1].w); const w = ramp(-d, -Z_ELB, Z_ELB); return [['farm1', 1 - w], ['uarm1', w]]; } }],
  ['uarm_far', { curve: ['arm1', 0], rigid: 'uarm1', mesh: p => { const d = along(p, ARM[1].s, ARM[1].e) - ARM[1].UARM; const w = ramp(d, -Z_ELB, Z_ELB); return [['uarm1', 1 - w], ['farm1', w]]; } }],
  ['shin_far', { curve: ['leg1', 1], rigid: 'shin1', mesh: p => { const d = along(p, restLeg[1].k, restLeg[1].a); const w = ramp(-d, -Z_KNEE, Z_KNEE); return [['shin1', 1 - w], ['thigh1', w]]; } }],
  ['thigh_far', { curve: ['leg1', 0], rigid: 'thigh1', mesh: p => { const d = along(p, restHip, restLeg[1].k) - len(sub(restLeg[1].k, restHip)); const w = ramp(d, -Z_KNEE, Z_KNEE); return [['thigh1', 1 - w], ['shin1', w]]; } }],
  ['shoe_far', { rigid: 'foot1', mesh: shoeMesh(1) }],
  ['shin_near', { curve: ['leg0', 1], rigid: 'shin0', mesh: p => { const d = along(p, restLeg[0].k, restLeg[0].a); const w = ramp(-d, -Z_KNEE, Z_KNEE); return [['shin0', 1 - w], ['thigh0', w]]; } }],
  ['thigh_near', { curve: ['leg0', 0], rigid: 'thigh0', mesh: p => { const d = along(p, restHip, restLeg[0].k) - len(sub(restLeg[0].k, restHip)); const w = ramp(d, -Z_KNEE, Z_KNEE); return [['thigh0', 1 - w], ['shin0', w]]; } }],
  ['shoe_near', { rigid: 'foot0', mesh: shoeMesh(0) }],
  ['neck', { rigid: 'neck' }],
  ['torso', { curve: ['torso', v => along(v, restHip, restNeck) < PELVIS ? 0 : 1], rigid: 'torso', mesh: p => { const d = along(p, restHip, restNeck) - PELVIS; const w = ramp(d, -Z_SPINE, Z_SPINE); return [['pelvis', 1 - w], ['chest', w]]; } }],
  ['hand_near', { rigid: 'hand0' }],
  ['uarm_near', { curve: ['arm0', 0], rigid: 'uarm0', mesh: p => { const d = along(p, ARM[0].s, ARM[0].e) - ARM[0].UARM; const w = ramp(d, -Z_ELB, Z_ELB); return [['uarm0', 1 - w], ['farm0', w]]; } }],
  ['farm_near', { curve: ['arm0', 1], rigid: 'farm0', mesh: p => { const d = along(p, ARM[0].e, ARM[0].w); const w = ramp(-d, -Z_ELB, Z_ELB); return [['farm0', 1 - w], ['uarm0', w]]; } }],
  ['face', { rigid: 'head' }], ['features', { rigid: 'head' }], ['eye_hi', { rigid: 'head' }], ['hair', { rigid: 'head' }],
  ['scarf_tail', { rigid: 'tailRigid', mesh: p => {
    const t = along(p, restTailPts[0], restTailPts[3]) / tailLen * 3;   // 0..3
    const out = [];
    for (let i = 0; i < 3; i++) {
      const lo = i === 0 ? -9 : i, hi = i === 2 ? 9 : i + 1;
      const w = (i === 0 ? 1 : ramp(t, lo - Z_TAIL * 3, lo + Z_TAIL * 3)) * (i === 2 ? 1 : 1 - ramp(t, hi - Z_TAIL * 3, hi + Z_TAIL * 3));
      if (w > 1e-4) out.push(['tail' + i, w]);
    }
    return out;
  } }],
  ['scarf_collar', { rigid: 'chest' }],
];

// ---------- Meshes: each part is a grid over its bounding box (one quad when rigid) ----------
const meshes = PARTS.map(([name, rig]) => {
  const [x0, y0, x1, y1] = ART.parts[name].bbox;
  const w = x1 - x0, h = y1 - y0;
  const nx = rig.mesh ? Math.max(2, Math.min(28, Math.ceil(w / 22))) : 1;
  const ny = rig.mesh ? Math.max(2, Math.min(28, Math.ceil(h / 22))) : 1;
  const rest = [], uvs = [], idx = [];
  for (let j = 0; j <= ny; j++) for (let i = 0; i <= nx; i++) {
    const ax = x0 + w * i / nx, ay = y0 + h * j / ny;
    rest.push({ x: ax / U, y: -ay / U }); uvs.push(i / nx, j / ny);
  }
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const a = j * (nx + 1) + i, b = a + 1, c = a + nx + 1, d = c + 1; idx.push(a, b, c, b, d, c); }
  const wMesh = rig.mesh ? rest.map(rig.mesh) : null;
  const cParam = rig.curve ? rest.map(v => chainParam(rig.curve[0], typeof rig.curve[1] === 'function' ? rig.curve[1](v) : rig.curve[1], v)) : null;
  return { name, rig, rest, uvs, idx, wMesh, cParam, n: rest.length, pos: new Float32Array(rest.length * 2) };
});

function skin(B, C) {
  for (const m of meshes) {
    const useMesh = state.skin === 'mesh' && m.wMesh;
    const cf = useMesh && m.cParam ? C[m.rig.curve[0]] : null, fl = state.flex;
    for (let k = 0; k < m.n; k++) {
      const v = m.rest[k];
      if (!useMesh) { const q = B[m.rig.rigid](v.x, v.y); m.pos[2*k] = q[0]; m.pos[2*k+1] = q[1]; continue; }
      let X = 0, Y = 0, W = 0;
      for (const [bn, w] of m.wMesh[k]) { if (w <= 0) continue; const q = B[bn](v.x, v.y); X += q[0] * w; Y += q[1] * w; W += w; }
      X /= W; Y /= W;
      if (cf && fl > 0) { const [kk, tt, nn] = m.cParam[k]; const q = cf(kk, tt, nn); X = lerp(X, q[0], fl); Y = lerp(Y, q[1], fl); }
      m.pos[2*k] = X; m.pos[2*k+1] = Y;
    }
  }
}

// ---------- Driving the rig ----------
function reset() {
  hipX = 0; phase = 0; simT = 0;
  for (const k of ['arm', 'elbow', 'wrist', 'bow']) S[k].forEach(s => { s.x = 0; s.v = 0; });
  S.head = { x: 0, v: 0 }; S.tail = { x: 0, v: 0 }; S.hipY = null; S.lastChest = null; S.chestVel = { x: 0, y: 0 }; S.chestAcc = { x: 0, y: 0 }; S._lastHipY = undefined;
}
// One frame: the slope eases to its new value (easeSlope), time advances unless still, and the pose is solved
function update(dt, opts) {
  const still = !!(opts && opts.still), ease = !!(opts && opts.easeSlope);
  if (ease) slopeShown = still ? slopeDeg : lerp(slopeShown, slopeDeg, 1 - Math.exp(-dt * 3));
  if (!still) simT += dt;
  return solve(state.posture, still ? 0 : dt, still);
}
// n steps of dt (the tools' fixed-step simulation); returns the last pose
function step(n, dt) { let J = null; for (let i = 0; i < n; i++) { simT += dt; J = solve(state.posture, dt, false); } return J; }

return {
  state, BODY, SPIRIT, SLOPE, POSTURE, VARIANTS, meshes,
  solve, bones, chains, update, step, reset,
  pose: J => skin(bones(J), chains(J)),
  setSlope: d => { slopeDeg = d; slopeShown = d; },
  setSlopeTarget: d => { slopeDeg = d; },
  groundY, slopeShown: () => slopeShown,
  consts: { U, THIGH, SHIN, LEG, HEEL, ANK, BALL, TOE, FIG_H, footLen, REST_FOOT, REST_HEAD },
};
}
if (typeof module !== 'undefined') module.exports = { createRig };
