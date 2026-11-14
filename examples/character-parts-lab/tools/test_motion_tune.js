// Tests for the clip edits by intent (lab/motion-tune.js) and the motion tools' edit lists (tools/motion.js). Pure Node, no packages.
//   node examples/character-parts-lab/tools/test_motion_tune.js
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const ROOT = path.resolve(__dirname, '..');
const { lab } = require('./motion/context.js');
const { validate } = require('./clip_check.js');
const L = lab(), MT = L.MT, R = L.R;
const SCHEMA = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', 'clip.schema.json'), 'utf8'));
const EXAMPLES = path.resolve(ROOT, '..', '..', 'docs', 'specs', 'ui-mocks', 'actions', 'tuning-examples');
// The near-hand head scratch the operation tests were written on; Roger took a far-hand scratch on 31 October 2026, and this one is
// frozen under the examples' sources/
const NEAR_SCRATCH = JSON.parse(fs.readFileSync(path.join(EXAMPLES, 'sources', 'scratch_head.before-2026-10-31.json'), 'utf8'));
// The stretch and the wave the timing tests were written on; Roger took their calmer variants on 4 November 2026, and these are frozen
// there too
const OLD_STRETCH = JSON.parse(fs.readFileSync(path.join(EXAMPLES, 'sources', 'stretch.before-2026-11-04.json'), 'utf8'));
const OLD_WAVE = JSON.parse(fs.readFileSync(path.join(EXAMPLES, 'sources', 'wave.before-2026-11-04.json'), 'utf8'));
// The hand shading the eyes the order tests were written on; Roger took its calmer hands on 10 November 2026, and it is frozen there
// too
const OLD_SHADE = JSON.parse(fs.readFileSync(path.join(EXAMPLES, 'sources', 'shade_eyes.before-2026-11-10.json'), 'utf8'));
let n = 0;
const test = (name, fn) => { fn(); n++; console.log(`ok ${n} ${name}`); };
const near = (a, b, eps, what) => assert(Math.abs(a - b) <= eps, `${what}: ${a} vs ${b}`);
// Equal except key slopes (tin, tout), which may differ in the fourth decimal: a retime scales them and the writer rounds to four
const sameUpToSlopes = (a, b, what) => {
  const strip = (o, slopes) => JSON.parse(JSON.stringify(o, (k, v) => { if (k === 'tin' || k === 'tout') { slopes.push(v); return undefined; } return v; }));
  const sa = [], sb = [];
  assert.deepStrictEqual(strip(a, sa), strip(b, sb), what);
  assert.strictEqual(sa.length, sb.length, `${what}: slope count`);
  sa.forEach((v, i) => near(v, sb[i], 2e-4, `${what}: slope ${i}`));
};
const clips = L.clips, names = Object.keys(clips);
// Every operation with arguments that change something on most clips
const CHANGING = [
  { op: 'retime', factor: 1.3 }, { op: 'retime', factor: 0.7 }, { op: 'retime', from: 0.2, to: 0.9, factor: 1.4 }, { op: 'retime', length: 2 },
  { op: 'amplitude', bones: 'upper', scale: 1.25 }, { op: 'amplitude', bones: 'arms', scale: 0.8, about: 'mean' }, { op: 'amplitude', bones: 'legs', scale: 1.3, about: 'start' },
  { op: 'offset', bones: 'head', by: 6 }, { op: 'offset', bones: 'arm0', by: -10, from: 0.3, to: 0.8 }, { op: 'offset', channels: ['chest.rot'], by: 3, keepEnds: false },
  { op: 'hold', at: 0.6, duration: 0.3 }, { op: 'hold', at: 0.5, duration: 0.2, drift: 0 }, { op: 'ease', amount: 0.6 }, { op: 'ease', amount: -0.6 },
  { op: 'anticipate' }, { op: 'anticipate', extend: true, bones: 'arms' }, { op: 'overshoot', bones: 'upper' }, { op: 'delay', bones: 'head', frames: 2 },
  { op: 'delay', bones: 'arm1', frames: -2 }, { op: 'delay', bones: 'arms', frames: 3, extend: true },
  { op: 'pose', pose: 'arms_up', bones: 'arms', at: 0.5, blend: 0.5 }, { op: 'pose', pose: 'stretch@1.4', bones: 'head', at: 0.3, hold: 0.2 },
  { op: 'mirror' }, { op: 'mirror', bones: 'arms' }, { op: 'micro' }, { op: 'vary', amount: 0.2, frames: 1 }, { op: 'touch', on: 'knee0', at: 0.5, hold: 0.3 },
  { op: 'touch', hand: 1, on: 'head', at: 0.6, hold: 'end' }, { op: 'look', where: 'sky', at: 0.4 }, { op: 'rename', name: 'renamed', title: '改名' },
];
// Arguments with no effect: the result must be the input, key for key
const IDENTITY = [
  { op: 'retime', factor: 1 }, { op: 'retime', from: 0.2, to: 0.6, factor: 1 }, { op: 'amplitude', scale: 1 }, { op: 'offset', bones: 'head', by: 0 },
  { op: 'hold', at: 0.5, duration: 0 }, { op: 'ease', amount: 0 }, { op: 'anticipate', amount: 0 }, { op: 'overshoot', amount: 0 }, { op: 'delay', bones: 'arms', frames: 0 },
  { op: 'pose', pose: 'sit', at: 0.4, blend: 0 }, { op: 'micro', amount: 0 }, { op: 'vary', amount: 0, frames: 0 }, { op: 'rename' },
  { op: 'fade' },
];

