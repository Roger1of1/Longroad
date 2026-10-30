// Golden frames of the action player for the FigureRig tests, exported from the JS parts lab (examples/character-parts-lab: the
// player `createActionPlayer` in lab/rig.js, the clips in clips/, walk set C from walk-variants.json). A build-time tool: never
// shipped, never run by tests.
//
//   node tools/figure-rig/export_clip_poses.js [--lab <dir>] [--out <file>]
//
// <dir> is the lab (default examples/character-parts-lab); <file> defaults to tools/figure-rig/fixtures/lab-clip-poses.json.
// lab/rig.js is pure JavaScript with no DOM, so it is loaded straight into Node (the lab page runs the same file in Chromium's
// V8); nothing else is needed.
//
// Each sequence drives one player in 1/240 s steps (`update(1 / 240)`), issuing commands (play, release, stop, walk) at steps
// chosen from what happened (a clip starting, a loop wrapping); the steps are written into the fixture as a script, so the
// Swift test replays the same calls. Every SAMPLE_EVERY steps: the joints, the hair's turn, the root and the walk's share;
// every step: the events, the attachments and draw order when they change, the locomotion when it changes.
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

const R = require(path.join(LAB, 'lab', 'rig.js'));
const read = f => fs.readFileSync(path.join(LAB, f), 'utf8');
const ART = { parts: JSON.parse(read('art/parts.json')).parts, landmarks: JSON.parse(read('art/landmarks.json')) };
const WALKS = JSON.parse(read('walk-variants.json'));
const CLIPS = {};
const clipFiles = fs.readdirSync(path.join(LAB, 'clips')).filter(f => f.endsWith('.json') && f !== 'clip.schema.json').sort();
for (const f of clipFiles) { const c = JSON.parse(read('clips/' + f)); CLIPS[c.name] = c; }

const STEP_HZ = 240, SAMPLE_EVERY = 24, U = 240;
// The player's walk: young body (0), Steady (1), walk set C (WALKS.chosen); secondary motion, breathing and blinks on.
const PLAYER = { walk: 'C', body: 0, spirit: 1 };

// A sequence: the player's slope and seed, how it starts, and a driver called after each step with the step count and that
// step's events, which may issue commands (each is recorded with its step) and says when the sequence is done.
const SEQUENCES = [
  {
    name: 'walk_sit_stand_walk', slope: 0, seed: 3, start: { op: 'startWalking', x: 0, phase: 0 },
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
    name: 'walk_sit_stand_walk_5deg', slope: 5, seed: 7, start: { op: 'startWalking', x: 0, phase: 0.3 },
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
    name: 'scratch_standing', slope: 0, seed: 1, start: { op: 'startStanding', x: 0, front: 0 },
    note: 'standing, scratch_head on the gesture track',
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
    name: 'scratch_seated', slope: 0, seed: 5, start: { op: 'startStanding', x: 0.2, front: 1 },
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
    name: 'stretch', slope: 5, seed: 11, start: { op: 'startWalking', x: 0, phase: 0 },
    note: 'walk, play stretch (the walk stops first), then walk on',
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
];
const MAX_STEPS = 240 * 40;

// Points to 0.001 px and angles to 1e-5°: ten times finer than the tests' tolerance, and the file stays small.
const r3 = v => Math.round(v * 1e3) / 1e3;
const r5 = v => Math.round(v * 1e5) / 1e5;
const P = p => [r3(p.x * U), r3(-p.y * U)];

function run(seq) {
  const p = R.createActionPlayer(ART, WALKS, { ...PLAYER, slope: seq.slope, seed: seq.seed, clips: CLIPS });
  const script = [{ step: 0, ...seq.start }];
  if (seq.start.op === 'startWalking') p.startWalking(seq.start.x, seq.start.phase); else p.startStanding(seq.start.x, seq.start.front);
  const drive = seq.driver();
  const samples = [], events = [], attachments = [], locomotion = [];
  let lastSwaps = null, lastLoco = null, step = 0;
  for (;;) {
    const F = p.update(1 / STEP_HZ);
    step++;
    for (const e of F.events) events.push({ step, name: e.name, source: e.source, ...(e.data === undefined ? {} : { data: e.data }) });
    const swaps = JSON.stringify([Object.keys(F.swaps).sort().map(k => [k, F.swaps[k]]), F.order || null]);
    if (swaps !== lastSwaps) { attachments.push({ step, swaps: Object.fromEntries(JSON.parse(swaps)[0]), order: F.order || null }); lastSwaps = swaps; }
    if (F.loco !== lastLoco) { locomotion.push({ step, loco: F.loco }); lastLoco = F.loco; }
    if (step % SAMPLE_EVERY === 0) {
      const J = F.J;
      samples.push({
        step, root: r3(p.root * U), walkShare: r5(F.walkW), hairRotDeg: r5(J.hairRot || 0), headAngleDeg: r5(J.headAngle),
        hip: P(J.hip), spineMid: P(J.spineMid), neck: P(J.neck), headBase: P(J.headBase), head: P(J.head),
        legs: J.leg.map(l => ({ knee: P(l.knee), ankle: P(l.ankle), pitchDeg: r5(l.pitch), toeDeg: r5(l.toe || 0), missPx: r3(l.miss * U) })),
        arms: J.arm.map(a => ({ shoulder: P(a.shoulder), elbow: P(a.elbow), wrist: P(a.wrist), hand: P(a.hand), bowUnits: r5(a.bow || 0) })),
        tail: J.tail.map(P),
      });
    }
    const cmd = (op, o) => { script.push({ step, op, ...(o || {}) }); if (op === 'play') p.play(o.clip); else if (op === 'release') p.release(o.track); else if (op === 'stop') p.stop(); else if (op === 'walk') p.walk(); };
    if (drive(step, F.events, cmd, p)) break;
    if (step >= MAX_STEPS) throw new Error(`${seq.name}: did not finish in ${MAX_STEPS} steps`);
  }
  return { name: seq.name, note: seq.note, slopeDegrees: seq.slope, seed: seq.seed, steps: step, script, samples, events, attachments, locomotion };
}

const sha = f => crypto.createHash('sha256').update(fs.readFileSync(path.join(LAB, f))).digest('hex').slice(0, 16);
const sequences = SEQUENCES.map(run);
const fixture = {
  comment: 'Golden frames of the parts lab\'s action player (lab/rig.js createActionPlayer, clips/*.json, walk set C) for Tests/FigureRigTests. Written by tools/figure-rig/export_clip_poses.js; do not edit.',
  sources: Object.fromEntries(['lab/rig.js', 'walk-variants.json', ...clipFiles.map(f => 'clips/' + f)].map(f => [f, sha(f)])),
  stepHz: STEP_HZ, sampleEvery: SAMPLE_EVERY, player: PLAYER,
  units: 'points: world PSD px (x along the level from where the player started, y down); root: PSD px; *Deg: degrees (lab space, y up); missPx: PSD px; bowUnits: lab units',
  sequences,
};
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, JSON.stringify(fixture) + '\n');
for (const s of sequences) console.log(`${s.name}: ${s.steps} steps (${(s.steps / STEP_HZ).toFixed(2)} s), ${s.samples.length} samples, ${s.events.length} events, ${s.attachments.length} attachment changes; script ${s.script.map(c => `${c.op}${c.clip ? ' ' + c.clip : ''}@${c.step}`).join(', ')}`);
console.log(`${OUT} (${fs.statSync(OUT).size.toLocaleString()} bytes)`);
