// Fingerprints of the rig's output, to prove that a change to lab/rig.js leaves the walk and the version 1 player bit for bit
// as they were. Pure Node, no packages.
//   node examples/character-parts-lab/tools/rig_hash.js          # prints the six hashes (tools/test_player.js holds the goldens)
//
// - walk:    rig.solve over every walk set (A, B, C) and the stand, several bodies, spirits and slopes and the widget loop: the
//            version 1 joint fields at full precision. (Until 9 November 2026 it also held the lab's unreviewed version-5 run; the run
//            replaced it and has fingerprints of its own, below. Over these cases the code before the run gives the same hashes.)
// - meshes:  the version 1 parts skinned on those poses (rig.pose with the first PSD's 20 parts; mesh, curve and rigid skinning).
// - metrics: tools/walk_metrics.js for every walk set on 5° and on level ground.
// - run, runMeshes: the run (walk-variants.json `runs`, 9 November 2026) for several bodies, spirits and slopes, and the walk changing
//            into the run and back (the change of gait, its feet anchored): the joints and the version 1 parts' meshes.
// - player:  the action player on the version 1 clips (tools/fixtures/clips-v1/: sit down > idle > stand up, scratch, stretch, on
//            0° and 5°, from a walk), a stop and start at 240 Hz, and the editor's static evaluation.
// Only the fields version 1 defined are hashed, so a field added later (an additive output) does not change a hash.
'use strict';
const fs = require('fs'), path = require('path'), crypto = require('crypto');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));

const readJSON = p => JSON.parse(fs.readFileSync(p, 'utf8'));
function artV1() { return { parts: readJSON(path.join(ROOT, 'art', 'parts.json')).parts, landmarks: readJSON(path.join(ROOT, 'art', 'landmarks.json')) }; }
const WALKS = readJSON(path.join(ROOT, 'walk-variants.json'));
function clipsV1() {
  const dir = path.join(ROOT, 'tools', 'fixtures', 'clips-v1'), out = {};
  for (const f of fs.readdirSync(dir).sort()) if (f.endsWith('.json')) { const c = readJSON(path.join(dir, f)); out[c.name] = c; }
  return out;
}

// The version 1 joint structure, in a fixed order (numbers as JavaScript prints them: the shortest exact representation)
const P = p => p ? [p.x, p.y] : null;
function jointsV1(J) {
  return [P(J.hip), P(J.spineMid), P(J.neck), P(J.headBase), P(J.head), J.headAngle, J.phase ?? null, J.D ?? null, J.T ?? null,
    J.chestF ? [P(J.chestF.o), P(J.chestF.e1), P(J.chestF.e2)] : null,
    J.leg.map(l => [P(l.knee), P(l.ankle), l.pitch, l.toe ?? null, l.miss ?? null]),
    J.arm.map(a => [P(a.shoulder), P(a.elbow), P(a.wrist), P(a.hand), a.bow ?? null]),
    J.cane ? [P(J.cane.tip), P(J.cane.top)] : null, (J.tail || []).map(P), J.tailAng || null, J.hairRot ?? null];
}
const sha = () => crypto.createHash('sha256');
const V1_PARTS = ['hand_far', 'farm_far', 'uarm_far', 'shin_far', 'thigh_far', 'shoe_far', 'shin_near', 'thigh_near', 'shoe_near', 'neck', 'torso',
  'hand_near', 'uarm_near', 'farm_near', 'face', 'features', 'eye_hi', 'hair', 'scarf_tail', 'scarf_collar'];

