// Tests for tools/pose_map.js on synthetic "videos": the rig itself acting a clip, filmed from the side as Vision would report it
// (normalized, y up, left and right joints, some noise, a dropout), facing right or left. The draft must recover the clip's motion.
//   node examples/character-parts-lab/tools/test_pose_map.js
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const PoseMap = require('./pose_map.js');
const ART = { parts: JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'parts.json'), 'utf8')).parts, landmarks: JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'landmarks.json'), 'utf8')) };
const WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
const clipOf = n => R.parseClip(fs.readFileSync(path.join(ROOT, 'clips', `${n}.json`), 'utf8'));
let count = 0;
const test = (name, fn) => { fn(); count++; console.log(`ok ${count} ${name}`); };

// The rig acting `clip` (evaluated without the clock), after `pad` seconds of standing still, filmed at `rate` fps
function film(clip, { facing = 1, rate = 30, pad = 0.5, noise = 0, drop = null, seed = 7 } = {}) {
  const p = R.createActionPlayer(ART, WALKS, { slope: 0 });
  const K = p.rig.kin, rnd = R.mulberry32(seed), W = 1920, H = 1080, scale = 0.14, cx = 0.5, cy = 0.12;   // units -> image height
  const frames = [];
  const total = pad + clip.duration;
  for (let i = 0; i <= Math.round(total * rate); i++) {
    const t = i / rate, J = p.evalStatic(clip, Math.max(0, t - pad)).J;
    const F = K.axes(J.headBase, J.headAngle), hd = (x, y) => K.inFrame(F, x, y);
    const near = facing > 0 ? 'right' : 'left', far = facing > 0 ? 'left' : 'right';
    const pts = { nose: hd(0.48, 0.32), neck: J.neck, root: J.hip, [`${near}Ear`]: hd(-0.05, 0.3), [`${far}Ear`]: hd(-0.05, 0.3), [`${near}Eye`]: hd(0.38, 0.4), [`${far}Eye`]: hd(0.4, 0.4) };
    [[near, 0], [far, 1]].forEach(([s, k]) => {
      Object.assign(pts, { [`${s}Shoulder`]: J.arm[k].shoulder, [`${s}Elbow`]: J.arm[k].elbow, [`${s}Wrist`]: J.arm[k].wrist,
        [`${s}Hip`]: { x: J.hip.x + (k ? -0.02 : 0.02), y: J.hip.y }, [`${s}Knee`]: J.leg[k].knee, [`${s}Ankle`]: J.leg[k].ankle });
    });
    const joints = {};
    for (const [k, q] of Object.entries(pts)) {
      const x = cx + facing * q.x * scale * H / W + noise * (rnd() - 0.5) / W, y = cy + q.y * scale + noise * (rnd() - 0.5) / H;
      const gone = drop && drop.joint === k && t >= drop.from && t < drop.to;
      joints[k] = [x, y, gone ? 0.05 : 0.9];
    }
    frames.push({ t, joints });
  }
  return { width: W, height: H, frames };
}
// The clip's pose and the draft's pose at time t, as joints (in rig units, the hips together)
function compare(clip, draft, pad, ts) {
  const p = R.createActionPlayer(ART, WALKS, { slope: 0 }), errs = { torso: 0, uarm0: 0, farm0: 0, thigh0: 0, hipY: 0 };
  for (const t of ts) {
    const a = p.evalStatic(clip, t).J, b = p.evalStatic(draft, t + pad).J, K = p.rig.kin;
    errs.torso = Math.max(errs.torso, Math.abs(K.wrapD(K.angUp(a.hip, a.neck) - K.angUp(b.hip, b.neck))));
    errs.uarm0 = Math.max(errs.uarm0, Math.abs(K.wrapD(K.angDown(a.arm[0].shoulder, a.arm[0].elbow) - K.angDown(b.arm[0].shoulder, b.arm[0].elbow))));
    errs.farm0 = Math.max(errs.farm0, Math.abs(K.wrapD(K.angDown(a.arm[0].elbow, a.arm[0].wrist) - K.angDown(b.arm[0].elbow, b.arm[0].wrist))));
    errs.thigh0 = Math.max(errs.thigh0, Math.abs(K.wrapD(K.angDown(a.hip, a.leg[0].knee) - K.angDown(b.hip, b.leg[0].knee))));
    errs.hipY = Math.max(errs.hipY, Math.abs(a.hip.y - b.hip.y));
  }
  return errs;
}
const ts = clip => Array.from({ length: Math.round(clip.duration * 10) + 1 }, (_, i) => i / 10);

