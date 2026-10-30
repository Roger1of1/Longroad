// Golden frames of the action player for the FigureRig tests, exported from the JS parts lab (examples/character-parts-lab: the
// player is createActionPlayer in lab/rig.js, the clips are clips/*.json, the walk sets walk-variants.json). A build-time tool:
// never shipped, never run by tests. Regenerate it with the walk's fixture (export_lab_poses.js) after an art, rig or clip change.
//
//   node tools/figure-rig/export_lab_clips.js [--lab <dir>] [--out <file>]
//
// <dir> is the lab (default examples/character-parts-lab); <file> defaults to tools/figure-rig/fixtures/lab-clip-frames.json.
// Pure Node: the player has no DOM, so lab/rig.js is required as it is (no page, no Playwright).
//
// Each scenario is a player (options), a list of calls by frame and a frame rate; the script plays it and records, at every
// SAMPLE-th frame and the last, the final joints (FORMAT.md: "The player returns per update"), and at every frame the events,
// swaps, draw order and locomotion. The calls it made (a release one second after a held clip starts) are written out, so the
// Swift tests replay exactly the same calls. Stills (the player's evalStatic) sample every clip at three of its times, and two
// frames carry every part's skinned mesh (the hair bending with its follow-through). Values are in the lab's units (y up;
// 1 unit = 240 PSD px), rounded to 1e-8 (joints, 2.4e-6 px) and 1e-6 (mesh points, 2.4e-4 px): far below the tests' 0.01 px.
'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..');
const args = process.argv.slice(2);
const option = (name, fallback) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : fallback; };
const LAB = path.resolve(option('--lab', path.join(ROOT, 'examples', 'character-parts-lab')));
const OUT = path.resolve(option('--out', path.join(ROOT, 'tools', 'figure-rig', 'fixtures', 'lab-clip-frames.json')));
const R = require(path.join(LAB, 'lab', 'rig.js'));

const ART = {
  parts: JSON.parse(fs.readFileSync(path.join(LAB, 'art', 'parts.json'), 'utf8')).parts,
  landmarks: JSON.parse(fs.readFileSync(path.join(LAB, 'art', 'landmarks.json'), 'utf8')),
};
const WALKS = JSON.parse(fs.readFileSync(path.join(LAB, 'walk-variants.json'), 'utf8'));
const LAB_CLIPS = {};
for (const f of fs.readdirSync(path.join(LAB, 'clips')).sort()) {
  if (!f.endsWith('.json') || f === 'clip.schema.json') continue;
  const c = JSON.parse(fs.readFileSync(path.join(LAB, 'clips', f), 'utf8'));
  LAB_CLIPS[c.name] = c;
}