// An operation may refuse a clip it cannot apply to (a move too short for a wind-up); it must say why and never return a broken clip
const refused = [];
// (a plain Error with a reason, not a TypeError from a crash)
const tryApply = (name, e) => {
  try { return MT.apply(clips[name], e, L.ctx); } catch (err) {
    assert(err.name === 'Error' && !/would not be a valid clip/.test(err.message), `${name} ${JSON.stringify(e)}: ${err.name}: ${err.message}`);
    refused.push(`${name} ${e.op}: ${err.message}`); return null;
  }
};

test('every operation keeps every clip valid (the parser and the JSON Schema)', () => {
  for (const name of names) for (const e of CHANGING) {
    const r = tryApply(name, e);
    if (!r) continue;
    const c = r.clip;
    R.parseClip(c);
    const errs = validate(SCHEMA, JSON.parse(MT.clipJSON(c)));
    assert.deepStrictEqual(errs, [], `${name} ${JSON.stringify(e)}: ${errs.join('; ')}`);
    assert.strictEqual(typeof r.summary, 'string');
    assert(!r.summary.includes('\n'), 'one-line summary');
    const fps = c.fps || 30;
    for (const tr of MT.numericTracks(c)) for (const k of tr.keys) {
      assert(Math.abs(k.t * fps - Math.round(k.t * fps)) < 0.01, `${name} ${e.op}: ${tr.path.join('.')} key at ${k.t} is off the grid`);
      assert(k.t <= c.duration + 1e-9, `${name} ${e.op}: key past the end`);
    }
  }
  // Each operation applies to most clips (the library's subtle ones, such as idle_breathe, may have no move to wind up). Counted
  // by clip, as the message says: a clip may refuse an operation's every variant (a gesture of the head alone, such as nod and the
  // seated picks of 10 November 2026, has no arm to wind up, whatever the wind-up).
  for (const e of CHANGING) {
    const mine = new Set(refused.filter(x => x.split(' ')[1] === `${e.op}:`).map(x => x.split(' ')[0])).size;
    assert(mine <= names.length / 4, `${e.op} refused ${mine} of ${names.length} clips:\n${refused.join('\n')}`);
  }
  for (const x of refused) console.log(`   refused, as it should: ${x}`);
});

test('operations are deterministic and never change their input', () => {
  for (const name of names) for (const e of CHANGING) {
    if (refused.some(x => x.startsWith(`${name} ${e.op}:`))) continue;
    const before = JSON.stringify(clips[name]);
    const a = MT.clipJSON(MT.apply(clips[name], e, L.ctx).clip), b = MT.clipJSON(MT.apply(clips[name], e, L.ctx).clip);
    assert.strictEqual(a, b, `${name} ${e.op} is not deterministic`);
    assert.strictEqual(JSON.stringify(clips[name]), before, `${name} ${e.op} changed its input`);
  }
});

test('operations without effect return the clip exactly as it was', () => {
  for (const name of names) for (const e of IDENTITY) {
    const r = MT.apply(clips[name], e, L.ctx);
    assert.deepStrictEqual(r.clip, clips[name], `${name} ${JSON.stringify(e)}`);
    assert.strictEqual(r.changed, false, `${name} ${e.op} says it changed`);
    assert.strictEqual(MT.clipJSON(r.clip), fs.readFileSync(path.join(ROOT, 'clips', `${name}.json`), 'utf8'));
  }
});

test('the writer gives the canonical clips back byte for byte (the editor\'s format)', () => {
  for (const name of names) assert.strictEqual(MT.clipJSON(clips[name]), fs.readFileSync(path.join(ROOT, 'clips', `${name}.json`), 'utf8'), name);
});

test('mirror twice is the identity; mirror once swaps the sides', () => {
  for (const name of names) {
    const once = MT.apply(clips[name], { op: 'mirror' }, L.ctx).clip, twice = MT.apply(once, { op: 'mirror' }, L.ctx).clip;
    assert.deepStrictEqual(twice, clips[name], name);
    for (const [b, ch] of Object.entries(clips[name].bones)) if (/[01]$/.test(b)) assert.deepStrictEqual(once.bones[b.slice(0, -1) + (b.endsWith('0') ? '1' : '0')], ch, `${name} ${b}`);
    const arms = MT.apply(MT.apply(clips[name], { op: 'mirror', bones: 'arms' }, L.ctx).clip, { op: 'mirror', bones: 'arms' }, L.ctx).clip;
    assert.deepStrictEqual(arms, clips[name], `${name} arms`);
  }
  const s = MT.apply(NEAR_SCRATCH, { op: 'mirror' }, L.ctx).clip;
  assert(s.ik.hand1 && !s.ik.hand0 && s.swaps.hand_far && s.order.some(k => k.v === 'farHandFront'), 'the scratch moves to the far hand');
});

