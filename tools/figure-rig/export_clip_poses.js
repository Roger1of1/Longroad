// Golden frames of the action player for the FigureRig tests, exported from the JS parts lab (examples/character-parts-lab: the
// player `createActionPlayer` in lab/rig.js, the clips in clips/, walk set C from walk-variants.json). A build-time tool: never
// shipped, never run by tests.
//
//   node tools/figure-rig/export_clip_poses.js [--lab <dir>] [--out <file>] [--director <file>]
//
// <dir> is the lab (default examples/character-parts-lab); <file> defaults to tools/figure-rig/fixtures/lab-clip-poses.json and
// the director's to tools/figure-rig/fixtures/lab-director.json. lab/rig.js and lab/editor-states.js are pure JavaScript with no
// DOM, so they are loaded straight into Node (the lab page runs the same files in Chromium's V8); nothing else is needed.
//
// Each sequence drives one player in 1/240 s steps (`update(1 / 240)`), issuing commands (play, release, stop, walk, cut) at
// steps chosen from what happened (a clip starting, a loop wrapping); the steps are written into the fixture as a script, so
// the Swift test replays the same calls. Every SAMPLE_EVERY steps: the joints, the hair's and the tufts' turns, the root, the
// walk's share and the look-at; every step: the events, the attachments and draw order when they change, the locomotion when
// it changes. A second player with the step 2 slots (`parts: 'v2'`, the stand-ins from tools/load_art.js) runs the same script
// in lockstep: its joints must be the first's, and its attachments (in the slots' names) are recorded too, with the slots'
// skinned meshes at a few steps.
//
// The clips: the lab's clips/ (format version 2), the frozen version 1 copies in tools/fixtures/clips-v1/ (one sequence plays
// them: the back-compatibility check), and test clips defined here that use every version 2 key the lab's clips do not
// (tin/tout, layer.reference, weighted exit.next, ik.look, bone spaces, rot, reach, slot swaps, draw-order moves, pins,
// springs); the fixture carries their JSON text, so the Swift test reads exactly these files.
//
// Stills (the player's `evalStatic`, the editor's pose, which the Swift player's `still(of:at:)` ports): every clip in clips/
// and every test clip at three of its times over the still stand on level ground; the clips that name their feet by stance or
// move a foot relative to its contact also on 5° with the far foot in front, and the seated clips on a higher seat given from
// outside. Each still: its joints (as the samples'), its attachments in both art sets' names, its draw order and its look-at.
//
// The director (lab/editor-states.js, `createDirector`, over clips/states.json): a few scripts of triggers, stepped at 1/240 s,
// recording the director's state changes and every step's player events.
// Points are in world PSD px: x along the level from where the player started, y down (lab space × 240, y flipped).
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const ROOT = path.resolve(__dirname, '..', '..');
const args = process.argv.slice(2);
const option = (name, fallback) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : fallback; };
const LAB = path.resolve(option('--lab', path.join(ROOT, 'examples', 'character-parts-lab')));
const OUT = path.resolve(option('--out', path.join(ROOT, 'tools', 'figure-rig', 'fixtures', 'lab-clip-poses.json')));
const OUT_DIRECTOR = path.resolve(option('--director', path.join(ROOT, 'tools', 'figure-rig', 'fixtures', 'lab-director.json')));

const R = require(path.join(LAB, 'lab', 'rig.js'));
const S = require(path.join(LAB, 'lab', 'editor-states.js'));
const { loadArt } = require(path.join(LAB, 'tools', 'load_art.js'));
const read = f => fs.readFileSync(path.join(LAB, f), 'utf8');
const ART = { parts: JSON.parse(read('art/parts.json')).parts, landmarks: JSON.parse(read('art/landmarks.json')) };
const ART2 = loadArt();   // the first PSD's parts and the step 2 images (the stand-ins)
const WALKS = JSON.parse(read('walk-variants.json'));
// Clip files: every JSON whose format is the clip format (clips/ also holds states.json and, later, poses.json)
const clipDir = dir => fs.readdirSync(path.join(LAB, dir)).filter(f => f.endsWith('.json')).sort()
  .filter(f => { try { return JSON.parse(read(dir + '/' + f)).format === 'longroad-clip'; } catch (e) { return false; } });
const clipFiles = clipDir('clips'), v1Files = clipDir('tools/fixtures/clips-v1');
const LAB_CLIPS = {}, V1_CLIPS = {};
for (const f of clipFiles) { const c = JSON.parse(read('clips/' + f)); LAB_CLIPS[c.name] = c; }
for (const f of v1Files) { const c = JSON.parse(read('tools/fixtures/clips-v1/' + f)); V1_CLIPS[c.name] = c; }

