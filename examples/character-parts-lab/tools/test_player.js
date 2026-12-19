// Tests for the clip format and the action player in lab/rig.js (clips/FORMAT.md), and for rig v2 (slots and attachments, the
// waist, the shoulder cap, look-at, hand reach, foot locks, springs). Pure Node, no packages.
//   node examples/character-parts-lab/tools/test_player.js
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const { loadArt } = require('./load_art.js');
const H = require('./rig_hash.js');
const ART = loadArt();   // the first PSD's parts (v1, the default) and the step 2 images (stand-ins) for rig v2
const WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
const CLIPS = {};
for (const f of fs.readdirSync(path.join(ROOT, 'clips'))) if (f.endsWith('.json') && f !== 'clip.schema.json' && f !== 'states.json' && f !== 'poses.json') { const c = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', f), 'utf8')); CLIPS[c.name] = c; }
let n = 0;
const test = (name, fn) => { fn(); n++; console.log(`ok ${n} ${name}`); };
const near = (a, b, eps, what) => assert(Math.abs(a - b) <= eps, `${what}: ${a} vs ${b}`);
const pts = J => [J.hip, J.spineMid, J.neck, J.headBase, J.head, ...J.leg.flatMap(l => [l.knee, l.ankle]), ...J.arm.flatMap(a => [a.shoulder, a.elbow, a.wrist, a.hand])];

test('channels decompose and rebuild the walk and the stand exactly', () => {
  for (const posture of ['walking', 'standing']) for (const slope of [0, 5, 11]) {
    const rig = R.createRig(ART, WALKS, { walk: 'C', posture, body: 0 });
    rig.setSlope(slope); rig.reset();
    for (let i = 0; i < 120; i++) {
      const J = rig.step(4, 1 / 240), K = rig.kin.fk(rig.kin.decompose(J, rig.getGait().hipX));
      pts(J).forEach((p, k) => near(Math.hypot(p.x - pts(K)[k].x, p.y - pts(K)[k].y), 0, 1e-9, `${posture} ${slope}° joint ${k}`));
      J.leg.forEach((l, k) => near(l.pitch, K.leg[k].pitch, 1e-9, 'pitch'));
    }
  }
});

test('foot contacts round-trip through the stance model', () => {
  const rig = R.createRig(ART, WALKS, { walk: 'C', posture: 'walking' });
  // on the ground exactly; in the air outside the pivot band exactly, inside it (15 degrees of flat, found by iteration) within 2e-5
  // units (0.005 px)
  for (const th of [0, 5, 18]) for (const roll of [-50, -10, 0, 12, 25]) for (const lift of [0, 0.1]) {
    rig.setSlope(th);
    const y = 0.3 * Math.tan(th * Math.PI / 180) + lift, f = rig.kin.footFromContact({ x: 0.3, y, roll }, th), c = rig.kin.contactOf(f, th);
    const eps = lift > 0 && roll !== 0 && Math.abs(roll) < 15 ? 2e-5 : 1e-12;
    near(c.x, 0.3, eps, 'x'); near(c.y, y, eps, 'y'); near(c.roll, roll, 1e-12, 'roll');
  }
});
test('a foot in the air turns about a pivot that moves from the ball to the heel near flat: no break in the ankle\'s speed', () => {
  const rig = R.createRig(ART, WALKS, { walk: 'C', posture: 'walking' }), K = rig.kin;
  rig.setSlope(0);
  // the roll sweeping through 0 at 200 deg/s, 0.1 units up and on the ground: the ankle's velocity change per 1/240 s step
  const worst = lift => {
    let w = 0, prev = null, pv = null;
    for (let k = 0; k <= 120; k++) {
      const a = K.footFromContact({ x: 0.3, y: lift, roll: -25 + 200 * k / 240 }, 0).ankle;
      if (prev) { const v = { x: (a.x - prev.x) * 240, y: (a.y - prev.y) * 240 }; if (pv) w = Math.max(w, Math.hypot(v.x - pv.x, v.y - pv.y) * 240); pv = v; }
      prev = a;
    }
    return w;
  };
  assert(worst(0.1) < 40, `in the air: ${worst(0.1)} px/s per step`);
  assert(worst(0) > 300, `on the ground the foot still rolls on its heel or its ball: ${worst(0)} px/s per step`);
});

test('easing: keys, smooth tangents without overshoot, Béziers, hold, linear', () => {
  const keys = [{ t: 0, v: 0 }, { t: 1, v: 10 }, { t: 2, v: 10.5 }, { t: 3, v: 0 }];
  near(R.sampleKeys(keys, -1), 0, 0, 'before'); near(R.sampleKeys(keys, 9), 0, 0, 'after'); near(R.sampleKeys(keys, 1), 10, 1e-12, 'at a key');
  for (let t = 0; t <= 3; t += 0.01) { const v = R.sampleKeys(keys, t); assert(v >= -1e-9 && v <= 10.5 + 1e-9, `overshoot at ${t}: ${v}`); }
  // smooth passes through a breakdown key without stopping (non-zero slope at t = 1 for a rising-then-rising track)
  const rising = [{ t: 0, v: 0 }, { t: 1, v: 5 }, { t: 2, v: 10 }];
  assert(R.sampleKeys(rising, 1.01) - R.sampleKeys(rising, 0.99) > 0.05, 'stops at a breakdown');
  near(R.bezierEase([0.42, 0, 0.58, 1], 0.5), 0.5, 1e-6, 'inOut middle');
  near(R.bezierEase([0.42, 0, 0.58, 1], 0), 0, 1e-9, 'start'); near(R.bezierEase([0.42, 0, 0.58, 1], 1), 1, 1e-9, 'end');
  assert(R.bezierEase(R.CLIP_EASES.backOut, 0.6) > 1, 'backOut overshoots');
  near(R.sampleKeys([{ t: 0, v: 1, ease: 'hold' }, { t: 1, v: 2 }], 0.99), 1, 0, 'hold');
  near(R.sampleKeys([{ t: 0, v: 1, ease: 'linear' }, { t: 1, v: 2 }], 0.25), 1.25, 1e-12, 'linear');
});

test('parseClip rejects what the format forbids', () => {
  const ok = { format: 'longroad-clip', version: 1, name: 'x', duration: 1 };
  R.parseClip(ok);
  for (const bad of [{ ...ok, version: 6 }, { ...ok, version: 1.1 }, { ...ok, name: 'Bad' }, { ...ok, extra: 1 }, { ...ok, bones: { tail: { rot: [{ t: 0, v: 0 }] } } },
    { ...ok, bones: { uarm0: { rot: [{ t: 0.5, v: 0 }, { t: 0.2, v: 1 }] } } }, { ...ok, ik: { hand0: { space: 'seat' } } },
    { ...ok, ik: { foot0: { space: 'head', weight: [{ t: 0, v: 1 }] } } }, { ...ok, order: [{ t: 0, v: 'sideways' }] }, { ...ok, loop: { start: 0.5, end: 2 } }])
    assert.throws(() => R.parseClip(bad), undefined, JSON.stringify(bad));
});

test('mulberry32 gives the values the Swift player must reproduce', () => {
  const r = R.mulberry32(1), first = [r(), r(), r()].map(x => Math.round(x * 1e9) / 1e9);
  assert.deepStrictEqual(first, [0.627073941, 0.002735721, 0.52744704]);   // the reference mulberry32 for seed 1
});

const run = (setup, seconds, fps) => {
  const p = R.createActionPlayer(ART, WALKS, { slope: 5, clips: CLIPS, seed: 3 });
  setup(p);
  const frames = [];
  for (let i = 0; i < Math.round(seconds * (fps || 30)); i++) frames.push(p.update(1 / (fps || 30)));
  return { p, frames };
};

test('the player is deterministic', () => {
  const go = p => { p.startWalking(0); p.play('sit_down'); };
  const a = run(go, 6).frames, b = run(go, 6).frames;
  assert.deepStrictEqual(a.map(f => JSON.stringify([f.J.hip, f.J.head, f.J.arm[0].wrist, f.swaps])), b.map(f => JSON.stringify([f.J.hip, f.J.head, f.J.arm[0].wrist, f.swaps])));
});

test('stop and start: the hip never jumps, planted feet never slide', () => {
  const p = R.createActionPlayer(ART, WALKS, { slope: 5, clips: CLIPS, seed: 3 }), frames = [];
  p.startWalking(0); p.stop();
  for (let i = 0; i < 240 * 6; i++) { if (i === 240 * 3) p.walk(); frames.push(p.update(1 / 240)); }
  assert(frames[frames.length - 1].loco === 'walk', 'did not walk on');
  let worstDv = 0;
  for (let i = 2; i < frames.length; i++) {
    const v1 = (frames[i].J.hip.x - frames[i - 1].J.hip.x) * 240, v0 = (frames[i - 1].J.hip.x - frames[i - 2].J.hip.x) * 240;
    worstDv = Math.max(worstDv, Math.abs(v1 - v0));
  }
  assert(worstDv < 0.05, `hip velocity jumps by ${worstDv} units/s in one substep`);
  // A foot on the ground with its heel down keeps its flat-heel point while standing
  const stand = frames.filter(f => f.loco === 'stand');
  assert(stand.length > 100, 'never stood');
  const rig = R.createRig(ART, WALKS, {});
  for (const i of [0, 1]) { const xs = stand.map(f => rig.kin.contactOf(f.J.leg[i], 5).x); near(Math.max(...xs) - Math.min(...xs), 0, 0.002, `foot ${i} slides while standing (units; 0.002 = 0.5 px)`); }
});

test('every clip plays to its end from a walk, with its chain, on 0° and 5°', () => {
  const { seatChainOf } = require('./clip_check.js');
  for (const slope of [0, 5]) for (const name of Object.keys(CLIPS)) {
    const p = R.createActionPlayer(ART, WALKS, { slope, clips: CLIPS, seed: 1 });
    // A clip seated on the ground (9 November 2026: its feet are where the ground seat put them, not under a stand) plays as the app
    // plays it: after its sit chain's sit down, over the seat it settles in
    const c = CLIPS[name], ground = c.entry.posture === 'seated' && !c.stage.seat, [down, seat] = seatChainOf(c);
    let leadIn = ground && name !== seat;
    p.startWalking(-4); p.play(ground ? down : name);
    let t = 0, releaseAt = null, started = [];
    while (t < 20) {
      const F = p.update(1 / 30); t += 1 / 30;
      for (const e of F.events) if (e.name === 'clipStart') {
        started.push(e.source);
        if (leadIn && e.source === seat) { p.play(name); leadIn = false; } else if (CLIPS[e.source].loop) releaseAt = t + 1;
      }
      if (releaseAt !== null && t >= releaseAt) { p.release(); releaseAt = null; }
      for (const l of F.J.leg) assert(l.miss * 240 < 2, `${name} ${slope}°: a foot misses its target by ${(l.miss * 240).toFixed(1)} px`);
      if (!p.busy() && p.loco === 'stand' && started.length) break;
    }
    assert(!p.busy(), `${name} never finished`);
    let chain = [name]; for (let c = CLIPS[name]; c.exit && c.exit.next; c = CLIPS[c.exit.next]) chain.push(c.exit.next);
    if (ground) chain = [down, ...(name === seat ? [] : [seat]), ...chain];
    assert.deepStrictEqual(started, chain, `${name}: played ${started.join(' > ')}`);
  }
});

test('a seat target follows the seat: the hips land on a higher stone', () => {
  for (const height of [0.6, 0.75, 0.95]) {
    const p = R.createActionPlayer(ART, WALKS, { slope: 0, clips: CLIPS });
    p.startStanding(0); p.setSeat({ x: -0.45, height, depth: 1 }); p.play('sit_down');
    let F; for (let i = 0; i < 45; i++) F = p.update(1 / 30);
    near(F.J.hip.y, height + 0.31, 0.02, `hip over a ${height} seat`);
  }
});

test('blinks: on schedule, 100-150 ms, and a clip showing its own eyes wins', () => {
  const { frames } = run(p => p.startStanding(0), 20, 240);
  const closed = []; let run0 = null;
  frames.forEach((f, i) => { const b = !!f.swaps.features; if (b && run0 === null) run0 = i; if (!b && run0 !== null) { closed.push([run0 / 240, (i - run0) / 240]); run0 = null; } });
  assert(closed.length >= 3 && closed.length <= 9, `${closed.length} blinks in 20 s`);
  for (const [, d] of closed) assert(d >= 0.099 && d <= 0.151, `a blink lasts ${d} s`);
  for (let k = 1; k < closed.length; k++) { const gap = closed[k][0] - closed[k - 1][0]; assert(gap >= 0.2 && gap <= 6.2, `gap ${gap}`); }
});


// ---------- Rig v2 and format version 2 ----------
// Fingerprints (tools/rig_hash.js). walk, meshes, metrics: claude/animation at 154e23a, before rig v2; the walk C (and A, B), its
// skinned meshes and its metrics stay bit for bit. player: the version 1 clips (tools/fixtures/clips-v1/) with one change since
// 154e23a, the stand-foot fix of 30 October 2026 (standing feet pinned where the stand means them, not where its soft knee IK
// leaves them: no drift with the sway, no jump at the stop's and the start's hand-overs). meshes: one change since 154e23a,
// main's eye order (c7d1fe6, merged on claude/animation-main, 31 October 2026): the eye white is drawn under the features, so
// rig.meshes lists eye_hi before features; every mesh's points are as before (with the old order the hash is c546e7a3…).
// player, 31 October 2026 (backlog 11, the stop and start hop; was 2e559152…): the hip-height clamp of the stop and the start
// eases in and out at their ends, so only the stops and starts change; walk, meshes and metrics, the static evaluation and every
// frame before the first stop are bit for bit as they were, and so are the walk's and the stand's own joints after a transition
// (what springs carry, the hair, tufts and scarf and a clip's follow-through, differs for a second or so without the hop's kick).
// player, 1 November 2026 (claude/smooth-core; was a6aadc1d…): a foot in the air turns about a pivot that moves smoothly from the
// ball to the heel near flat (footFromContact, PIVOT_BAND), so the start's stepping foot no longer breaks the knee's speed (557 px/s)
// where its roll crosses 0. Only feet in the air with a roll within 15 degrees of flat change (the stepping feet of the stops and the
// starts); feet on the ground, the walk, its meshes and metrics, and every frame before the first stop are as they were.
// walk, meshes, 9 November 2026 (the run; were 561849b1… and 66227aed…): the lab's unreviewed version-5 run left these cases for
// fingerprints of its own (run, runMeshes: the run on four slopes, three bodies and spirits, and the walk changing into the run and
// back). Over the walk and stand cases that remain, the code before the run (claude/sleepy-meitner-fcf9up at 61eb5240) gives the same
// two hashes: the walk, its meshes and its metrics are bit for bit as they were.
// walk, meshes, player, run, runMeshes, 9 November 2026 (the scarf and the hair, docs/research/2026-11-09-scarf-hair.md; were
// 28055922…, 115d7b3b…, fb0d1f25…, cde19e80…, 34c9ecfe…): the scarf's tail hangs (lab/rig.js, scarf) instead of streaming back with a
// flutter, and the player's hair and tufts move rigidly with the head. Over every walk, run and stand case and the player through a
// stop, the ground seat, a scratch and a start, every joint but the tail's and every part's mesh but scarf_tail's and hair's are bit
// for bit as they were (a comparison of the two rigs, 27,840 poses); the metrics are unchanged.
// run, runMeshes, 9 November 2026 (the run's arms, docs/research/2026-11-09-run-arms.md; were 74770728… and 158a6596…): the run's arms
// swing on the legs' phase (walk-variants.json `runs.run`: armLead and new arm keys), and read a change of gait to or from the run a
// little ahead (`armGait`). Over the run's, the walk's, the stand's and the
// change of gait's cases, every joint but the arms' (shoulder, elbow, wrist, hand, bow) and every part's mesh but the arms' are bit
// for bit as they were (a comparison of the two rigs, 26 cases of 1,200 steps); walk, meshes, metrics and player are unchanged.
// player, 14 November 2026 (claude/v3-figure-motion; was ab6d2cfc…): the ground seat's lowering and rise are new choreography
// (sit_ground_down and sit_ground_up, clips/choreo/), and the scarf's tail falls faster once it hangs more than 12 degrees further
// out than where it is going (lab/rig.js, SCARF.fall*). The walk, its meshes, its metrics and the run are bit for bit as they were.
// player, 15 November 2026 (a folded arm does not bow, rig.kin.bowRoom; was ab6d2cfc…): the clips' bow fades as an arm owned by a
// clip folds past 95 degrees (none from 115), so the version 1 head scratch's raised arm bows less; every joint is as it was (the bow
// bends only the drawn limb), and with the fade turned off the hash is the old one. walk, meshes, metrics, run and runMeshes are
// unchanged.
// player, 17 November 2026 (claude/product-v3 merged into the work branch; was 1d21136d… there, 966b7d67… here): the two changes
// above together, with the work branch's covered targets giving way (coverTargets) and the face map over product v3's seat, coat,
// stick and look-at. walk, meshes, metrics, run and runMeshes are unchanged.
const GOLDEN = {
  walk: '53cee1ec772b5dd304c7b543f4ab288c982bd7150c8f12ad9c83ce586ce5b9d4',
  meshes: '255aea019dc7ecc0c3e1051141dba295f6b9335d0fa8a623828ad631b9f1f385',
  metrics: 'e3c374c3ee1823073040ff835f9e8a1890c1d9f63effeb72142a517ba8b49d59',
  player: 'fe4c77cff987fe2e6012bafd63fb70f69a067b5e2afc6bab3c31af9f2f327782',
  run: '01e9db1b59d427364f5833422b373cdcce2559588c625c207789bedc45fc6208',
  runMeshes: 'a0cd444b94977a3c408ab65672939ed3bca01192ecfd9adca1bd7d413c721a32',
};
const SCARF0 = () => ({ last: null, vel: null, acc: null, seg: null });   // a fresh scarf state (rig.kin.scarfState())
const clipOf = (name, extra) => R.parseClip(Object.assign({ format: 'longroad-clip', version: 2, name, duration: 2, fade: { in: 0, out: 0 }, entry: { locomotion: 'any' },
  layer: { track: 'gesture' } }, extra));
const KIN = R.createRig(ART, WALKS).kin;

test('rig v2 and the run leave the walk, its meshes and its metrics bit for bit as they were; the version 1 clips play as recorded', () => {
  const h = H.all();
  for (const k of Object.keys(GOLDEN)) assert.strictEqual(h[k], GOLDEN[k], `the ${k} fingerprint changed`);
});

test('standing feet hold exactly through the sway, and no planted foot jumps at the stop\'s or the start\'s hand-over', () => {
  for (const slope of [0, 5]) for (const body of [0, 2]) {
    const p = R.createActionPlayer(ART, WALKS, { slope, body, clips: {}, seed: 3 });
    p.startWalking(0); p.stop();
    let prev = null, mode = null, worstHandOver = 0;
    const stand = [[], []];
    for (let i = 0; i < 240 * 18; i++) {
      if (i === 240 * 14) p.walk();
      const F = p.update(1 / 240), c = F.J.leg.map(l => KIN.contactOf(l, slope)), lift = c.map(q => Math.abs(q.y - q.x * Math.tan(slope * Math.PI / 180)));
      // A foot on the ground in both steps across a change of locomotion (stop -> stand, stand -> start, start -> walk)
      if (prev && F.loco !== mode) for (const k of [0, 1]) if (lift[k] < 1e-9 && prev.lift[k] < 1e-9) worstHandOver = Math.max(worstHandOver, Math.abs(c[k].x - prev.c[k].x) * 240);
      if (F.loco === 'stand') c.forEach((q, k) => stand[k].push(q.x));
      prev = { c, lift }; mode = F.loco;
    }
    assert(stand[0].length > 240 * 7, 'stood for 7 s');
    for (const k of [0, 1]) near((Math.max(...stand[k]) - Math.min(...stand[k])) * 240, 0, 0.1, `${slope}° body ${body}: foot ${k} drifts while standing (px)`);
    assert(worstHandOver < 0.1, `${slope}° body ${body}: a planted foot jumps ${worstHandOver.toFixed(2)} px at a hand-over`);
  }
});

// Backlog 11: the hip-height clamp of the stop and the start, applied in full from their first substep to their last, hopped the
// whole figure 2 to 7 px in one 1/240 s step at each end (1000 to 2000 px/s; the steady walk's own largest is 40 to 75 px/s)
test('the stop and the start do not hop: the hip\'s velocity changes in one step about as much as in the steady walk, no more', () => {
  for (const slope of [0, 5]) for (const body of [0, 2]) {
    const p = R.createActionPlayer(ART, WALKS, { slope, body, clips: {}, seed: 3 });
    p.startWalking(0);
    const hist = [];
    for (let i = 0; i < 240 * 9; i++) {
      if (i === 240 * 2) p.stop();
      if (i === 240 * 5) p.walk();
      const F = p.update(1 / 240);
      hist.push({ loco: F.loco, x: F.J.hip.x, y: F.J.hip.y });
    }
    const worst = { walk: 0, toStand: 0, toWalk: 0 };
    for (let k = 62; k < hist.length; k++) {
      const [a, b, c] = [hist[k - 2], hist[k - 1], hist[k]], d = Math.hypot(c.x - 2 * b.x + a.x, c.y - 2 * b.y + a.y) * 240 * 240;   // px/s
      const g = [a, b, c].every(q => q.loco === 'walk') ? 'walk' : [a, b, c].map(q => q.loco).find(m => m === 'toStand' || m === 'toWalk');
      if (g) worst[g] = Math.max(worst[g], d);
    }
    assert(worst.toStand > 0 && worst.toWalk > 0, `${slope}° body ${body}: no stop or no start`);
    for (const g of ['toStand', 'toWalk']) assert(worst[g] <= 1.25 * worst.walk,
      `${slope}° body ${body}: the hip's velocity changes by ${worst[g].toFixed(0)} px/s in one step in ${g} (the walk's own largest: ${worst.walk.toFixed(0)})`);
  }
});

test('the art set changes only what is drawn: the same joints with the v1 parts and the v2 slots', () => {
  const F = parts => { const p = R.createActionPlayer(ART, WALKS, { slope: 5, clips: H.clipsV1(), seed: 3, parts }); p.startWalking(-4); p.play('scratch_head');
    const out = []; for (let i = 0; i < 30 * 6; i++) out.push(JSON.stringify(H.jointsV1(p.update(1 / 30).J))); return out; };
  assert.deepStrictEqual(F('v2'), F('v1'));
});

test('format version 2: additive keys need version 2, files without them stay version 1, the parser adds none of them', () => {
  const ok = { format: 'longroad-clip', version: 1, name: 'x', duration: 1 }, k1 = [{ t: 0, v: 1 }];
  R.parseClip({ ...ok, version: 2 });
  for (const c of Object.values(H.clipsV1())) assert.strictEqual(R.clipMinVersion(c).version, 1, c.name);
  const uses = [{ swaps: { eye: [{ t: 0, v: 'closed' }] } }, { pins: { foot0: k1 } }, { springs: { scarf: { gravity: 0.5, mix: k1 } } },
    { exit: { next: [{ name: 'a', weight: 2 }, { name: 'b', weight: 1 }] } }, { entry: { posture: 'seated' } }, { exit: { next: null, posture: 'stand' } },
    { order: [{ t: 0, v: 'farHandFront' }] }, { order: [{ t: 0, v: { move: ['hand_far'], after: 'hair' } }] },
    { ik: { look: { space: 'ground', x: k1, y: [{ t: 0, v: 4 }], weight: k1 } } }, { ik: { hand0: { space: 'thigh0', x: k1, y: k1, weight: k1 } } },
    { ik: { hand0: { space: 'root', reach: 'hand', weight: k1 } } }, { ik: { hand1: { space: 'head', rot: k1, weight: k1 } } },
    { bones: { uarm0: { rot: [{ t: 0, v: 0, tout: 30 }, { t: 1, v: 10 }] } } }, { layer: { mode: 'additive', reference: 'stand' }, bones: { head: { rot: k1 } } }];
  for (const u of uses) {
    const c = { ...ok, version: 2, ...u };
    assert.strictEqual(R.clipMinVersion(c).version, 2, JSON.stringify(u));
    R.parseClip(c);
    assert.throws(() => R.parseClip({ ...c, version: 1 }), /set version 2/, JSON.stringify(u));
  }
  const p = R.parseClip(ok);
  assert(!('pins' in p) && !('springs' in p) && !('posture' in p.entry) && !('posture' in p.exit) && !('reference' in p.layer), 'parseClip filled in a version 2 key');
  const v2 = { ...ok, version: 2 };
  for (const bad of [{ swaps: { tail: [{ t: 0, v: 'x' }] } }, { order: [{ t: 0, v: { move: ['wing'], after: 'hair' } }] },
    { order: [{ t: 0, v: { move: ['hand_far'], after: 'hair', before: 'face' } }] }, { pins: { foot0: [{ t: 0, v: 2 }] } }, { pins: { hand0: k1 } },
    { springs: { scarf: { gravity: 2 } } }, { springs: { tail: {} } }, { springs: { farm0: { wind: 1 } } }, { ik: { look: { space: 'head', x: k1, y: k1, weight: k1 } } },
    { ik: { hand0: { space: 'uarm0', weight: k1 } } }, { ik: { hand0: { space: 'root', reach: 'elbow', weight: k1 } } }, { exit: { next: [{ name: 'a', weight: 0 }] } },
    { layer: { reference: 'stand' } }, { entry: { posture: 'lying' } }, { bones: { head: { rot: [{ t: 0, v: 1, tin: 'flat' }] } } }])
    assert.throws(() => R.parseClip({ ...v2, ...bad }), undefined, JSON.stringify(bad));
});

test('per-key slopes: tout leaves a key, tin arrives at one, smooth segments only; absent, the automatic tangent', () => {
  const slope = (keys, t) => (R.sampleKeys(keys, t + 1e-5) - R.sampleKeys(keys, t - 1e-5)) / 2e-5;
  const keys = [{ t: 0, v: 0, tout: 30 }, { t: 1, v: 10, tin: 0 }];
  near((R.sampleKeys(keys, 1e-6) - R.sampleKeys(keys, 0)) / 1e-6, 30, 0.01, 'tout'); near((R.sampleKeys(keys, 1) - R.sampleKeys(keys, 1 - 1e-6)) / 1e-6, 0, 0.01, 'tin');
  const broken = [{ t: 0, v: 0 }, { t: 1, v: 5, tin: 12, tout: -4 }, { t: 2, v: 0 }];
  near(slope(broken, 1 - 1e-3), 12, 0.1, 'arriving'); near(slope(broken, 1 + 1e-3), -4, 0.1, 'leaving');
  const auto = [{ t: 0, v: 0 }, { t: 1, v: 5 }, { t: 2, v: 10 }];
  near(slope(auto, 1), 5, 1e-3, 'automatic at a breakdown'); near(slope([{ t: 0, v: 0, ease: 'linear', tout: 99 }, { t: 1, v: 1 }], 0.5), 1, 1e-6, 'linear ignores slopes');
});

test('rig v2 slots: v1 by default; the v2 set draws the step 2 slots from stand-ins, real art first, optional slots only with art', () => {
  const v1 = R.createRig(ART, WALKS);
  assert.strictEqual(v1.partSet, 'v1'); assert.deepStrictEqual(v1.meshes.map(m => m.name), R.CLIP_PARTS);
  const rig = R.createRig(ART, WALKS, { parts: 'v2' }), by = Object.fromEntries(rig.meshes.map(m => [m.name, m]));
  assert.deepStrictEqual(rig.meshes.map(m => m.name), R.RIG_SLOTS.filter(s => !s.optional).map(s => s.slot));
  // the limbs are her parts with their covered ends filled (the stand-ins' joint fills, tools/art_fill.py); the face is her own part
  assert(by.chest.standIn && by.pelvis.standIn && by.shoulder_near.standIn && by.eye.standIn && by.mouth.standIn && by.thigh_near.standIn && !by.face.standIn);
  assert(ART.images.thigh_near.fill && by.thigh_near.image === 'thigh_near', 'rig v2 draws the joint fill of the near thigh');
  assert.deepStrictEqual(Object.keys(by.hand_near.attachments), ['relaxed', 'open', 'fist', 'scratch', 'hold', 'palm_up']);
  assert.deepStrictEqual(Object.keys(by.hand_far.attachments), ['relaxed', 'open', 'fist', 'scratch']);
  assert.deepStrictEqual(Object.keys(by.eye.attachments), ['open', 'half', 'closed', 'up', 'smile']);
  assert.deepStrictEqual(Object.keys(by.mouth.attachments), ['smile', 'yawn', 'content']);
  assert.strictEqual(by.hand_near.image, 'hand_near', 'the drawn hand (real art) wins over its stand-in copy');
  assert.strictEqual(by.hand_near.attachments.scratch.image, 'hand_near.scratch'); assert.strictEqual(by.scarf_tail.image, 'scarf_tail');
  assert(by.pelvis.wMesh && !by.pelvis.cParam && by.shoe_near.wMesh, 'pelvis blends at the waist without the curve; the shoe keeps its crease');
  // Real art beats a stand-in; the toe split and the props appear with their art (boxes are enough for the rig)
  const art2 = { ...ART, images: { ...ART.images, 'eye.closed': { bbox: [967, 383, 1018, 461] }, toe_near: { bbox: [1150, 1380, 1200, 1456] }, cup: { bbox: [600, 1000, 660, 1060] } } };
  const b2 = Object.fromEntries(R.createRig(art2, WALKS, { parts: 'v2' }).meshes.map(m => [m.name, m]));
  assert(!b2.eye.attachments.closed.standIn && b2.eye.attachments.half.standIn && b2.toe_near && b2.cup && !b2.toe_far);
  assert(!b2.shoe_near.wMesh && b2.shoe_far.wMesh, 'the near shoe turns rigid once its toe is a part; the far shoe keeps its crease');
  // Draw order: the base order, an arrangement by name or object, the v1 arrangement unchanged for the v1 parts
  assert.deepStrictEqual(rig.orderFor('nearArmFront').slice(-7), ['hair', 'uarm_near', 'shoulder_near', 'farm_near', 'hand_near', 'scarf_tail', 'scarf_collar']);
  // (the first PSD's scarf tail is drawn behind the near arm since 9 November 2026: it hangs down the back)
  assert.deepStrictEqual(v1.orderFor(R.CLIP_ORDERS.nearArmFront).slice(-5), ['hair', 'uarm_near', 'farm_near', 'hand_near', 'scarf_collar']);
  assert.deepStrictEqual(v1.baseOrder().slice(10, 14), ['torso', 'scarf_tail', 'hand_near', 'uarm_near']);
  assert.deepStrictEqual(rig.orderFor({ move: ['cup'], before: 'hand_near' }), rig.baseOrder(), 'an absent part is skipped');
  assert.deepStrictEqual(R.orderParts(['a', 'b', 'c', 'd'], [{ move: ['d'], before: 'b' }, { move: ['a'], after: 'c' }]), ['d', 'b', 'c', 'a']);
});

test('swap aliases: v1 clips show on the v2 slots and v2 swaps on the v1 parts', () => {
  assert.deepStrictEqual(R.swapsFor({ features: 'eyesClosed', eye_hi: 'none', hand_near: 'open' }, 'v2'), { eye: 'closed', hand_near: 'open' });
  assert.deepStrictEqual(R.swapsFor({ eye: 'half', mouth: 'yawn', hand_near: 'relaxed', hand_far: 'fist', shoulder_near: 'none' }, 'v1'), { features: 'eyesHalf', eye_hi: 'eyesHalf', hand_far: 'fist' });
  assert.deepStrictEqual(R.swapsFor({ features: 'eyesHalf', eye_hi: 'eyesHalf', hand_near: 'scratch' }, 'v1'), { features: 'eyesHalf', eye_hi: 'eyesHalf', hand_near: 'scratch' });
});

test('attachments swap on their key frames, in either art set\'s names', () => {
  const clip = clipOf('swapper', { swaps: { hand_near: [{ t: 0.5, v: 'scratch' }, { t: 1.5, v: null }], eye: [{ t: 1, v: 'closed' }, { t: 1.25, v: null }] } });
  for (const parts of ['v1', 'v2']) {
    const p = R.createActionPlayer(ART, WALKS, { clips: { swapper: clip }, blinks: false, parts });
    p.startStanding(0); p.play('swapper');
    const runs = [];
    for (let i = 1; i <= 480; i++) { const key = JSON.stringify(p.update(1 / 240).swaps); if (!runs.length || runs[runs.length - 1][0] !== key) runs.push([key, i]); }
    const eyes = parts === 'v2' ? '"eye":"closed"' : '"features":"eyesClosed","eye_hi":"none"';
    const want = [['{}', 1], ['{"hand_near":"scratch"}', 120], [`{"hand_near":"scratch",${eyes}}`, 240], ['{"hand_near":"scratch"}', 300], ['{}', 360]];
    assert.strictEqual(runs.length, want.length, `${parts}: ${JSON.stringify(runs)}`);
    runs.forEach(([k, i], j) => { assert.strictEqual(k, want[j][0], parts); assert(Math.abs(i - want[j][1]) <= 1, `${parts}: ${k} from substep ${i}, wanted ${want[j][1]}`); });
  }
});

test('rig v2 waist: the chest turns rigidly over the pelvis, joined by the short blend', () => {
  const rig = R.createRig(ART, WALKS, { parts: 'v2', posture: 'standing' }), K = rig.kin, C = rig.consts;
  const base = K.decompose(rig.solve('standing', 0, true), 0), J = K.fk({ ...base, 'chest.rot': 35 });
  K.scarf(J, J.chestF, 0, false, SCARF0(), 0); rig.pose(J);
  const along = v => (v.x - C.WAIST.x) * Math.sin(C.REST_CHEST * Math.PI / 180) + (v.y - C.WAIST.y) * Math.cos(C.REST_CHEST * Math.PI / 180);
  for (const name of ['chest', 'pelvis']) {
    const m = rig.meshes.find(x => x.name === name), out = [];
    m.rest.forEach((v, k) => { const d = along(v); if (name === 'chest' ? d > C.Z_WAIST + 0.01 : d < -C.Z_WAIST - 0.01) out.push(k); });
    assert(out.length > 50, `${name}: vertices outside the blend`);
    const P = k => ({ x: m.pos[2 * k], y: m.pos[2 * k + 1] });
    for (let a = 0; a < out.length; a += 7) for (let b = a + 3; b < out.length; b += 11) {
      const r0 = Math.hypot(m.rest[out[a]].x - m.rest[out[b]].x, m.rest[out[a]].y - m.rest[out[b]].y), p0 = Math.hypot(P(out[a]).x - P(out[b]).x, P(out[a]).y - P(out[b]).y);
      near(p0, r0, 2e-5, `${name} moves rigidly outside the blend`);
    }
  }
});

test('rig v2 shoulder cap: turns with the chest plus half of the upper arm\'s turn against it', () => {
  const rig = R.createRig(ART, WALKS, { parts: 'v2', posture: 'standing' }), K = rig.kin, C = rig.consts;
  const base = K.decompose(rig.solve('standing', 0, true), 0), s = K.ARM[0].s;
  for (const [ua, ch] of [[C.REST_UARM0, 0], [4, 0], [90, 5], [182, -7], [205, 2.5], [-40, 0]]) {
    const J = K.fk({ ...base, 'uarm0.rot': ua, 'chest.rot': ch }); K.scarf(J, J.chestF, 0, false, SCARF0(), 0);
    const B = rig.pose(J), a = B.cap0(s.x, s.y), b = B.cap0(s.x + 1, s.y), turn = Math.atan2(b[1] - a[1], b[0] - a[0]) * 180 / Math.PI;
    const chest = K.angUp(J.spineMid, J.neck);
    near(K.wrapD(turn - (-(chest - C.REST_CHEST) + 0.5 * (ua - C.REST_UARM0))), 0, 1e-6, `cap at upper arm ${ua}`);
    near(Math.hypot(a[0] - J.arm[0].shoulder.x, a[1] - J.arm[0].shoulder.y), 0, 1e-9, 'the cap sits on the shoulder');
  }
});

// A clip's pose with the player's static evaluation (the editor's), over the still stand
const still = (clip, t, parts) => R.createActionPlayer(ART, WALKS, { clips: {}, parts: parts || 'v2' }).evalStatic(clip, t);
const gazeErr = (K, J, T) => { const E = K.eyeAt(J.headBase, J.headAngle); return K.wrapD(Math.atan2(T.y - E.y, T.x - E.x) * 180 / Math.PI - K.gazeOf(J.headAngle)); };

test('look-at: the gaze reaches a target within the head\'s range; above it the eyes look up (eye.up); behind the face it fades', () => {
  const look = (x, y, extra) => clipOf('look', { ik: { look: Object.assign({ space: 'root', x: [{ t: 0, v: x }], y: [{ t: 0, v: y }], weight: [{ t: 0, v: 1 }] }, extra || {}) } });
  for (const [x, y] of [[2.5, 5], [3, 4.2], [3, 2.5], [1.2, 6], [5, 1.5]]) {
    const o = still(look(x, y), 1);
    assert(Math.abs(gazeErr(KIN, o.J, { x, y })) < 0.3, `gaze misses (${x}, ${y}) by ${gazeErr(KIN, o.J, { x, y }).toFixed(2)}°`);
    assert(!('eye' in o.swaps), 'eyes stay open within reach');
  }
  const high = still(look(0.6, 9), 1);
  assert(high.look.error > 8 && high.swaps.eye === 'up', `a target overhead: error ${high.look.error}, eye ${high.swaps.eye}`);
  assert(!('eye' in still(look(0.6, 9, { eyes: false }), 1).swaps), 'eyes: false keeps the eyes');
  const behind = still(look(-3, 4.2), 1), plain = still(clipOf('none', {}), 1);
  near(behind.J.headAngle, plain.J.headAngle, 1e-9, 'a target behind the face does not turn the head');
  // In the player, over time: the gaze holds on the target through breathing and follow-through
  const p = R.createActionPlayer(ART, WALKS, { clips: { look: look(2.5, 5.2) }, parts: 'v2', blinks: false });
  p.startStanding(0); p.play('look');
  let F; for (let i = 0; i < 45; i++) F = p.update(1 / 30);   // 1.5 s into the 2 s clip
  assert(Math.abs(gazeErr(KIN, F.J, F.look.target)) < 0.3 && F.look.weight === 1, `player gaze error ${gazeErr(KIN, F.J, F.look.target)}`);
});

test('hand IK in bone spaces: the hand lands at an offset on another bone (reach: hand); rot sets its angle there; fold its elbow', () => {
  for (const [space, x, y] of [['thigh0', 0.18, 0.15], ['head', -0.1, 0.95], ['pelvis', 0.3, 0.4]]) {
    const c = clipOf('reach', { ik: { hand0: { space, reach: 'hand', x: [{ t: 0, v: x }], y: [{ t: 0, v: y }], weight: [{ t: 0, v: 1 }] } } });
    const o = still(c, 1), T = KIN.inFrame(KIN.boneFrame(space, o.J), x, y), h = o.J.arm[0].hand;
    assert(Math.hypot(h.x - T.x, h.y - T.y) * 240 < 1, `${space}: the hand misses by ${(Math.hypot(h.x - T.x, h.y - T.y) * 240).toFixed(2)} px`);
  }
  // fold fixes the elbow's side, whatever the FK pose suggests
  for (const fold of ['forward', 'back']) for (const farm of [-40, 40]) {
    const c = clipOf('fold', { bones: { uarm0: { rot: [{ t: 0, v: 180 }] }, farm0: { rot: [{ t: 0, v: farm }] } }, layer: { track: 'gesture', mask: { uarm0: 1, farm0: 1 } },
      ik: { hand0: { space: 'head', fold, x: [{ t: 0, v: -0.3 }], y: [{ t: 0, v: 0.9 }], weight: [{ t: 0, v: 1 }] } } });
    const A = still(c, 1).J.arm[0], cr = (A.elbow.x - A.shoulder.x) * (A.wrist.y - A.elbow.y) - (A.elbow.y - A.shoulder.y) * (A.wrist.x - A.elbow.x);
    assert.strictEqual(cr > 0, fold === 'forward', `fold ${fold} with the FK forearm at ${farm}`);
  }
  for (const thigh of [18, 90]) {
    const c = clipOf('rot', { bones: { thigh0: { rot: [{ t: 0, v: thigh }] } }, layer: { track: 'gesture', mask: { thigh0: 1 } },
      ik: { hand0: { space: 'thigh0', reach: 'hand', x: [{ t: 0, v: 0.2 }], y: [{ t: 0, v: 0.3 }], rot: [{ t: 0, v: -20 }], weight: [{ t: 0, v: 1 }] } } });
    const o = still(c, 1), A = o.J.arm[0];
    near(KIN.wrapD(KIN.angDown(A.wrist, A.hand) - (-20 + KIN.boneTurn('thigh0', o.J))), 0, 1e-6, `hand angle on a thigh at ${thigh}°`);
  }
});

test('foot locks per clip (pins) replace the stand\'s automatic pin', () => {
  const mk = pins => clipOf('lean', Object.assign({ bones: { hip: { x: [{ t: 0, v: 0.3 }] } }, layer: { track: 'body', mask: { hip: 1 } } }, pins ? { pins } : {}));
  const x = (o, i) => KIN.contactOf(o.J.leg[i], 0).x;
  const pinned = still(mk(null), 1), free = still(mk({ foot0: [{ t: 0, v: 0 }] }), 1), stand = still(clipOf('none', {}), 1);
  near(x(pinned, 0), x(stand, 0), 1e-9, 'a pinned foot stays'); near(x(free, 1), x(stand, 1), 1e-9, 'the other foot stays');
  assert(x(free, 0) - x(stand, 0) > 0.2, 'an unlocked foot moves with the hip');
});

test('springs: per clip and global, deterministic; the scarf hangs (gravity 0: as painted); the hair still unless a mix asks', () => {
  const calm = clipOf('calm', { duration: 3, springs: { scarf: { gravity: 1, wind: 0 }, farm0: { stiffness: 1.5, mix: [{ t: 0, v: 0.5 }] } } });
  const run = (o, clip) => { const p = R.createActionPlayer(ART, WALKS, Object.assign({ clips: { calm }, slope: 5, seed: 9 }, o)); p.startWalking(0); if (clip) p.play('calm');
    const out = []; for (let i = 0; i < 90; i++) { const F = p.update(1 / 30); out.push(JSON.stringify([F.J.tail, F.J.hairRot, F.J.tuftRot, F.J.arm[0].wrist])); } return out; };
  assert.deepStrictEqual(run({}, true), run({}, true), 'not deterministic');
  assert.notDeepStrictEqual(run({}, true), run({}, false), 'clip springs changed nothing');
  // (9 November 2026: the hair and the tufts move rigidly with the head, mix 0; a mix above 0 brings their follow-through back)
  assert.deepStrictEqual(run({ springs: { hair: { stiffness: 4 } } }, false), run({}, false), 'the hair moved without a mix');
  assert.notDeepStrictEqual(run({ springs: { hair: { mix: 1 } } }, false), run({}, false), 'global springs changed nothing');
  for (const line of run({}, true)) { const [, hair, tufts] = JSON.parse(line); assert(hair === 0 && tufts[0] === 0 && tufts[1] === 0, 'the hair turned against the head'); }
  const trailOf = a => -a * 180 / Math.PI - 90;
  const p = R.createActionPlayer(ART, WALKS, { clips: { calm }, slope: 0 }); p.startStanding(0); p.play('calm');
  let F; for (let i = 0; i < 60; i++) F = p.update(1 / 30);
  for (const a of F.J.tailAng) assert(trailOf(a) >= 0 && trailOf(a) <= 30, `the scarf's tail rests on the back (${trailOf(a).toFixed(1)}° from straight down)`);
  assert.strictEqual(F.springs.scarf.gravity, 1); assert.deepStrictEqual(p.springs().scarf, R.SPRING_DEFAULTS.scarf);
  // gravity 0: the painted tail, turning with the chest (about 60° back from straight down when the chest stands as drawn)
  const q = R.createActionPlayer(ART, WALKS, { slope: 0, springs: { scarf: { gravity: 0 } } }); q.startStanding(0);
  for (let i = 0; i < 60; i++) F = q.update(1 / 30);
  for (const a of F.J.tailAng) assert(trailOf(a) > 40 && trailOf(a) < 75, `gravity 0 keeps the painted direction (${trailOf(a).toFixed(1)}°)`);
});

test('weighted exit.next is drawn from the seed: the same seed, the same pick; the weights show over many seeds', () => {
  const clips = { a: clipOf('a', { duration: 0.5, exit: { next: [{ name: 'b', weight: 3 }, { name: 'c', weight: 1 }] } }), b: clipOf('b', { duration: 0.5 }), c: clipOf('c', { duration: 0.5 }) };
  const pick = seed => { const p = R.createActionPlayer(ART, WALKS, { clips, seed }); p.startStanding(0); p.play('a');
    for (let i = 0; i < 40; i++) for (const e of p.update(1 / 30).events) if (e.name === 'clipStart' && e.source !== 'a') return e.source; return null; };
  assert.strictEqual(pick(5), pick(5));
  const n = { b: 0, c: 0 }; for (let s = 1; s <= 200; s++) n[pick(s)]++;
  assert(n.b > 120 && n.c > 25, JSON.stringify(n));
});

test('additive clips with a reference add their difference from it (start or stand)', () => {
  const stand = still(clipOf('none', {}), 0).P;
  const add = reference => clipOf('nod', { layer: { track: 'gesture', mode: 'additive', reference }, bones: { head: { rot: [{ t: 0, v: 10 }, { t: 1, v: 25 }] } } });
  near(still(add('start'), 0).P['head.rot'], stand['head.rot'], 1e-9, 'start: nothing at the first key');
  near(still(add('start'), 1).P['head.rot'], stand['head.rot'] + 15, 1e-9, 'start: the difference');
  near(still(add('stand'), 1).P['head.rot'], 25, 1e-9, 'stand: absolute keys');
});

test('the clips play to the end on both art sets with no foot slip while standing', () => {
  for (const parts of ['v1', 'v2']) for (const name of ['sit_down', 'scratch_head', 'stretch']) {
    const p = R.createActionPlayer(ART, WALKS, { slope: 5, clips: CLIPS, seed: 2, parts });
    p.startWalking(-4); p.play(name);
    const xs = [[], []]; let releaseAt = null, i = 0;
    for (; i < 30 * 20; i++) {
      const F = p.update(1 / 30);
      for (const e of F.events) if (e.name === 'clipStart' && CLIPS[e.source].loop) releaseAt = i + 30;
      if (releaseAt === i) p.release();
      if (F.loco === 'stand') F.J.leg.forEach((l, k) => xs[k].push(KIN.contactOf(l, 5).x));
      if (!p.busy() && F.loco === 'stand' && i > 60) break;
    }
    assert(!p.busy(), `${name} (${parts}) never finished`);
    for (const k of [0, 1]) near((Math.max(...xs[k]) - Math.min(...xs[k])) * 240, 0, 0.5, `${name} (${parts}): foot ${k} slides while standing (px)`);
  }
});

test('the motion lints catch what they look for (clip_check.js lintClip)', () => {
  const { lintClip } = require('./clip_check.js');
  const k = (t, v, e) => Object.assign({ t, v }, e ? { ease: e } : {});
  const base = { format: 'longroad-clip', version: 2, duration: 2, fade: { in: 0.2, out: 0.2 } };
  const bad = {
    attach: { ...base, name: 'attach', layer: { track: 'gesture' }, entry: { locomotion: 'any' }, swaps: { eye: [k(0.5, 'wink')] } },
    sink: { ...base, name: 'sink', bones: { hip: { y: [k(0, 2.08), k(1, 1.5)] }, thigh0: { rot: [k(0, 18)] }, shin0: { rot: [k(0, 24)] }, thigh1: { rot: [k(0, 10)] }, shin1: { rot: [k(0, 26)] } } },
    lunge: { ...base, name: 'lunge', bones: { hip: { x: [k(0, 0), k(1, 0.9)] } } },
    seam: { ...base, name: 'seam', exit: { next: 'stood', posture: 'seated' } },
    stood: { ...base, name: 'stood', entry: { locomotion: 'stand', posture: 'stand' } },
    looped: { ...base, name: 'looped', loop: { start: 0, end: 2 }, bones: { head: { rot: [k(0, -3), k(2, 12)] } } },
    jolt: { ...base, name: 'jolt', bones: { head: { rot: [k(0, -3, 'hold'), k(1, 70)] } } },
    glide: { ...base, version: 3, name: 'glide', ik: { footBack: { space: 'ground', relative: true, x: [k(0.2, 0), k(1.2, 0.3)], weight: [k(0, 1)] } } },
  };
  const clips = Object.fromEntries(Object.entries(bad).map(([n, c]) => [n, R.parseClip(c)]));
  const L = n => lintClip(n, clips, ART, WALKS);
  assert(L('attach').errors.some(e => /unknown attachment eye: "wink"/.test(e)), 'unknown attachment');
  assert(L('sink').errors.some(e => /below the ground/.test(e)), 'feet below the ground');
  const lunge = L('lunge');
  assert(lunge.errors.some(e => /short of its target/.test(e)) && lunge.errors.some(e => /planted foot \d slides/.test(e)), `reach and slide: ${lunge.errors}`);
  assert(L('seam').errors.some(e => /ends seated but stood starts stand/.test(e)), 'posture seam');
  assert(L('looped').warnings.some(e => /loop seam: head.rot/.test(e)), 'loop seam');
  const jolt = L('jolt');
  assert(jolt.warnings.some(e => /velocity kink/.test(e)) && jolt.warnings.some(e => /head.rot reaches 70°/.test(e)), `kink and joint limit: ${jolt.warnings}`);
  assert(L('glide').errors.some(e => /foot \d slides [\d.]+ px along the ground/.test(e)), `a foot dragged along the ground: ${L('glide').errors}`);
  for (const n of ['sit_down', 'sit_idle', 'stand_up', 'scratch_head', 'stretch']) assert.deepStrictEqual(lintClip(n, Object.fromEntries(Object.entries(CLIPS).map(([a, c]) => [a, R.parseClip(c)])), ART, WALKS).errors, [], n);
});

test('joint limits: a thigh is limited as the hip (against the pelvis), so lying and hugging the knees lint clean', () => {
  const { lintClip } = require('./clip_check.js');
  near(R.jointAngle({ 'thigh0.rot': 88, 'pelvis.rot': -88 }, 'thigh0.rot'), 0, 1e-12, 'lying on the back: the hip straight');
  near(R.jointAngle({ 'thigh1.rot': 141, 'pelvis.rot': 14 }, 'thigh1.rot'), 155, 1e-12, 'hugging the knees');
  near(R.jointAngle({ 'chest.rot': 12, 'pelvis.rot': 30 }, 'chest.rot'), 12, 1e-12, 'other joints are their own channel');
  // Every catalogue pose held as a one-second clip (as the editor's pose library or motion.js pose key it) is within the limits
  const poses = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', 'poses.json'), 'utf8')).poses;
  const hold = (name, P) => {
    const bones = {};
    for (const [ch, v] of Object.entries(P)) { const [b, k] = ch.split('.'); if (b !== 'root') (bones[b] = bones[b] || {})[k] = [{ t: 0, v }]; }
    return R.parseClip({ format: 'longroad-clip', version: 1, name, duration: 1, bones });
  };
  const limitWarnings = (name, P) => lintClip(name, { [name]: hold(name, P) }, ART, WALKS).warnings.filter(w => /outside the joint/.test(w));
  for (const p of poses.filter(q => /lie_|hug_knees|sit_ground/.test(q.name))) assert.deepStrictEqual(limitWarnings(p.name, p.P), [], p.name);
  // A hip folded past 160 degrees warns, with the thigh named as the hip
  const ground = poses.find(q => q.name === 'ground_hug_knees').P, folded = limitWarnings('folded', { ...ground, 'pelvis.rot': ground['pelvis.rot'] + 30 });
  assert(folded.some(w => /thigh0\.rot \(the hip: the thigh against the pelvis\) reaches 18\d/.test(w)), `a hip past its limit: ${folded}`);
});

test('a hand target lands the palm (reach "hand", 0.2 past the wrist); the lints see the drawn fingers, which reach HAND_TIP', () => {
  const { lintClip } = require('./clip_check.js');
  const rig = R.createRig(ART, WALKS), C = rig.consts;
  near(C.HAND, 0.2, 1e-12, 'the hand point'); near(C.HAND_TIP[0], 0.468, 0.001, 'the drawn near hand'); near(C.HAND_TIP[1], 0.438, 0.001, 'the drawn far hand');
  const J = rig.kin.fk(rig.kin.decompose(rig.solve('standing', 0, true), 0)), tip = rig.kin.handTip(J, 0), A = J.arm[0];
  near(Math.hypot(tip.x - A.wrist.x, tip.y - A.wrist.y), C.HAND_TIP[0], 1e-12, 'the fingertips along the hand');
  // A palm put on the ground leaves the drawn fingers in it: a warning (an error is the palm itself under the ground)
  const k = (t, v) => ({ t, v });
  const reach = y => R.parseClip({ format: 'longroad-clip', version: 2, name: 'reach', duration: 2.4, fade: { in: 0.2, out: 0.2 },
    layer: { track: 'body', mask: { hip: 1, pelvis: 1, chest: 1, neck: 1, head: 1, uarm0: 1, farm0: 1, hand0: 1 } },
    bones: { hip: { y: [k(0, 2.08), k(0.8, 1), k(1.6, 1), k(2.4, 2.08)] }, pelvis: { rot: [k(0, 0), k(0.8, 60), k(1.6, 60), k(2.4, 0)] }, chest: { rot: [k(0, 0), k(0.8, 20), k(1.6, 20), k(2.4, 0)] } },
    ik: { hand0: { space: 'root', reach: 'hand', fold: 'forward', x: [k(0, 0.55)], y: [k(0, y)], weight: [k(0, 0), k(0.8, 1), k(1.6, 1), k(2.4, 0)] } } });
  const fingers = y => lintClip('reach', { reach: reach(y) }, ART, WALKS).warnings.filter(w => /drawn fingers/.test(w));
  assert(fingers(0.05).some(w => /hand 0's drawn fingers go [4-6]\d\.\d+ px into the ground/.test(w)), `the palm on the ground: ${fingers(0.05)}`);
  assert.deepStrictEqual(fingers(0.05 + C.HAND_TIP[0] - C.HAND), [], 'the fingertips on the ground');
});

test('cut fades a track out now, even a clip without a loop before its canInterrupt; play(..., { cut }) ends a gesture', () => {
  const long = clipOf('long', { duration: 6, layer: { track: 'body' }, entry: { locomotion: 'stand' }, fade: { in: 0.2, out: 0.2 },
    exit: { next: 'after' }, bones: { head: { rot: [{ t: 0, v: 10 }] } }, events: [{ t: 5, name: 'canInterrupt' }] });
  const after = clipOf('after', { layer: { track: 'body' } });
  const wave = clipOf('wave', { duration: 6, bones: { uarm0: { rot: [{ t: 0, v: 120 }] } } });
  const p = R.createActionPlayer(ART, WALKS, { clips: { long, after, wave } });
  p.startStanding(0); p.play('long');
  for (let i = 0; i < 30; i++) p.update(1 / 30);
  p.cut('body', 0.25);
  const ev = p.update(1 / 30).events;
  assert(ev.some(e => e.name === 'clipEnd' && e.source === 'long' && e.data && e.data.cut), 'a clipEnd for the cut');
  for (let i = 0; i < 12; i++) p.update(1 / 30);
  assert(!p.busy(), `still playing: ${JSON.stringify(p.tracks())}`);
  // A body clip with cut: ['gesture'] fades the gesture out as it fades in
  p.play('wave');
  for (let i = 0; i < 15; i++) p.update(1 / 30);
  assert.strictEqual(p.tracks().gesture.length, 1);
  p.play('long', { cut: ['gesture'] });
  let F; for (let i = 0; i < 15; i++) F = p.update(1 / 30);
  assert.strictEqual(p.tracks().gesture.length, 0, 'the gesture was not cut');
  assert.strictEqual(p.tracks().body[0].name, 'long');
});

test('reset returns the player to its first state: the same frames as a new player', () => {
  const go = p => { p.startWalking(-4); p.play('scratch_head'); const out = []; for (let i = 0; i < 30 * 5; i++) { const F = p.update(1 / 30); out.push(JSON.stringify([H.jointsV1(F.J), F.swaps, F.events])); } return out; };
  const fresh = go(R.createActionPlayer(ART, WALKS, { slope: 5, clips: CLIPS, seed: 4 }));
  const p = R.createActionPlayer(ART, WALKS, { slope: 5, clips: CLIPS, seed: 4 });
  go(p); p.play('stretch'); for (let i = 0; i < 20; i++) p.update(1 / 30);
  p.reset();
  assert.deepStrictEqual(go(p), fresh);
});

// ---------- Format version 3: feet by stance, relative foot targets, the hand-over to the stand ----------
const v3 = (name, extra) => R.parseClip(Object.assign({ format: 'longroad-clip', version: 3, name, duration: 2, fade: { in: 0.2, out: 0.3 } }, extra));
const feetOf = (F, slope) => F.J.leg.map(l => KIN.contactOf(l, slope));
const onGround = (q, slope) => Math.abs(q.y - q.x * Math.tan(slope * Math.PI / 180)) < 1e-6;
// A step forward: the back foot lifts, steps 0.6 ahead (to 0.08 ahead of the new hip) and lands; the root follows by 0.3, so the
// old front foot ends 0.22 behind it: where the stand holds its feet (STAND_FEET)
// (its keys hold still through the 0.2 s fade in: blending a moving target's angles in would miss it)
const STEP = () => v3('step', { duration: 1.7, layer: { track: 'body', mask: { root: 1 } },
  bones: { root: { x: [{ t: 0, v: 0 }, { t: 0.25, v: 0 }, { t: 0.4, v: -0.02 }, { t: 1.1, v: 0.3 }] } },
  ik: { footBack: { space: 'ground', relative: true, x: [{ t: 0, v: 0 }, { t: 0.4, v: 0 }, { t: 0.9, v: 0.6 }],
    y: [{ t: 0, v: 0 }, { t: 0.4, v: 0 }, { t: 0.65, v: 0.08 }, { t: 0.95, v: 0 }],
    roll: [{ t: 0, v: 0 }, { t: 0.25, v: 0 }, { t: 0.4, v: -15 }, { t: 0.7, v: 5 }, { t: 0.95, v: 0 }], weight: [{ t: 0, v: 1 }] } } });

test('format version 3: feet by stance and relative targets need version 3; a clip names its feet by side or by stance', () => {
  const ok = { format: 'longroad-clip', version: 3, name: 'x', duration: 1 }, k1 = [{ t: 0, v: 1 }];
  const uses = [{ ik: { footBack: { space: 'ground', weight: k1 } } }, { ik: { foot0: { space: 'root', relative: true, x: k1, weight: k1 } } },
    { pins: { footFront: k1 } }, { ik: { footFront: { space: 'seat', relative: false, weight: k1 } } }];
  for (const u of uses) {
    const c = { ...ok, ...u };
    assert.strictEqual(R.clipMinVersion(c).version, 3, JSON.stringify(u));
    assert(R.clipMinVersion(c).byVersion[3].length > 0);
    R.parseClip(c);
    for (const v of [1, 2]) assert.throws(() => R.parseClip({ ...c, version: v }), /set version 3/, `version ${v}: ${JSON.stringify(u)}`);
  }
  assert.strictEqual(R.clipMinVersion({ ...ok, pins: { foot0: k1 } }).version, 2, 'a version 2 key alone needs version 2');
  R.parseClip({ ...ok, pins: { foot0: k1 } });   // a version 3 file may use version 2 keys
  for (const bad of [{ ik: { foot0: { space: 'ground', weight: k1 }, footBack: { space: 'ground', weight: k1 } } },
    { ik: { footFront: { space: 'ground', weight: k1 } }, pins: { foot1: k1 } }, { ik: { hand0: { space: 'root', relative: true, weight: k1 } } },
    { ik: { foot0: { space: 'ground', relative: 'yes', weight: k1 } } }, { pins: { footSide: k1 } }, { ik: { footFront: { space: 'head', weight: k1 } } }])
    assert.throws(() => R.parseClip({ ...ok, ...bad }), undefined, JSON.stringify(bad));
  assert.throws(() => R.parseClip({ ...ok, version: 6 }), /versions 1 to 5/);
  for (const c of Object.values(H.clipsV1())) { const pc = R.parseClip(c); assert.strictEqual(R.stanceClip(pc, 1), pc, `${c.name}: a clip without stance names plays as it is`); }
});

test('a relative foot target starts where the foot stands and moves it by its offsets, from either stand, on 0° and 5°', () => {
  const lift = v3('lift', { ik: { footBack: { space: 'ground', relative: true, x: [{ t: 0, v: 0 }, { t: 1, v: 0.4 }],
    y: [{ t: 0, v: 0 }, { t: 0.5, v: 0.1 }, { t: 1, v: 0.02 }], roll: [{ t: 0, v: 0 }, { t: 1, v: 6 }], weight: [{ t: 0, v: 1 }] } } });
  for (const slope of [0, 5]) for (const front of [0, 1]) {
    const p = R.createActionPlayer(ART, WALKS, { slope, clips: { lift }, seed: 1 });
    p.startStanding(0, front);
    const before = feetOf(p.update(1 / 240), slope), back = 1 - front;
    p.play('lift');
    let F = p.update(1 / 240);
    assert.strictEqual(p.tracks().body[0].front, front, 'footFront is the stand\'s front foot');
    near(Math.hypot(feetOf(F, slope)[back].x - before[back].x, feetOf(F, slope)[back].y - before[back].y) * 240, 0, 1e-6, `${slope}° front ${front}: the foot is pulled at the start (px)`);
    for (let i = 1; i < 240; i++) F = p.update(1 / 240);   // the clip's t = 1
    const c = feetOf(F, slope);
    near(c[back].x, before[back].x + 0.4, 1e-6, 'x moved by its offset');
    near(c[back].y - c[back].x * Math.tan(slope * Math.PI / 180), 0.02, 1e-6, 'y: the offset above the ground at the new x');
    near(c[back].roll, 6, 1e-6, 'roll'); near(c[front].x, before[front].x, 1e-9, 'the front foot stays');
    assert(F.J.leg[back].miss * 240 < 2, `misses by ${F.J.leg[back].miss * 240} px`);
  }
  // The editor's static evaluation resolves footBack over its still stand (front 0 by default, or s.front)
  const P = R.createActionPlayer(ART, WALKS, { clips: {} });
  for (const front of [0, 1]) {
    const o0 = P.evalStatic(lift, 0, { front }), o1 = P.evalStatic(lift, 1, { front }), b = 1 - front;
    near(KIN.contactOf(o1.J.leg[b], 0).x - KIN.contactOf(o0.J.leg[b], 0).x, 0.4, 1e-6, `static, front ${front}`);
  }
});

test('a step hands over to the stand with the new front foot: no foot on the ground moves, the walk starts from the new stand', () => {
  for (const slope of [0, 5]) for (const front of [0, 1]) {
    const p = R.createActionPlayer(ART, WALKS, { slope, clips: { step: STEP() }, seed: 2 });
    p.startStanding(0, front); p.play('step');
    let prev = null, worst = 0, worstMiss = 0, walked = false;
    for (let i = 0; i < 240 * 5; i++) {
      if (i === 240 * 3) { assert(!p.busy() && p.loco === 'stand', 'the step did not finish'); p.walk(); }
      const F = p.update(1 / 240), c = feetOf(F, slope);
      if (i === 240 * 3 - 1) {
        // the stand's feet: the stepped foot in front, 0.30 apart, the root moved 0.3
        near(c[1 - front].x - c[front].x, 0.3, 1e-9, `${slope}° front ${front}: the stepped foot leads`);
        near(p.root, 0.3, 1e-9, 'root');
      }
      if (prev) for (const k of [0, 1]) if (onGround(c[k], slope) && onGround(prev[k], slope)) worst = Math.max(worst, Math.abs(c[k].x - prev[k].x) * 240);
      worstMiss = Math.max(worstMiss, ...F.J.leg.map(l => l.miss * 240));
      if (F.loco === 'walk') walked = true;
      prev = c;
    }
    assert(walked, 'did not walk on');
    assert(worst < 0.05, `${slope}° front ${front}: a foot on the ground moves ${worst.toFixed(3)} px in a step`);
    assert(worstMiss < 2, `${slope}° front ${front}: a foot misses by ${worstMiss.toFixed(2)} px`);
  }
});

test('an additive clip hands nothing to the stand: its root offset fades out over the planted feet', () => {
  // t_nod of tools/figure-rig/export_clip_poses.js: additive from its start, root.x 0.5 -> 0.55 (before: a 12 px jump of the stand's feet)
  const nod = R.parseClip({ format: 'longroad-clip', version: 2, name: 'nod_root', duration: 1.2, layer: { track: 'gesture', mode: 'additive', reference: 'start' },
    fade: { in: 0.15, out: 0.2 }, bones: { neck: { rot: [{ t: 0, v: 2 }, { t: 0.5, v: 12 }, { t: 1.2, v: 2 }] }, root: { x: [{ t: 0, v: 0.5 }, { t: 1.2, v: 0.55 }] } } });
  for (const slope of [0, 5]) {
    const p = R.createActionPlayer(ART, WALKS, { slope, clips: { nod_root: nod }, seed: 2 });
    p.startStanding(0, 0);
    const root0 = (p.update(1 / 240), p.root);
    p.play('nod_root');
    let prev = null, worst = 0, peak = 0;
    for (let i = 0; i < 240 * 2; i++) {
      const F = p.update(1 / 240), c = feetOf(F, slope);
      if (prev) for (const k of [0, 1]) worst = Math.max(worst, Math.hypot(c[k].x - prev[k].x, c[k].y - prev[k].y) * 240);
      peak = Math.max(peak, p.root - root0);
      prev = c;
    }
    assert(!p.busy(), 'still playing');
    assert(worst < 0.01, `${slope}°: a planted foot moves ${worst.toFixed(3)} px in a step`);
    assert(peak > 0.04, 'the clip moved the root'); near(p.root, root0, 1e-12, 'the root comes back with the fade out');
  }
});

test('the version 3 clips move a foot from either stand, on 0° and 5°: no miss, no foot gliding on the ground, steps hand over', () => {
  // kick_stone, step_back, step_forward, shift_weight from a stand; sit_stretch_legs from sit_idle (sit_down first), as the app plays them;
  // the ground seat's sit_ground_down and sit_ground_up (9 November 2026) as the chain from the stand to the stand, a second on the seat
  const V3 = Object.keys(CLIPS).filter(n => R.clipMinVersion(CLIPS[n]).version === 3);
  assert.deepStrictEqual(V3.sort(), ['kick_stone', 'shift_weight', 'sit_ground_down', 'sit_ground_up', 'sit_stretch_legs', 'step_back', 'step_forward']);
  for (const name of V3) for (const slope of [0, 5]) for (const front of [0, 1]) {
    const p = R.createActionPlayer(ART, WALKS, { slope, clips: CLIPS, seed: 5 }), ground = name.startsWith('sit_ground_');
    const seated = !ground && CLIPS[name].entry.posture === 'seated';
    p.startStanding(0, front);
    p.play(ground ? 'sit_ground_down' : seated ? 'sit_down' : name);
    const tan = Math.tan(slope * Math.PI / 180), what = `${name} ${slope}° front ${front}`;
    let prev = null, glide = [0, 0], worstMiss = 0, played = false, loops = 0, releaseAt = null;
    for (let i = 0; i < 240 * 16 && !(played && !p.busy()); i++) {
      const F = p.update(1 / 240), c = feetOf(F, slope);
      if (releaseAt !== null && i >= releaseAt) { p.release(); releaseAt = null; }
      for (const e of F.events) {
        if (e.name === 'clipStart' && e.source === name) played = true;
        if (ground && e.name === 'clipStart' && e.source === 'sit_ground_idle') releaseAt = i + 240;
        if (e.name === 'loopStart' && e.source === 'sit_idle' && ++loops === 1 && !played) p.play(name);
        if (e.name === 'loopStart' && e.source === 'sit_idle' && played) p.release();
      }
      worstMiss = Math.max(worstMiss, ...F.J.leg.map(l => l.miss * 240));
      // A foot touching the ground (its flat-heel point on it) must not move along it
      if (prev) for (const k of [0, 1]) {
        const on = q => Math.abs(q.y - q.x * tan) * 240 < 0.25;
        glide[k] = on(c[k]) && on(prev[k]) ? glide[k] + Math.abs(c[k].x - prev[k].x) * 240 : 0;
        assert(glide[k] < 0.5, `${what}: foot ${k} glides ${glide[k].toFixed(2)} px along the ground`);
      }
      prev = c;
    }
    assert(played && !p.busy(), `${what}: did not play to the end`);
    assert(worstMiss < 2, `${what}: a foot misses by ${worstMiss.toFixed(2)} px`);
    // After a step the stand stands under the feet: the stepped foot in front (forward) or behind (back), 0.30 apart
    const c = prev;
    if (name.startsWith('step_')) {
      const stepped = name === 'step_forward' ? 1 - front : front, other = 1 - stepped, sign = name === 'step_forward' ? 1 : -1;
      near(sign * (c[stepped].x - c[other].x), 0.3, 1e-9, `${what}: feet 0.30 apart, the stepped foot ${name === 'step_forward' ? 'in front' : 'behind'}`);
      near(p.root, sign * 0.5, 1e-9, `${what}: the root`);
    } else near(Math.abs(c[0].x - c[1].x), 0.3, 1e-9, `${what}: the feet back where they stood`);
  }
});

test('format version 4: a cyclic loop shares one tangent across its seam; other clips sample as before', () => {
  const k = [{ t: 0, v: 0 }, { t: 0.5, v: 4 }, { t: 1.5, v: -4 }, { t: 2, v: 0 }], seam = { start: 0, end: 2, cyclic: true };
  // across the wrap: from -4 at 1.5 through 0 to 4 at 0.5: (4 - -4) / (0.5 + 0.5) = 8; the inner keys keep their tangents
  near(R.keyTangent(k, 0, seam), 8, 1e-12, 'seam start'); near(R.keyTangent(k, 3, seam), 8, 1e-12, 'seam end');
  assert(R.keyTangent(k, 0) === 0 && R.keyTangent(k, 3) === 0 && R.keyTangent(k, 1, seam) === R.keyTangent(k, 1));
  const h = 1e-6, at = t => R.sampleKeys(k, t, seam);
  near((at(2) - at(2 - h)) / h, (at(h) - at(0)) / h, 1e-4, 'the slope arriving at the end leaves the start');
  assert.strictEqual(R.keyTangent([{ t: 0, v: 0 }, { t: 1, v: 3 }, { t: 2, v: 0 }], 0, seam), 0, 'a turning point across the seam stays flat');
  for (let t = 0; t <= 2; t += 0.01) assert.strictEqual(R.sampleKeys(k, t), R.sampleKeys(k, t, null), 'no seam: as before');
  // the format: loop.cyclic needs version 4 and a boolean
  const ok = { format: 'longroad-clip', version: 4, name: 'sway', duration: 2, loop: { start: 0, end: 2, cyclic: true }, entry: { locomotion: 'any' },
    layer: { track: 'gesture' }, bones: { chest: { rot: k } } };
  assert.strictEqual(R.clipMinVersion(ok).version, 4); assert.deepStrictEqual(R.clipMinVersion(ok).byVersion[4], ['loop.cyclic']);
  for (const v of [1, 2, 3]) assert.throws(() => R.parseClip({ ...ok, version: v }), /set version 4/);
  assert.throws(() => R.parseClip({ ...ok, loop: { start: 0, end: 2, cyclic: 'yes' } }), /loop.cyclic/);
  assert(R.clipSeam(R.parseClip(ok)) && !R.clipSeam(R.parseClip({ ...ok, loop: { start: 0, end: 2, cyclic: false } })) && !R.clipSeam(R.parseClip({ ...ok, version: 2, loop: { start: 0, end: 2 } })));
  // played: the chest's speed is continuous through every wrap; released just before the clip's end, the loop keeps wrapping
  // while it fades out (no loopStart), so the motion does not stop at the clip's end
  const p = R.createActionPlayer(ART, WALKS, { slope: 0, seed: 1, clips: { sway: ok }, breathing: false, blinks: false, secondary: false });
  p.startStanding(0); p.play('sway');
  const chest = J => Math.atan2(J.neck.x - J.spineMid.x, J.neck.y - J.spineMid.y) * 180 / Math.PI;
  let prev = null, prevV = null, worst = 0, wraps = 0;
  for (let i = 0; i < 240 * 5; i++) {
    const F = p.update(1 / 240), a = chest(F.J);
    if (F.events.some(e => e.name === 'loopStart')) wraps++;
    if (prev !== null) { const v = (a - prev) * 240; if (prevV !== null && i > 240) worst = Math.max(worst, Math.abs(v - prevV)); prevV = v; }
    prev = a;
  }
  assert(wraps >= 2 && worst < 2, `${wraps} wraps; the chest's speed changes by ${worst} °/s in one step`);
  while (p.tracks().gesture[0].t < 1.98) p.update(1 / 240);
  p.release('gesture');
  const times = [];
  for (let i = 0; i < 240 * 0.3; i++) { const F = p.update(1 / 240); assert(!F.events.some(e => e.name === 'loopStart'), 'no loopStart once released'); const tr = p.tracks().gesture; if (tr.length) times.push(tr[0].t); }
  assert(times.some(t => t < 0.2), 'the released loop wrapped while it faded out');
});

test('fades sized by the pose gap: a short fade over a large gap grows (up to 0.6 s), a small gap keeps the clip\'s own; off, as before', () => {
  // the near arm raised straight forward at once: a gap of about 0.9 units at the hand over a 0.1 s fade
  const raise = { format: 'longroad-clip', version: 1, name: 'raise', duration: 2, fade: { in: 0.1, out: 0.1 }, layer: { track: 'gesture' }, entry: { locomotion: 'any' },
    bones: { uarm0: { rot: [{ t: 0, v: 90 }, { t: 2, v: 90 }] }, farm0: { rot: [{ t: 0, v: 10 }, { t: 2, v: 10 }] } } };
  const fadesOf = opts => {
    const p = R.createActionPlayer(ART, WALKS, Object.assign({ slope: 0, seed: 1, clips: { raise } }, opts));
    p.startStanding(0); p.update(1 / 240); p.play('raise'); p.update(1 / 240);
    const inst = p.tracks().gesture[0];
    return { in: inst.fadeIn, out: inst.out };
  };
  const on = fadesOf({}), off = fadesOf({ gapFades: false }), slow = fadesOf({ fadeSpeed: 0.1 });
  assert(on.in > 0.3 && on.in <= 0.6 && on.out > 0.3 && on.out <= 0.6, `gap fades ${JSON.stringify(on)}`);
  assert.deepStrictEqual(off, { in: 0.1, out: 0.1 }, 'gapFades: false keeps the clip\'s own fades');
  assert.deepStrictEqual(slow, { in: 0.6, out: 0.6 }, 'at most fadeLongest');
  // the speed of the crossfade: 1.875 x gap / fade stays at fadeSpeed (800 px/s) or below
  assert.strictEqual(R.PLAYER_DEFAULTS.fadeSpeed, 800 / 240); assert.strictEqual(R.PLAYER_DEFAULTS.fadeLongest, 0.6);
  // an explicit fade is played as asked
  const p = R.createActionPlayer(ART, WALKS, { slope: 0, seed: 1, clips: { raise } });
  p.startStanding(0); p.update(1 / 240); p.play('raise', { fade: 0.05 }); p.update(1 / 240);
  assert.strictEqual(p.tracks().gesture[0].fadeIn, 0.05);
  // the library's clips keep their own fades from the stand (round 6 tuned them; no gap asks for more)
  for (const name of ['wave', 'shrug', 'yawn', 'stretch', 'scratch_head']) {
    const q = R.createActionPlayer(ART, WALKS, { slope: 0, seed: 1, clips: CLIPS, parts: 'v2' });
    q.startStanding(0); q.update(1 / 240); q.play(name); q.update(1 / 240);
    const c = R.parseClip(CLIPS[name]), i = Object.values(q.tracks()).flat()[0];
    assert.strictEqual(i.fadeIn, c.fade.in, `${name} fades in over its own fade`); assert.strictEqual(i.out, c.fade.out, `${name} leaves with its own fade`);
  }
});

test('c2Weights (opt-in): an IK weight or foot lock ramp that leaves and arrives flat is the quintic smoother; off, as before', () => {
  const ramp = [{ t: 0, v: 0 }, { t: 1, v: 1 }, { t: 2, v: 1 }], sm = u => u * u * u * (u * (6 * u - 15) + 10);
  for (const u of [0.1, 0.25, 0.5, 0.9]) {
    near(R.sampleKeys(ramp, u, null, true), sm(u), 1e-12, `quintic at ${u}`);
    near(R.sampleKeys(ramp, u), 3 * u * u - 2 * u * u * u, 1e-12, `cubic at ${u}`);
  }
  const sloped = [{ t: 0, v: 0 }, { t: 1, v: 0.5 }, { t: 2, v: 1 }];   // the middle key has a slope: its segments stay Hermite
  for (const t of [0.5, 1.5]) assert.strictEqual(R.sampleKeys(sloped, t, null, true), R.sampleKeys(sloped, t));
  // played: the default player is as before; with the option the IK ramps change and nothing else
  const play = c2Weights => { const p = R.createActionPlayer(ART, WALKS, { slope: 0, seed: 1, clips: { pick_up: CLIPS.pick_up }, c2Weights }); p.startStanding(0); p.play('pick_up'); const out = []; for (let k = 0; k < 240 * 2; k++) out.push(p.update(1 / 240).J.arm[0].hand); return out; };
  const off = play(false), on = play(true), d = off.map((h, k) => Math.hypot(h.x - on[k].x, h.y - on[k].y) * 240);
  assert(Math.max(...d.slice(0, Math.round(0.83 * 240))) === 0 && Math.max(...d) > 1, 'only the IK ramp changes');
});

test('the layered idle (opt-in): small unrelated sines on a standing figure, none in the walk, the feet held; off, as before', () => {
  const stand = (idle, n) => { const p = R.createActionPlayer(ART, WALKS, { slope: 5, seed: 4, clips: {}, idle }); p.startStanding(0); const out = []; for (let k = 0; k < n; k++) out.push(p.update(1 / 240).J); return out; };
  const off = stand(0, 240 * 12), on = stand(1, 240 * 12), base = stand(undefined, 240 * 12);
  assert.strictEqual(JSON.stringify(off), JSON.stringify(base), 'idle 0 is the default');
  const d = off.map((J, k) => Math.hypot(J.head.x - on[k].head.x, J.head.y - on[k].head.y) * 240), feet = off.map((J, k) => Math.max(...[0, 1].map(i => Math.hypot(J.leg[i].ankle.x - on[k].leg[i].ankle.x, J.leg[i].ankle.y - on[k].leg[i].ankle.y))) * 240);
  assert(Math.max(...d) > 1 && Math.max(...d) < 8, `the head moves by up to ${Math.max(...d)} px`);
  assert(Math.max(...feet) < 0.01, `the feet stay: ${Math.max(...feet)} px`);
  const walk = idle => { const p = R.createActionPlayer(ART, WALKS, { slope: 5, seed: 4, clips: {}, idle }); p.startWalking(0); let J; for (let k = 0; k < 480; k++) J = p.update(1 / 240).J; return J; };
  assert.strictEqual(JSON.stringify(walk(1)), JSON.stringify(walk(0)), 'nothing in the walk');
  assert.strictEqual(JSON.stringify(stand(1, 600)), JSON.stringify(on.slice(0, 600)), 'deterministic');
});

test('format version 4: overlap samples the neck, head, forearms and hands later, giving way to an IK target; 0, as before', () => {
  const k = (t, v) => ({ t, v });
  const base = { format: 'longroad-clip', version: 4, name: 'swing', duration: 2, layer: { track: 'gesture' }, entry: { locomotion: 'any' }, fade: { in: 0, out: 0 },
    bones: { uarm0: { rot: [k(0, 4), k(1, 90), k(2, 4)] }, farm0: { rot: [k(0, 10), k(1, 40), k(2, 10)] }, hand0: { rot: [k(0, 6), k(1, 30), k(2, 6)] } } };
  assert.strictEqual(R.clipMinVersion({ ...base, overlap: 1 }).version, 4);
  assert.throws(() => R.parseClip({ ...base, version: 3, overlap: 1 }), /set version 4/);
  assert.throws(() => R.parseClip({ ...base, overlap: 5 }), /overlap/);
  const c0 = R.parseClip({ ...base, version: 1 }), c1 = R.parseClip({ ...base, overlap: 1 }), c2 = R.parseClip({ ...base, overlap: 2 });
  for (const t of [0.3, 0.9, 1.4]) {
    const a = R.sampleClip(c0, t).ch, b = R.sampleClip(c1, t).ch, d = R.sampleClip(c2, t).ch;
    assert.strictEqual(a['uarm0.rot'], b['uarm0.rot'], 'the upper arm leads');
    near(b['farm0.rot'], R.sampleKeys(c0.bones.farm0.rot, t - 0.03), 1e-12, 'the forearm 0.03 s later');
    near(b['hand0.rot'], R.sampleKeys(c0.bones.hand0.rot, t - 0.06), 1e-12, 'the hand 0.06 s later');
    near(d['hand0.rot'], R.sampleKeys(c0.bones.hand0.rot, t - 0.12), 1e-12, 'overlap 2: twice the lag');
  }
  assert.deepStrictEqual(R.sampleClip(R.parseClip({ ...base, overlap: 0 }), 0.9).ch, R.sampleClip(c0, 0.9).ch, 'overlap 0 is none');
  // a hand target at full weight takes the arm: no lag; at half weight, half the lag
  const held = R.parseClip({ ...base, overlap: 1, ik: { hand0: { space: 'chest', x: [k(0, 0.3)], y: [k(0, 0.6)], weight: [k(0, 1)] } } });
  assert.strictEqual(R.sampleClip(held, 0.9).ch['hand0.rot'], R.sampleClip(c0, 0.9).ch['hand0.rot']);
  const half = R.parseClip({ ...base, overlap: 1, ik: { hand0: { space: 'chest', x: [k(0, 0.3)], y: [k(0, 0.6)], weight: [k(0, 0.5)] } } });
  near(R.sampleClip(half, 0.9).ch['hand0.rot'], R.sampleKeys(c0.bones.hand0.rot, 0.9 - 0.03), 1e-12, 'half the lag');
  // a held loop that has wrapped wraps the lagging time too (no jump at the seam)
  const loop = R.parseClip({ ...base, overlap: 1, loop: { start: 0, end: 2 } });
  near(R.sampleClip(loop, 0.02, false, true).ch['hand0.rot'], R.sampleKeys(c0.bones.hand0.rot, 1.96), 1e-12, 'wrapped');
});

test('blinkShape asymmetric (opt-in): closing fast, opening slowly, 0.16-0.24 s; the schedule draws as before', () => {
  const runs = blinkShape => { const p = R.createActionPlayer(ART, WALKS, { slope: 0, seed: 3, clips: {}, blinkShape }); p.startStanding(0);
    const out = []; for (let k = 0; k < 240 * 30; k++) out.push(p.update(1 / 240).swaps.features || null); return out; };
  const blinks = seq => { const list = []; let cur = null; seq.forEach((v, k) => { if (v && !cur) { cur = { start: k, states: [] }; list.push(cur); } if (cur) { if (v) cur.states.push(v); else cur = null; } }); return list; };
  const even = blinks(runs(undefined)), asym = blinks(runs('asymmetric'));
  assert(even.length >= 5 && even.length === asym.length, `${even.length} and ${asym.length} blinks`);
  for (const b of asym) {
    const n = b.states.length, closed = b.states.indexOf('eyesClosed'), reopen = b.states.lastIndexOf('eyesClosed');
    assert(n / 240 >= 0.159 && n / 240 <= 0.241, `an asymmetric blink lasts ${n / 240} s`);
    assert(closed / n < 0.22 && (n - reopen - 1) / n > 0.45, `half ${closed} closed to ${reopen} of ${n}`);
  }
  assert.throws(() => R.createActionPlayer(ART, WALKS, { blinkShape: 'slow' }), /blinkShape/);
});

test('blinkProfile heavy: longer blinks that close fast and open slowly, now and then a half-lid hold; normal as before; setBlinkProfile on a live player', () => {
  const runs = (blinkProfile, change) => { const p = R.createActionPlayer(ART, WALKS, { slope: 0, seed: 3, clips: {}, ...(blinkProfile ? { blinkProfile } : {}) }); p.startStanding(0);
    const out = []; for (let k = 0; k < 240 * 60; k++) { if (change && k === change.at) p.setBlinkProfile(change.to); out.push(p.update(1 / 240).swaps.features || null); } return { out, p }; };
  const blinks = seq => { const list = []; let cur = null; seq.forEach((v, k) => { if (v && !cur) { cur = { start: k, states: [] }; list.push(cur); } if (cur) { if (v) cur.states.push(v); else cur = null; } }); return list; };
  const normal = runs(undefined).out, plain = runs('normal').out;
  assert.deepStrictEqual(plain, normal, 'blinkProfile normal is the default');
  const heavy = blinks(runs('heavy').out), even = blinks(normal);
  assert(heavy.length >= 8, `${heavy.length} heavy blinks in a minute`);
  let held = 0;
  for (const b of heavy) {
    const closed = b.states.indexOf('eyesClosed'), reopen = b.states.lastIndexOf('eyesClosed'), shut = (reopen - closed + 1) / 240;
    // Closed for 0.40 of 0.24-0.36 s (0.096-0.144 s, against 0.04-0.06 s), the half lid first for 0.15 and after for 0.45 at least
    assert(closed >= 0 && shut >= 0.095 && shut <= 0.145, `closed for ${shut} s`);
    assert(closed / 240 <= 0.36 * 0.15 + 1e-9, `half ${closed / 240} s before closing`);
    const after = (b.states.length - reopen - 1) / 240;
    if (after > 0.36 * 0.45 + 0.01) { held++; assert(after >= 0.6 + 0.24 * 0.45 - 0.01 && after <= 1.2 + 0.36 * 0.45 + 0.01, `a hold of ${after} s`); }
  }
  assert(held >= 1 && held <= heavy.length / 2, `${held} half-lid holds in ${heavy.length} blinks`);
  assert(Math.max(...even.map(b => b.states.length)) / 240 <= 0.151, 'normal blinks stay 0.10-0.15 s');
  // Switched on a live player: the blinks up to the switch are the normal ones, every blink that starts after it is heavy
  const at = 240 * 20, { out: switched, p } = runs(undefined, { at, to: 'heavy' });
  assert.strictEqual(p.blinkProfile, 'heavy');
  assert.deepStrictEqual(switched.slice(0, at), normal.slice(0, at), 'before the switch: as the normal player');
  for (const b of blinks(switched).filter(x => x.start > at + 240)) assert(b.states.length / 240 >= 0.239, `a blink after the switch lasts ${b.states.length / 240} s`);
  // Deterministic: the same seed and calls give the same eyes; reset keeps the profile
  assert.deepStrictEqual(runs('heavy').out, runs('heavy').out);
  p.reset(); assert.strictEqual(p.blinkProfile, 'heavy');
  assert.throws(() => R.createActionPlayer(ART, WALKS, { blinkProfile: 'sleepy' }), /blinkProfile/);
  assert.throws(() => p.setBlinkProfile('drowsy'), /blinkProfile/);
});

test('rig data: bone labels and groups, rotation limits, joints with their covered ends', () => {
  const v1 = R.createRig(ART, WALKS), v2 = R.createRig(ART, WALKS, { parts: 'v2' });
  for (const b of R.RIG_BONES) assert(v1.boneInfo[b] && v1.boneInfo[b].label && v1.boneInfo[b].keyable, b);
  for (const b of ['waist', 'cap0', 'tuft0', 'tuft1', 'toe0', 'toe1']) assert(v2.boneInfo[b] && ['身体', '头', '手臂', '腿', '围巾'].includes(v2.boneInfo[b].group), b);
  assert.strictEqual(v2.boneInfo.waist.label, '腰'); assert.strictEqual(v2.boneInfo.toe0.label, '近脚尖');
  assert.deepStrictEqual(v1.limits.uarm0, { min: -70, max: 235 }); assert(v1.limits.shin0.min < 0 && v1.limits.shin0.max > 140);
  assert.deepStrictEqual(v1.limits.thigh1, { min: -40, max: 160, against: 'pelvis' });
  const j1 = Object.fromEntries(v1.joints.map(j => [j.joint, j])), j2 = Object.fromEntries(v2.joints.map(j => [j.joint, j]));
  assert(!j1.waist && j2.waist && j2.waist.covered === 'pelvis' && j2.waist.top === 'chest');
  assert.strictEqual(j1.knee0.covered, 'shin_near'); assert.strictEqual(j1.hip0.covered, 'thigh_near'); assert.strictEqual(j2.hip0.top, 'pelvis');
  near(j1.knee0.at.x * 240, 971, 1e-9, 'knee pivot'); near(j1.knee0.radius * 240, 34, 1e-9, 'knee half width');
});

test('format version 5: deform shapes parse, sample with the channels\' easing, layer by the instance\'s weight and move only her parts', () => {
  // the lattice: smooth, a partition of unity inside its box, zero two grid steps outside, never past its largest control offset
  const L = { box: [0, 0, 100, 100], lattice: [5, 5] }, ones = Array.from({ length: 25 }, () => [3, -2]);
  for (const [x, y] of [[50, 50], [30, 70], [25, 25]]) { const q = R.latticeOffset(L, ones, x, y); near(q[0], 3, 1e-12, 'unity x'); near(q[1], -2, 1e-12, 'unity y'); }
  assert.deepStrictEqual(R.latticeOffset(L, ones, -50.01, 50), [0, 0]);
  const bump = ones.map((_, i) => i === 12 ? [10, 0] : [0, 0]);
  let most = 0; for (let x = -60; x <= 160; x += 2.5) for (let y = -60; y <= 160; y += 2.5) most = Math.max(most, Math.abs(R.latticeOffset(L, bump, x, y)[0]));
  near(most, 10 * (2 / 3) * (2 / 3), 1e-9, 'one control point: its kernel peak');
  // a clip: parse, version, sampling, refusals
  const k01 = [{ t: 0, v: 0 }, { t: 0.5, v: 1, ease: 'inOut' }, { t: 1.5, v: 1 }, { t: 2, v: 0 }];
  const box = [915, 761, 1098, 964], lat = [4, 4], offs = Array.from({ length: 16 }, (_, i) => [i % 4 === 3 ? 6 : 0, 0]);
  const raw = { format: 'longroad-clip', version: 5, name: 't_deform', duration: 2, fade: { in: 0.2, out: 0.2 }, entry: { locomotion: 'any' }, layer: { track: 'gesture' },
    bones: { uarm1: { rot: [{ t: 0, v: -3 }, { t: 2, v: -3 }] } }, deform: { farm_far: { box, lattice: lat, shapes: { puff: offs }, weight: { puff: k01 } } } };
  const c = R.parseClip(raw);
  assert.strictEqual(R.clipMinVersion(raw).version, 5); assert.deepStrictEqual(R.clipMinVersion(raw).byVersion[5], ['deform']);
  assert.throws(() => R.parseClip({ ...raw, version: 4 }), /set version 5/);
  for (const bad of [{ farm_far: { box, lattice: lat, shapes: { puff: offs.slice(1) }, weight: { puff: k01 } } }, { farm_far: { box, lattice: lat, shapes: { puff: offs }, weight: {} } },
    { farm_far: { box, lattice: [1, 4], shapes: { puff: offs }, weight: { puff: k01 } } }, { tail: { box, lattice: lat, shapes: { puff: offs }, weight: { puff: k01 } } },
    { farm_far: { box, lattice: lat, shapes: { puff: offs.map(() => [80, 0]) }, weight: { puff: k01 } } }, { farm_far: { box: [10, 0, 0, 10], lattice: lat, shapes: { puff: offs }, weight: { puff: k01 } } },
    { farm_far: { box, lattice: lat, shapes: { puff: offs }, weight: { puff: [{ t: 0, v: 1.5 }] } } }])
    assert.throws(() => R.parseClip({ ...raw, deform: bad }), undefined, JSON.stringify(bad).slice(0, 80));
  for (const t of [0.1, 0.25, 0.5, 1.7]) near(R.sampleClip(c, t).deform.farm_far[0][2], R.sampleKeys(k01, t), 1e-12, `weight at ${t}`);
  // the player: frames carry deform while a shape weighs anything, scaled by the instance's weight; the joints are those of the
  // same clip without it; a player without such clips gives frames without the key, as before
  const plain = { ...raw, version: 1, name: 't_plain' }; delete plain.deform;
  const play = name => { const pl = R.createActionPlayer(ART, WALKS, { clips: { t_deform: raw, t_plain: { ...plain } }, parts: 'v2', seed: 3 }); pl.startStanding(0); pl.play(name); return pl; };
  const a = play('t_deform'), b = play('t_plain');
  let seen = 0;
  for (let i = 0; i < 240 * 2.5; i++) {
    const Fa = a.update(1 / 240), Fb = b.update(1 / 240);
    pts(Fa.J).forEach((p, k) => assert(p.x === pts(Fb.J)[k].x && p.y === pts(Fb.J)[k].y, 'a deformation never moves a joint'));
    assert(!('deform' in Fb), 'no deform key without a deforming clip');
    const inst = a.tracks().gesture.find(x => x.name === 't_deform');
    if (Fa.deform) { seen++; near(Fa.deform.farm_far[0][2], inst.w * R.sampleKeys(k01, inst.t), 1e-9, 'weight x instance weight'); }
    else assert(!inst || inst.w * R.sampleKeys(k01, inst.t) <= 0, 'deform while a shape weighs');
  }
  assert(seen > 240, `${seen} frames with a deformation`);
  // rig.pose: no deformation and a zero shape skin as before, bit for bit; a shape moves only its part's meshes
  const rig = R.createRig(ART, WALKS, { parts: 'v2', posture: 'standing', hairMesh: true });
  const J = rig.solve('standing', 0, true); KIN.scarf(J, J.chestF, 0, false, SCARF0(), 0);
  rig.pose(J); const before = rig.meshes.map(m => Float32Array.from(m.pos));
  rig.pose(J, { farm_far: [[{ box, lattice: lat }, offs.map(() => [0, 0]), 1]] });
  rig.meshes.forEach((m, i) => assert.deepStrictEqual(Array.from(m.pos), Array.from(before[i]), `${m.name}: a zero shape`));
  rig.pose(J, { farm_far: [[{ box, lattice: lat }, offs, 1]] });
  let moved = 0;
  rig.meshes.forEach((m, i) => { const d = Math.max(...Array.from(m.pos).map((v, k) => Math.abs(v - before[i][k]))) * 240; if (m.name === 'farm_far') moved = d; else assert.strictEqual(d, 0, `${m.name} moved`); });
  assert(moved > 1 && moved <= 6 + 1e-6, `the forearm moved ${moved} px`);
  // characters: retargeting drops the lattice (it is in one painting's pixels)
  assert(!('deform' in R.retargetClip(c, { offset: {}, scale: {}, space: {}, k: 1 })));
});

console.log(`${n} tests passed`);