test('retime: by 1 exact, by 2 then 0.5 restores every key (slopes to 2e-4), durations scale on the grid', () => {
  for (const name of names) {
    const c = clips[name];
    assert.deepStrictEqual(MT.apply(c, { op: 'retime', factor: 1 }, L.ctx).clip, c);
    const back = MT.apply(MT.apply(c, { op: 'retime', factor: 2 }, L.ctx).clip, { op: 'retime', factor: 0.5 }, L.ctx).clip;
    sameUpToSlopes(back, c, `${name} x2 x0.5`);
    const r = MT.apply(c, { op: 'retime', factor: 1.5 }, L.ctx).clip;
    near(r.duration, Math.round(c.duration * 1.5 * 30) / 30, 1e-4, `${name} duration`);
    for (const tr of MT.numericTracks(c)) { const k0 = tr.keys[0]; const k1 = MT.numericTracks(r).find(t => t.path.join() === tr.path.join()).keys[0]; near(k1.t, Math.round(k0.t * 1.5 * 30) / 30, 1e-4, `${name} ${tr.path.join('.')} first key`); }
  }
  // a range: keys before it stay, keys after it shift by the added time
  const c = OLD_STRETCH, r = MT.apply(c, { op: 'retime', from: 1.6, to: 2.5, factor: 1.5 }, L.ctx).clip;
  near(r.duration, Math.round(3.45 * 30) / 30, 1e-4, 'range duration (on the grid)');
  assert.deepStrictEqual(r.bones.chest.rot.filter(k => k.t <= 1.6), c.bones.chest.rot.filter(k => k.t <= 1.6), 'keys before the range');
  assert.strictEqual(r.swaps.eye[0].t, c.swaps.eye[0].t, 'swaps before the range');
});

test('amplitude scales about the stand and holds the joint limits', () => {
  const c = clips.stretch, r = MT.apply(c, { op: 'amplitude', bones: 'arm0', scale: 1.5 }, L.ctx).clip, stand = L.ctx.stand['farm0.rot'];
  c.bones.farm0.rot.forEach((k, j) => near(r.bones.farm0.rot[j].v, Math.min(155, stand + (k.v - stand) * 1.5), 1e-4, 'farm0'));
  assert.deepStrictEqual(r.bones.uarm1, c.bones.uarm1, 'the far arm is not touched');
  const big = MT.apply(c, { op: 'amplitude', bones: 'arm0', scale: 3 }, L.ctx).clip;
  for (const k of big.bones.uarm0.rot) assert(k.v <= 235 + 1e-9 && k.v >= -70 - 1e-9, `uarm0 ${k.v} past its limit`);
  near(MT.apply(c, { op: 'amplitude', bones: 'leg0', scale: 2 }, L.ctx).clip.ik.foot0.roll[2].v, -28, 1e-9, 'tiptoe roll');
});

test('hold inserts time and holds with a drift; delay shifts a part and keeps its ends', () => {
  const c = OLD_STRETCH, h = MT.apply(c, { op: 'hold', at: 1.3333, duration: 0.4, drift: 0.1 }, L.ctx).clip;
  near(h.duration, 3.4, 1e-4, 'duration');
  const k = h.bones.uarm0.rot, i = k.findIndex(q => Math.abs(q.t - 1.3333) < 1e-4), nx = k[i + 2];
  near(k[i + 1].t, 1.7333, 1e-4, 'hold end'); near(k[i + 1].v, k[i].v + (nx.v - k[i].v) * 0.1, 1e-3, 'drift');
  const d = MT.apply(c, { op: 'delay', bones: 'head', frames: 3 }, L.ctx).clip;
  assert.strictEqual(d.duration, c.duration, 'the clip keeps its length');
  const hk = c.bones.head.rot, dk = d.bones.head.rot;
  assert.strictEqual(dk[0].t, 0); assert(dk[dk.length - 1].t <= c.duration + 1e-9, 'no key past the end');
  const sk = d.bones.chest.rot, ck = c.bones.chest.rot;
  assert.deepStrictEqual(sk, ck, 'other parts stay');
  near(dk[1].t, hk[1].t + 0.1, 1e-4, 'second key 3 frames later');
  const loop = MT.apply(clips.sit_idle, { op: 'delay', bones: 'head', frames: 4 }, L.ctx).clip;
  const hk2 = loop.bones.head.rot;
  near(hk2[0].v, hk2[hk2.length - 1].v, 1e-9, 'the loop seam stays closed');
});

test('inserting a key with preserve keeps the curve (smooth and Bézier segments)', () => {
  const tracks = [clips.stretch.bones.uarm0.rot, clips.sit_down.bones.hip.y, [{ t: 0, v: 0, ease: 'backOut' }, { t: 1, v: 10, ease: [0.2, 0.7, 0.4, 1] }, { t: 2, v: -5 }]];
  for (const keys of tracks) for (const t of [0.13, 0.5, 0.77, 1.31]) {
    if (t <= keys[0].t || t >= keys[keys.length - 1].t) continue;
    const r = MT.insertKey(keys, t, true);
    for (let u = keys[0].t; u <= keys[keys.length - 1].t; u += 0.01) near(R.sampleKeys(r.keys, u), R.sampleKeys(keys, u), 5e-3, `curve at ${u.toFixed(2)} after a key at ${t}`);
  }
});