// Test clips for the version 2 keys the lab's clips do not use yet. Each must read (parseClip) and need version 2.
const K = (...kv) => kv.map(([t, v, more]) => ({ t, v, ...(more || {}) }));
const TEST_CLIPS = [
  {
    format: 'longroad-clip', version: 2, name: 't_look', title: '抬头看',
    note: 'Test clip (tools/figure-rig/export_clip_poses.js): the look-at with hands on the head and the chest, key slopes, springs.',
    duration: 3, layer: { track: 'gesture', mask: { chest: 1, neck: 1, head: 1, uarm0: 1, farm0: 1, hand0: 1, uarm1: 1, farm1: 1, hand1: 1 } },
    fade: { in: 0.3, out: 0.4 }, entry: { locomotion: 'any', posture: 'stand' }, exit: { next: null, posture: 'stand' },
    bones: {
      chest: { rot: K([0, 0, { tout: 10 }], [1.5, 6, { tin: -4, tout: 4 }], [3, 0]) },
      uarm0: { rot: K([0, 4], [0.8, 150, { ease: 'out' }], [2.4, 150], [3, 4]) }, farm0: { rot: K([0, 10], [0.8, 60], [3, 10]) },
    },
    ik: {
      look: { space: 'ground', x: K([0, 2.5], [1.2, 0.8, { ease: 'inOut' }], [2.2, 0.5]), y: K([0, 3], [1.2, 9], [2.2, 6]), weight: K([0, 0], [0.4, 1], [2.6, 1], [3, 0]) },
      hand0: { space: 'head', fold: 'back', x: K([0, -0.12]), y: K([0, 0.95], [2, 1.05, { tin: 0.2 }]), weight: K([0, 0], [0.6, 1], [2.4, 1], [2.8, 0]) },
      hand1: { space: 'chest', weight: K([0, 0], [0.5, 1], [1.5, 1], [2, 0], [2.2, 0], [2.5, 1], [2.9, 0]) },
    },
    swaps: { mouth: K([1, 'yawn'], [2, null]), eye: K([2.3, 'smile'], [2.7, null]) },
    springs: {
      // (the hair and the tufts are rigid with the head by default since 9 November 2026: this clip asks for their follow-through)
      head: { stiffness: 1.5, mix: K([0, 1], [1.5, 2], [3, 1]) }, hair: { damping: 0.15, gain: 0.4, mix: K([0, 1]) }, scarf: { gravity: 0.5, wind: 8, mix: K([0, 1.5]) },
      tuft0: { wind: 3, mix: K([0, 1]) }, farm0: { gain: -0.2, limit: 20 },
    },
    events: [{ t: 1, name: 'xGaze' }],
  },
  {
    format: 'longroad-clip', version: 2, name: 't_reach', title: '摸腿',
    note: 'Test clip: a hand in the other arm\'s space listed first and captured, reach, rot, fold, slot swaps, draw-order moves.',
    duration: 2.4, layer: { track: 'gesture', mask: { uarm0: 1, farm0: 1, hand0: 1, uarm1: 1, farm1: 1, hand1: 1 } },
    bones: { uarm1: { rot: K([0, -3], [1, 40]) }, farm1: { rot: K([0, 8], [1, 60]) } },
    ik: {
      hand1: { space: 'farm0', reach: 'hand', x: K([0, 0.05]), weight: K([0, 0], [0.6, 1], [1.8, 1], [2.4, 0]) },
      hand0: { space: 'thigh0', reach: 'hand', fold: 'forward', rot: K([0, 20], [1.2, -10]), x: K([0, 0.18]), y: K([0, 0.6]), weight: K([0, 0], [0.5, 1], [1.9, 1], [2.4, 0]) },
    },
    swaps: { hand_far: K([0.4, 'fist'], [2, null]), hand_near: K([0.5, 'palm_up'], [2, null]), torso: K([1.9, 'none'], [2.1, null]) },
    order: K([0.3, [{ move: ['hand_far'], before: 'face' }, { move: ['hand_near', 'farm_near'], after: 'scarf_tail' }]], [1.2, 'farHandFront'],
      [1.6, { move: ['uarm_far', 'farm_far'], after: 'torso' }], [2.2, null]),
    events: [{ t: 0.6, name: 'contact', data: { part: 'hand1' } }],
  },
  {
    format: 'longroad-clip', version: 2, name: 't_sway', note: 'Test clip: additive from the stand (layer.reference: stand).',
    duration: 2, layer: { track: 'gesture', mode: 'additive', reference: 'stand', mask: { pelvis: 1, chest: 0.5, head: 1 } }, entry: { locomotion: 'any' },
    bones: { pelvis: { rot: K([0, 0], [1, 8], [2, 0]) }, chest: { rot: K([0, 0], [1, -6, { ease: 'backOut' }], [2, 0]) }, head: { rot: K([0, -3], [1, 5], [2, -3]) } },
  },
  {
    format: 'longroad-clip', version: 2, name: 't_nod', note: 'Test clip: additive from its own start (layer.reference: start), root.x without an anchor.',
    duration: 1.2, layer: { track: 'gesture', mode: 'additive', reference: 'start' }, fade: { in: 0.15, out: 0.2 },
    bones: { neck: { rot: K([0, 2], [0.5, 12, { tout: 0 }], [1.2, 2, { tin: -30 }]) }, root: { x: K([0, 0.5], [1.2, 0.55]) } },
  },
  {
    format: 'longroad-clip', version: 2, name: 't_lunge', note: 'Test clip: foot locks (pins), a weighted exit, spring settings.',
    duration: 2.5, layer: { track: 'body', mask: { hip: 1, pelvis: 1, thigh0: 1, shin0: 1, thigh1: 1, shin1: 1 } },
    bones: {
      hip: { x: K([0, 0.02], [1, 0.25], [2.5, 0.02]), y: K([0, 2.05], [1, 1.86], [2.5, 2.05]) }, pelvis: { rot: K([0, 2], [1, 14], [2.5, 2]) },
      thigh0: { rot: K([0, 18], [1, 50], [2.5, 18]) }, shin0: { rot: K([0, 24], [1, 70], [2.5, 24]) }, thigh1: { rot: K([0, 10], [2.5, 10]) }, shin1: { rot: K([0, 26], [2.5, 26]) },
    },
    pins: { foot0: K([0, 1], [1.2, 1], [1.6, 0], [2.5, 1]), foot1: K([0, 1]) },
    exit: { next: [{ name: 't_rest_a', weight: 1 }, { name: 't_rest_b', weight: 3 }] },
    springs: { farm0: { stiffness: 4, gain: -0.1 }, bow1: { limit: 0.03 }, hand1: { mix: K([0, 0.5], [2.5, 2]) } },
  },
  { format: 'longroad-clip', version: 2, name: 't_rest_a', duration: 0.8, layer: { track: 'body', mask: { chest: 1 } }, fade: { in: 0.25, out: 0.25 },
    exit: { next: null, posture: 'stand' }, bones: { chest: { rot: K([0, 0], [0.4, 8], [0.8, 0]) } } },
  { format: 'longroad-clip', version: 2, name: 't_rest_b', duration: 1, layer: { track: 'body', mask: { neck: 1 } }, fade: { in: 0.25, out: 0.25 },
    exit: { next: [{ name: 't_rest_a', weight: 1 }] }, bones: { neck: { rot: K([0, 0], [0.5, -10], [1, 0]) } } },
  // Version 3: the feet by stance (footFront, footBack in ik and pins) and foot targets relative to the foot's contact
  {
    format: 'longroad-clip', version: 3, name: 't_step', title: '上一步',
    note: 'Test clip: the back foot (footBack, relative) steps 0.6 forward and the root 0.3, so the stand hands over with the other foot in front.',
    duration: 1.7, fade: { in: 0.2, out: 0.3 }, layer: { track: 'body', mask: { root: 1 } },
    bones: { root: { x: K([0, 0], [0.25, 0], [0.4, -0.02], [1.1, 0.3]) } },
    ik: {
      footBack: { space: 'ground', relative: true, x: K([0, 0], [0.4, 0], [0.9, 0.6]), y: K([0, 0], [0.4, 0], [0.65, 0.08], [0.95, 0]),
        roll: K([0, 0], [0.25, 0], [0.4, -15], [0.7, 5, { tout: 0 }], [0.95, 0]), weight: K([0, 1]) },
    },
    pins: { footFront: K([0, 1]) },
  },
  {
    format: 'longroad-clip', version: 3, name: 't_tap', title: '点脚',
    note: 'Test clip: a relative target by side (foot0) in root space while the root sways, the other foot locked by side.',
    duration: 2, fade: { in: 0.2, out: 0.3 }, layer: { track: 'body', mask: { root: 1, hip: 1 } },
    bones: { root: { x: K([0, 0], [0.8, 0.06], [2, 0]) }, hip: { y: K([0, 2.08], [0.8, 2.05], [2, 2.08]) } },
    ik: {
      foot0: { space: 'root', relative: true, x: K([0, 0], [0.3, 0], [0.8, 0.25], [1.4, 0]), y: K([0, 0], [0.3, 0], [0.55, 0.12], [1.4, 0]),
        roll: K([0, 0], [0.8, 18], [1.4, 0]), weight: K([0, 1]) },
    },
    pins: { foot1: K([0, 1]) },
  },
  {
    format: 'longroad-clip', version: 3, name: 't_lift', title: '抬脚',
    note: 'Test clip: the front foot lifted by stance (footFront, relative: y and roll only), the back foot partly freed by a stance pin; cut before its end.',
    duration: 3, fade: { in: 0.25, out: 0.3 }, layer: { track: 'body', mask: { hip: 1, pelvis: 1 } },
    bones: { hip: { x: K([0, 0], [1, -0.08]), y: K([0, 2.08], [1, 2.04]) }, pelvis: { rot: K([0, 0], [1, -4]) } },
    ik: { footFront: { space: 'ground', relative: true, y: K([0, 0], [0.4, 0], [1.2, 0.2]), roll: K([0, 0], [1.2, 25]), weight: K([0, 1], [2.6, 1], [3, 0]) } },
    pins: { footBack: K([0, 1], [0.8, 1], [1.4, 0.5]) },
  },
  // Version 4: overlap, with a hand target that takes the arm halfway through (the lag gives way by its weight)
  {
    format: 'longroad-clip', version: 4, name: 't_overlap', title: '挥两下',
    note: 'Test clip: overlap 1.5 on a two-beat arm swing and a nod; the near hand then reaches the chest by IK (its arm\'s lag gives way).',
    duration: 2.4, overlap: 1.5, fade: { in: 0.25, out: 0.3 }, entry: { locomotion: 'any' },
    layer: { track: 'gesture', mask: { neck: 1, head: 1, uarm0: 1, farm0: 1, hand0: 1 } },
    bones: {
      uarm0: { rot: K([0, 4], [0.4, 80], [0.8, 30], [1.2, 80], [1.6, 20], [2.4, 4]) }, farm0: { rot: K([0, 10], [0.4, 50], [0.8, 20], [1.2, 50], [2.4, 10]) },
      hand0: { rot: K([0, 6], [0.4, 30], [0.8, -10], [1.2, 30], [2.4, 6]) },
      neck: { rot: K([0, 0], [0.5, 8], [1, -2], [2.4, 0]) }, head: { rot: K([0, -3], [0.6, 6], [1.1, -6], [2.4, -3]) },
    },
    ik: { hand0: { space: 'chest', reach: 'hand', x: K([0, 0.35]), y: K([0, 0.55]), weight: K([0, 0], [1.4, 0], [1.7, 1], [2.0, 1], [2.3, 0]) } },
  },
  // Version 5: corrective deformations (deform), on a bending part with two shapes (one keyed with slopes), a rigid part, and a
  // step 2 slot name the first PSD draws as its torso; with overlap, so the far forearm's and hand's weights lag with their bones
  {
    format: 'longroad-clip', version: 5, name: 't_deform', title: '袖子堆起',
    note: 'Test clip: deform on farm_far (two shapes), hand_far (rigid) and chest (the first PSD\'s torso), overlap 1, over a far-arm raise.',
    duration: 2, overlap: 1, fade: { in: 0.3, out: 0.3 }, entry: { locomotion: 'any' },
    layer: { track: 'body', mask: { uarm1: 1, farm1: 1, hand1: 1 } },
    bones: { uarm1: { rot: K([0, -3], [0.8, 40], [1.4, 40], [2, -3]) }, farm1: { rot: K([0, 8], [0.8, 70], [1.4, 70], [2, 8]) } },
    deform: {
      farm_far: { box: [932, 773, 1098, 964], lattice: [4, 5], shapes: { bunch: deformShape(4, 5, 7, 0.0), curl: deformShape(4, 5, 5, 1.7) },
        weight: { bunch: K([0, 0], [0.6, 1], [1.4, 1], [2, 0]), curl: K([0, 0], [1, 0.5, { ease: 'linear' }], [2, 0]) } },
      hand_far: { box: [1042, 903, 1143, 1012], lattice: [3, 3], shapes: { turn: deformShape(3, 3, 6, 0.6) }, weight: { turn: K([0, 0], [0.8, 1], [2, 0]) } },
      chest: { box: [712, 533, 969, 800], lattice: [3, 4], shapes: { lean: deformShape(3, 4, 6, 2.3) }, weight: { lean: K([0, 0, { tout: 0 }], [1, 1], [2, 0, { tin: 0 }]) } },
    },
  },
  {
    format: 'longroad-clip', version: 5, name: 't_deform_add', note: 'Test clip: an additive deformation of farm_far on the gesture track, over t_deform\'s override.',
    duration: 1.2, fade: { in: 0.2, out: 0.2 }, entry: { locomotion: 'any' }, layer: { track: 'gesture', mode: 'additive' },
    deform: { farm_far: { box: [940, 780, 1090, 950], lattice: [3, 3], shapes: { swell: deformShape(3, 3, 4, 0.9) }, weight: { swell: K([0, 0], [0.5, 1], [1.2, 0]) } } },
  },
];
// A test shape: nx x ny smooth control offsets (PSD px) up to `amplitude`, from a phase.
function deformShape(nx, ny, amplitude, phase) {
  const out = [];
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
    out.push([Math.round(amplitude * Math.sin(1.3 * i + 0.7 * j + phase) * 100) / 100, Math.round(amplitude * Math.cos(0.9 * i - 1.1 * j + phase) * 100) / 100]);
  }
  return out;
}
const TEST = {};
for (const c of TEST_CLIPS) {
  R.parseClip(c);
  if (R.clipMinVersion(c).version !== c.version || c.version < 2) throw new Error(`${c.name} does not need version ${c.version}`);   // (t_overlap: 4)
  TEST[c.name] = c;
}
const LIBRARIES = { lab: { ...LAB_CLIPS, ...TEST }, v1: V1_CLIPS };

