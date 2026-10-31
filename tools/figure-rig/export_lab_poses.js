// Golden poses for the FigureRig tests, exported from the JS parts lab (examples/character-parts-lab, its rig in lab/rig.js
// and the walk sets in walk-variants.json, from branch claude/walk-lab). A build-time tool: never shipped, never run by tests.
//
//   node tools/figure-rig/export_lab_poses.js [--lab <dir>] [--out <file>]
//
// <dir> is the lab (default examples/character-parts-lab); <file> defaults to tools/figure-rig/fixtures/lab-walk-poses.json.
// Needs Playwright with Chromium (`require('playwright')`).
//
// The page is built in a scratch directory the way lab/build.py builds it (art, walk sets, rig and renderer inlined) and
// driven through its `window.__lab.rig`: for each case, reset, then 1/240 s steps (`rig.step`, the lab's fixed-step
// simulation); every SAMPLE_EVERY steps the joints, and for some cases every part's skinned mesh at one step (`rig.pose`).
// Points are in figure space, PSD pixels: origin at the ground under the hip, x forward, y down. Scalars keep the lab's own
// units and signs (lab space is y up). The walk sets themselves are copied in, so the tests can check the Swift presets.
'use strict';
const { chromium } = require('playwright');
const fs = require('fs');
const os = require('os');
const path = require('path');

const ROOT = path.resolve(__dirname, '..', '..');
const args = process.argv.slice(2);
const option = (name, fallback) => { const i = args.indexOf(name); return i >= 0 ? args[i + 1] : fallback; };
const LAB = path.resolve(option('--lab', path.join(ROOT, 'examples', 'character-parts-lab')));
const OUT = path.resolve(option('--out', path.join(ROOT, 'tools', 'figure-rig', 'fixtures', 'lab-walk-poses.json')));

const STEP_HZ = 240;
const TOTAL_STEPS = 960;        // 4 s
const SAMPLE_EVERY = 32;        // 7.5 samples per second
// The lab state of the normal walk (walk-variants.json's normalWalk: young body, Steady), curve bending at flex 0.8, the
// round-2 arm swing, secondary motion on.
const STATE = { loopT: null, bake: false, flex: 0.8, arms: 'v2', posture: 'walking', body: 0, spirit: 1, speed: 1,
  secondary: true, joints: false, skin: 'mesh', view: 'anim' };
// C is Roger's choice for the normal walk (28 October 2026); A is the lab's version 5, B the motion lane's first proposal.
const CASES = [
  { walk: 'C', slopeDegrees: 5, meshStep: 960 },
  { walk: 'C', slopeDegrees: 0, meshStep: 880 },
  { walk: 'A', slopeDegrees: 5, meshStep: 880 },
  { walk: 'A', slopeDegrees: 0 },
  { walk: 'B', slopeDegrees: 5 },
];
const EXPORT_LINE = "if (typeof module !== 'undefined') module.exports = { createRig };\n";

function fill(html, marker, value) {
  if (html.split(marker).length !== 2) throw new Error(`template marker not found exactly once: ${marker}`);
  return html.replace(marker, () => value);
}

function buildPage(dir) {
  const meta = JSON.parse(fs.readFileSync(path.join(LAB, 'art', 'parts.json'), 'utf8'));
  const parts = {};
  for (const [name, m] of Object.entries(meta.parts)) {
    const data = fs.readFileSync(path.join(LAB, 'art', `${name}.png`)).toString('base64');
    parts[name] = { bbox: m.bbox, src: 'data:image/png;base64,' + data };
  }
  const art = { parts, landmarks: JSON.parse(fs.readFileSync(path.join(LAB, 'art', 'landmarks.json'), 'utf8')) };
  const walks = JSON.parse(fs.readFileSync(path.join(LAB, 'walk-variants.json'), 'utf8'));
  const script = name => fs.readFileSync(path.join(LAB, 'lab', name), 'utf8').replace(EXPORT_LINE, '');
  let html = fs.readFileSync(path.join(LAB, 'lab', 'template.html'), 'utf8');
  html = fill(html, '/*ART_JSON*/null', JSON.stringify(art));
  html = fill(html, '/*WALKS_JSON*/null', JSON.stringify(walks));
  html = fill(html, '/*RIG_JS*/', script('rig.js'));
  html = fill(html, '/*FIGURE_GL_JS*/', script('figure-gl.js'));
  const file = path.join(dir, 'parts-lab.html');
  fs.writeFileSync(file, html);
  return file;
}

