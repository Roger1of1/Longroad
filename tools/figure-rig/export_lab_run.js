// Golden poses of the run for the FigureRig tests (9 November 2026), from the JS parts lab (examples/character-parts-lab: lab/rig.js
// and the run in walk-variants.json `runs`). A build-time tool: never shipped, never run by the tests. Pure Node (the rig is the
// same file the lab page inlines; tools/figure-rig/export_lab_poses.js drives the page for the walk's goldens).
//
//   node tools/figure-rig/export_lab_run.js [--lab <dir>] [--out <file>]
//
// <file> defaults to tools/figure-rig/fixtures/lab-run-poses.json. Each case: reset, then 1/240 s steps (`rig.step`), the posture
// set to `running` or `walking` before the steps the case names (a change of gait), and every SAMPLE steps the joints (figure space,
// PSD px, as export_lab_poses.js writes them); for some cases every part's skinned mesh at one step. The run sets are copied in.
'use strict';
const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..');
const args = process.argv.slice(2);
const option = (name, fallback) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : fallback; };
const LAB = path.resolve(option('--lab', path.join(ROOT, 'examples', 'character-parts-lab')));
const OUT = path.resolve(option('--out', path.join(ROOT, 'tools', 'figure-rig', 'fixtures', 'lab-run-poses.json')));
const { createRig } = require(path.join(LAB, 'lab', 'rig.js'));

const HZ = 240, U = 240;
const STATE = { loopT: null, bake: false, flex: 0.8, arms: 'v2', walk: 'C', speed: 1, secondary: true, joints: false, skin: 'mesh', view: 'anim' };
// [name, body, spirit, slope, steps, sample every, changes [[step, posture], ...] (the first sets the start), mesh step]
const CASES = [
  { name: 'run, young, Steady, 5°', body: 0, spirit: 1, slope: 5, steps: 960, every: 16, changes: [[0, 'running']], mesh: 900 },
  { name: 'run, level body, Care, 18°', body: 2, spirit: 2, slope: 18, steps: 720, every: 16, changes: [[0, 'running']] },
  { name: 'run, old body, Recover, 0°', body: 4, spirit: 3, slope: 0, steps: 720, every: 16, changes: [[0, 'running']] },
  { name: 'run, young, Go, 11°', body: 0, spirit: 0, slope: 11, steps: 720, every: 16, changes: [[0, 'running']] },
  { name: 'walk to run at 1 s and back at 2.5 s, young, Steady, 5°', body: 0, spirit: 1, slope: 5, steps: 1200, every: 8,
    changes: [[0, 'walking'], [240, 'running'], [600, 'walking']], mesh: 300 },
  { name: 'walk to run at 1.25 s and back mid-change, level body, Care, 0°', body: 2, spirit: 2, slope: 0, steps: 960, every: 8,
    changes: [[0, 'walking'], [300, 'running'], [400, 'walking']] },
];

const read = p => JSON.parse(fs.readFileSync(p, 'utf8'));
const parts = read(path.join(LAB, 'art', 'parts.json')).parts;
const ART = { parts, landmarks: read(path.join(LAB, 'art', 'landmarks.json')) };
const WALKS = read(path.join(LAB, 'walk-variants.json'));

const cases = CASES.map(c => {
  const rig = createRig(ART, WALKS, Object.assign({}, STATE, { body: c.body, spirit: c.spirit, posture: c.changes[0][1] }));
  rig.setSlope(c.slope); rig.reset();
  const tn = Math.tan(c.slope * Math.PI / 180), samples = [];
  let mesh = null;
  for (let step = 1; step <= c.steps; step++) {
    for (const [at, posture] of c.changes) if (at === step) rig.state.posture = posture;
    const J = rig.step(1, 1 / HZ);
    const hipX = J.hip.x, groundY = hipX * tn;
    const P = p => [(p.x - hipX) * U, (groundY - p.y) * U];
    if (step % c.every === 0) {
      samples.push({
        step, phase: J.phase, distance: hipX * U, gaitK: rig.getGait().gaitK, anchored: rig.getGait().anchored,
        hip: P(J.hip), spineMid: P(J.spineMid), neck: P(J.neck), headBase: P(J.headBase), head: P(J.head),
        headAngleDeg: J.headAngle,
        legs: J.leg.map(l => ({ knee: P(l.knee), ankle: P(l.ankle), pitchDeg: l.pitch, toeDeg: l.toe, missUnits: l.miss })),
        arms: J.arm.map(a => ({ shoulder: P(a.shoulder), elbow: P(a.elbow), wrist: P(a.wrist), hand: P(a.hand), bowUnits: a.bow })),
        tail: J.tail.map(P), tailAngRad: J.tailAng,
      });
    }
    if (step === c.mesh) {
      rig.pose(J);
      mesh = { step, parts: {} };
      for (const m of rig.meshes) {
        const pos = [];
        for (let k = 0; k < m.n; k++) {
          const q = P({ x: m.pos[2 * k], y: m.pos[2 * k + 1] });
          pos.push(Math.round(q[0] * 100) / 100, Math.round(q[1] * 100) / 100);
        }
        mesh.parts[m.name] = { vertices: m.n, positions: pos };
      }
    }
  }
  return { name: c.name, body: c.body, spirit: c.spirit, slopeDegrees: c.slope, changes: c.changes.map(([step, posture]) => ({ step, posture })), samples, mesh };
});

const round = (k, v) => (typeof v === 'number' && !Number.isInteger(v)) ? Math.round(v * 1e6) / 1e6 : v;
const fixture = {
  comment: 'Golden poses of the parts lab\'s run (lab/rig.js, walk-variants.json `runs`; 9 November 2026) for Tests/FigureRigTests (RunGoldenTests). Written by tools/figure-rig/export_lab_run.js; do not edit.',
  stepHz: HZ, state: STATE,
  units: 'points: figure space, PSD px (origin at the ground under the hip, x forward, y down); distance: PSD px walked; *Deg, *Rad, *Units: lab space (y up, 1 unit = 240 px)',
  walk: WALKS.chosen, runs: WALKS.runs, chosenRun: WALKS.chosenRun, cases,
};
fs.mkdirSync(path.dirname(OUT), { recursive: true });
fs.writeFileSync(OUT, JSON.stringify(fixture, round) + '\n');
console.log(`${OUT} (${fs.statSync(OUT).size.toLocaleString()} bytes)`);