const STEP_HZ = 240, SAMPLE_EVERY = 24, U = 240;
// The player's walk: young body (0), Steady (1), walk set C (WALKS.chosen); secondary motion, breathing and blinks on.
const PLAYER = { walk: 'C', body: 0, spirit: 1 };

// A sequence: the clips (`lab`: clips/ and the test clips; `v1`: the frozen version 1 copies), the player's slope and seed, how
// it starts, and a driver called after each step with the step count and that step's events, which may issue commands (each
// is recorded with its step) and says when the sequence is done. meshAt: steps at which the slots' meshes are recorded.
const SEQUENCES = [
  {
    name: 'walk_sit_stand_walk', clips: 'lab', slope: 0, seed: 3, start: { op: 'startWalking', x: 0, phase: 0 },
    note: 'walk, play sit_down (the walk stops on a foot plant), sit_idle loops twice, release: stand_up, then walk on',
    driver() {
      let loops = 0, walkAt = null;
      return (step, events, cmd, p) => {
        if (step === 240) cmd('play', { clip: 'sit_down' });
        for (const e of events) if (e.name === 'loopStart' && e.source === 'sit_idle' && ++loops === 2) { cmd('release', { track: 'body' }); cmd('walk'); }
        if (walkAt === null && loops >= 2 && p.loco === 'walk') walkAt = step;
        return walkAt !== null && step >= walkAt + 480;
      };
    },
  },
  {
    name: 'walk_sit_stand_walk_5deg', clips: 'lab', slope: 5, seed: 7, start: { op: 'startWalking', x: 0, phase: 0.3 },
    note: 'the same on a 5° slope, from another phase (the other foot plants)',
    driver() {
      let loops = 0, walkAt = null;
      return (step, events, cmd, p) => {
        if (step === 200) cmd('play', { clip: 'sit_down' });
        for (const e of events) if (e.name === 'loopStart' && e.source === 'sit_idle' && ++loops === 2) { cmd('release', { track: 'body' }); cmd('walk'); }
        if (walkAt === null && loops >= 2 && p.loco === 'walk') walkAt = step;
        return walkAt !== null && step >= walkAt + 480;
      };
    },
  },
  {
    name: 'scratch_standing', clips: 'lab', slope: 0, seed: 1, start: { op: 'startStanding', x: 0, front: 0 },
    note: 'standing, scratch_head on the gesture track', meshAt: [400],
    driver() {
      let doneAt = null;
      return (step, events, cmd, p) => {
        if (step === 120) cmd('play', { clip: 'scratch_head' });
        if (doneAt === null && step > 120 && !p.busy()) doneAt = step;
        return doneAt !== null && step >= doneAt + 240;
      };
    },
  },
  {
    name: 'scratch_seated', clips: 'lab', slope: 0, seed: 5, start: { op: 'startStanding', x: 0.2, front: 1 },
    note: 'standing (far foot in front), sit_down, scratch_head over sit_idle, release: stand_up',
    driver() {
      let idleAt = null, scratchEnd = null, doneAt = null;
      return (step, events, cmd, p) => {
        if (step === 1) cmd('play', { clip: 'sit_down' });
        for (const e of events) {
          if (e.name === 'clipStart' && e.source === 'sit_idle' && idleAt === null) idleAt = step;
          if (e.name === 'clipEnd' && e.source === 'scratch_head') scratchEnd = step;
        }
        if (idleAt !== null && step === idleAt + 240) cmd('play', { clip: 'scratch_head' });
        if (scratchEnd !== null && step === scratchEnd + 120) cmd('release', { track: 'body' });
        if (doneAt === null && scratchEnd !== null && step > scratchEnd + 120 && !p.busy()) doneAt = step;
        return doneAt !== null && step >= doneAt + 240;
      };
    },
  },
  {
    name: 'stretch', clips: 'lab', slope: 5, seed: 11, start: { op: 'startWalking', x: 0, phase: 0 },
    note: 'walk, play stretch (the walk stops first), then walk on', meshAt: [1000],
    driver() {
      let walkAt = null, ended = false;
      return (step, events, cmd, p) => {
        if (step === 360) cmd('play', { clip: 'stretch' });
        for (const e of events) if (e.name === 'clipEnd' && e.source === 'stretch') { ended = true; cmd('walk'); }
        if (walkAt === null && ended && p.loco === 'walk') walkAt = step;
        return walkAt !== null && step >= walkAt + 360;
      };
    },
  },
  {
    name: 'v1_frozen_clips', clips: 'v1', slope: 5, seed: 13, start: { op: 'startWalking', x: 0, phase: 0.6 },
    note: 'the frozen version 1 clips (tools/fixtures/clips-v1): walk, sit_down, scratch_head over sit_idle, release, walk on, stretch',
    driver() {
      let idleAt = null, scratchEnd = null, walkAt = null, stretched = false;
      return (step, events, cmd, p) => {
        if (step === 240) cmd('play', { clip: 'sit_down' });
        for (const e of events) {
          if (e.name === 'clipStart' && e.source === 'sit_idle' && idleAt === null) idleAt = step;
          if (e.name === 'clipEnd' && e.source === 'scratch_head') scratchEnd = step;
          if (e.name === 'clipEnd' && e.source === 'stretch') stretched = true;
        }
        if (idleAt !== null && step === idleAt + 240) cmd('play', { clip: 'scratch_head' });
        if (scratchEnd !== null && step === scratchEnd + 60) { cmd('release', { track: 'body' }); cmd('walk'); }
        if (walkAt === null && scratchEnd !== null && p.loco === 'walk') { walkAt = step; }
        if (walkAt !== null && step === walkAt + 240) cmd('play', { clip: 'stretch' });
        return stretched && !p.busy() && p.loco === 'stand';
      };
    },
  },
  {
    name: 'v2_look_sway_nod', clips: 'lab', slope: 5, seed: 2, start: { op: 'startStanding', x: 0, front: 0 },
    note: 'standing: t_look (look-at past the head\'s range, a hand on the head, a captured hand on the chest, slopes, springs), then t_sway (additive from the stand), then t_nod (additive from its start)',
    meshAt: [500],
    driver() {
      let lookEnd = null, swayEnd = null, nodEnd = null;
      return (step, events, cmd) => {
        if (step === 60) cmd('play', { clip: 't_look' });
        for (const e of events) {
          if (e.name === 'clipEnd' && e.source === 't_look') lookEnd = step;
          if (e.name === 'clipEnd' && e.source === 't_sway') swayEnd = step;
          if (e.name === 'clipEnd' && e.source === 't_nod') nodEnd = step;
        }
        if (lookEnd !== null && step === lookEnd + 30) cmd('play', { clip: 't_sway' });
        if (swayEnd !== null && step === swayEnd + 10) cmd('play', { clip: 't_nod' });
        return nodEnd !== null && step >= nodEnd + 120;
      };
    },
  },
  {
    name: 'v2_reach_order', clips: 'lab', slope: 0, seed: 4, start: { op: 'startStanding', x: 0.1, front: 1 },
    note: 'standing (far foot in front): t_reach (a hand in the other arm\'s space listed first and captured; reach, rot, fold; slot swaps; draw-order moves)',
    meshAt: [300],
    driver() {
      let endAt = null;
      return (step, events, cmd) => {
        if (step === 30) cmd('play', { clip: 't_reach' });
        for (const e of events) if (e.name === 'clipEnd' && e.source === 't_reach') endAt = step;
        return endAt !== null && step >= endAt + 200;
      };
    },
  },
  {
    name: 'v2_pins_exits', clips: 'lab', slope: 0, seed: 9, start: { op: 'startStanding', x: 0, front: 0 },
    note: 'standing: t_lunge (foot locks, springs) four times, each drawing its weighted exit (t_rest_a or t_rest_b, which draws again)',
    meshAt: [240],
    driver() {
      let plays = 1, doneAt = null;
      return (step, events, cmd, p) => {
        if (step === 30) cmd('play', { clip: 't_lunge' });
        if (step > 30 && !p.busy() && doneAt === null) {
          if (plays < 4) { cmd('play', { clip: 't_lunge' }); plays++; } else doneAt = step;
        }
        return doneAt !== null && step >= doneAt + 120;
      };
    },
  },
  {
    name: 'v2_cut', clips: 'lab', slope: 5, seed: 6, start: { op: 'startWalking', x: 0, phase: 0.1 },
    note: 'walking: t_look over the walk; t_lunge with cut: [gesture] (stops the walk, then cuts the look); cut the body track as its exit starts; walk on',
    driver() {
      let restAt = null, walkAt = null;
      return (step, events, cmd, p) => {
        if (step === 100) cmd('play', { clip: 't_look' });
        if (step === 300) cmd('play', { clip: 't_lunge', cut: ['gesture'] });
        for (const e of events) if (e.name === 'clipStart' && e.source.startsWith('t_rest') && restAt === null) restAt = step;
        if (restAt !== null && step === restAt + 30) { cmd('cut', { track: 'body', fade: 0.25 }); cmd('walk'); }
        if (walkAt === null && restAt !== null && p.loco === 'walk') walkAt = step;
        return walkAt !== null && step >= walkAt + 240;
      };
    },
  },
  {
    name: 'v3_steps', clips: 'lab', slope: 5, seed: 8, start: { op: 'startStanding', x: 0.1, front: 1 },
    note: 'version 3 on 5°, standing with the far foot in front: t_step (the back foot steps; the stand hands over with the other foot in front), then the library\'s kick_stone, step_back, step_forward and shift_weight, each from the stand the last one left; then walk on from it',
    meshAt: [600],
    driver() {
      const order = ['t_step', 'kick_stone', 'step_back', 'step_forward', 'shift_weight'];
      let k = 0, quietSince = null, walking = false, walkAt = null;
      return (step, events, cmd, p) => {
        if (step === 30) { cmd('play', { clip: order[k++] }); return false; }
        if (step < 30) return false;
        if (walkAt !== null) return step >= walkAt + 360;
        if (walking) { if (p.loco === 'walk') walkAt = step; return false; }
        if (p.busy()) { quietSince = null; return false; }
        if (quietSince === null) quietSince = step;
        if (step === quietSince + 60) {
          quietSince = null;
          if (k < order.length) cmd('play', { clip: order[k++] }); else { cmd('walk'); walking = true; }
        }
        return false;
      };
    },
  },
  {
    name: 'v3_seated', clips: 'lab', slope: 0, seed: 12, start: { op: 'startStanding', x: 0, front: 0 },
    note: 'sit_down, sit_idle, then sit_stretch_legs over it (both feet by stance, relative), chained back to sit_idle; release: stand_up',
    driver() {
      let loops = 0, stretched = false, doneAt = null;
      return (step, events, cmd, p) => {
        if (step === 1) cmd('play', { clip: 'sit_down' });
        for (const e of events) {
          if (e.name === 'clipStart' && e.source === 'sit_stretch_legs') stretched = true;
          if (e.name === 'loopStart' && e.source === 'sit_idle' && ++loops === 1) cmd('play', { clip: 'sit_stretch_legs' });
          else if (e.name === 'loopStart' && e.source === 'sit_idle' && stretched && loops === 2) cmd('release', { track: 'body' });
        }
        if (doneAt === null && stretched && !p.busy()) doneAt = step;
        return doneAt !== null && step >= doneAt + 240;
      };
    },
  },
  {
    name: 'v3_side_cut', clips: 'lab', slope: 0, seed: 3, start: { op: 'startWalking', x: 0, phase: 0.4 },
    note: 'walking: t_tap (a relative target by side in root space; the walk stops first), then t_lift (the front foot by stance, a stance pin), cut before its end; walk on',
    driver() {
      let tapEnd = null, liftAt = null, walkAt = null;
      return (step, events, cmd, p) => {
        if (step === 100) cmd('play', { clip: 't_tap' });
        for (const e of events) {
          if (e.name === 'clipEnd' && e.source === 't_tap') tapEnd = step;
          if (e.name === 'clipStart' && e.source === 't_lift') liftAt = step;
        }
        if (tapEnd !== null && step === tapEnd + 120) cmd('play', { clip: 't_lift' });
        if (liftAt !== null && step === liftAt + 400) { cmd('cut', { track: 'body', fade: 0.3 }); cmd('walk'); }
        if (walkAt === null && liftAt !== null && step > liftAt + 400 && p.loco === 'walk') walkAt = step;
        return walkAt !== null && step >= walkAt + 300;
      };
    },
  },
  {
    name: 'v4_cyclic_loops', clips: 'lab', slope: 0, seed: 14, start: { op: 'startStanding', x: 0, front: 0 },
    note: 'version 4, cyclic loops: hands_on_knees (an inner loop) wraps twice and is released to play on to its end; idle_breathe (a loop to the clip\'s end) wraps once and is released 0.05 s before its next wrap, so it keeps wrapping while it fades out',
    driver() {
      let kneeLoops = 0, kneeDone = null, idleAt = null, releasedAt = null;
      return (step, events, cmd, p) => {
        if (step === 30) cmd('play', { clip: 'hands_on_knees' });
        for (const e of events) {
          if (e.name === 'loopStart' && e.source === 'hands_on_knees' && ++kneeLoops === 2) cmd('release', { track: 'body' });
          if (e.name === 'loopStart' && e.source === 'idle_breathe' && idleAt === null) idleAt = step;
        }
        if (kneeLoops >= 2 && kneeDone === null && !p.busy()) { kneeDone = step; cmd('play', { clip: 'idle_breathe' }); }
        if (idleAt !== null && releasedAt === null && step === idleAt + Math.round(6.35 * STEP_HZ)) { releasedAt = step; cmd('release', { track: 'body' }); }
        return releasedAt !== null && step >= releasedAt + 240;
      };
    },
  },
  {
    name: 'opt_c2_weights', clips: 'lab', slope: 0, seed: 15, start: { op: 'startStanding', x: 0, front: 0 }, options: { c2Weights: true },
    note: 'the player option c2Weights: pick_up and wipe_sweat, their IK weight ramps and stand_up\'s (after sit_down) with the quintic',
    driver() {
      const order = ['pick_up', 'wipe_sweat'];
      let k = 0, quietSince = null, sat = false, loops = 0, doneAt = null;
      return (step, events, cmd, p) => {
        if (step === 30) { cmd('play', { clip: order[k++] }); return false; }
        if (step < 30) return false;
        for (const e of events) if (e.name === 'loopStart' && e.source === 'sit_idle' && ++loops === 1) cmd('release', { track: 'body' });
        if (doneAt !== null) return step >= doneAt + 120;
        if (p.busy()) { quietSince = null; return false; }
        if (quietSince === null) quietSince = step;
        if (step === quietSince + 60) {
          quietSince = null;
          if (k < order.length) cmd('play', { clip: order[k++] });
          else if (!sat) { cmd('play', { clip: 'sit_down' }); sat = true; } else doneAt = step;
        }
        return false;
      };
    },
  },
  {
    name: 'v4_overlap', clips: 'lab', slope: 0, seed: 17, start: { op: 'startWalking', x: 0, phase: 0.2 },
    note: 'version 4, overlap: t_overlap over the walk (an arm swing, a nod, then a hand target on the chest), then from the stand',
    driver() {
      let ends = 0, walkAt = null;
      return (step, events, cmd, p) => {
        if (step === 120) cmd('play', { clip: 't_overlap' });
        for (const e of events) if (e.name === 'clipEnd' && e.source === 't_overlap' && ++ends === 1) cmd('stop');
        if (ends === 1 && p.loco === 'stand' && walkAt === null) { walkAt = step; cmd('play', { clip: 't_overlap' }); }
        return ends >= 2 && !p.busy() && step >= walkAt + 240;
      };
    },
  },
  {
    name: 'opt_idle_layers', clips: 'lab', slope: 5, seed: 16, start: { op: 'startStanding', x: 0, front: 1 }, options: { idle: 1.5, blinkShape: 'asymmetric' },
    note: 'the player options idle (the layered idle) at 1.5 and blinkShape asymmetric: standing for 8 s, idle_breathe for a turn, then walking on (no idle in the walk)',
    driver() {
      let loops = 0, walkAt = null;
      return (step, events, cmd, p) => {
        if (step === 240 * 8) cmd('play', { clip: 'idle_breathe' });
        for (const e of events) if (e.name === 'loopStart' && e.source === 'idle_breathe' && ++loops === 1) { cmd('release', { track: 'body' }); cmd('walk'); }
        if (walkAt === null && loops >= 1 && p.loco === 'walk') walkAt = step;
        return walkAt !== null && step >= walkAt + 240;
      };
    },
  },
  {
    name: 'opt_home_breath_breeze', clips: 'lab', slope: 5, seed: 1, start: { op: 'startStanding', x: 0, front: 0 },
    options: { idle: 1, breath: 2, breeze: 1 },
    note: 'Home\'s standing hold (10 November 2026): the layered idle at 1, the breath at 2 and the breeze at 1; idle_breathe held, shift_weight over it 2 s in (an additive clip covers nothing: the breath goes on under it), then nod (gesture) over the breath, released and walking on',
    driver() {
      let shiftEnd = null, nodEnd = null, walkAt = null;
      return (step, events, cmd, p) => {
        if (step === 1) cmd('play', { clip: 'idle_breathe' });
        if (step === 480) cmd('play', { clip: 'shift_weight' });
        for (const e of events) {
          if (e.name === 'clipEnd' && e.source === 'shift_weight') shiftEnd = step;
          if (e.name === 'clipEnd' && e.source === 'nod') nodEnd = step;
        }
        if (shiftEnd !== null && step === shiftEnd + 240) cmd('play', { clip: 'nod' });
        if (nodEnd !== null && step === nodEnd + 240) { cmd('release', { track: 'body' }); cmd('walk'); }
        if (walkAt === null && nodEnd !== null && p.loco === 'walk') walkAt = step;
        return walkAt !== null && step >= walkAt + 240;
      };
    },
  },
  {
    name: 'opt_heavy_blinks', clips: 'lab', slope: 5, seed: 22, start: { op: 'startStanding', x: 0, front: 0 },
    options: { idle: 1, breath: 2, breeze: 1, blinkProfile: 'heavy' },
    note: 'the blink profile heavy (14 November 2026, the action pruning): longer blinks that close fast and open slowly, now and then the lid held half closed; standing 12 s on Home\'s hold, set back to normal on the live player for 6 s, heavy again, then the yawn (whose own eyes win over the blink) and its end',
    driver() {
      let yawnEnd = null;
      return (step, events, cmd) => {
        if (step === 240 * 12) cmd('blinkProfile', { profile: 'normal' });
        if (step === 240 * 18) cmd('blinkProfile', { profile: 'heavy' });
        if (step === 240 * 20) cmd('play', { clip: 'yawn' });
        for (const e of events) if (e.name === 'clipEnd' && e.source === 'yawn') yawnEnd = step;
        return yawnEnd !== null && step >= yawnEnd + 240 * 3;
      };
    },
  },
  {
    name: 'state_clips', clips: 'lab', slope: 5, seed: 23, start: { op: 'startStanding', x: 0, front: 1 },
    options: { breath: 2, breeze: 1 },
    note: 'the action pruning\'s clips (14 November 2026) as the packs play them: bounce_toes and hand_on_back standing, then down on the ground seat, seat_yawn and seat_doze over it, and up again',
    driver() {
      let phase = 0, at = 0;
      return (step, events, cmd, p) => {
        const ended = n => events.some(e => e.name === 'clipEnd' && e.source === n);
        if (step === 60) cmd('play', { clip: 'bounce_toes' });
        if (phase === 0 && ended('bounce_toes')) { phase = 1; at = step; }
        if (phase === 1 && step === at + 120) cmd('play', { clip: 'hand_on_back' });
        if (phase === 1 && ended('hand_on_back')) { phase = 2; at = step; }
        if (phase === 2 && step === at + 120) cmd('play', { clip: 'sit_ground_down' });
        if (phase === 2 && events.some(e => e.name === 'clipStart' && e.source === 'sit_ground_idle')) { phase = 3; at = step; }
        if (phase === 3 && step === at + 240) cmd('play', { clip: 'seat_yawn' });
        if (phase === 3 && ended('seat_yawn')) { phase = 4; at = step; }
        if (phase === 4 && step === at + 120) cmd('play', { clip: 'seat_doze' });
        if (phase === 4 && ended('seat_doze')) { phase = 5; at = step; }
        if (phase === 5 && step === at + 120) { cmd('release', { track: 'body' }); phase = 6; }
        if (phase === 6 && p.loco === 'stand' && !p.busy()) { phase = 7; at = step; }
        return phase === 7 && step >= at + 120;
      };
    },
  },
  {
    name: 'v5_deform', clips: 'lab', slope: 0, seed: 18, start: { op: 'startStanding', x: 0, front: 0 },
    note: 'version 5, deform: t_deform on the body track (two shapes on the far forearm, the far hand, the chest as the torso, overlap), t_deform_add (additive) on the gesture track over it',
    partMeshAt: [96, 180, 240, 300, 420, 520],
    driver() {
      let ends = 0;
      return (step, events, cmd, p) => {
        if (step === 30) cmd('play', { clip: 't_deform' });
        if (step === 150) cmd('play', { clip: 't_deform_add' });
        for (const e of events) if (e.name === 'clipEnd' && e.source.startsWith('t_deform')) ends++;
        return ends >= 2 && !p.busy() && step >= 600;
      };
    },
  },
];
const MAX_STEPS = 240 * 40;
// Version 5: the first PSD's skinned meshes of the parts a frame deforms (deform, rig.pose(J, deform)): positions in world PSD px,
// vertices on the lab's grid over the part's box, and the weights of the part's shapes in order
function partMeshes(rig, J, deform) {
  rig.pose(J, deform);
  const drawn = R.deformFor(deform, 'v1'), parts = {};
  for (const m of rig.meshes) {
    if (!drawn[m.name]) continue;
    const pos = [];
    for (let k = 0; k < m.n; k++) pos.push(r3(m.pos[2 * k] * U), r3(-m.pos[2 * k + 1] * U));
    parts[m.name] = { vertices: m.n, positions: pos, weights: drawn[m.name].map(([, , w]) => r5(w)) };
  }
  return parts;
}
// The slots whose meshes are recorded: the waist's two (rigid with a blend across it), the shoulder cap, the face's new slots,
// the hands' attachments, and the hair bending with its follow-through (the player's `hairMesh`).
const MESH_SLOTS = ['pelvis', 'chest', 'shoulder_near', 'eye', 'mouth', 'hand_near', 'hand_far', 'hair'];

