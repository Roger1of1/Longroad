// Longroad widget-animation rig: walk and run loops on a signed slope with support-foot ground contact.
//
// Pure math, no DOM. source-renderer.html loads it as a classic script (window.LongroadSlopeRig);
// check_contact.mjs loads it through require() and measures the same poses the renderer draws.
//
// Frame of reference: x points forward (the figure faces +x), y points UP, and the origin is the point
// on the road directly below the hip. The camera follows the hip along the road, so the road is the
// fixed line y = x * tan(slope) and a world-fixed point on the road moves by -stride * (1, tan slope)
// per loop. One loop is exactly one gait cycle (the near foot strikes at phase 0), so frame N and
// frame 0 are the same pose and the timer-font loop wraps without a seam.
//
// Positive slope = uphill (the road rises to the right), negative = downhill. The renderer flips y.
(function (root) {
  'use strict';

  const D2R = Math.PI / 180;

  // Rig dimensions in the MVP's figure units (the eight-part atlas is drawn at about 2.27 px per unit
  // on the 420 px canvas). The shoe is a rigid crop: its sole runs from 5 units behind the ankle (heel)
  // to 12 units in front of it (toe tip), 3 units below the ankle.
  const DIM = Object.freeze({ thigh: 22, shin: 22, ankle: 3, heel: 5, toe: 12, hipSpread: 2 });
  const LEG = DIM.thigh + DIM.shin;
  const REACH = 0.985; // the hip is lowered so no ankle is further than 98.5 % of the leg length

  // Gait tables. duty = stance share of the cycle (walk > 0.5 gives double support, run < 0.5 gives a
  // flight phase); stride = distance the road scrolls per loop; bias shifts the heel strike forward;
  // strike / push are shoe pitch offsets (degrees, toe up positive) at heel strike and at toe-off.
  const GAITS = Object.freeze({
    walk: Object.freeze({
      duty: 0.60, stride: 46, bias: 2, lift: 4.2, hipFrac: 0.955, bob: 0.8, bobPhase: 0.10,
      lean: 2, strike: 12, push: -24, rollIn: 0.14, heelRise: 0.62, carry: 0.4,
      armSwing: 0.42, elbowBend: 0.25,
    }),
    run: Object.freeze({
      duty: 0.36, stride: 70, bias: 4, lift: 9.5, hipFrac: 0.925, bob: 1.8, bobPhase: 0.18,
      lean: 6, strike: 5, push: -30, rollIn: 0.08, heelRise: 0.42, carry: 0.4,
      armSwing: 0.62, elbowBend: 1.05,
    }),
  });

  // Supported signed slope range for the prototype. The renderer clamps; the adapter must not rely on
  // values outside the range that check_contact.mjs has verified.
  const SLOPE_RANGE = Object.freeze({ min: -8, max: 18 });

  const lerp = (a, b, t) => a + (b - a) * t;
  const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
  const smooth = t => t * t * (3 - 2 * t);
  const add = (p, q) => ({ x: p.x + q.x, y: p.y + q.y });
  const mul = (p, k) => ({ x: p.x * k, y: p.y * k });
  const rot = (v, deg) => {
    const c = Math.cos(deg * D2R), s = Math.sin(deg * D2R);
    return { x: v.x * c - v.y * s, y: v.x * s + v.y * c };
  };
  const hermite = (x0, x1, m0, m1, u) => {
    const u2 = u * u, u3 = u2 * u;
    return (2 * u3 - 3 * u2 + 1) * x0 + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * x1 + (u3 - u2) * m1;
  };
  const wrap = p => ((p % 1) + 1) % 1;

  // Slope-dependent gait adjustments: shorter strides on both inclines (braking downhill), forward lean
  // uphill and a slight backward correction downhill, a little more swing lift uphill.
  function gaitFor(gaitId, slopeDegrees) {
    const g = GAITS[gaitId];
    if (!g) throw new Error(`unknown gait ${gaitId}`);
    const th = clamp(slopeDegrees, SLOPE_RANGE.min, SLOPE_RANGE.max);
    const strideScale = th >= 0 ? 1 - 0.012 * th : 1 - 0.008 * -th;
    const lean = g.lean + (th >= 0 ? 0.45 * th : 0.30 * th);
    const lift = g.lift * (1 + 0.02 * Math.max(0, th));
    return { ...g, id: gaitId, slope: th, strideEff: g.stride * strideScale, leanEff: lean, liftEff: lift };
  }

  // Road height at x for slope th (degrees).
  const groundAt = (x, th) => x * Math.tan(th * D2R);

  // Signed distance of point q above the road, measured along the road normal.
  const aboveRoad = (q, th) => (q.y - groundAt(q.x, th)) * Math.cos(th * D2R);

  const soleFromAnkle = (ankle, pitch) => ({
    heel: add(ankle, rot({ x: -DIM.heel, y: -DIM.ankle }, pitch)),
    toe: add(ankle, rot({ x: DIM.toe, y: -DIM.ankle }, pitch)),
  });

  // One foot at gait phase p in [0, 1). Stance: heel strike (pivot on the heel), flat foot, then heel
  // rise (pivot on the toe tip, because the shoe crop is rigid). Swing: Hermite path relative to the
  // hip that leaves and lands at road speed, with lift added along the road's height.
  function footAt(p, g) {
    const th = g.slope;
    const D = g.strideEff, beta = g.duty;
    const c0 = 0.5 * D * beta + g.bias; // heel x relative to the hip at heel strike
    const along = { x: Math.cos(th * D2R), y: Math.sin(th * D2R) };
    const soleLength = DIM.heel + DIM.toe;
    const ankFromHeel = { x: DIM.heel, y: DIM.ankle };
    const ankFromToe = { x: -DIM.toe, y: DIM.ankle };
    let ankle, pitch, contact, pivot = null;
    if (p < beta) {
      const u = p / beta;
      const hx = c0 - D * beta * u; // world-fixed heel point, scrolling with the road
      const heelG = { x: hx, y: groundAt(hx, th) };
      if (u < g.rollIn) {
        const k = 1 - smooth(u / g.rollIn);
        pitch = th + g.strike * k;
        ankle = add(heelG, rot(ankFromHeel, pitch));
        contact = 'heel'; pivot = heelG;
      } else if (u < g.heelRise) {
        pitch = th;
        ankle = add(heelG, rot(ankFromHeel, pitch));
        contact = 'flat'; pivot = heelG;
      } else {
        const k = Math.pow((u - g.heelRise) / (1 - g.heelRise), 1.5);
        pitch = th + g.push * k;
        const toeG = add(heelG, mul(along, soleLength));
        ankle = add(toeG, rot(ankFromToe, pitch));
        contact = 'toe'; pivot = toeG;
      }
    } else {
      const u = (p - beta) / (1 - beta);
      // Toe-off state, expressed in the frame at toe-off (it depends only on the gait, not on p).
      const heelEndX = c0 - D * beta;
      const toeEnd = add({ x: heelEndX, y: groundAt(heelEndX, th) }, mul(along, soleLength));
      const pitchEnd = th + g.push;
      const ankEnd = add(toeEnd, rot(ankFromToe, pitchEnd));
      const heelStart = add(ankEnd, rot({ x: -DIM.heel, y: -DIM.ankle }, pitchEnd));
      const offStart = heelStart.y - groundAt(heelStart.x, th);
      const m = -D * (1 - beta); // road speed per unit of swing progress
      const rx = hermite(heelStart.x, c0, m, m, u);
      const liftY = g.liftEff * Math.pow(Math.sin(Math.PI * Math.pow(u, 0.8)), 1.1);
      const pushRate = g.push * 1.5 / ((1 - g.heelRise) * beta) * (1 - beta);
      pitch = hermite(pitchEnd, th + g.strike, pushRate * g.carry, 0, u);
      const heel = { x: rx, y: groundAt(rx, th) + lerp(offStart, 0, smooth(u)) + liftY };
      ankle = add(heel, rot(ankFromHeel, pitch));
      contact = null;
    }
    const sole = soleFromAnkle(ankle, pitch);
    return { ankle, pitch, contact, pivot, heel: sole.heel, toe: sole.toe };
  }

  // Analytic two-bone IK; the knee bends forward (+x).
  function knee(rootP, target) {
    let dx = target.x - rootP.x, dy = target.y - rootP.y;
    let dist = Math.hypot(dx, dy);
    const maxd = LEG * 0.999;
    if (dist > maxd) { dx *= maxd / dist; dy *= maxd / dist; dist = maxd; }
    const a = DIM.thigh, b = DIM.shin;
    const cosA = clamp((a * a + dist * dist - b * b) / (2 * a * dist), -1, 1);
    const ang = Math.atan2(dy, dx) + Math.acos(cosA);
    return { x: rootP.x + a * Math.cos(ang), y: rootP.y + a * Math.sin(ang) };
  }

  // Full pose at phase p. near = the leg drawn in front (strikes at p = 0); far = the other (p + 0.5).
  function pose(gaitId, slopeDegrees, phase) {
    const g = gaitFor(gaitId, slopeDegrees);
    const p = wrap(phase);
    const near = footAt(p, g), far = footAt(wrap(p + 0.5), g);
    const bob = -g.bob * Math.cos(4 * Math.PI * (p - g.bobPhase));
    let hy = DIM.ankle + LEG * g.hipFrac + bob;
    const r = LEG * REACH;
    for (const [f, rootX] of [[near, DIM.hipSpread], [far, -DIM.hipSpread]]) {
      const dx = f.ankle.x - rootX;
      if (Math.abs(dx) < r) hy = Math.min(hy, f.ankle.y + Math.sqrt(r * r - dx * dx));
    }
    const hip = { x: 0, y: hy };
    const nearRoot = { x: DIM.hipSpread, y: hy }, farRoot = { x: -DIM.hipSpread, y: hy };
    const legs = {
      near: { root: nearRoot, knee: knee(nearRoot, near.ankle), ...near },
      far: { root: farRoot, knee: knee(farRoot, far.ankle), ...far },
    };
    const lean = g.leanEff + (gaitId === 'run' ? 1.5 : 1.0) * Math.sin(4 * Math.PI * p);
    // Arms swing against the same-side leg: the near arm is furthest back when the near foot strikes.
    const arm = { near: -g.armSwing * Math.cos(2 * Math.PI * p), far: g.armSwing * Math.cos(2 * Math.PI * p) };
    return { gait: gaitId, slope: g.slope, phase: p, stride: g.strideEff, hip, legs, lean, arm, elbowBend: g.elbowBend };
  }

  const api = { DIM, LEG, REACH, GAITS, SLOPE_RANGE, gaitFor, pose, groundAt, aboveRoad };
  root.LongroadSlopeRig = api;
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
})(typeof globalThis !== 'undefined' ? globalThis : this);
