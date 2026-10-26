// Numeric foot-contact check for the sloped walk and run loops (same idea as tools/motion-lab/check.mjs).
//
// It measures the geometry the renderer draws: the rigid shoe's sole corners (heel and toe tip) computed
// from the ankle and the shoe pitch, the knees from the IK, and the hip. No browser is needed because
// source-renderer.html and this script share slope-rig.js.
//
// Usage:
//   node Tools/check_contact.mjs                 # default slope grid, prints a summary, exit 1 on failure
//   node Tools/check_contact.mjs --json out.json # also write the full report
//   node Tools/check_contact.mjs --slopes -8,0,12 --samples 1200
//
// Checks per gait x slope (units are rig units; 1 unit is about 2.27 px on the 420 px frame):
//   slip         a sole point in contact must stay fixed in the world (heel from strike to heel rise,
//                toe tip from flat foot to toe-off) while the road scrolls by stride * (1, tan slope)
//   contactGap   that sole point must lie on the road
//   penetration  no sole corner of either foot may go below the road at any time
//   clearance    the swing foot must stay above the road between lift-off and touchdown
//   reach        no ankle further from its hip than 99 % of the leg (no straight-leg pop)
//   kneeForward  every knee bends forward of the hip-ankle line
//   jump         no joint may move more than `jumpLimit` between neighbouring fine samples (seam, pops)
//   support      walking has a double-support phase, running has a flight phase
import { createRequire } from 'node:module';
import fs from 'node:fs';

const require = createRequire(import.meta.url);
const rig = require('./slope-rig.js');

const args = process.argv.slice(2);
const opt = (name, fallback) => {
  const i = args.indexOf(name);
  return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
};
const slopes = opt('--slopes', '-8,-5,-2,0,2,5,8,11,12,15,18').split(',').map(Number);
const samples = Number(opt('--samples', '1200'));
const jsonPath = opt('--json', null);
const negativeControl = args.includes('--negative-control');

const LIMITS = Object.freeze({
  slip: 0.05, contactGap: 0.05, penetration: -0.05, clearance: 0.3, reach: 0.99, jump: 1.0,
  swingMargin: 0.04, // ignore the first and last 4 % of swing for clearance (lift-off and touchdown)
});

const D2R = Math.PI / 180;
const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);

// poseFn defaults to the real rig. The negative control swaps in deliberately wrong rigs to prove the
// checks can fail: a level gait drawn on a sloped road, and a road that scrolls 5 % too slowly.
function checkOne(gait, slope, poseFn = rig.pose, scrollScale = 1) {
  const g0 = rig.gaitFor(gait, slope);
  const g = { ...g0, strideEff: g0.strideEff * scrollScale };
  const th = g.slope;
  const t = Math.tan(th * D2R);
  // Camera point -> world point at unwrapped phase s (the hip has advanced stride * s along the road).
  const toWorld = (q, s) => ({ x: q.x + g.strideEff * s, y: q.y + g.strideEff * s * t });
  const r = {
    gait, slope: th, stride: +g.strideEff.toFixed(2), lean: +g.leanEff.toFixed(2),
    slip: 0, contactGap: 0, penetration: Infinity, clearance: Infinity, reach: 0,
    kneeForward: true, jump: 0, doubleSupport: false, flight: false,
  };
  const anchors = { near: null, far: null };
  let prev = null;
  // Two loops so contact segments that straddle the wrap are measured, plus one sample past the end.
  for (let i = 0; i <= 2 * samples; i++) {
    const s = i / samples;
    const P = poseFn(gait, slope, s);
    let inContact = 0;
    for (const side of ['near', 'far']) {
      const L = P.legs[side];
      const legPhase = side === 'near' ? P.phase : (P.phase + 0.5) % 1;
      for (const q of [L.heel, L.toe]) r.penetration = Math.min(r.penetration, rig.aboveRoad(q, th));
      r.reach = Math.max(r.reach, dist(L.ankle, L.root) / rig.LEG);
      const v1 = { x: L.ankle.x - L.root.x, y: L.ankle.y - L.root.y };
      const v2 = { x: L.knee.x - L.root.x, y: L.knee.y - L.root.y };
      if (v1.x * v2.y - v1.y * v2.x <= 0) r.kneeForward = false;
      if (L.contact) {
        inContact++;
        // Which sole corners are planted: heel during strike and flat foot, toe tip during flat foot and push.
        const planted = [];
        if (L.contact === 'heel' || L.contact === 'flat') planted.push(['heel', L.heel]);
        if (L.contact === 'flat' || L.contact === 'toe') planted.push(['toe', L.toe]);
        const a = anchors[side] ?? (anchors[side] = {});
        for (const [name, q] of planted) {
          r.contactGap = Math.max(r.contactGap, Math.abs(rig.aboveRoad(q, th)));
          const w = toWorld(q, s);
          if (!a[name]) a[name] = w;
          else r.slip = Math.max(r.slip, dist(a[name], w));
        }
        // A corner that is no longer planted releases its anchor (the next stance re-anchors it).
        if (L.contact === 'toe') a.heel = null;
      } else {
        anchors[side] = null;
        const u = (legPhase - g.duty) / (1 - g.duty);
        if (u > LIMITS.swingMargin && u < 1 - LIMITS.swingMargin) {
          for (const q of [L.heel, L.toe]) r.clearance = Math.min(r.clearance, rig.aboveRoad(q, th));
        }
      }
    }
    if (inContact === 2) r.doubleSupport = true;
    if (inContact === 0) r.flight = true;
    const joints = [P.hip, P.legs.near.knee, P.legs.near.ankle, P.legs.near.toe, P.legs.far.knee, P.legs.far.ankle, P.legs.far.toe];
    if (prev) for (let k = 0; k < joints.length; k++) r.jump = Math.max(r.jump, dist(joints[k], prev[k]));
    prev = joints;
  }
  const fails = [];
  if (r.slip > LIMITS.slip) fails.push('slip');
  if (r.contactGap > LIMITS.contactGap) fails.push('contactGap');
  if (r.penetration < LIMITS.penetration) fails.push('penetration');
  if (r.clearance < LIMITS.clearance) fails.push('clearance');
  if (r.reach > LIMITS.reach) fails.push('reach');
  if (!r.kneeForward) fails.push('kneeForward');
  if (r.jump > LIMITS.jump * (1200 / samples)) fails.push('jump');
  if (gait === 'walk' && !r.doubleSupport) fails.push('support');
  if (gait === 'run' && !r.flight) fails.push('support');
  for (const k of ['slip', 'contactGap', 'penetration', 'clearance', 'reach', 'jump']) r[k] = +r[k].toFixed(4);
  return { ...r, pass: fails.length === 0, fails };
}