// Clips for what the lab's own clips do not use: the additive mode, entry over the walk, an inner loop, the named and array
// Béziers, hold and linear keys, custom events, root.x keys (the root hand-off), a toe and shoulder keys, hand targets in the
// chest and ground spaces, a foot target in root space with every channel keyed, an instant fade in.
const k = (t, v, ease) => ease === undefined ? { t, v } : { t, v, ease };
const SYNTHETIC = {
  test_nod: {
    format: 'longroad-clip', version: 1, name: 'test_nod', duration: 2, loop: { start: 0.4, end: 1.2 },
    layer: { track: 'gesture', mode: 'additive', mask: { head: 1, neck: 0.5, chest: 1, shoulder0: 1 } },
    fade: { in: 0.15, out: 0.4 }, entry: { locomotion: 'any' },
    bones: {
      head: { rot: [k(0, 0, 'inOut'), k(0.4, 9, 'backOut'), k(0.8, -4, [0.2, 0.9, 0.4, 1.4]), k(1.2, 0, 'hold'), k(1.6, 6, 'linear'), k(2, 0)] },
      neck: { rot: [k(0, 0, 'backIn'), k(1, 5, 'backInOut'), k(2, 0)] },
      chest: { rot: [k(0, 0, 'in'), k(1, 2, 'out'), k(2, 0)] },
      shoulder0: { y: [k(0, 0), k(0.5, 0.02), k(1, -0.01), k(1.5, 0.015), k(2, 0)] },
    },
    swaps: { features: [k(0.5, 'eyesHalf'), k(1.4, null)] },
    events: [{ t: 0.2, name: 'xSound', data: { cue: 'hmm' } }, { t: 0.4, name: 'loopStart' }, { t: 1.5, name: 'canInterrupt' }],
  },
  test_reach: {
    format: 'longroad-clip', version: 1, name: 'test_reach', duration: 1.8,
    layer: { track: 'body', mode: 'override', mask: { root: 1, hip: 0.8, pelvis: 1, chest: 1, uarm0: 1, farm0: 1, uarm1: 1, farm1: 1, shoulder1: 1, toe1: 1, thigh1: 0.5 } },
    fade: { in: 0, out: 0.5 }, entry: { locomotion: 'stand' },
    bones: {
      root: { x: [k(0, 0), k(0.6, 0.12, 'linear'), k(1.8, 0.3)] },
      hip: { y: [k(0, 2.08), k(0.9, 1.98), k(1.8, 2.06)] },
      pelvis: { rot: [k(0, 0), k(0.6, 12), k(1.2, 18), k(1.8, 4)] },
      chest: { rot: [k(0, 0), k(0.9, 8), k(1.8, 2)] },
      uarm0: { rot: [k(0, 4), k(0.6, 60), k(1.2, 85), k(1.8, 20)] },
      farm0: { rot: [k(0, 10), k(0.9, 30), k(1.8, 12)] },
      uarm1: { rot: [k(0, -3), k(0.9, 40), k(1.8, 0)] },
      farm1: { rot: [k(0, 8), k(1.8, 20)] },
      shoulder1: { x: [k(0, 0), k(0.9, 0.03), k(1.8, 0)] },
      toe1: { rot: [k(0, 0), k(0.9, 15), k(1.8, 0)] },
      thigh1: { rot: [k(0, 10), k(0.9, 25), k(1.8, 12)] },
    },
    ik: {
      foot0: { space: 'root', x: [k(0, 0.1), k(0.9, 0.18), k(1.8, 0.1)], y: [k(0, 0), k(0.9, 0.03), k(1.8, 0)], roll: [k(0, 0), k(0.9, -12), k(1.8, 0)], weight: [k(0, 1)] },
      hand0: { space: 'ground', x: [k(0, 0.8), k(1.8, 1.0)], y: [k(0, 2.4), k(1.8, 2.6)], weight: [k(0, 0), k(0.5, 0, 'hold'), k(0.7, 0.8), k(1.4, 0.8), k(1.6, 0)] },
      hand1: { space: 'chest', weight: [k(0, 0), k(0.3, 1), k(1.2, 1), k(1.5, 0)] },
    },
    order: [k(0.4, 'nearArmFront'), k(1.5, null)],
    swaps: { hand_near: [k(0.6, 'open'), k(1.3, null)], eye_hi: [k(0.2, 'none'), k(0.4, null)] },
    events: [{ t: 0.9, name: 'contact', data: { part: 'hand_near' } }, { t: 1.0, name: 'canInterrupt' }],
  },
};
const CLIPS = { ...LAB_CLIPS, ...SYNTHETIC };
for (const c of Object.values(SYNTHETIC)) R.parseClip(c);

const SAMPLE = 10;   // at 30 fps: three samples a second
// The scenarios. `options`: createActionPlayer's (the walk set defaults to walk-variants.json's chosen set, C); `start`: the
// calls before the first frame; `at`: calls before a frame's update; `releaseHeld`: release a held clip's track this many
// frames after it starts; `until`: stop once the player is idle and standing (or walking, after a walk call) for 5 frames.
const SCENARIOS = [];
for (const name of ['sit_down', 'scratch_head', 'stretch', 'stand_up', 'sit_idle']) for (const slope of [0, 5]) {
  SCENARIOS.push({ name: `walk_${name}_${slope}`, options: { slope, seed: 1 }, fps: 30, maxFrames: 600,
    start: [['startWalking', -4], ['play', name]], releaseHeld: 30, until: 'idle', mesh: name === 'stretch' && slope === 5 ? [75] : [] });
}
SCENARIOS.push({ name: 'stop_start', options: { slope: 5, seed: 3 }, fps: 240, frames: 1440, sample: 48,
  start: [['startWalking', 0], ['stop']], at: { 720: [['walk']] } });
