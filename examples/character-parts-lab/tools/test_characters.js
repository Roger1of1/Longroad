// Tests for characters (another body on the same rig; clips/FORMAT.md, "Characters and retargeting"): the reference figure loads
// and plays as before, a body that is the reference scaled plays every clip and pose and walks as the reference scaled (the
// retargeting is exact there), a body with another stand keeps its feet and hands on the ground, and the registered test bodies
// pass the lints. Pure Node, no packages.
//   node examples/character-parts-lab/tools/test_characters.js
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const { loadArt, characters } = require('./load_art.js');
const CC = require('./character_check.js');
const WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
const CLIPS = {};
for (const f of fs.readdirSync(path.join(ROOT, 'clips')).sort()) if (f.endsWith('.json') && !['clip.schema.json', 'states.json', 'poses.json'].includes(f)) { const c = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', f), 'utf8')); CLIPS[c.name] = c; }
const POSES = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', 'poses.json'), 'utf8')).poses;
let n = 0;
const test = (name, fn) => { fn(); n++; console.log(`ok ${n} ${name}`); };
const REF = loadArt();

// The reference figure scaled by s about the ground point under its hip (PSD px), with a crown landmark (the hair's top)
function scaledBody(s, extra) {
  const L = REF.landmarks, hx = L.hip[0], gy = 1456, out = {};
  // (and the points the rig otherwise takes from the first PSD: the crown, the eye, the hair's pivot and the tufts' roots)
  const more = { crown: [L.headBase[0], 288], eye: [1000, 441], hairPivot: [940, 330], tuftBack: [850, 372], tuftFront: [1030, 330] };
  for (const [k, [x, y]] of Object.entries({ ...L, ...more })) out[k] = [hx + (x - hx) * s, gy + (y - gy) * s];
  return { parts: {}, images: {}, attachments: {}, slots: {}, landmarks: out, character: Object.assign({ id: 'scaled', reference: { landmarks: L } }, extra || {}) };
}
// The joints that scale with the body (the head's own point and the scarf follow springs and are left out)
const pts = J => [J.hip, J.spineMid, J.neck, J.headBase, ...J.leg.flatMap(l => [l.knee, l.ankle]), ...J.arm.flatMap(a => [a.shoulder, a.elbow, a.wrist, a.hand])];
const worst = (A, B, s) => Math.max(...pts(A).map((p, k) => Math.hypot(p.x - pts(B)[k].x * s, p.y - pts(B)[k].y * s)));

test('the reference figure loads as before and its player does not retarget', () => {
  assert.deepStrictEqual(loadArt({ character: characters().default }), REF);
  const p = R.createActionPlayer(REF, WALKS, { clips: CLIPS });
  assert.strictEqual(p.retargetMap, null);
  assert.strictEqual(p.rig.character, null);
  for (const c of Object.values(CLIPS)) { const parsed = R.parseClip(c); assert.strictEqual(p.retarget(parsed), parsed); }
});

test('a body that is the reference scaled: every clip and every pose is the reference scaled (static evaluation)', () => {
  for (const s of [0.7, 1.2]) {
    const a = R.createActionPlayer(scaledBody(s), WALKS, { clips: {} }), b = R.createActionPlayer(REF, WALKS, { clips: {} });
    assert(Math.abs(a.retargetMap.k - s) < 1e-9, `k ${a.retargetMap.k}`);
    let w = 0;
    for (const c of Object.values(CLIPS)) {
      const parsed = R.parseClip(c);
      for (let t = 0; t <= parsed.duration + 1e-9; t += parsed.duration / 8) {
        a.setSlope(parsed.stage.slope); b.setSlope(parsed.stage.slope);
        w = Math.max(w, worst(a.evalStatic(parsed, t).J, b.evalStatic(parsed, t).J, s));
      }
    }
    for (const p of POSES) w = Math.max(w, worst(a.evalStatic(CC.poseClip(p), 0.5).J, b.evalStatic(CC.poseClip(p), 0.5).J, s));
    assert(w < 1e-4, `scaled ${s}: joints off by ${w} units`);   // 0.03 px: rounding, near a straight arm
  }
});

test('a body that is the reference scaled plays clips and walks as the reference scaled (the player, 240 Hz)', () => {
  const s = 0.8;
  for (const name of ['sit_down', 'scratch_head', 'pick_up', 'stretch']) {
    const a = R.createActionPlayer(scaledBody(s), WALKS, { clips: CLIPS, seed: 3 }), b = R.createActionPlayer(REF, WALKS, { clips: CLIPS, seed: 3 });
    a.startStanding(0); b.startStanding(0); a.play(name); b.play(name);
    let w = 0;
    for (let i = 0; i < 30 * 6; i++) { const A = a.update(1 / 30), B = b.update(1 / 30); w = Math.max(w, worst(A.J, B.J, s)); if (i === 90) { a.release(); b.release(); } }
    assert(w < 1e-3, `${name}: joints off by ${w} units`);   // 0.24 px: the head and hair springs follow accelerations, which do not scale
  }
  const ra = R.createRig(scaledBody(s), WALKS, { walk: 'C', posture: 'walking' }), rb = R.createRig(REF, WALKS, { walk: 'C', posture: 'walking' });
  ra.setSlope(5); rb.setSlope(5); ra.reset(); rb.reset();
  assert(Math.abs(ra.gaitInfo().D - s * rb.gaitInfo().D) < 1e-12 && ra.gaitInfo().T === rb.gaitInfo().T, 'gait');
  let w = 0;
  for (let i = 0; i < 120; i++) { const A = ra.step(4, 1 / 240), B = rb.step(4, 1 / 240); w = Math.max(w, worst(A, B, s)); }
  assert(w < 1e-6, `walk: joints off by ${w} units`);
});

test('the rig measures a body against the reference: legs, the stand, the drawn lean, the hand', () => {
  const r = R.createRig(scaledBody(0.8), WALKS, { posture: 'standing' }), q = R.createRig(REF, WALKS, { posture: 'standing' });
  const C = r.consts, Q = q.consts;
  for (const [k, v] of [['LEG', C.LEG / Q.LEG], ['KB', C.KB], ['FIG_H', C.FIG_H / Q.FIG_H], ['HEAD_SIZE', C.HEAD_SIZE / Q.HEAD_SIZE], ['HAND', C.HAND / Q.HAND], ['STAND_FEET', C.STAND_FEET[1] / Q.STAND_FEET[1]]])
    assert(Math.abs(v - 0.8) < 1e-9, `${k}: ${v}`);
  assert(C.REST_LEAN.every(x => Math.abs(x) < 1e-9), 'no lean of its own');
  // A body drawn with its chest turned 12 degrees forward at the waist stands with that lean
  const L = JSON.parse(JSON.stringify(REF.landmarks)), hip = L.hip, neck = L.neckBase, w0 = [hip[0] + 0.47 * (neck[0] - hip[0]), hip[1] + 0.47 * (neck[1] - hip[1])];
  const turn = ([x, y]) => { const a = 12 * Math.PI / 180, dx = x - w0[0], dy = y - w0[1]; return [w0[0] + dx * Math.cos(a) - dy * Math.sin(a), w0[1] + dx * Math.sin(a) + dy * Math.cos(a)]; };
  for (const k of ['neckBase', 'headBase', 'shoulderN', 'shoulderF', 'scarfKnot']) L[k] = turn(L[k]);
  L.waist = w0;
  const art = { parts: {}, images: {}, landmarks: L, character: { reference: { landmarks: REF.landmarks } } };
  const st = R.createRig(art, WALKS, { posture: 'standing' });
  assert(Math.abs(st.consts.REST_LEAN[1] - 12) < 1e-9 && Math.abs(st.consts.REST_LEAN[0]) < 1e-9, JSON.stringify(st.consts.REST_LEAN));
  const P = st.kin.decompose(st.solve('standing', 0, true), 0), P0 = q.kin.decompose(q.solve('standing', 0, true), 0);
  assert(Math.abs(P['chest.rot'] - P0['chest.rot'] - 12) < 1e-9, 'the stand keeps the stoop');
  // character.json's stand.lean replaces the drawn lean
  const art2 = { ...art, character: { ...art.character, stand: { lean: [0, 5, 0] } } };
  assert.deepStrictEqual(R.createRig(art2, WALKS, { posture: 'standing' }).consts.REST_LEAN, [0, 5, 0]);
});

test('retargetClip: translations scale, rotations keep their difference from the stand, IK spaces by their own scale', () => {
  const S = Object.fromEntries(R.RIG_CHANNELS.map(c => [c, 1])), S2 = { ...S, 'chest.rot': 6, 'hip.y': 1.8 };
  S['hip.y'] = 2;
  const M = { k: 0.5, S, S2, space: { ground: 0.5, root: 0.5, seat: 0.5, head: 2, thigh0: 0.25 }, offset: { 'chest.rot': 5 },
    scale: { 'root.x': 0.5, 'hip.x': 0.5, 'hip.y': 0.9, 'shoulder0.y': 0.75 } };
  const c = R.parseClip({ format: 'longroad-clip', version: 2, name: 'x', duration: 1, stage: { slope: 0, seat: { x: -0.4, height: 0.8, depth: 1 } },
    bones: { chest: { rot: [{ t: 0, v: 10, tout: 4 }] }, thigh0: { rot: [{ t: 0, v: 30 }] }, hip: { y: [{ t: 0, v: 1, tout: 2 }] }, root: { x: [{ t: 0, v: 2 }] }, shoulder0: { y: [{ t: 0, v: 0.04 }] } },
    ik: { hand0: { space: 'head', x: [{ t: 0, v: 0.3 }], y: [{ t: 0, v: 0.1 }], weight: [{ t: 0, v: 1 }] }, hip: { space: 'root', y: [{ t: 0, v: 2 }], weight: [{ t: 0, v: 1 }] },
      foot0: { space: 'ground', x: [{ t: 0, v: 0.2 }], weight: [{ t: 0, v: 1 }] }, hand1: { space: 'thigh0', y: [{ t: 0, v: 1 }], weight: [{ t: 0, v: 1 }] } } });
  const r = R.retargetClip(c, M);
  assert.strictEqual(r.bones.chest.rot[0].v, 15); assert.strictEqual(r.bones.chest.rot[0].tout, 4);
  assert.strictEqual(r.bones.thigh0.rot[0].v, 30, 'legs keep their angles');
  assert(Math.abs(r.bones.hip.y[0].v - 0.9) < 1e-12 && Math.abs(r.bones.hip.y[0].tout - 1.8) < 1e-12, 'hip.y by the stands');
  assert.strictEqual(r.bones.root.x[0].v, 1); assert(Math.abs(r.bones.shoulder0.y[0].v - 0.03) < 1e-12);
  assert.strictEqual(r.ik.hand0.x[0].v, 0.6, 'head space by the head'); assert.strictEqual(r.ik.hand1.y[0].v, 0.25, 'a bone space by its bone');
  assert(Math.abs(r.ik.hip.y[0].v - 1.8) < 1e-12, 'a hip height as hip.y'); assert.strictEqual(r.ik.foot0.x[0].v, 0.1);
  assert.deepStrictEqual(r.stage.seat, { x: -0.2, height: 0.4, depth: 0.5 });
  assert.strictEqual(c.bones.chest.rot[0].v, 10, 'the clip itself is unchanged');
});

test('a body with a bent-knee stand and a stoop keeps its feet and hands on the ground in every pose (keepContacts)', () => {
  const a = R.createActionPlayer(scaledBody(0.9, { stand: { hipHeight: 0.94, lean: [0, 14, 0] } }), WALKS, { clips: {} });
  const C = a.rig.consts, U = 240;
  for (const p of POSES) {
    a.setSlope(p.slope || 0);   // a pose made on a slope (the walk's uphill and downhill keys) stands on it
    const J = a.evalStatic(CC.poseClip(p), 0.5).J, g = x => a.rig.groundY(x);
    for (const L of J.leg) { const h = Math.min(L.ankle.y - C.ANK, L.ankle.y) - g(L.ankle.x); assert(h > -2 / U, `${p.name}: a foot ${(-h * U).toFixed(1)} px under the ground`); }
    for (const A of J.arm) assert(A.hand.y - g(A.hand.x) > -2 / U, `${p.name}: a hand under the ground`);
  }
});

test('the test bodies are registered TEST-ONLY and pass the lints on every clip and pose', () => {
  const reg = characters();
  for (const c of reg.characters.filter(x => x.id !== reg.default)) {
    const info = JSON.parse(fs.readFileSync(path.join(ROOT, c.dir, 'character.json'), 'utf8'));
    if (c.id.startsWith('test_')) assert(info.testOnly && c.testOnly && /TEST-ONLY/.test(info.note), `${c.id} is marked TEST-ONLY`);
    assert(WALKS.variants[info.walk], `${c.id}: walk ${info.walk}`);
    const L = CC.lint(c.id, true);
    assert.strictEqual(L.bad, 0, `${c.id}:\n${L.text}`);
  }
});

test('a body holding a prop that steps (holds.plant): the tip planted where it lands, the arm reaching it, the hand relaxed, no pop', () => {
  const ART = loadArt({ character: 'old' }), hold = ART.character.holds;
  assert(hold && hold.hand === 'near' && hold.prop === 'cane' && ART.images.cane && hold.plant && hold.plant.with === 'far', 'old steps his cane with the far leg');
  const p = R.createActionPlayer(ART, WALKS, { clips: CLIPS, parts: 'v2' }), K = p.rig.kin, C = p.rig.consts, U = 240, A = K.ARM[0];
  assert(p.rig.slots.some(s => s.slot === 'cane'), 'the cane is drawn');
  const over = tip => tip.y - p.rig.groundY(tip.x);
  // the elbow on the drawn arm's side, within the rig's joint limits; the grip within the planted reach
  const arm = (J, what) => {
    const a = J.arm[0], flex = K.wrapD(K.angDown(a.elbow, a.wrist) - K.angDown(a.shoulder, a.elbow)), wrist = K.wrapD(K.angDown(a.wrist, a.hand) - K.angDown(a.elbow, a.wrist));
    const [f0, f1] = R.JOINT_LIMITS['farm0.rot'], [h0, h1] = R.JOINT_LIMITS['hand0.rot'];
    assert(flex > 5 && flex >= f0 && flex <= f1, `${what}: the elbow bent ${flex}°`);
    assert(wrist >= h0 && wrist <= h1, `${what}: the wrist ${wrist}°`);
    const r = Math.hypot(a.wrist.x - a.shoulder.x, a.wrist.y - a.shoulder.y) / (A.UARM + A.FARM);
    assert(r < 0.99 && r > 0.2, `${what}: the grip ${r} of the arm from the shoulder`);
  };
  for (const slope of [0, 5]) {
    p.setSlope(slope);
    // Standing: the tip stays on one spot ahead of the stand's root, on the ground, whatever the breath does
    p.startStanding(0);
    let spot = null;
    for (let k = 0; k < 120; k++) {
      const J = p.update(1 / 30).J, tip = J.held.tip;
      spot = spot || { ...tip };
      assert(Math.abs(tip.x - spot.x) * U < 1e-6 && Math.abs(over(tip)) * U < 1e-6, `standing on ${slope}°, the tip moved to ${(tip.x - spot.x) * U} px, ${over(tip) * U} px up`);
      assert(Math.abs(tip.x - C.PLANT.stand.ahead) < 1e-9 && J.held.planted === 1, 'standing, planted ahead of the root');
      arm(J, `standing on ${slope}°`);
    }
    // Walking, then stopping and walking on (240 Hz): while on the ground the tip does not slide; it lands with the far foot's heel
    // strike; it never goes under the ground; no step moves it more than a swing does
    p.startWalking(0);
    let last = null, lifts = 0, liftedAt = -1;
    for (let k = 0; k < 240 * 9; k++) {
      if (k === 240 * 4) p.stop();
      if (k === 240 * 6) p.walk();
      const F = p.update(1 / 240), tip = F.J.held.tip, h = over(tip);
      assert(h > -1e-9, `the tip ${-h * U} px under the ground at ${F.t} s`);
      if (last && last.h < 1e-9 && h < 1e-9) assert(Math.abs(tip.x - last.x) * U < 1e-6, `the planted tip slid ${(tip.x - last.x) * U} px at ${F.t} s`);
      if (last) assert(Math.hypot(tip.x - last.x, tip.y - last.y) * U < 16, `the tip jumped ${Math.hypot(tip.x - last.x, tip.y - last.y) * U} px at ${F.t} s`);
      if (last && last.h > 1e-9 && h < 1e-9) lifts++;
      if (h > 1e-6) liftedAt = F.t;
      for (const e of F.events) if (e.name === 'footPlant' && e.data.foot === 1 && F.loco === 'walk' && last.loco === 'walk') assert(h < 1e-9 && F.t - liftedAt < 0.05, `the tip lands with the far heel strike (${h * U} px up at ${F.t} s, in the air until ${liftedAt} s)`);
      if (k % 8 === 0) arm(F.J, `walking on ${slope}° at ${F.t} s`);
      last = { x: tip.x, y: tip.y, h, loco: F.loco };
    }
    assert(lifts >= 6, `the cane stepped ${lifts} times`);
  }
  // The far arm is still: its pose against the chest the same in the walk and the stand
  const far = J => { const a = J.arm[1], c = K.angUp(J.spineMid, J.neck); return [K.wrapD(K.angDown(a.shoulder, a.elbow) + c), K.wrapD(K.angDown(a.elbow, a.wrist) + c)]; };
  assert(C.FAR_STILL, 'arms.far is still');
  const rig = R.createRig(ART, WALKS, { walk: 'older', posture: 'walking', breath: false }), still = far(rig.step(1, 1 / 240));
  for (let k = 0; k < 600; k++) far(rig.step(1, 1 / 240)).forEach((v, i) => assert(Math.abs(v - still[i]) < 1e-9, 'the far arm swings'));
  rig.state.posture = 'standing';
  for (let k = 0; k < 600; k++) far(rig.step(1, 1 / 240)).forEach((v, i) => assert(Math.abs(v - still[i]) < 1e-9, 'the far arm moves standing'));
  // Through clips: the tip never under the ground and the hand as drawn; seated, still planted; clips with a far-hand target reach
  // the part of his drawn head they aim at (15 November 2026: his head is painted turned down about 18 degrees from the head's axis,
  // so the axis's end is not where his crown is; the targets land on his face, FACE_MAP): the crown for the scratch, the brow for the
  // hand shading the eyes
  p.setSlope(0);
  const restHead = K.axes({ x: ART.landmarks.headBase[0] / U, y: -ART.landmarks.headBase[1] / U }, C.REST_HEAD);
  const drawn = k => K.ofFrame(restHead, { x: ART.landmarks[k][0] / U, y: -ART.landmarks[k][1] / U });
  const aim = { scratch_head: drawn('crown'), shade_eyes: drawn('brow') };
  for (const name of ['wave', 'scratch_head', 'shade_eyes', 'sit_down', 'crouch_tie_shoe', 'pick_up', 'look_around', 'shift_weight']) {
    p.startStanding(0); p.play(name);
    let near = Infinity;
    for (let k = 0; k < 240 && p.busy(); k++) {
      const F = p.update(1 / 30), tip = F.J.held.tip;
      assert(over(tip) > -1e-6, `${name}: the tip under the ground at step ${k}`);
      // While the hips are up the hand holds the cane as drawn and, in the clips that stay on their feet, keeps it planted. (Since
      // 15 November 2026, lane E1's hand-over by the hips' height, propShares: as the hips sink below 2.05 units the hand lifts the
      // cane off its spot and lets go of it, the hand the clip's again; the stone seat's `sit_down` and the crouches, on no table,
      // stop it part of the way, lifted: progress.md, lane E1. Its tip never under the ground holds throughout.)
      const hipsUp = F.J.hip.y - p.rig.groundY(F.J.hip.x) >= 2.05;
      if (hipsUp) assert(!('hand_near' in F.swaps), `${name}: the held hand swapped`);
      if (hipsUp && ['sit_down', 'crouch_tie_shoe', 'pick_up', 'look_around', 'shift_weight'].includes(name)) {
        assert(F.J.held.planted === 1 && Math.abs(over(tip)) < 1e-9, `${name}: the cane planted`);
      }
      if (aim[name]) {
        const q = K.inFrame(K.axes(F.J.headBase, F.J.headAngle), aim[name].x, aim[name].y);
        near = Math.min(near, Math.hypot(F.J.arm[1].hand.x - q.x, F.J.arm[1].hand.y - q.y));
      }
    }
    if (aim[name]) assert(near * U < 60, `${name}: the far hand reaches his ${name === 'shade_eyes' ? 'brow' : 'crown'} (${near * U} px)`);
  }
  // The reference and the test bodies hold nothing, their far arms swing
  for (const id of ['young', 'test_elder', 'test_child']) {
    const c = R.createRig(loadArt(id === 'young' ? {} : { character: id }), WALKS).consts;
    assert.strictEqual(c.HOLD, null, id); assert.strictEqual(c.PLANT, null, id); assert.strictEqual(c.FAR_STILL, false, id);
  }
});

test('walk variants by age: C is untouched, each age has a walk, the older walk is shorter, slower and swings less', () => {
  const V = WALKS.variants;
  assert.deepStrictEqual(Object.keys(V).slice(0, 3), ['A', 'B', 'C']);
  for (const age of ['child', 'young', 'middle', 'old']) assert(V[WALKS.byAge[age]], age);
  assert.strictEqual(WALKS.byAge.young, WALKS.chosen);
  const o = V.older, c = V.C;
  assert(o.stride < c.stride && o.cycle > c.cycle && o.armAmp < c.armAmp && o.lean > c.lean && o.footReach < c.footReach && o.beta > c.beta && o.push > c.push);
});

console.log(`${n} tests passed`);