// Points to 0.001 px and angles to 1e-5°: ten times finer than the tests' tolerance, and the file stays small.
const r3 = v => Math.round(v * 1e3) / 1e3;
const r5 = v => Math.round(v * 1e5) / 1e5;
const P = p => [r3(p.x * U), r3(-p.y * U)];
const jointsKey = J => JSON.stringify([J.hip, J.spineMid, J.neck, J.headBase, J.head, J.leg, J.arm, J.tail, J.hairRot, J.tuftRot]);

function run(seq) {
  const clips = LIBRARIES[seq.clips];
  // seq.options: player options a sequence plays with (the opt-in ones: c2Weights, idle, blinkShape, breath, breeze, blinkProfile), recorded for the
  // Swift replay
  const opts = { ...PLAYER, slope: seq.slope, seed: seq.seed, clips, ...(seq.options || {}) };
  const p = R.createActionPlayer(ART, WALKS, opts), p2 = R.createActionPlayer(ART2, WALKS, { ...opts, parts: 'v2' });
  if (p.partSet !== 'v1' || p2.partSet !== 'v2') throw new Error('art sets');
  const script = [{ step: 0, ...seq.start }];
  for (const q of [p, p2]) {
    if (seq.start.op === 'startWalking') q.startWalking(seq.start.x, seq.start.phase); else q.startStanding(seq.start.x, seq.start.front);
  }
  const drive = seq.driver();
  const samples = [], events = [], attachments = [], slotAttachments = [], locomotion = [], meshes = [], partMeshList = [];
  let lastSwaps = null, lastSlots = null, lastLoco = null, step = 0;
  for (;;) {
    const F = p.update(1 / STEP_HZ), F2 = p2.update(1 / STEP_HZ);
    step++;
    if (jointsKey(F.J) !== jointsKey(F2.J)) throw new Error(`${seq.name}: the two art sets' joints differ at step ${step}`);
    for (const e of F.events) events.push({ step, name: e.name, source: e.source, ...(e.data === undefined ? {} : { data: e.data }) });
    const swaps = JSON.stringify([Object.keys(F.swaps).sort().map(k => [k, F.swaps[k]]), F.order || null]);
    if (swaps !== lastSwaps) { attachments.push({ step, swaps: Object.fromEntries(JSON.parse(swaps)[0]), order: F.order || null }); lastSwaps = swaps; }
    const slots = JSON.stringify(Object.keys(F2.swaps).sort().map(k => [k, F2.swaps[k]]));
    if (slots !== lastSlots) { slotAttachments.push({ step, swaps: Object.fromEntries(JSON.parse(slots)) }); lastSlots = slots; }
    if (F.loco !== lastLoco) { locomotion.push({ step, loco: F.loco }); lastLoco = F.loco; }
    if (step % SAMPLE_EVERY === 0) {
      const J = F.J;
      samples.push({
        step, root: r3(p.root * U), walkShare: r5(F.walkW), hairRotDeg: r5(J.hairRot || 0), tuftRotDeg: (J.tuftRot || [0, 0]).map(r5),
        headAngleDeg: r5(J.headAngle),
        hip: P(J.hip), spineMid: P(J.spineMid), neck: P(J.neck), headBase: P(J.headBase), head: P(J.head),
        legs: J.leg.map(l => ({ knee: P(l.knee), ankle: P(l.ankle), pitchDeg: r5(l.pitch), toeDeg: r5(l.toe || 0), missPx: r3(l.miss * U) })),
        arms: J.arm.map(a => ({ shoulder: P(a.shoulder), elbow: P(a.elbow), wrist: P(a.wrist), hand: P(a.hand), bowUnits: r5(a.bow || 0) })),
        tail: J.tail.map(P),
        look: F.look ? { target: P(F.look.target), weight: r5(F.look.weight), errorDeg: r5(F.look.error), eye: F.look.eye || null } : null,
      });
    }
    if ((seq.meshAt || []).includes(step)) {
      // The skinned meshes of the slots rig v2 adds or rigs anew (the others follow the first PSD's rules, checked against the
      // walk's own golden): the default image and each attachment with its own box; positions in world PSD px, vertices on
      // the lab's grid over the image's box
      p2.rig.pose(F2.J);
      const parts = {};
      for (const m of p2.rig.meshes) {
        if (!MESH_SLOTS.includes(m.name)) continue;
        for (const [a, mm] of [['', m], ...Object.entries(m.attachments || {}).filter(([, x]) => x !== m)]) {
          const pos = [];
          for (let k = 0; k < mm.n; k++) pos.push(r3(mm.pos[2 * k] * U), r3(-mm.pos[2 * k + 1] * U));
          parts[a ? `${m.name}.${a}` : m.name] = { image: mm.image, box: (ART2.images[mm.image] || ART2.parts[mm.image]).bbox, vertices: mm.n, positions: pos };
        }
      }
      meshes.push({ step, parts });
    }
    if ((seq.partMeshAt || []).includes(step)) partMeshList.push({ step, parts: F.deform ? partMeshes(p.rig, F.J, F.deform) : {} });
    const cmd = (op, o) => {
      script.push({ step, op, ...(o || {}) });
      for (const q of [p, p2]) {
        if (op === 'play') q.play(o.clip, o.cut ? { cut: o.cut } : undefined); else if (op === 'release') q.release(o.track);
        else if (op === 'stop') q.stop(); else if (op === 'walk') q.walk(); else if (op === 'cut') q.cut(o.track, o.fade);
        else if (op === 'blinkProfile') q.setBlinkProfile(o.profile);
      }
    };
    if (drive(step, F.events, cmd, p)) break;
    if (step >= MAX_STEPS) throw new Error(`${seq.name}: did not finish in ${MAX_STEPS} steps`);
  }
  return { name: seq.name, note: seq.note, clips: seq.clips, slopeDegrees: seq.slope, seed: seq.seed, options: seq.options || null, steps: step, script, samples, events,
    attachments, slotAttachments, locomotion, slotMeshes: meshes, ...(seq.partMeshAt ? { partMeshes: partMeshList } : {}) };
}

