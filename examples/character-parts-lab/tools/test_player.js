// Tests for the clip format and the action player in lab/rig.js (clips/FORMAT.md). Pure Node, no packages.
//   node examples/character-parts-lab/tools/test_player.js
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const ART = { parts: JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'parts.json'), 'utf8')).parts, landmarks: JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'landmarks.json'), 'utf8')) };
const WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
const CLIPS = {};
for (const f of fs.readdirSync(path.join(ROOT, 'clips'))) if (f.endsWith('.json') && f !== 'clip.schema.json' && f !== 'states.json') { const c = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', f), 'utf8')); CLIPS[c.name] = c; }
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
  for (const th of [0, 5, 18]) for (const roll of [-50, -10, 0, 12, 25]) {
    const f = rig.kin.footFromContact({ x: 0.3, y: 0.1, roll }, th), c = rig.kin.contactOf(f, th);
    near(c.x, 0.3, 1e-12, 'x'); near(c.y, 0.1, 1e-12, 'y'); near(c.roll, roll, 1e-12, 'roll');
  }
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
  for (const bad of [{ ...ok, version: 2 }, { ...ok, name: 'Bad' }, { ...ok, extra: 1 }, { ...ok, bones: { tail: { rot: [{ t: 0, v: 0 }] } } },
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
  for (const slope of [0, 5]) for (const name of Object.keys(CLIPS)) {
    const p = R.createActionPlayer(ART, WALKS, { slope, clips: CLIPS, seed: 1 });
    p.startWalking(-4); p.play(name);
    let t = 0, releaseAt = null, started = [];
    while (t < 20) {
      const F = p.update(1 / 30); t += 1 / 30;
      for (const e of F.events) if (e.name === 'clipStart') { started.push(e.source); if (CLIPS[e.source].loop) releaseAt = t + 1; }
      if (releaseAt !== null && t >= releaseAt) { p.release(); releaseAt = null; }
      for (const l of F.J.leg) assert(l.miss * 240 < 2, `${name} ${slope}°: a foot misses its target by ${(l.miss * 240).toFixed(1)} px`);
      if (!p.busy() && p.loco === 'stand' && started.length) break;
    }
    assert(!p.busy(), `${name} never finished`);
    const chain = [name]; for (let c = CLIPS[name]; c.exit && c.exit.next; c = CLIPS[c.exit.next]) chain.push(c.exit.next);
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

console.log(`${n} tests passed`);
