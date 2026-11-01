// Tests for the smoothness measure (tools/motion/smoothness.js, tools/motion.js smooth) on synthetic signals: a smooth path has no
// pops, an injected step, kink or acceleration step is found at its time and told apart, the finite differences give a sine's
// speed, acceleration and jerk, jitter reads white noise, a planted foot's skate is measured, and --compare flags a worse score.
// Then the measure on the player itself: the stand alone has no pops and no skate. Pure Node, no packages.
//   node examples/character-parts-lab/tools/test_smoothness.js
'use strict';
const assert = require('assert');
const S = require('./motion/smoothness.js');
const RATE = 240, T = S.THRESHOLDS;
let n = 0;
const test = (name, fn) => { fn(); n++; console.log(`ok ${n} ${name}`); };
const near = (a, b, tol, what) => assert(Math.abs(a - b) <= tol, `${what}: ${a} vs ${b} (tolerance ${tol})`);
// A path of N substeps (px) from f(t) -> { x, y }
const path = (N, f) => { const X = new Float64Array(N), Y = new Float64Array(N); for (let k = 0; k < N; k++) { const p = f(k / RATE, k); X[k] = p.x; Y[k] = p.y; } return { X, Y }; };
const popsOf = p => S.pointPops(S.velocityChanges(p.X, p.Y));
// A hand waving: 100 px at 1.5 Hz across, 40 px at 0.7 Hz up and down (peak speed about 960 px/s, a brisk gesture)
const wave = t => ({ x: 100 * Math.sin(2 * Math.PI * 1.5 * t), y: 40 * Math.sin(2 * Math.PI * 0.7 * t + 0.3) });

test('a smooth sine has no pops, at any phase and speed', () => {
  assert.strictEqual(popsOf(path(960, wave)).length, 0);
  assert.strictEqual(popsOf(path(960, t => ({ x: 300 * Math.sin(2 * Math.PI * 2 * t + 1), y: 0 }))).length, 0, 'a fast swing (3800 px/s)');
  assert.strictEqual(popsOf(path(960, () => ({ x: 5, y: 7 }))).length, 0, 'a still point');
});

test('an injected step (a 4 px jump at 1.25 s) is one pop at its substep, a jump', () => {
  const k0 = 300, p = path(960, (t, k) => { const q = wave(t); return { x: q.x + (k >= k0 ? 4 : 0), y: q.y }; });
  const pops = popsOf(p);
  assert.strictEqual(pops.length, 1, JSON.stringify(pops));
  assert(Math.abs(pops[0].k - k0) <= 1, `at substep ${pops[0].k}, not ${k0}`);
  near(pops[0].k / RATE, k0 / RATE, 1 / RATE, 'time');
  near(pops[0].dv, 4 * RATE, 0.1 * 4 * RATE, 'size: 4 px in one substep');
  assert.strictEqual(S.classify(p.X, p.Y, S.velocityChanges(p.X, p.Y), pops[0].k), 'jump');
});

test('an injected kink (the velocity steps by 500 px/s at 2 s) is one pop at its substep, a kink', () => {
  const k1 = 480, p = path(960, (t, k) => { const q = wave(t); return { x: q.x + (k > k1 ? 500 * (k - k1) / RATE : 0), y: q.y }; });
  const pops = popsOf(p);
  assert.strictEqual(pops.length, 1, JSON.stringify(pops));
  assert(Math.abs(pops[0].k - k1) <= 1, `at substep ${pops[0].k}, not ${k1}`);
  near(pops[0].dv, 500, 60, 'size');
  assert.strictEqual(S.classify(p.X, p.Y, S.velocityChanges(p.X, p.Y), pops[0].k), 'kink');
});

test('a small kink under the floor is no pop; the same kink on a still point over the floor is', () => {
  const kink = v => path(960, (t, k) => ({ x: k > 480 ? v * (k - 480) / RATE : 0, y: 0 }));
  assert.strictEqual(popsOf(kink(T.popFloor * 0.8)).length, 0, 'under the floor');
  assert.strictEqual(popsOf(kink(T.popFloor * 1.2)).length, 1, 'over the floor');
});

test('an acceleration step reads as a snap, not as a kink or a jump', () => {
  const k2 = 400, p = path(800, (t, k) => ({ x: k > k2 ? 0.5 * 60000 * ((k - k2) / RATE) ** 2 : 0, y: 0 }));
  const dv = S.velocityChanges(p.X, p.Y);
  assert.strictEqual(S.classify(p.X, p.Y, dv, k2 + 1), 'snap');
});

test('speed, acceleration and jerk of a sine at 240 Hz and at 30 fps', () => {
  const A = 100, w = 2 * Math.PI * 1.5, p = path(1200, t => ({ x: A * Math.sin(w * t), y: 0 }));
  const k240 = S.kinematics(p.X, p.Y, 1, 0), k30 = S.kinematics(p.X, p.Y, 8, 7);
  near(k240.speed, A * w, 0.01 * A * w, 'speed (240 Hz)');
  near(k240.acceleration, A * w * w, 0.01 * A * w * w, 'acceleration (240 Hz)');
  near(k240.jerk, A * w ** 3, 0.01 * A * w ** 3, 'jerk (240 Hz)');
  near(k30.speed, A * w, 0.03 * A * w, 'speed (30 fps)');
  near(k30.jerk, A * w ** 3, 0.05 * A * w ** 3, 'jerk (30 fps)');
  // a substep left out drops the differences that reach it: every other one left out, none is left
  const skip = S.kinematics(p.X, p.Y, 1, 0, k => k % 2 === 0);
  assert.strictEqual(skip.speed + skip.acceleration + skip.jerk, 0, 'left-out substeps are skipped');
});