// ---------- The director (clips/states.json) ----------
// Each script fires triggers (or travels) at steps; the director and its player step at 1/240 s. Recorded: every state change
// (step, from, to, how), every step's player events, the locomotion changes, and the root and hip every 48 steps.
const DIRECTOR_SCRIPTS = [
  { name: 'sit_rise', x: 0, slope: 5, seed: 7, until: 11, script: [[1.0, 'fire', 'sit'], [7.0, 'fire', 'rise']], note: 'sit, then rise (editor_check.js)' },
  { name: 'travel_walk', x: 0, slope: 5, seed: 7, until: 14, script: [[1.0, 'fire', 'sit'], [6.0, 'travel', 'walk']], note: 'sit, then travel to the walk' },
  { name: 'stretch_go', x: 0, slope: 5, seed: 7, until: 12, script: [[0.5, 'fire', 'stop'], [3.0, 'fire', 'stretch'], [3.6, 'fire', 'go']], note: '"go" during the stretch waits for its end' },
  { name: 'idle_picks', x: 0, slope: 0, seed: 3, until: 16, script: [[0.4, 'fire', 'stop'], [2.5, 'fire', 'idle'], [7, 'fire', 'idle'], [11, 'fire', 'idle'], [14.5, 'fire', 'scratch']], note: 'weighted picks of "idle"' },
  { name: 'walk_scratch_stop', x: -1, slope: 0, seed: 21, until: 9, script: [[0.6, 'fire', 'scratch'], [3.5, 'fire', 'stop'], [5.2, 'fire', 'go']], note: 'scratch from the walk, stop, go' },
];
function runDirector(d) {
  const def = S.parseStates(JSON.parse(read('clips/states.json')), Object.fromEntries(Object.entries(LAB_CLIPS).map(([n, c]) => [n, R.parseClip(c)])));
  const player = R.createActionPlayer(ART, WALKS, { ...PLAYER, slope: d.slope, seed: d.seed, clips: LAB_CLIPS });
  const dir = S.createDirector(player, def, { x: d.x, mulberry32: R.mulberry32 });
  dir.start();
  const states = [], events = [], locomotion = [], samples = [];
  const steps = Math.round(d.until * STEP_HZ), script = d.script.map(([t, op, arg]) => ({ step: Math.round(t * STEP_HZ), op, arg }));
  let lastLoco = null;
  for (let step = 1; step <= steps; step++) {
    for (const c of script) if (c.step === step) { if (c.op === 'fire') dir.fire(c.arg); else dir.travel(c.arg); }
    const F = dir.update(1 / STEP_HZ);
    for (const e of F.events) {
      if (e.source === 'director') states.push({ step, from: e.from, to: e.to, how: e.how });
      else events.push({ step, name: e.name, source: e.source });
    }
    if (player.loco !== lastLoco) { locomotion.push({ step, loco: player.loco }); lastLoco = player.loco; }
    if (step % 48 === 0) samples.push({ step, state: dir.state, pending: dir.pending ? dir.pending.to : null, root: r3(player.root * U), hip: P(F.J.hip) });
  }
  return { name: d.name, note: d.note, x: d.x, slopeDegrees: d.slope, seed: d.seed, steps, script, states, events, locomotion, samples };
}

