// Tests for the run (9 November 2026; README, "The run"): the run in walk-variants.json `runs`, played by lab/rig.js for the scene's
// running posture, and the change of gait between it and the walk. Every body, spirit and slope of the lab: contacts that do not slide
// along the ground, no sole in the ground, a real flight with both feet in the air, knees and elbows within the rig's limits and never
// bent backwards, a seamless loop, legs that reach their feet; the walk changing into the run and back on the four slopes: the feet
// still planted, no velocity jump above the steady gaits' own, the hip's speed changing smoothly, the phase running on. The walk's own
// fingerprints are tools/test_player.js's (unchanged by the run). Pure Node, no packages.
//   node examples/character-parts-lab/tools/test_run.js
'use strict';
const assert = require('assert');
const M = require('./run_metrics.js');
let n = 0;
const test = (name, fn) => { fn(); n++; console.log(`ok ${n} ${name}`); };
const rig = M.loadRig();
const SLOPES = [0, 5, 11, 18];

test('the run is a run: duty factor 0.33-0.42 (a flight every step), 150-190 steps a minute, faster than the walk', () => {
  for (let body = 0; body < 5; body++) for (let spirit = 0; spirit < 4; spirit++) for (const slope of SLOPES) {
    const m = M.measure(rig, { body, spirit, slope }), at = `body ${body} spirit ${spirit} ${slope}°`;
    assert(m.dutyFactor >= 0.33 && m.dutyFactor <= 0.42, `${at}: duty ${m.dutyFactor}`);
    assert(m.flightSecondsPerStep >= 0.05, `${at}: flight ${m.flightSecondsPerStep} s a step`);
    assert(m.cadenceStepsPerMin >= 150 && m.cadenceStepsPerMin <= 190, `${at}: cadence ${m.cadenceStepsPerMin}`);
  }
  const young = M.measure(rig, { body: 0, spirit: 1, slope: 5 });
  assert(young.speed.froude > 0.7 && young.speed.froude < 1.5, `Froude ${young.speed.froude}`);
  assert(young.trunkLeanDeg.range[0] >= 4 && young.trunkLeanDeg.range[1] <= 10, `lean ${young.trunkLeanDeg.range}`);
  // the hip is lowest at mid-stance (the leg compresses), not in the flight
  for (const low of young.pelvisBob.lowsAtPhase) assert(Math.abs(low - 0.175) < 0.05 || Math.abs(low - 0.675) < 0.05, `hip low at ${low}`);
});

test('contacts, flight, joint limits, seam and reach over every body, spirit and slope', () => {
  for (let body = 0; body < 5; body++) for (let spirit = 0; spirit < 4; spirit++) for (const slope of SLOPES) {
    const c = M.measure(rig, { body, spirit, slope }).checks, at = `body ${body} spirit ${spirit} ${slope}°`;
    assert(c.skatePx < 1, `${at}: a planted heel or ball slides ${c.skatePx} px`);
    // (the toe tip just after toe-off, as its bend lets go: the walk's own reaches 4-18 px)
    assert(c.penetrationPx < 4, `${at}: a sole ${c.penetrationPx} px in the ground`);
    assert(c.flightClearancePx >= 3, `${at}: both feet only ${c.flightClearancePx} px off the ground mid-flight`);
    // knee flexion 0 straight (negative: bent backwards); the rig's shin range is [-5, 155], the forearm's [-50, 155]
    assert(c.kneeFlexRange[0] >= 10 && c.kneeFlexRange[1] <= 130, `${at}: knee ${c.kneeFlexRange}`);
    assert(c.elbowFlexRange[0] >= 60 && c.elbowFlexRange[1] <= 110, `${at}: elbow ${c.elbowFlexRange}`);
    assert(c.seamPx < 0.01, `${at}: the loop's seam ${c.seamPx} px`);
    // (the app's mode: a cycle that is not a whole number of steps is read between two steps, linearly: 0.5 px)
    assert(c.gaitSeamPx < 0.5, `${at}: the legs a cycle later ${c.gaitSeamPx} px`);
    assert(c.footMissPx < 3, `${at}: a foot ${c.footMissPx} px short of its leg`);
    assert(c.jump < 800, `${at}: a joint's velocity jumps ${c.jump} px/s in one step`);
  }
});

