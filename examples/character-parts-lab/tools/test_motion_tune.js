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
  // Each operation applies to most clips (the library's subtle ones, such as idle_breathe, may have no move to wind up)
  for (const e of CHANGING) {
    const mine = refused.filter(x => x.split(' ')[1] === `${e.op}:`).length;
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
  const s = MT.apply(clips.scratch_head, { op: 'mirror' }, L.ctx).clip;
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
  const c = clips.stretch, r = MT.apply(c, { op: 'retime', from: 1.6, to: 2.5, factor: 1.5 }, L.ctx).clip;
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
  const c = clips.stretch, h = MT.apply(c, { op: 'hold', at: 1.3333, duration: 0.4, drift: 0.1 }, L.ctx).clip;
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
  const c = clips.scratch_head, r = MT.apply(c, { op: 'offset', bones: 'head', by: 8 }, L.ctx).clip;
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
  const c = clips.scratch_head;
  const a = MT.apply(c, { op: 'vary', seed: 3 }, L.ctx).clip, b = MT.apply(c, { op: 'vary', seed: 3 }, L.ctx).clip, d = MT.apply(c, { op: 'vary', seed: 4 }, L.ctx).clip;
  assert.deepStrictEqual(a, b); assert.notDeepStrictEqual(a, d);
  for (const k of [0, a.ik.hand0.x.length - 1]) assert.deepStrictEqual(a.ik.hand0.x[k], c.ik.hand0.x[k], 'first and last keys stay');
  const xt = a.ik.hand0.x.map(k => k.t), yt = a.ik.hand0.y.map(k => k.t);
  assert.deepStrictEqual(xt, yt, 'x and y of a target keep their keys together');
  const m = MT.apply(clips.sit_idle, { op: 'micro', seed: 2 }, L.ctx).clip;
  assert(MT.numericTracks(m).reduce((s, tr) => s + tr.keys.length, 0) > MT.numericTracks(clips.sit_idle).reduce((s, tr) => s + tr.keys.length, 0), 'micro adds keys in holds');
  const moves = MT.findMoves(clips.stretch, 'body');
  assert(moves.length >= 3, 'stretch: sink, rise, release');
  assert(moves.some(mv => mv.start >= 1.4 && mv.start <= 1.8 && mv.end >= 2.2), 'the release');
});

test('edit lists in the tuning examples reproduce their variants', () => {
  const { loadEdits } = require('./motion.js');
  const files = fs.existsSync(EXAMPLES) ? fs.readdirSync(EXAMPLES).filter(f => f.endsWith('.edits.json')) : [];
  for (const f of files) {
    const { clip, edits } = loadEdits(L, path.join(EXAMPLES, f));
    const out = MT.applyEdits(clip, edits, L.ctx).clip, want = path.join(EXAMPLES, `${out.name}.json`);
    assert(fs.existsSync(want), `${f}: no ${out.name}.json beside it`);
    assert.strictEqual(MT.clipJSON(out), fs.readFileSync(want, 'utf8'), `${f} no longer gives ${out.name}.json (re-run motion.js apply)`);
  }
  console.log(`   (${files.length} edit lists)`);
});

test('in a page: inlined after rig.js in one scope (as lab/build.py inlines scripts), createMotionTune() finds the rig', () => {
  const vm = require('vm'), cut = f => { const t = fs.readFileSync(path.join(ROOT, 'lab', f), 'utf8'), i = t.indexOf("if (typeof module !== 'undefined')"); return i < 0 ? t : t.slice(0, i); };
  const ctx = vm.createContext({ clip: clips.stretch, out: null });
  vm.runInContext(`(() => { ${cut('rig.js')}\n${cut('motion-tune.js')}\nconst MT = createMotionTune(); out = MT.clipJSON(MT.apply(clip, { op: 'retime', factor: 1.2 }).clip); })();`, ctx);
  assert.strictEqual(ctx.out, MT.clipJSON(MT.apply(clips.stretch, { op: 'retime', factor: 1.2 }).clip));
});

console.log(`${n} tests passed`);