// ---------- Stills ----------
const STILL_TIMES = [0.25, 0.5, 1];
const STILL_SEAT = { x: -0.5, height: 0.9, depth: 1 };
const jointsOf = J => ({
  headAngleDeg: r5(J.headAngle), hip: P(J.hip), spineMid: P(J.spineMid), neck: P(J.neck), headBase: P(J.headBase), head: P(J.head),
  legs: J.leg.map(l => ({ knee: P(l.knee), ankle: P(l.ankle), pitchDeg: r5(l.pitch), toeDeg: r5(l.toe || 0), missPx: r3((l.miss || 0) * U) })),
  arms: J.arm.map(a => ({ shoulder: P(a.shoulder), elbow: P(a.elbow), wrist: P(a.wrist), hand: P(a.hand), bowUnits: r5(a.bow || 0) })),
  tail: J.tail.map(P),
});
function stills() {
  const clips = LIBRARIES.lab, out = [];
  const players = {};
  for (const slope of [0, 5]) {
    const opts = { ...PLAYER, slope, seed: 1, clips };
    players[slope] = [R.createActionPlayer(ART, WALKS, opts), R.createActionPlayer(ART2, WALKS, { ...opts, parts: 'v2' })];
  }
  for (const name of Object.keys(clips).sort()) {
    const c = R.parseClip(clips[name]);
    const v3 = Object.keys(c.ik).some(e => e === 'footFront' || e === 'footBack' || c.ik[e].relative !== undefined)
      || Object.keys(c.pins || {}).some(k => k === 'footFront' || k === 'footBack');
    const seated = Object.values(c.ik).some(t => t.space === 'seat');
    const cases = [{ slope: 0, front: 0, seat: null }];
    if (v3) cases.push({ slope: 5, front: 1, seat: null });
    if (seated) cases.push({ slope: 0, front: 0, seat: STILL_SEAT });
    for (const k of cases) for (const share of STILL_TIMES) {
      const t = Math.round(c.duration * share * 1e4) / 1e4;
      const [p, p2] = players[k.slope];
      const st = { front: k.front, ...(k.seat ? { seat: { ...k.seat } } : {}) };
      const o = p.evalStatic(c, t, st), o2 = p2.evalStatic(c, t, { ...st, ...(k.seat ? { seat: { ...k.seat } } : {}) });
      if (JSON.stringify(jointsOf(o.J)) !== JSON.stringify(jointsOf(o2.J))) throw new Error(`${name}: the two art sets' stills differ`);
      out.push({
        clip: name, t, slopeDegrees: k.slope, front: k.front, seat: k.seat, root: r3(o.P['root.x'] * U), ...jointsOf(o.J),
        swaps: Object.fromEntries(Object.keys(o.swaps).sort().map(n => [n, o.swaps[n]])),
        slotSwaps: Object.fromEntries(Object.keys(o2.swaps).sort().map(n => [n, o2.swaps[n]])), order: o.order || null,
        look: o.look ? { target: P(o.look.target), weight: r5(o.look.weight), errorDeg: r5(o.look.error), eye: o.look.eye || null } : null,
        // Version 5: the deformed parts' meshes (a clip without deform has none, and its record is as before)
        ...(o.deform ? { partMeshes: partMeshes(p.rig, o.J, o.deform) } : {}),
      });
    }
  }
  return out;
}

const sha = f => crypto.createHash('sha256').update(fs.readFileSync(path.join(LAB, f))).digest('hex').slice(0, 16);

// ---------- Another body (--character <id>; docs/handoffs/characters.md) ----------
// The lab's registered body (characters/<id>/, as tools/load_art.js loads it, with the reference's landmarks), and on it: the rig's
// measures (createRig's consts, the kinematics' arms), its walk from rest (its own walk set, walk-variants.json's byAge or
// character.json's walk; 0° and 5°, joints every 32 steps for 4 s, its slots' skinned meshes at one step) and its stand, and the
// player playing the clips retargeted onto it (one player drawing the body's own slots): the sequences below and every clip's
// stills. Written to tools/figure-rig/fixtures/lab-character-<id>.json for FigureRigTests (`CharacterGoldenTests`), which hold
// FigureBody, FigureRig and FigureActionPlayer on that body to the lab. The reference's fixtures are not touched.
const CHARACTER = option('--character', null);
const CHARACTER_SEQUENCES = ['walk_sit_stand_walk_5deg', 'scratch_standing', 'stretch', 'v2_look_sway_nod', 'v2_reach_order',
  'v2_pins_exits', 'v3_steps', 'v3_seated', 'v4_cyclic_loops', 'v5_deform'];