test('jitter reads white noise and ignores a smooth path', () => {
  const rng = require('../lab/rig.js').mulberry32(3), gauss = () => Math.sqrt(-2 * Math.log(rng() || 1e-12)) * Math.cos(2 * Math.PI * rng());
  const noisy = path(4000, t => ({ x: 200 * t + 0.5 * gauss(), y: 0 })), smooth = path(4000, t => ({ x: 30 * t ** 3 - 40 * t, y: 10 * t * t }));
  const mean = a => { let s = 0, m = 0; for (let k = 2; k < a.length - 2; k++) { s += a[k]; m++; } return s / m; };
  const rms = a => { let s = 0, m = 0; for (let k = 2; k < a.length - 2; k++) { s += a[k] * a[k]; m++; } return Math.sqrt(s / m); };
  near(rms(S.jitter(noisy.X, null)), 0.5, 0.06, 'noise of 0.5 px');
  assert(mean(S.jitter(smooth.X, smooth.Y)) < 1e-6, 'a cubic path has no jitter');
});

test('a planted foot: its skate along the ground, the run ending when it lifts', () => {
  // flat on the ground for 0.5 s sliding 0.01 px a substep, then lifting 1 px a substep
  const p = path(240, (t, k) => ({ x: 100 + 0.01 * Math.min(k, 119), y: k < 120 ? 0 : (k - 119) }));
  const runs = S.plantedRuns(p.X, p.Y, 0);
  assert.strictEqual(runs.length, 1);
  assert.strictEqual(runs[0].k0, 0); assert.strictEqual(runs[0].k1, 119);
  near(runs[0].drift, 1.19, 1e-6, 'drift'); near(runs[0].slide, 0.01 * RATE, 1e-6, 'slide (px/s)');
  // on a 5° slope, a foot standing still on the ground has no skate
  const tan = Math.tan(5 * Math.PI / 180), still = path(100, () => ({ x: 50, y: 50 * tan }));
  assert.strictEqual(S.plantedRuns(still.X, still.Y, tan)[0].drift, 0);
  assert.strictEqual(S.plantedRuns(path(5, () => ({ x: 0, y: 0 })).X, path(5, () => ({ x: 0, y: 0 })).Y, 0).length, 0, 'too short to be planted');
});

test('the clips\' own curves: a linear key into a smooth one breaks the slope, a hold steps, automatic tangents do neither', () => {
  const { lab } = require('./motion/context.js');
  const L = lab(), keys = [{ t: 0, v: 0, ease: 'linear' }, { t: 0.5, v: 10 }, { t: 1, v: 30, ease: 'hold' }, { t: 1.5, v: 0 }, { t: 2, v: 5 }];
  const clip = { format: 'longroad-clip', version: 1, name: 'probe', duration: 2, layer: { track: 'body', mask: { chest: 1 } }, bones: { chest: { rot: keys } } };
  const b = S.keyBreaks(L.R, clip);
  const at = t => b.find(x => Math.abs(x.t - t) < 1e-9);
  assert(at(0.5) && at(0.5).slopeBreak > 1, `the linear key: ${JSON.stringify(b)}`);
  assert(at(1.5) && Math.abs(at(1.5).step - 30) < 1e-3, 'the hold steps by 30 degrees');
  const smooth = { ...clip, bones: { chest: { rot: keys.map(k => ({ t: k.t, v: k.v })) } } };
  assert.strictEqual(S.keyBreaks(L.R, smooth).length, 0, 'automatic tangents');
});

test('compare: a worse score is flagged, an equal run is quiet', () => {
  const doc = { baselines: {}, transitions: {}, clips: { wave: { worstJerk: 800000, pops: 0, worstPop: 0, c1: 2, worstC1: 100, skate: 0.01 } } };
  const worse = JSON.parse(JSON.stringify(doc)); worse.clips.wave.pops = 1; worse.clips.wave.worstPop = 600;
  assert.strictEqual(S.compare(doc, doc).length, 0);
  const rows = S.compare(doc, worse);
  assert(rows.some(r => r.key === 'wave' && r.metric === 'worstPop' && r.verdict === 'worse'), JSON.stringify(rows));
  assert(S.compare(worse, doc).every(r => r.verdict === 'better'));
});

test('on the player: the stand alone has no pops and no skate; the scores and the JSON are complete', () => {
  const { lab } = require('./motion/context.js');
  const L = lab();
  const rec = S.playScene(L, {}, { kind: 'baseStand', name: null }, {}), A = S.analyse(L, rec, null, {});
  assert.strictEqual(A.pops.length, 0, JSON.stringify(A.pops.map(p => [p.point, p.dv])));
  const s = S.spanScore(A, 0, A.n - 1, 'stand');
  assert(s.skate < 0.05, `skate ${s.skate}`);
  assert(s.jitter < 0.01, `jitter ${s.jitter}`);
  const r = S.measureLibrary(L, { names: ['nod'], ablation: false }), doc = S.toJSON(r);
  assert(doc.clips.nod && doc.baselines['the walk, 4.5 s'] && doc.transitions['fade in of nod from the walk'], Object.keys(doc.transitions).join(', '));
  for (const key of ['worstJerk', 'step30', 'pops', 'worstPop', 'c1', 'skate', 'jitter']) assert(typeof doc.clips.nod[key] === 'number', key);
  assert.strictEqual(S.compare(doc, JSON.parse(JSON.stringify(doc))).length, 0, 'a run against itself');
});

console.log(`${n} tests passed`);