test('offset ramps a part between the first and last keys; touch and look add version 2 targets', () => {
  const c = NEAR_SCRATCH, r = MT.apply(c, { op: 'offset', bones: 'head', by: 8 }, L.ctx).clip;
  const sum = (x, t) => R.sampleKeys(x.bones.neck.rot, t) + R.sampleKeys(x.bones.head.rot, t);
  near(sum(r, 0), sum(c, 0), 1e-9, 'start'); near(sum(r, c.duration), sum(c, c.duration), 1e-9, 'end'); near(sum(r, 1.2) - sum(c, 1.2), 8, 0.05, 'middle');
  const t = MT.apply(clips.sit_down, { op: 'touch', on: 'knee0', at: 0.8, hold: 'end' }, L.ctx).clip;
  assert.strictEqual(t.ik.hand0.space, 'thigh0'); assert.strictEqual(t.ik.hand0.reach, 'hand'); assert.strictEqual(t.version, 2);
  near(R.sampleKeys(t.ik.hand0.weight, 0.8), 1, 0, 'arrived'); near(R.sampleKeys(t.ik.hand0.weight, 0.5), 0, 0, 'before');
  assert(t.events.some(e => e.name === 'contact' && e.t === 0.8 && e.data.part === 'hand_near'), 'contact event');
  const l = MT.apply(clips.stretch, { op: 'look', where: 'down', at: 0.5, hold: 0.3 }, L.ctx).clip;
  assert.strictEqual(l.ik.look.space, 'root'); near(R.sampleKeys(l.ik.look.weight, 0.65), 1, 0, 'look weight');
});

test('vary and micro are seeded; moves are found where the actions move', () => {
  const c = NEAR_SCRATCH;
  const a = MT.apply(c, { op: 'vary', seed: 3 }, L.ctx).clip, b = MT.apply(c, { op: 'vary', seed: 3 }, L.ctx).clip, d = MT.apply(c, { op: 'vary', seed: 4 }, L.ctx).clip;
  assert.deepStrictEqual(a, b); assert.notDeepStrictEqual(a, d);
  for (const k of [0, a.ik.hand0.x.length - 1]) assert.deepStrictEqual(a.ik.hand0.x[k], c.ik.hand0.x[k], 'first and last keys stay');
  const xt = a.ik.hand0.x.map(k => k.t), yt = a.ik.hand0.y.map(k => k.t);
  assert.deepStrictEqual(xt, yt, 'x and y of a target keep their keys together');
  const m = MT.apply(clips.sit_idle, { op: 'micro', seed: 2 }, L.ctx).clip;
  assert(MT.numericTracks(m).reduce((s, tr) => s + tr.keys.length, 0) > MT.numericTracks(clips.sit_idle).reduce((s, tr) => s + tr.keys.length, 0), 'micro adds keys in holds');
  const moves = MT.findMoves(OLD_STRETCH, 'body');
  assert(moves.length >= 3, 'stretch: sink, rise, release');
  assert(moves.some(mv => mv.start >= 1.4 && mv.start <= 1.8 && mv.end >= 2.2), 'the release');
});

test('edit lists in the tuning examples reproduce their variants (and the transition fixes in transitions/, the smoothness variants in smooth/, the calm hands in calm-hands/)', () => {
  const { loadEdits } = require('./motion.js');
  let n = 0;
  for (const dir of [EXAMPLES, path.join(EXAMPLES, 'transitions'), path.join(EXAMPLES, 'smooth'), path.join(EXAMPLES, 'calm-hands')]) {
    const files = fs.existsSync(dir) ? fs.readdirSync(dir).filter(f => f.endsWith('.edits.json')) : [];
    for (const f of files) {
      const { clip, edits } = loadEdits(L, path.join(dir, f));
      const out = MT.applyEdits(clip, edits, L.ctx).clip, want = path.join(dir, `${out.name}.json`);
      assert(fs.existsSync(want), `${f}: no ${out.name}.json beside it`);
      assert.strictEqual(MT.clipJSON(out), fs.readFileSync(want, 'utf8'), `${f} no longer gives ${out.name}.json (re-run motion.js apply)`);
      n++;
    }
  }
  assert(n >= 20, `only ${n} edit lists`);
  console.log(`   (${n} edit lists)`);
});