// The bodies' own sequences, after the ten above (20 November 2026, the outside review's F-5: the bodies' sequences were all on 0° and
// 5°, with none of the rules the action pruning and product v3 added, where the two players are likeliest to part, on the slopes most
// of the seams were found on). On 11° and 18°, with Home's breath and breeze (and its layered idle standing): off the walk down onto
// the ground seat (the coat's skirt laid on the ground, the older man's stick planted and leant on his shoulder), the seated yawn (a
// hand to the face over the seat), the book over the seat, and up again; and standing, the yawn and the brow wipe (the hands to the
// face) and the pause on the stick (`cane_rest`). Each sample also carries the stick's line (`cane`) when the body holds one.
const groundSeat = slope => ({
  name: `ground_seat_${slope}deg`, clips: 'lab', slope, seed: 31 + slope, start: { op: 'startWalking', x: 0, phase: 0.2 },
  options: { breath: 2, breeze: 1 },
  note: `on ${slope}°: off the walk down onto the ground seat (sit_ground_down, sit_ground_idle), seat_yawn over it, read_ground_idle for 4 s, released: sit_ground_up, standing`,
  driver() {
    let phase = 0, at = 0;
    return (step, events, cmd, p) => {
      const started = n => events.some(e => e.name === 'clipStart' && e.source === n);
      const ended = n => events.some(e => e.name === 'clipEnd' && e.source === n);
      if (step === 200) cmd('play', { clip: 'sit_ground_down' });
      if (phase === 0 && started('sit_ground_idle')) { phase = 1; at = step; }
      if (phase === 1 && step === at + 240) cmd('play', { clip: 'seat_yawn' });
      if (phase === 1 && ended('seat_yawn')) { phase = 2; at = step; }
      if (phase === 2 && step === at + 120) { cmd('play', { clip: 'read_ground_idle' }); phase = 3; at = step; }
      if (phase === 3 && step === at + 240 * 4) { cmd('release', { track: 'body' }); phase = 4; }
      if (phase === 4 && p.loco === 'stand' && !p.busy()) { phase = 5; at = step; }
      return phase === 5 && step >= at + 120;
    };
  },
});
const handsToFace = slope => ({
  name: `hands_to_face_${slope}deg`, clips: 'lab', slope, seed: 41 + slope, start: { op: 'startStanding', x: 0, front: 0 },
  options: { idle: 1, breath: 2, breeze: 1 },
  note: `on ${slope}°, standing on Home's hold: yawn, wipe_sweat, then cane_rest`,
  driver() {
    let phase = 0, at = 0;
    return (step, events, cmd, p) => {
      const ended = n => events.some(e => e.name === 'clipEnd' && e.source === n);
      if (step === 60) cmd('play', { clip: 'yawn' });
      if (phase === 0 && ended('yawn')) { phase = 1; at = step; }
      if (phase === 1 && step === at + 120) cmd('play', { clip: 'wipe_sweat' });
      if (phase === 1 && ended('wipe_sweat')) { phase = 2; at = step; }
      if (phase === 2 && step === at + 120) cmd('play', { clip: 'cane_rest' });
      if (phase === 2 && ended('cane_rest')) { phase = 3; at = step; }
      return phase === 3 && step >= at + 240 && !p.busy();
    };
  },
});
const CHARACTER_EXTRA_SEQUENCES = [groundSeat(11), groundSeat(18), handsToFace(11), handsToFace(18)];
const WALK_STATE = { loopT: null, bake: false, flex: 0.8, arms: 'v2', body: 0, spirit: 1, speed: 1, secondary: true, joints: false,
  skin: 'mesh', view: 'anim' };
const meshesOf = (rig, names) => {
  const parts = {};
  for (const m of rig.meshes) {
    if (names && !names.includes(m.name)) continue;
    const pos = [];
    for (let k = 0; k < m.n; k++) pos.push(r3(m.pos[2 * k] * U), r3(-m.pos[2 * k + 1] * U));
    parts[m.name] = { image: m.image, vertices: m.n, positions: pos };
  }
  return parts;
};
function characterWalks(CART, walk) {
  const out = [];
  // (running, 10 November 2026: the run's lengths on the body's legs, walk-variants.json `runs` through the rig's scaleWalk)
  for (const [posture, slope, meshStep] of [['walking', 0, 880], ['walking', 5, 960], ['standing', 0, null], ['running', 0, null], ['running', 5, null]]) {
    const rig = R.createRig(CART, WALKS, { ...WALK_STATE, walk, posture });
    rig.setSlope(slope);
    rig.reset();
    const tn = Math.tan(slope * Math.PI / 180), samples = [];
    let mesh = null;
    for (let step = 1; step <= 960; step++) {
      const J = rig.step(1, 1 / STEP_HZ);
      if (step % 32 === 0) {
        const hipX = posture !== 'standing' ? J.hip.x : rig.getGait().hipX, gy = hipX * tn;
        const F = p => [r3((p.x - hipX) * U), r3((gy - p.y) * U)];
        samples.push({ step, phase: r5(J.phase), distance: r3(hipX * U), headAngleDeg: r5(J.headAngle),
          hip: F(J.hip), spineMid: F(J.spineMid), neck: F(J.neck), headBase: F(J.headBase), head: F(J.head),
          legs: J.leg.map(l => ({ knee: F(l.knee), ankle: F(l.ankle), pitchDeg: r5(l.pitch), toeDeg: r5(l.toe || 0) })),
          arms: J.arm.map(a => ({ shoulder: F(a.shoulder), elbow: F(a.elbow), wrist: F(a.wrist), hand: F(a.hand), bowUnits: r5(a.bow || 0) })),
          tail: J.tail.map(F) });
      }
      if (step === meshStep) {
        rig.pose(J);
        const hipX = J.hip.x, gy = hipX * tn, parts = {};
        for (const m of rig.meshes) {
          const pos = [];
          for (let k = 0; k < m.n; k++) pos.push(r3((m.pos[2 * k] - hipX) * U), r3((gy - m.pos[2 * k + 1]) * U));
          parts[m.name] = { image: m.image, vertices: m.n, positions: pos };
        }
        mesh = { step, parts };
      }
    }
    out.push({ posture, slopeDegrees: slope, samples, mesh });
  }
  return out;
}
function runCharacter(seq, CART, player) {
  const clips = LIBRARIES[seq.clips];
  const opts = { ...player, slope: seq.slope, seed: seq.seed, clips, ...(seq.options || {}) };
  const p = R.createActionPlayer(CART, WALKS, opts);
  if (p.partSet !== 'v2' || !p.retargetMap) throw new Error('a body in its own slots, retargeted');
  const script = [{ step: 0, ...seq.start }];
  if (seq.start.op === 'startWalking') p.startWalking(seq.start.x, seq.start.phase); else p.startStanding(seq.start.x, seq.start.front);
  const drive = seq.driver();
  const samples = [], events = [], slotAttachments = [], locomotion = [], meshes = [];
  let lastSlots = null, lastLoco = null, step = 0;
  for (;;) {
    const F = p.update(1 / STEP_HZ);
    step++;
    for (const e of F.events) events.push({ step, name: e.name, source: e.source, ...(e.data === undefined ? {} : { data: e.data }) });
    const slots = JSON.stringify([Object.keys(F.swaps).sort().map(k => [k, F.swaps[k]]), F.order || null]);
    if (slots !== lastSlots) { slotAttachments.push({ step, swaps: Object.fromEntries(JSON.parse(slots)[0]), order: F.order || null }); lastSlots = slots; }
    if (F.loco !== lastLoco) { locomotion.push({ step, loco: F.loco }); lastLoco = F.loco; }
    if (step % SAMPLE_EVERY === 0) {
      const J = F.J;
      samples.push({
        step, root: r3(p.root * U), walkShare: r5(F.walkW), hairRotDeg: r5(J.hairRot || 0), tuftRotDeg: (J.tuftRot || [0, 0]).map(r5),
        headAngleDeg: r5(J.headAngle), hip: P(J.hip), spineMid: P(J.spineMid), neck: P(J.neck), headBase: P(J.headBase), head: P(J.head),
        legs: J.leg.map(l => ({ knee: P(l.knee), ankle: P(l.ankle), pitchDeg: r5(l.pitch), toeDeg: r5(l.toe || 0), missPx: r3(l.miss * U) })),
        arms: J.arm.map(a => ({ shoulder: P(a.shoulder), elbow: P(a.elbow), wrist: P(a.wrist), hand: P(a.hand), bowUnits: r5(a.bow || 0) })),
        tail: J.tail.map(P),
        look: F.look ? { target: P(F.look.target), weight: r5(F.look.weight), errorDeg: r5(F.look.error), eye: F.look.eye || null } : null,
        // The stick's line where the player sets it apart from the near hand (seated on the ground; 20 November 2026)
        ...(J.cane ? { cane: { tip: P(J.cane.tip), grip: P(J.cane.grip || J.cane.top) } } : {}),
      });
    }
    if ((seq.meshAt || []).includes(step)) { p.rig.pose(F.J); meshes.push({ step, parts: meshesOf(p.rig, MESH_SLOTS) }); }
    const cmd = (op, o) => {
      script.push({ step, op, ...(o || {}) });
      if (op === 'play') p.play(o.clip, o.cut ? { cut: o.cut } : undefined); else if (op === 'release') p.release(o.track);
      else if (op === 'stop') p.stop(); else if (op === 'walk') p.walk(); else if (op === 'cut') p.cut(o.track, o.fade);
      else if (op === 'blinkProfile') p.setBlinkProfile(o.profile);
    };
    if (drive(step, F.events, cmd, p)) break;
    if (step >= MAX_STEPS) throw new Error(`${seq.name}: did not finish in ${MAX_STEPS} steps`);
  }
  return { name: seq.name, note: seq.note, clips: seq.clips, slopeDegrees: seq.slope, seed: seq.seed, options: seq.options || null, steps: step,
    script, samples, events, slotAttachments, locomotion, slotMeshes: meshes };
}
function characterStills(CART, player) {
  const clips = LIBRARIES.lab, out = [], players = {};
  for (const slope of [0, 5]) players[slope] = R.createActionPlayer(CART, WALKS, { ...player, slope, seed: 1, clips });
  for (const name of Object.keys(clips).sort()) {
    const c = R.parseClip(clips[name]);
    const v3 = Object.keys(c.ik).some(e => e === 'footFront' || e === 'footBack' || c.ik[e].relative !== undefined)
      || Object.keys(c.pins || {}).some(k => k === 'footFront' || k === 'footBack');
    const seated = Object.values(c.ik).some(t => t.space === 'seat');
    const cases = [{ slope: 0, front: 0, seat: null }];
    if (v3) cases.push({ slope: 5, front: 1, seat: null });
    if (seated) cases.push({ slope: 0, front: 0, seat: STILL_SEAT });
    for (const k of cases) for (const share of STILL_TIMES) {
      const t = Math.round(c.duration * share * 1e4) / 1e4;
      const o = players[k.slope].evalStatic(c, t, { front: k.front, ...(k.seat ? { seat: { ...k.seat } } : {}) });
      out.push({
        clip: name, t, slopeDegrees: k.slope, front: k.front, seat: k.seat, root: r3(o.P['root.x'] * U), ...jointsOf(o.J),
        slotSwaps: Object.fromEntries(Object.keys(o.swaps).sort().map(n => [n, o.swaps[n]])), order: o.order || null,
        look: o.look ? { target: P(o.look.target), weight: r5(o.look.weight), errorDeg: r5(o.look.error), eye: o.look.eye || null } : null,
      });
    }
  }
  return out;
}
// A body with a skirt (a long coat; lab/rig.js skirtMesh): its skirt's mesh in the stills where the hem hangs from the knees or the
// legs part (seated, crouching, bent over, a leg stretched or kicked), each a still of the lab's evalStatic posed by the player's
// rig. The walks' meshes already hold it walking.
const SKIRT_STILLS = [['sit_idle', 0.5, true], ['sit_stretch_legs', 0.45, true], ['sit_down', 0.8, false], ['crouch_tie_shoe', 0.4, false],
  ['pick_up', 0.3, false], ['hands_on_knees', 0.5, false], ['kick_stone', 0.4, false], ['step_forward', 0.5, false]];