// The walk cases: [walk set, posture, body, spirit, slope, extra state]
function walkCases() {
  const out = [];
  for (const walk of ['A', 'B', 'C']) for (const slope of [0, 5, 11, 18]) out.push([walk, 'walking', 0, 1, slope, {}]);
  for (const [body, spirit] of [[2, 0], [3, 2], [4, 3]]) out.push(['C', 'walking', body, spirit, 5, {}]);
  out.push(['C', 'walking', 0, 1, 5, { loopT: 1 }], ['A', 'walking', 0, 1, 5, { arms: 'v3' }], ['C', 'walking', 0, 1, 5, { secondary: false }]);
  for (const slope of [0, 5]) out.push(['C', 'standing', 0, 1, slope, {}], ['C', 'standing', 4, 1, slope, { standFront: 1 }]);
  return out;
}
// The run's cases (9 November 2026): [walk set, posture, body, spirit, slope, extra state, posture changes [[block, posture], ...]]
function runCases() {
  const out = [];
  for (const slope of [0, 5, 11, 18]) out.push(['C', 'running', 0, 1, slope, {}, []]);
  for (const [body, spirit] of [[0, 0], [2, 2], [4, 3]]) out.push(['C', 'running', body, spirit, 5, {}, []]);
  out.push(['C', 'running', 0, 1, 5, { secondary: false }, []]);
  // the walk into the run at 0.5 s and back at 1.5 s (60 blocks of 8 steps: 2 s)
  for (const slope of [0, 5]) out.push(['C', 'walking', 0, 1, slope, {}, [[15, 'running'], [45, 'walking']]]);
  return out;
}
function hashCases(cases, hJ, hM) {
  const ART = artV1();
  for (const [walk, posture, body, spirit, slope, extra, changes] of cases) {
    for (const skin of ['mesh', 'rigid']) {
      if (skin === 'rigid' && posture !== 'walking') continue;
      const rig = R.createRig(ART, WALKS, Object.assign({ walk, posture, body, spirit, skin }, extra));
      rig.setSlope(slope); rig.reset();
      for (let i = 0; i < 60; i++) {
        for (const [at, p] of changes || []) if (at === i) rig.state.posture = p;
        const J = rig.step(8, 1 / 240);
        if (skin === 'mesh') hJ.update(JSON.stringify(jointsV1(J)));
        if (i % 6 === 0) {
          rig.pose(J);
          for (const m of rig.meshes) if (V1_PARTS.includes(m.name)) { hM.update(m.name); hM.update(Buffer.from(m.pos.buffer, m.pos.byteOffset, m.pos.byteLength)); }
        }
      }
      // A still frame (the review pages' stills)
      const Js = rig.update(0, { still: true });
      if (skin === 'mesh') hJ.update(JSON.stringify(jointsV1(Js)));
    }
  }
}
function walkHashes(cases) {
  const hJ = sha(), hM = sha();
  hashCases(cases || walkCases(), hJ, hM);
  return { walk: hJ.digest('hex'), meshes: hM.digest('hex') };
}
function runHashes() {
  const hJ = sha(), hM = sha();
  hashCases(runCases(), hJ, hM);
  return { run: hJ.digest('hex'), runMeshes: hM.digest('hex') };
}
function metricsHash() {
  const { measure, loadRig } = require(path.join(ROOT, 'tools', 'walk_metrics.js'));
  const h = sha();
  for (const v of ['A', 'B', 'C']) for (const slope of [5, 0]) h.update(JSON.stringify(measure(loadRig(WALKS), v, { slope, body: 0, spirit: 1 })));
  return h.digest('hex');
}
// The player on the version 1 clips: every frame's joints, swaps, order, events, locomotion and walk share
function playerHash(opts) {
  const ART = artV1(), CLIPS = clipsV1(), h = sha();
  const frame = F => h.update(JSON.stringify([F.t, jointsV1(F.J), Object.keys(F.swaps).sort().map(k => [k, F.swaps[k]]), F.order,
    F.events.map(e => [e.t, e.name, e.source ?? null, e.data ?? null]), F.loco, F.walkW]));
  for (const slope of [0, 5]) for (const name of ['sit_down', 'scratch_head', 'stretch']) {
    const p = R.createActionPlayer(ART, WALKS, Object.assign({ slope, clips: CLIPS, seed: 3 }, opts || {}));
    p.startWalking(-4); p.play(name);
    let releaseAt = null;
    for (let i = 0; i < 30 * 14; i++) {
      const F = p.update(1 / 30); frame(F);
      for (const e of F.events) if (e.name === 'clipStart' && CLIPS[e.source].loop) releaseAt = i + 30;
      if (releaseAt === i) p.release();
      if (i === 30 * 11) p.walk();
    }
  }
  const p = R.createActionPlayer(ART, WALKS, Object.assign({ slope: 5, clips: CLIPS, seed: 3 }, opts || {}));
  p.startWalking(0); p.stop();
  for (let i = 0; i < 240 * 6; i++) { if (i === 240 * 3) p.walk(); const F = p.update(1 / 240); if (i % 4 === 0) frame(F); }
  for (const [name, c] of Object.entries(CLIPS)) for (let t = 0; t <= c.duration + 1e-9; t += c.duration / 12) {
    p.setSlope(c.stage.slope);
    const o = p.evalStatic(c, t);
    h.update(JSON.stringify([name, t, Object.keys(o.P).sort().map(k => [k, o.P[k]]), jointsV1(o.J), o.swaps, o.order]));
  }
  return h.digest('hex');
}
function all() { return Object.assign(walkHashes(), { metrics: metricsHash(), player: playerHash() }, runHashes()); }

if (require.main === module) console.log(JSON.stringify(all(), null, 1));
module.exports = { all, walkHashes, walkCases, runHashes, runCases, metricsHash, playerHash, jointsV1, artV1, clipsV1, WALKS };