// ---------- The transition operations (round 6: fade, ik, order, key) and the pose operation's angles ----------
test('fade, ik, order and key: exact, refusing what they cannot do', () => {
  const f = MT.apply(clips.shrug, { op: 'fade', fadeIn: 0.35, fadeOut: 0.4 }, L.ctx).clip;
  assert.deepStrictEqual(f.fade, { in: 0.35, out: 0.4 });
  assert.throws(() => MT.apply(clips.shrug, { op: 'fade', fadeIn: -1 }, L.ctx), /must be >= 0/);
  const k = MT.apply(clips.sit_look_around, { op: 'ik', effector: 'hand1', fold: 'forward' }, L.ctx).clip;
  assert.strictEqual(k.ik.hand1.fold, 'forward');
  assert.deepStrictEqual(Object.keys(k.ik.hand1), ['space', 'fold', 'x', 'y', 'weight'], 'the options before the channels, as the editor writes them');
  assert.strictEqual(MT.apply(k, { op: 'ik', effector: 'hand1', fold: 'none' }, L.ctx).clip.ik.hand1.fold, undefined);
  assert.throws(() => MT.apply(clips.cheer, { op: 'ik', effector: 'hand1', fold: 'back' }, L.ctx), /has no target/);
  // order: a range replaced, the order after it restored; null from 0 clears the track
  const o = MT.apply(OLD_SHADE, { op: 'order', at: 0.5, until: 2.9667, value: 'farHandFront' }, L.ctx).clip;
  assert.deepStrictEqual(o.order, [{ t: 0.5, v: 'farHandFront' }, { t: 2.9667, v: null }]);
  assert.deepStrictEqual(MT.apply(OLD_SHADE, { op: 'order', at: 0, value: null }, L.ctx).clip.order, []);
  assert.throws(() => MT.apply(OLD_SHADE, { op: 'order', at: 1, value: 'sideways' }, L.ctx), /value is/);
  // swap: a part's attachment over a range, the one after it restored
  const sw = MT.apply(NEAR_SCRATCH, { op: 'swap', part: 'hand_near', at: 0.6, until: 2.1333, value: 'fist' }, L.ctx).clip;
  assert.deepStrictEqual(sw.swaps.hand_near, [{ t: 0.6, v: 'fist' }, { t: 2.1333, v: null }]);
  assert.strictEqual(MT.apply(NEAR_SCRATCH, { op: 'swap', part: 'hand_near', at: 0, value: null }, L.ctx).clip.swaps.hand_near, undefined);
  // key: an exact value on a bone or a target channel; an unkeyed (captured) target channel is refused
  const y = MT.apply(clips.stand_up, { op: 'key', channel: 'ik.hand1.weight', at: 0.4, v: 0.3 }, L.ctx).clip;
  assert.strictEqual(R.sampleKeys(y.ik.hand1.weight, 0.4), 0.3);
  const u = MT.apply(clips.wave, { op: 'key', channel: 'uarm0.rot', at: 0.3, v: 100 }, L.ctx).clip;
  assert.strictEqual(R.sampleKeys(u.bones.uarm0.rot, 0.3), 100);
  assert.throws(() => MT.apply(clips.sit_idle, { op: 'key', channel: 'ik.foot0.x', at: 0.3, v: 0 }, L.ctx), /no keys/);
  // pose: an angle is the turn nearest the clip's value that the joint can take (144, not -216, where the clip has -40)
  const p = MT.apply(NEAR_SCRATCH, { op: 'pose', pose: { 'farm0.rot': 144 }, bones: 'farm0', at: 0.7333 }, L.ctx).clip;
  assert.strictEqual(R.sampleKeys(p.bones.farm0.rot, 0.7333), 144);
  // overlap: the version 4 key, written after the fade; 0 takes it off and the version goes back down with it
  const ov = MT.apply(OLD_WAVE, { op: 'overlap', amount: 1 }, L.ctx).clip;
  assert.strictEqual(ov.overlap, 1); assert.strictEqual(ov.version, 4);
  assert(MT.clipJSON(ov).indexOf('"overlap": 1') > MT.clipJSON(ov).indexOf('"fade"'), 'overlap after the fade');
  const off = MT.apply(ov, { op: 'overlap', amount: 0 }, L.ctx).clip;
  assert.strictEqual(off.overlap, undefined); assert.strictEqual(off.version, OLD_WAVE.version);
  assert.throws(() => MT.apply(OLD_WAVE, { op: 'overlap', amount: 5 }, L.ctx), /0 to 4/);
});

// ---------- The transition audit (tools/motion/transitions.js) ----------
test('transition audit: the seated elbow flip, the swoop over the walk and the player\'s own findings; the fixes are quiet', () => {
  const { auditTransitions } = require('./motion/transitions.js');
  const { seatedLeadIn } = require('./motion.js');
  const T = path.join(EXAMPLES, 'transitions'), ex = n => JSON.parse(fs.readFileSync(path.join(T, `${n}.json`), 'utf8'));
  const audit = c => auditTransitions(L, c, { clips: L.setWith(c) });
  // the clips as they were before Roger took the fixes (31 October 2026), frozen under the examples' sources/
  const was = n => JSON.parse(fs.readFileSync(path.join(EXAMPLES, 'sources', `${n}.before-2026-10-31.json`), 'utf8'));
  const a = audit(was('sit_look_around')), b = audit(ex('sit_look_around_elbow'));
  assert(a.findings.some(f => f.check === 'speed jump' && /far elbow/.test(f.point) && f.value > 10000 && f.boundary === 'chain'), 'the far elbow flips at the hand-over from sit_idle');
  assert(b.score < 1, `sit_look_around_elbow scores ${b.score}`);
  assert(a.score > 20 * b.score, 'the fix is far quieter');
  // (the swoop is played as the player played it then, with each clip's own fades: since 1 November 2026 the player sizes a fade
  // by the pose gap it covers, which removes this one by itself)
  L.playerOptions = { gapFades: false };
  const s = audit(was('shrug')), sAgain = audit(was('shrug'));
  L.playerOptions = null;
  const s2 = audit(ex('shrug_soft_entry')), s3 = audit(was('shrug'));
  assert(s.findings.some(f => f.check === 'crossfade' && f.scene === 'over the walk' && f.boundary === 'in'), 'the shrug flicks in over the walk');
  assert(!s2.findings.some(f => f.check === 'crossfade' && f.vis >= 1), 'shrug_soft_entry fades in');
  assert(!s3.findings.some(f => f.check === 'crossfade'), 'with fades sized by the gap, the old shrug no longer swoops');
  // the walk's stop and start: what the player does there is reported as the player's, outside the clip's score; the whole body
  // no longer hops at them (it did by 600 to 1700 px/s under every clip until lab/rig.js's hip clamp eased in and out, backlog 11)
  assert(!a.player.some(f => f.point === 'whole body' || f.point === 'hip'), 'the stop or the start hops the whole body');
  assert(!a.findings.some(f => f.player), 'the player\'s findings are kept apart');
  // deterministic
  assert.strictEqual(JSON.stringify(sAgain.findings), JSON.stringify(s.findings));
  // the scenes play a seated clip after sit_down and sit_idle, as the app does
  const lead = seatedLeadIn(L.setWith(clips.sit_look_around), 'sit_look_around');
  assert.strictEqual(lead.play, 'sit_look_around_sit');
  assert.strictEqual(lead.clips.sit_look_around_sit.exit.next, 'sit_look_around_rest');
  assert.strictEqual(lead.clips.sit_look_around_rest.exit.next, 'sit_look_around');
  assert.strictEqual(seatedLeadIn(L.setWith(clips.stand_up), 'stand_up').play, 'sit_down');
});