function skirtStills(CART, player) {
  const clips = LIBRARIES.lab, p = R.createActionPlayer(CART, WALKS, { ...player, slope: 0, seed: 1, clips });
  if (!p.rig.meshes.some(m => m.name === 'skirt')) return null;
  return SKIRT_STILLS.filter(([name]) => clips[name]).map(([name, share, seated]) => {
    const c = R.parseClip(clips[name]), t = Math.round(c.duration * share * 1e4) / 1e4;
    const o = p.evalStatic(c, t, { front: 0, ...(seated ? { seat: { ...STILL_SEAT } } : {}) });
    p.rig.pose(o.J);
    return { clip: name, t, slopeDegrees: 0, front: 0, seat: seated ? STILL_SEAT : null, mesh: meshesOf(p.rig, ['skirt']).skirt };
  });
}
function writeCharacter(id) {
  const CART = loadArt({ character: id });
  if (!CART.character) throw new Error(`${id} is the reference figure: its goldens are the default output`);
  const info = CART.character, walk = info.walk || WALKS.byAge[info.age] || WALKS.chosen;
  const player = { walk, body: 0, spirit: 1 };
  const still = R.createRig(CART, WALKS, { ...WALK_STATE, walk, posture: 'standing' });
  const C = still.consts, K = still.kin, V = v => [r5(v.x * U), r5(-v.y * U)];
  const consts = {
    THIGH: C.THIGH, SHIN: C.SHIN, LEG: C.LEG, KB: C.KB, HEEL: C.HEEL, ANK: C.ANK, BALL: C.BALL, PELVIS: C.PELVIS, CHEST: C.CHEST,
    NECK: C.NECK, HAND: C.HAND, HEAD_SIZE: C.HEAD_SIZE, STAND_HIP: C.STAND_HIP, STAND_FEET: C.STAND_FEET, REST_LEAN: C.REST_LEAN,
    REST_CHEST: C.REST_CHEST, REST_UARM0: C.REST_UARM0, REST_EYE: V(C.REST_EYE), TUFT_ROOT: C.TUFT_ROOT.map(V), WAIST: V(C.WAIST),
    arms: K.ARM.map(a => ({ UARM: a.UARM, FARM: a.FARM })), shoulderLocal: K.shoulderLocal,
  };
  const out = path.resolve(option('--out', path.join(ROOT, 'tools', 'figure-rig', 'fixtures', `lab-character-${id}.json`)));
  const sequences = SEQUENCES.filter(s => CHARACTER_SEQUENCES.includes(s.name)).concat(CHARACTER_EXTRA_SEQUENCES)
    .map(s => runCharacter(s, CART, player));
  const stillList = characterStills(CART, player);
  const fixture = {
    comment: `Golden frames of the parts lab on the body ${id} (characters/${id}/; lab/rig.js createRig and createActionPlayer, the clips retargeted onto it) for Tests/FigureRigTests (CharacterGoldenTests). Written by tools/figure-rig/export_clip_poses.js --character ${id}; do not edit.`,
    sources: Object.fromEntries(['lab/rig.js', 'walk-variants.json', `characters/${id}/character.json`, `characters/${id}/landmarks.json`,
      `characters/${id}/parts.json`, ...clipFiles.map(f => 'clips/' + f)].map(f => [f, sha(f)])),
    character: id, stepHz: STEP_HZ, sampleEvery: SAMPLE_EVERY, player,
    units: 'walks: figure space, PSD px (origin at the ground under the hip, x forward, y down); sequences and stills: world PSD px (x along the level from where the player started, y down); consts: lab units and degrees, REST_EYE, TUFT_ROOT and WAIST in PSD px',
    consts, walks: characterWalks(CART, walk),
    testClips: Object.fromEntries(TEST_CLIPS.map(c => [c.name, JSON.stringify(c)])),
    sequences, stills: stillList,
  };
  const skirt = skirtStills(CART, player);
  if (skirt) fixture.skirtStills = skirt;
  fs.mkdirSync(path.dirname(out), { recursive: true });
  fs.writeFileSync(out, JSON.stringify(fixture) + '\n');
  console.log(`${id}: walk ${walk}, KB ${C.KB.toFixed(4)}, stills ${stillList.length}${skirt ? `, skirt stills ${skirt.length}` : ''}`);
  for (const s of sequences) console.log(`${s.name}: ${s.steps} steps, ${s.samples.length} samples, ${s.events.length} events`);
  console.log(`${out} (${fs.statSync(out).size.toLocaleString()} bytes)`);
}
if (CHARACTER) {
  writeCharacter(CHARACTER);
  process.exit(0);
}

const sequences = SEQUENCES.map(run);
const stillList = stills();
const fixture = {
  comment: 'Golden frames of the parts lab\'s action player (lab/rig.js createActionPlayer, clips/*.json, the frozen version 1 clips and the test clips below, walk set C) for Tests/FigureRigTests. Written by tools/figure-rig/export_clip_poses.js; do not edit.',
  sources: Object.fromEntries(['lab/rig.js', 'walk-variants.json', ...clipFiles.map(f => 'clips/' + f), ...v1Files.map(f => 'tools/fixtures/clips-v1/' + f)].map(f => [f, sha(f)])),
  stepHz: STEP_HZ, sampleEvery: SAMPLE_EVERY, player: PLAYER,
  units: 'points: world PSD px (x along the level from where the player started, y down); root: PSD px; *Deg: degrees (lab space, y up); missPx: PSD px; bowUnits: lab units',
  testClips: Object.fromEntries(TEST_CLIPS.map(c => [c.name, JSON.stringify(c)])),
  sequences, stills: stillList,
};
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, JSON.stringify(fixture) + '\n');
console.log(`stills: ${stillList.length} (${new Set(stillList.map(s => s.clip)).size} clips)`);
for (const s of sequences) console.log(`${s.name}: ${s.steps} steps (${(s.steps / STEP_HZ).toFixed(2)} s), ${s.samples.length} samples, ${s.events.length} events, ${s.attachments.length}/${s.slotAttachments.length} attachment changes, ${s.slotMeshes.length} meshes; script ${s.script.map(c => `${c.op}${c.clip ? ' ' + c.clip : ''}@${c.step}`).join(', ')}`);
console.log(`${OUT} (${fs.statSync(OUT).size.toLocaleString()} bytes)`);

const directors = DIRECTOR_SCRIPTS.map(runDirector);
const directorFixture = {
  comment: 'Golden runs of the parts lab\'s director (lab/editor-states.js createDirector over clips/states.json and lab/rig.js createActionPlayer, walk set C) for Tests/FigureRigTests. Written by tools/figure-rig/export_clip_poses.js; do not edit.',
  sources: Object.fromEntries(['lab/rig.js', 'lab/editor-states.js', 'clips/states.json', ...clipFiles.map(f => 'clips/' + f)].map(f => [f, sha(f)])),
  stepHz: STEP_HZ, player: PLAYER, runs: directors,
};
fs.writeFileSync(OUT_DIRECTOR, JSON.stringify(directorFixture) + '\n');
for (const d of directors) console.log(`director ${d.name}: ${d.states.map(s => `${s.to}(${s.how})@${s.step}`).join(' > ')}`);
console.log(`${OUT_DIRECTOR} (${fs.statSync(OUT_DIRECTOR).size.toLocaleString()} bytes)`);