// The 30 rendered frames sample the same pose function at phase i / 30; report the per-frame step of
// the fastest joint so a reviewer can see how much motion each timer-font frame carries.
function frameStep(gait, slope, frames = 30) {
  let maxStep = 0;
  let prev = null;
  for (let i = 0; i <= frames; i++) {
    const P = rig.pose(gait, slope, i / frames);
    const joints = [P.legs.near.ankle, P.legs.far.ankle, P.legs.near.knee, P.legs.far.knee];
    if (prev) for (let k = 0; k < joints.length; k++) maxStep = Math.max(maxStep, dist(joints[k], prev[k]));
    prev = joints;
  }
  return +maxStep.toFixed(2);
}

if (negativeControl) {
  const level = (gait, _slope, s) => rig.pose(gait, 0, s);
  const cases = [];
  for (const gait of Object.keys(rig.GAITS)) {
    cases.push({ name: `${gait}: level gait on a +8° road`, r: checkOne(gait, 8, level) });
    cases.push({ name: `${gait}: level gait on a -8° road`, r: checkOne(gait, -8, level) });
    cases.push({ name: `${gait}: road scrolls 5 % slow at 0°`, r: checkOne(gait, 0, rig.pose, 0.95) });
  }
  let caught = 0;
  for (const c of cases) {
    if (!c.r.pass) caught++;
    console.log(`${c.r.pass ? 'MISSED' : 'caught'}  ${c.name}: ${c.r.fails.join(', ') || 'no failure'}`);
  }
  console.log(`${caught}/${cases.length} injected faults caught`);
  process.exit(caught === cases.length ? 0 : 1);
}

const results = [];
for (const gait of Object.keys(rig.GAITS)) for (const slope of slopes) {
  results.push({ ...checkOne(gait, slope), maxFrameStep: frameStep(gait, slope) });
}
const failed = results.filter(x => !x.pass);
const worst = (k, dir = 1) => results.slice().sort((a, b) => dir * (b[k] - a[k]))[0];
const summary = {
  samplesPerLoop: samples, limits: LIMITS, slopeRange: rig.SLOPE_RANGE, cases: results.length, failed: failed.length,
  worst: {
    slip: worst('slip'), contactGap: worst('contactGap'), penetration: worst('penetration', -1),
    clearance: worst('clearance', -1), reach: worst('reach'), jump: worst('jump'),
  },
};
const line = x => `${x.gait.padEnd(4)} ${String(x.slope).padStart(4)}°  slip ${x.slip.toFixed(4)}  gap ${x.contactGap.toFixed(4)}  pen ${x.penetration.toFixed(3)}  clear ${x.clearance.toFixed(2)}  reach ${x.reach.toFixed(3)}  jump ${x.jump.toFixed(3)}  step/frame ${x.maxFrameStep}  ${x.pass ? 'ok' : 'FAIL ' + x.fails.join(',')}`;
for (const x of results) console.log(line(x));
console.log(`${results.length - failed.length}/${results.length} cases pass`);
if (jsonPath) fs.writeFileSync(jsonPath, JSON.stringify({ summary, results }, null, 2) + '\n');
process.exit(failed.length ? 1 : 0);