// ---------- Compose (beat sheets) and styles ----------
const { composeCtx } = require('./motion.js');
const CTX = composeCtx(L);
const COMPOSE_EXAMPLES = path.resolve(ROOT, '..', '..', 'docs', 'specs', 'ui-mocks', 'actions', 'compose-examples');
const sheetOf = (name, beats, extra) => ({ format: MT.BEATS_FORMAT, version: 1, name, beats, ...(extra || {}) });
// A compiled clip and its chain: valid for the parser and the schema, on the fps grid, deterministic
function validComposed(r, what) {
  for (const c of [r.clip, ...r.extras]) {
    R.parseClip(c);
    const errs = validate(SCHEMA, JSON.parse(MT.clipJSON(c)));
    assert.deepStrictEqual(errs, [], `${what} ${c.name}: ${errs.join('; ')}`);
    for (const tr of MT.numericTracks(c)) {
      for (let j = 1; j < tr.keys.length; j++) assert(tr.keys[j].t > tr.keys[j - 1].t, `${what}: ${tr.path.join('.')} keys not increasing`);
      for (const k of tr.keys) { assert(Math.abs(k.t * 30 - Math.round(k.t * 30)) < 0.01, `${what}: ${tr.path.join('.')} key at ${k.t} off the grid`); assert(k.t <= c.duration + 1e-9, `${what}: key past the end`); }
    }
  }
}
const poseNames = Object.keys(L.ctx.poses);
const seatedPoses = new Set(Object.entries(CTX.poseExtras).filter(([, p]) => p.posture === 'seated').map(([n]) => n));

test('compose: every catalogue pose, on the body and on a part, compiles into a valid, deterministic clip', () => {
  for (const p of poseNames) {
    const seated = seatedPoses.has(p) || p === 'sit';
    for (const on of ['body', seated ? 'head' : 'arm0']) {
      const sheet = sheetOf(`t_${p}`, [{ pose: p, on, after: 0.6, hold: 0.4 }], seated ? { start: 'seated' } : {});
      const a = MT.compose(sheet, CTX), b = MT.compose(JSON.parse(JSON.stringify(sheet)), CTX);
      validComposed(a, `${p} on ${on}`);
      assert.strictEqual(MT.clipJSON(a.clip), MT.clipJSON(b.clip), `${p} on ${on} is not deterministic`);
      assert.strictEqual(a.clip.version, 2);
      if (seated) assert(a.extras.length === 1 && a.extras[0].exit.next === `t_${p}` && a.clip.exit.next === 'sit_idle', `${p}: the seated chain`);
    }
  }
  console.log(`   (${poseNames.length} poses)`);
});

test('compose: track, mask, mode and chain are inferred from what moves', () => {
  const wave = MT.compose(sheetOf('t_wave', [{ pose: 'wave_high', on: 'arm0', after: 0.4 }]), CTX).clip;
  assert.strictEqual(wave.layer.track, 'gesture'); assert.strictEqual(wave.layer.mode, 'override'); assert.strictEqual(wave.entry.locomotion, 'any');
  assert(wave.layer.mask.uarm0 === 1 && !('hip' in wave.layer.mask) && !('uarm1' in wave.layer.mask), 'only the waving arm');
  assert(wave.order.some(k => k.v === 'nearArmFront') && wave.swaps.hand_near, 'the pose library\'s draw order and hand come along');
  const nod = MT.compose(sheetOf('t_nod', [{ pose: 'nod_down', on: 'head', after: 0.3 }]), CTX).clip;
  assert.strictEqual(nod.layer.mode, 'additive'); assert.strictEqual(nod.layer.reference, 'stand');
  const bend = MT.compose(sheetOf('t_bend', [{ pose: 'hands_on_knees', after: 0.6, hold: 0.5, contacts: [{ hand: 0, on: 'knee0' }] }]), CTX);
  const c = bend.clip;
  assert.strictEqual(c.layer.track, 'body'); assert.strictEqual(c.entry.posture, 'stand');
  assert(!c.bones.thigh0 && !c.pins, 'legs stay with the stand unless named');
  assert.strictEqual(c.ik.hand0.space, 'thigh0'); assert(c.events.some(e => e.name === 'contact'));
  // anticipation: the hip rises a little before it sinks; follow-through: the head passes its pose and settles
  const hipY = c.bones.hip.y, stand = L.ctx.stand['hip.y'];
  assert(hipY.some(k => k.v > stand + 1e-3), 'a rise before the bend');
  // overlap: the head's keys trail the chest's
  assert(c.bones.head.rot[1].t > c.bones.chest.rot[1].t, 'the head after the chest');
  const legs = MT.compose(sheetOf('t_legs', [{ pose: 'crouch', on: 'legs,torso', after: 0.6, contacts: [{ foot: 0, planted: false }] }]), CTX).clip;
  assert(legs.layer.mask.thigh0 === 1 && legs.pins && legs.pins.foot0.some(k => k.v === 0), 'named legs are keyed and their feet locked unless lifted');
});