(async () => {
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'figure-rig-lab-'));
  const page = buildPage(scratch);
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const tab = await browser.newPage({ viewport: { width: 400, height: 760 } });
  const errors = [];
  tab.on('pageerror', e => errors.push(e.message));
  await tab.goto('file://' + page);
  await tab.waitForFunction(() => window.__lab !== undefined);
  if (errors.length) throw new Error(errors.join('\n'));

  // One synchronous evaluation: the page's animation frames cannot step the rig in between.
  const result = await tab.evaluate(([STATE, CASES, TOTAL_STEPS, SAMPLE_EVERY, STEP_HZ]) => {
    const L = window.__lab, rig = L.rig, U = 240, dt = 1 / STEP_HZ;
    const cases = [];
    for (const c of CASES) {
      Object.assign(L.state, STATE, { walk: c.walk });
      L.setSlope(c.slopeDegrees);
      L.reset();
      const tn = Math.tan(c.slopeDegrees * Math.PI / 180);
      const samples = [];
      let mesh = null;
      for (let step = 1; step <= TOTAL_STEPS; step++) {
        const J = rig.step(1, dt);
        const hipX = J.hip.x, groundY = hipX * tn;
        const P = p => [(p.x - hipX) * U, (groundY - p.y) * U];
        if (step % SAMPLE_EVERY === 0) {
          samples.push({
            step, phase: J.phase, distance: hipX * U,
            hip: P(J.hip), spineMid: P(J.spineMid), neck: P(J.neck), headBase: P(J.headBase), head: P(J.head),
            headAngleDeg: J.headAngle,
            legs: J.leg.map(l => ({ knee: P(l.knee), ankle: P(l.ankle), pitchDeg: l.pitch, toeDeg: l.toe, missUnits: l.miss })),
            arms: J.arm.map(a => ({ shoulder: P(a.shoulder), elbow: P(a.elbow), wrist: P(a.wrist), hand: P(a.hand), bowUnits: a.bow })),
            tail: J.tail.map(P), tailAngRad: J.tailAng,
          });
        }
        if (step === c.meshStep) {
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
      cases.push({ walk: c.walk, slopeDegrees: c.slopeDegrees, samples, mesh });
    }
    return { walks: rig.VARIANTS, cases };
  }, [STATE, CASES, TOTAL_STEPS, SAMPLE_EVERY, STEP_HZ]);
  await browser.close();
  fs.rmSync(scratch, { recursive: true, force: true });
  if (errors.length) throw new Error(errors.join('\n'));

  // Joints to 1e-6 px (mesh points to 0.01 px): far below the tests' tolerance, and the file stays small.
  const round = (k, v) => (typeof v === 'number' && !Number.isInteger(v)) ? Math.round(v * 1e6) / 1e6 : v;
  const fixture = {
    comment: 'Golden poses of the parts lab (lab/rig.js, walk-variants.json; branch claude/walk-lab) for Tests/FigureRigTests. Written by tools/figure-rig/export_lab_poses.js; do not edit.',
    stepHz: STEP_HZ, sampleEvery: SAMPLE_EVERY, state: STATE,
    units: 'points: figure space, PSD px (origin at the ground under the hip, x forward, y down); distance: PSD px walked; *Deg, *Rad, *Units: lab space (y up, 1 unit = 240 px)',
    walks: result.walks, cases: result.cases,
  };
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  fs.writeFileSync(OUT, JSON.stringify(fixture, round) + '\n');
  console.log(`${OUT} (${fs.statSync(OUT).size.toLocaleString()} bytes)`);
})().catch(e => { console.error(e); process.exit(1); });