SCENARIOS.push({ name: 'seat_high', options: { slope: 0, seed: 1 }, fps: 30, frames: 60,
  start: [['startStanding', 0], ['setSeat', { x: -0.45, height: 0.95, depth: 1 }], ['play', 'sit_down']] });
SCENARIOS.push({ name: 'blinks_stand', options: { slope: 5, seed: 3 }, fps: 30, frames: 600, sample: 30, start: [['startStanding', 0]] });
SCENARIOS.push({ name: 'gesture_over_sit', options: { slope: 0, seed: 2 }, fps: 30, maxFrames: 600,
  start: [['startStanding', 0, 1], ['play', 'sit_down']], at: { 75: [['play', 'scratch_head']], 200: [['release', 'body']] },
  until: 'idle', mesh: [110] });
SCENARIOS.push({ name: 'old_care_plain', options: { body: 3, spirit: 2, slope: 11, seed: 7, secondary: false, breathing: false },
  fps: 30, maxFrames: 600, start: [['startWalking', 1.5, 0.3], ['play', 'stretch', 0.6]], at: { 160: [['walk']] }, until: 'walking' });
SCENARIOS.push({ name: 'synthetic', options: { slope: 5, seed: 11, blinks: false }, fps: 30, maxFrames: 600,
  start: [['startWalking', 0], ['play', 'test_nod']], at: { 50: [['play', 'test_reach']], 70: [['release', 'gesture']], 150: [['walk']] },
  until: 'walking' });
SCENARIOS.push({ name: 'synthetic_slope_change', options: { slope: 0, seed: 5 }, fps: 30, frames: 150,
  start: [['startStanding', 0.5], ['play', 'test_reach', 0.25]], at: { 20: [['setSlope', 5]], 40: [['play', 'test_nod']], 60: [['setSeat', null]] } });

const r8 = v => Math.round(v * 1e8) / 1e8, r6 = v => Math.round(v * 1e6) / 1e6;
const pt = p => [r8(p.x), r8(p.y)];
function joints(J) {
  return {
    hip: pt(J.hip), spineMid: pt(J.spineMid), neck: pt(J.neck), headBase: pt(J.headBase), head: pt(J.head), headAngle: r8(J.headAngle),
    legs: J.leg.map(l => ({ knee: pt(l.knee), ankle: pt(l.ankle), pitch: r8(l.pitch), toe: r8(l.toe || 0), miss: r8(l.miss) })),
    arms: J.arm.map(a => ({ shoulder: pt(a.shoulder), elbow: pt(a.elbow), wrist: pt(a.wrist), hand: pt(a.hand), bow: r8(a.bow || 0) })),
    tail: J.tail.map(pt), tailAngles: J.tailAng.map(r8), hairRotation: r8(J.hairRot || 0),
  };
}
function mesh(rig) {
  const parts = {};
  for (const m of rig.meshes) {
    const pos = [];
    for (let i = 0; i < m.n; i++) pos.push(r6(m.pos[2 * i]), r6(m.pos[2 * i + 1]));
    parts[m.name] = { vertices: m.n, positions: pos };
  }
  return parts;
}
const sortedSwaps = s => Object.fromEntries(Object.keys(s).sort().map(k2 => [k2, s[k2]]));

function apply(p, call) {
  const [fn, ...a] = call;
  if (fn === 'play') p.play(a[0], a[1] === undefined ? undefined : { fade: a[1] });
  else p[fn](...a);
}