test('compose: every beat field (at, after, repeat, layers, inline channels, clip@t, adjust, contacts, look, swaps, order, events, ease)', () => {
  const sheet = sheetOf('t_all', [
    { pose: [{ pose: 'look_up_sky', on: 'spine', blend: 0.5 }, { 'head.rot': -12 }], look: 'sky', at: 0.5, hold: 0.2, eye: 'half', event: 'xLook' },
    { pose: 'stretch@1.4', on: 'arm1', after: 0.5, ease: 'soft', order: 'farHandFront', look: { x: 2, y: 5 } },
    { repeat: 2, beats: [{ adjust: { 'farm1.rot': 20 }, after: 0.2 }, { adjust: { 'farm1.rot': -20 }, after: 0.2, ease: 'snappy' }] },
    { pose: 'stand', on: 'arm1', after: 0.5, look: null, swaps: { eye: null } },
    { contacts: [{ hand: 0, on: 'hip' }], after: 0.5, hold: 0.3 },
    { pose: 'rest', after: 0.6 },
  ], { title: '全部', options: { anticipation: 0.15, overlap: 2, seed: 4 }, edits: [{ op: 'retime', factor: 1.1 }] });
  const r = MT.compose(sheet, CTX);
  validComposed(r, 't_all');
  const c = r.clip;
  assert(c.ik.look && c.ik.look.weight.some(k => k.v === 1), 'look');
  assert(c.swaps.eye[0].v === 'half' && c.swaps.eye.some(k => k.v === null), 'swaps set and reset');
  assert(c.events.some(e => e.name === 'xLook') && c.events.some(e => e.name === 'canInterrupt'), 'events');
  assert(c.ik.hand0.space === 'pelvis', 'a hand on the hip');
  assert.strictEqual(MT.compose(sheet, CTX).clip.duration, c.duration);
  // the same sheet with another seed differs only where the seed acts (the repeat, the drift of still parts)
  assert.notStrictEqual(MT.clipJSON(MT.compose({ ...sheet, options: { ...sheet.options, seed: 5 } }, CTX).clip), MT.clipJSON(c));
});

test('compose: refuses what it cannot make, with a reason', () => {
  const bad = [
    [sheetOf('t', [{ pose: 'stand', after: 0.5 }], { colour: 'red' }), /unknown key/],
    [sheetOf('t', [{ pose: 'no_such_pose' }]), /unknown pose/],
    [sheetOf('t', [{ pose: 'wave_high', at: 0.5 }, { pose: 'stand', at: 0.5 }]), /arrives/],
    [sheetOf('t', [{ contacts: [{ hand: 0, on: 'knee0' }], after: 0.5 }, { contacts: [{ hand: 0, on: 'head' }], after: 0.5 }]), /two spaces/],
    [sheetOf('t', [{ adjust: { 'elbow.rot': 3 } }]), /unknown channel/],
    [sheetOf('t', [{ repeat: 2, beats: [{ pose: 'stand', at: 1 }] }]), /repeat/],
    [{ ...sheetOf('t', []), format: 'nope' }, /format/],
  ];
  for (const [s, re] of bad) assert.throws(() => MT.compose(s, CTX), e => e.name === 'Error' && re.test(e.message), JSON.stringify(s).slice(0, 80));
});

test('style: every style keeps every clip valid and is deterministic; young and amount 0 change nothing', () => {
  const styles = Object.keys(MT.STYLES);
  for (const name of names) {
    for (const s of styles) {
      const a = MT.apply(clips[name], { op: 'style', style: s }, CTX), b = MT.apply(clips[name], { op: 'style', style: s }, CTX);
      R.parseClip(a.clip);
      assert.deepStrictEqual(validate(SCHEMA, JSON.parse(MT.clipJSON(a.clip))), [], `${name} ${s}`);
      assert.strictEqual(MT.clipJSON(a.clip), MT.clipJSON(b.clip), `${name} ${s} is not deterministic`);
      assert(!/\n/.test(a.summary));
    }
    assert.deepStrictEqual(MT.apply(clips[name], { op: 'style', style: 'young' }, CTX).clip, clips[name], `${name} young`);
    assert.deepStrictEqual(MT.apply(clips[name], { op: 'style', style: 'old', amount: 0 }, CTX).clip, clips[name], `${name} amount 0`);
    MT.apply(clips[name], { op: 'style', style: 'old,tired,sad' }, CTX);
  }
  const old = MT.apply(clips.stretch, { op: 'style', style: 'old' }, CTX).clip;
  assert(old.duration > clips.stretch.duration * 1.35, 'old is slower');
  for (const b of ['uarm0', 'uarm1']) for (const k of old.bones[b].rot) assert(k.v <= MT.STYLES.old.armCap + 1e-6, `old raises ${b} only to ${MT.STYLES.old.armCap}° (${k.v})`);
  assert(MT.apply(clips.wave, { op: 'style', style: 'lively' }, CTX).clip.duration < clips.wave.duration, 'lively is quicker');
  assert.throws(() => MT.apply(clips.wave, { op: 'style', style: 'grumpy' }, CTX), /unknown style/);
  console.log(`   (${names.length} clips x ${styles.length} styles)`);
});