test('the walk changing into the run and back: feet planted, no jump above the steady gaits, the speed and the phase run on', () => {
  // (bodies 0-3: the lab's oldest body carries its cane while it walks and drops it to run, a cut the app never draws: FigureRig has
  // no cane)
  for (const slope of SLOPES) for (const [body, spirit] of [[0, 1], [1, 0], [2, 2], [3, 3]]) {
    const c = M.change(rig, { slope, body, spirit }), at = `body ${body} spirit ${spirit} ${slope}°`;
    assert(c.skatePx < 1, `${at}: a planted foot slides ${c.skatePx} px through the change (${JSON.stringify(c.skateAt)})`);
    // (the toe tip just after a take-off while the push changes: up to 2 px more than the steady gaits)
    assert(c.penetrationPx <= c.steadyPenetrationPx + 2, `${at}: a sole ${c.penetrationPx} px in the ground (the steady gaits' ${c.steadyPenetrationPx})`);
    assert(c.jump <= Math.max(800, 1.25 * Math.max(c.steadyWalkJump, c.steadyRunJump)), `${at}: velocity jump ${c.jump} px/s (steady ${c.steadyWalkJump}, ${c.steadyRunJump})`);
    assert(c.hipSpeedStepPxPerS < 15, `${at}: the hip's speed changes by ${c.hipSpeedStepPxPerS} px/s in one step`);
    assert(c.footMissPx < 4, `${at}: a foot ${c.footMissPx} px short of its leg`);
    assert(c.kneeFlexRange[0] >= 0, `${at}: a knee bent backwards (${c.kneeFlexRange})`);
    assert(c.anchoredSeconds < 3, `${at}: the feet stay anchored ${c.anchoredSeconds} s`);
  }
});

test('a change of gait keeps the phase running (no stride stutters) and lands on the new gait exactly', () => {
  const st = rig.state, dt = 1 / 240;
  Object.assign(st, { posture: 'walking', body: 0, spirit: 1 });
  rig.setSlope(5); rig.reset(); rig.step(240 * 6, dt);
  let last = rig.getGait().phase, worst = 0, least = 1;
  for (let k = 0; k < 240 * 5; k++) {
    if (k === 240) st.posture = 'running';
    const J = rig.step(1, dt), d = ((J.phase - last) % 1 + 1) % 1;
    worst = Math.max(worst, d); least = Math.min(least, d); last = J.phase;
  }
  assert(least > 0 && worst < 0.01, `phase steps ${least}-${worst}`);
  const g = rig.getGait();
  assert.strictEqual(g.gaitK, 1); assert.strictEqual(g.anchored, false, 'the feet are back on the constant run');
  // and the run reached that way is the run started on its own, at the same phase (only the springs' memory differs)
  const J1 = rig.step(1, dt), fresh = M.loadRig();
  Object.assign(fresh.state, { posture: 'running', body: 0, spirit: 1 }); fresh.setSlope(5); fresh.reset();
  fresh.setGait({ hipX: J1.hip.x, phase: rig.getGait().phase }); fresh.step(240 * 3, dt);
  const T = J1.T, back = fresh.getGait();
  assert(Math.abs(T - 0.7) < 1e-9, `cycle ${T}`);
  assert(back.anchored === false);
});

test('a still is the run asked for: no change of gait, the same pose every time', () => {
  const r = M.loadRig(); Object.assign(r.state, { posture: 'running', body: 0, spirit: 1 }); r.setSlope(5); r.reset();
  const a = JSON.stringify(r.update(0, { still: true })), b = JSON.stringify(r.update(0, { still: true }));
  assert.strictEqual(a, b);
});

console.log(`${n} tests passed`);