test('facing: the nose ahead of the ears, either way', () => {
  const c = clipOf('stretch');
  assert.strictEqual(PoseMap.facingOf(film(c, { facing: 1 }), 0.3), 1);
  assert.strictEqual(PoseMap.facingOf(film(c, { facing: -1 }), 0.3), -1);
});

test('smoothing removes a one-frame spike and keeps a step', () => {
  const v = [0, 0, 0, 0, 10, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1];
  const s = PoseMap.smooth(v, 1.5);
  assert(Math.max(...s.slice(0, 8)) < 0.2, 'spike survives');
  assert(s[14] > 0.95 && s[0] < 0.05, 'step lost');
});

test('key reduction stays within tolerance with far fewer keys', () => {
  const v = Array.from({ length: 91 }, (_, i) => 40 * Math.sin(i / 90 * Math.PI * 2) + 10 * Math.sin(i / 9));
  const keys = PoseMap.reduceKeys(v, 1.5, PoseMap.DEFAULTS);
  for (let f = 0; f < v.length; f++) assert(Math.abs(R.sampleKeys(keys, f / 30) - v[f]) <= 1.5 + 1e-9, `frame ${f}`);
  assert(keys.length < 30, `${keys.length} keys`);
  assert.strictEqual(PoseMap.reduceKeys(Array(30).fill(3), 1.5, PoseMap.DEFAULTS).length, 1, 'a constant needs one key');
});

for (const [name, facing, rate, noise] of [['stretch', 1, 30, 0], ['stretch', -1, 60, 2], ['sit_down', 1, 30, 1.5], ['scratch_head', -1, 30, 1]]) {
  test(`${name}, facing ${facing > 0 ? 'right' : 'left'}, ${rate} fps, noise ${noise} px: the draft follows the clip`, () => {
    const clip = clipOf(name), video = film(clip, { facing, rate, noise });
    const draft = PoseMap.posesToClip(video, { name: `${name}_draft`, source: 'a test' }, { ART, WALKS });
    R.parseClip(draft);
    const e = compare(clip, draft, 0.5, ts(clip));
    // The clip's fast moves (the scratch's 4 Hz) are smoothed a little by the filter; the arm and leg angles stay close
    assert(e.torso < 4 && e.uarm0 < 9 && e.farm0 < 14 && e.thigh0 < 8 && e.hipY < 0.05, JSON.stringify(e));
    const keys = Object.values(draft.bones).flatMap(b => Object.values(b)).reduce((s, k) => s + k.length, 0);
    assert(keys < 12 * Object.keys(draft.bones).length, `${keys} keys`);
  });
}

test('a dropout of the near elbow during the hold is bridged', () => {
  // The window was set on the stretch's timing before Roger took its calmer variant (4 November 2026), so the frozen copy plays
  const clip = R.parseClip(fs.readFileSync(path.join(ROOT, '..', '..', 'docs', 'specs', 'ui-mocks', 'actions', 'tuning-examples', 'sources', 'stretch.before-2026-11-04.json'), 'utf8'));
  const draft = PoseMap.posesToClip(film(clip, { drop: { joint: 'rightElbow', from: 1.6, to: 1.95 } }), { name: 'x' }, { ART, WALKS });
  const e = compare(clip, draft, 0.5, ts(clip));
  assert(e.uarm0 < 9, JSON.stringify(e));
});

test('planted feet become foot pins', () => {
  const draft = PoseMap.posesToClip(film(clipOf('sit_down')), { name: 'x' }, { ART, WALKS });
  for (const k of ['foot0', 'foot1']) {
    assert(draft.ik[k], `${k} pinned`);
    assert(R.sampleKeys(draft.ik[k].weight, 1.0) === 1, `${k} planted mid-sit`);
  }
});

console.log(`${count} tests passed`);