test('the worked beat sheets reproduce their clips byte for byte (and their variants)', () => {
  const { sheetVariant, SHEET_VARIANTS } = require('./motion.js');
  const files = fs.existsSync(COMPOSE_EXAMPLES) ? fs.readdirSync(COMPOSE_EXAMPLES).filter(f => f.endsWith('.beats.json')) : [];
  let n = 0;
  for (const f of files) {
    const sheet = JSON.parse(fs.readFileSync(path.join(COMPOSE_EXAMPLES, f), 'utf8'));
    const runs = [{ name: sheet.name, sheet }];
    for (const v of SHEET_VARIANTS) runs.push({ name: `${sheet.name}_${v.label.toLowerCase()}`, sheet: { ...sheetVariant(MT, sheet, v), name: `${sheet.name}_${v.label.toLowerCase()}` } });
    for (const run of runs) {
      const want = path.join(COMPOSE_EXAMPLES, `${run.name}.json`);
      if (!fs.existsSync(want)) continue;
      const r = MT.compose(run.sheet, CTX);
      for (const c of [r.clip, ...r.extras]) {
        const file = path.join(COMPOSE_EXAMPLES, `${c.name}.json`);
        assert(fs.existsSync(file), `${f}: no ${c.name}.json beside it`);
        assert.strictEqual(MT.clipJSON(c), fs.readFileSync(file, 'utf8'), `${f} no longer gives ${c.name}.json (re-run motion.js make)`);
        n++;
      }
    }
  }
  assert(files.length >= 4, 'the four worked sentences');
  console.log(`   (${files.length} beat sheets, ${n} clips)`);
});

test('side view: the broken-looking stretch and the reversed raised elbow are flagged and their fixes are not; elbows and a hand inside the head are caught', () => {
  const { sideViewOf } = require('./motion/stats.js');
  const ex = n => JSON.parse(fs.readFileSync(path.join(EXAMPLES, `${n}.json`), 'utf8'));
  const flags = c => sideViewOf(L, c).filter(f => f.level === 'warning').map(f => f.text);
  assert(flags(ex('stretch_big_b')).some(t => /past vertical/.test(t) && /wrist bent back/.test(t)), 'stretch_big_b must flag');
  assert.deepStrictEqual(flags(ex('stretch_big_b2')), [], 'stretch_big_b2 must not flag');
  // Every canonical clip is clean since Roger adopted the far-hand fixes (31 October 2026, "先换上"); the clips they replaced, frozen
  // under sources/, keep the reversed elbow the check was made for
  for (const name of names) assert.deepStrictEqual(flags(clips[name]), [], `${name} is clean`);
  for (const name of ['scratch_head', 'wipe_sweat']) {
    assert(flags(ex(`sources/${name}.before-2026-10-31`)).some(t => /reversed joint/.test(t)), `the old ${name} must flag the reversed elbow`);
    assert.deepStrictEqual(flags(ex(`${name}_far_hand`)), [], `${name}_far_hand must not flag`);
  }
  const elbow = MT.apply(OLD_STRETCH, { op: 'offset', channels: ['farm0.rot'], by: -22, from: 1.0, to: 1.6 }, L.ctx).clip;
  assert(flags(elbow).some(t => /elbow bends/.test(t)), 'a backwards elbow');
  const s = JSON.parse(JSON.stringify(NEAR_SCRATCH));
  s.order = []; s.ik.hand0.y = s.ik.hand0.y.map(k => ({ ...k, v: k.v - 0.45 })); s.ik.hand0.x = s.ik.hand0.x.map(k => ({ ...k, v: k.v + 0.35 }));
  assert(flags(s).some(t => /disappears into the head/.test(t)), 'a hand inside the head');
  s.order = [{ t: 0, v: 'nearHandFront' }];
  assert(!flags(s).some(t => /disappears into the head/.test(t)), 'drawn in front, it is a touch');
  const wave = MT.apply(OLD_WAVE, { op: 'offset', channels: ['uarm0.rot'], by: 25, from: 0.6, to: 1.7 }, L.ctx).clip;
  assert(flags(wave).some(t => /front of the face/.test(t)), 'an arm held across the face');
});

test('in a page: inlined after rig.js in one scope (as lab/build.py inlines scripts), createMotionTune() finds the rig', () => {
  const vm = require('vm'), cut = f => { const t = fs.readFileSync(path.join(ROOT, 'lab', f), 'utf8'), i = t.indexOf("if (typeof module !== 'undefined')"); return i < 0 ? t : t.slice(0, i); };
  const ctx = vm.createContext({ clip: clips.stretch, out: null });
  vm.runInContext(`(() => { ${cut('rig.js')}\n${cut('motion-tune.js')}\nconst MT = createMotionTune(); out = MT.clipJSON(MT.apply(clip, { op: 'retime', factor: 1.2 }).clip); })();`, ctx);
  assert.strictEqual(ctx.out, MT.clipJSON(MT.apply(clips.stretch, { op: 'retime', factor: 1.2 }).clip));
});

console.log(`${n} tests passed`);