function play(sc) {
  const p = R.createActionPlayer(ART, WALKS, { clips: CLIPS, ...sc.options });
  const calls = [];
  const call = (frame, c) => { calls.push({ frame, call: c }); apply(p, c); };
  for (const c of sc.start) call(0, c);
  const frames = [], timeline = [], meshes = [];
  const sampleEvery = sc.sample || SAMPLE, total = sc.frames || sc.maxFrames;
  let releases = [], walkCalled = sc.start.some(c => c[0] === 'walk'), idleFor = 0, started = false, last = '';
  for (let f = 0; f < total; f++) {
    for (const c of (sc.at && sc.at[f]) || []) { call(f, c); if (c[0] === 'walk') walkCalled = true; }
    for (const r of releases.filter(x => x.frame === f)) call(f, ['release', r.track]);
    releases = releases.filter(x => x.frame !== f);
    const F = p.update(1 / sc.fps);
    for (const e of F.events) {
      if (e.name === 'clipStart') { started = true; const c = CLIPS[e.source]; if (c.loop && sc.releaseHeld) releases.push({ frame: f + 1 + sc.releaseHeld, track: c.layer && c.layer.track || 'body' }); }
    }
    const state = JSON.stringify([F.loco, sortedSwaps(F.swaps), F.order || null]);
    if (F.events.length || state !== last) {
      timeline.push({ frame: f, events: F.events.map(e => [e.name, e.source]), loco: F.loco, swaps: sortedSwaps(F.swaps), order: F.order || null });
      last = state;
    }
    const done = sc.until === 'idle' ? started && !p.busy() && p.loco === 'stand' : sc.until === 'walking' ? walkCalled && !p.busy() && p.loco === 'walk' : false;
    idleFor = done ? idleFor + 1 : 0;
    const end = f === total - 1 || idleFor >= 5;
    if (f % sampleEvery === sampleEvery - 1 || end) {
      frames.push({ frame: f, t: r8(F.t), loco: F.loco, walkShare: r8(F.walkW), root: r8(p.root), busy: p.busy(), joints: joints(F.J) });
    }
    if ((sc.mesh || []).includes(f)) { p.rig.pose(F.J); meshes.push({ frame: f, parts: mesh(p.rig) }); }
    if (end) { if (sc.until && idleFor < 5) throw new Error(`${sc.name}: did not finish in ${total} frames`); break; }
  }
  return { name: sc.name, options: sc.options, fps: sc.fps, calls, frames, timeline, meshes, lastFrame: frames[frames.length - 1].frame };
}

function stills() {
  const out = [];
  for (const slope of [0, 5]) {
    const p = R.createActionPlayer(ART, WALKS, { clips: CLIPS, slope, seed: 1 });
    for (const [name, clip] of Object.entries(p.clips)) for (const share of [0.2, 0.5, 0.8]) for (const front of slope ? [1] : [0]) {
      const t = r8(clip.duration * share), S = p.evalStatic(clip, t, { front });
      out.push({ clip: name, t, slope, front, joints: joints(S.J), swaps: sortedSwaps(S.swaps), order: S.order || null });
    }
  }
  return out;
}

const fixture = {
  comment: 'Golden frames of the parts lab\'s action player (lab/rig.js createActionPlayer, clips/, walk-variants.json) for Tests/FigureRigTests. Written by tools/figure-rig/export_lab_clips.js; do not edit.',
  units: 'lab space: 1 unit = 240 PSD px, y up, world coordinates (the player\'s origin); angles in degrees, tailAngles in radians',
  stepHz: 240, walkSet: WALKS.chosen,
  syntheticClips: SYNTHETIC,
  scenarios: SCENARIOS.map(play),
  stills: stills(),
};
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, JSON.stringify(fixture) + '\n');
const sizes = fixture.scenarios.map(s => `${s.name} ${s.lastFrame + 1}`).join(', ');
console.log(`${OUT} (${fs.statSync(OUT).size.toLocaleString()} bytes): ${sizes}; ${fixture.stills.length} stills`);
