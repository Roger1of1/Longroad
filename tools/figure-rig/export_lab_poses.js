// Golden poses for the FigureRig tests, exported from the JS parts lab (examples/character-parts-lab on
// claude/character-parts-lab, version 5). A build-time tool: never shipped, never run by the tests.
//
//   node tools/figure-rig/export_lab_poses.js [--lab <dir>] [--out <file>]
//
// <dir> holds the lab's lab/template.html and art/ (default examples/character-parts-lab); <file> defaults to
// tools/figure-rig/fixtures/lab-walk-poses.json. Needs Playwright with Chromium (`require('playwright')`).
//
// The page is built in a scratch directory the way lab/build.py builds it (the art inlined), plus two hooks that only
// read state: `render` keeps the joints it was given (window.__lastJ), and window.__lab also exposes the meshes and the
// gait phase. The lab's own tools read joints by calling solve(…, 0), which can move the springs by an ulp; the hooks
// avoid that, so the export is the lab's own fixed-step trajectory.
//
// For each case (the normal walk on 0° and 5°): reset, then 1/240 s steps; every SAMPLE_EVERY steps the joints, and
// at one step the skinned mesh of every part. Points are in figure space, PSD pixels: origin at the ground under the
// hip, x forward, y down. Scalars keep the lab's own units and signs (lab space is y up).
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
const SAMPLE_EVERY = 16;        // 15 samples per second
// The lab's default state (version 5): level body, Steady, curve bending at flex 0.8, round-2 arms, stride 1.9.
const STATE = { loopT: null, bake: false, flex: 0.8, arms: 'v2', stride: 1.9, posture: 'walking', body: 2, spirit: 1,
  speed: 1, secondary: true, joints: false, skin: 'mesh', view: 'anim' };
const CASES = [
  { slopeDegrees: 0, meshStep: 960 },
  { slopeDegrees: 5, meshStep: 880 },
];

function inject(html, anchor, replacement) {
  if (html.split(anchor).length !== 2) throw new Error(`template anchor not found exactly once: ${anchor}`);
  return html.replace(anchor, replacement);
}

function buildPage(dir) {
  const meta = JSON.parse(fs.readFileSync(path.join(LAB, 'art', 'parts.json'), 'utf8'));
  const parts = {};
  for (const [name, m] of Object.entries(meta.parts)) {
    const data = fs.readFileSync(path.join(LAB, 'art', `${name}.png`)).toString('base64');
    parts[name] = { bbox: m.bbox, src: 'data:image/png;base64,' + data };
  }
  const art = { parts, landmarks: JSON.parse(fs.readFileSync(path.join(LAB, 'art', 'landmarks.json'), 'utf8')) };
  let html = fs.readFileSync(path.join(LAB, 'lab', 'template.html'), 'utf8');
  html = inject(html, '/*ART_JSON*/null', JSON.stringify(art));
  html = inject(html, 'function render(J, B) {', 'function render(J, B) { window.__lastJ = J;');
  html = inject(html, 'window.__lab = { reset:',
    'window.__lab = { meshes, get phase() { return phase; }, get simT() { return simT; }, reset:');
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

  const cases = await tab.evaluate(([STATE, CASES, TOTAL_STEPS, SAMPLE_EVERY, STEP_HZ]) => {
    const L = window.__lab, U = 240, dt = 1 / STEP_HZ;
    const out = [];
    for (const c of CASES) {
      Object.assign(L.state, STATE);
      L.setSlope(c.slopeDegrees);
      L.reset();
      const tn = Math.tan(c.slopeDegrees * Math.PI / 180);
      const samples = [];
      let mesh = null;
      for (let step = 1; step <= TOTAL_STEPS; step++) {
        L.step(1, dt);
        const J = window.__lastJ;
        const hipX = J.hip.x, groundY = hipX * tn;
        const P = p => [(p.x - hipX) * U, (groundY - p.y) * U];
        if (step % SAMPLE_EVERY === 0) {
          samples.push({
            step, phase: L.phase,
            hip: P(J.hip), spineMid: P(J.spineMid), neck: P(J.neck), headBase: P(J.headBase), head: P(J.head),
            headAngleDeg: J.headAngle,
            legs: J.leg.map(l => ({ knee: P(l.knee), ankle: P(l.ankle), pitchDeg: l.pitch, toeDeg: l.toe, missUnits: l.miss })),
            arms: J.arm.map(a => ({ shoulder: P(a.shoulder), elbow: P(a.elbow), wrist: P(a.wrist), hand: P(a.hand), bowUnits: a.bow })),
            tail: J.tail.map(P), tailAngRad: J.tailAng,
          });
        }
        if (step === c.meshStep) {
          mesh = { step, phase: L.phase, parts: {} };
          for (const m of L.meshes) {
            const pos = [];
            for (let k = 0; k < m.n; k++) {
              const q = P({ x: m.pos[2 * k], y: m.pos[2 * k + 1] });
              pos.push(Math.round(q[0] * 100) / 100, Math.round(q[1] * 100) / 100);
            }
            mesh.parts[m.name] = { vertices: m.n, positions: pos };
          }
        }
      }
      out.push({ slopeDegrees: c.slopeDegrees, samples, mesh });
    }
    return out;
  }, [STATE, CASES, TOTAL_STEPS, SAMPLE_EVERY, STEP_HZ]);
  await browser.close();
  fs.rmSync(scratch, { recursive: true, force: true });
  if (errors.length) throw new Error(errors.join('\n'));

  // Joints to 1e-6 px: far below the tests' tolerance, and the file stays small.
  const round = (k, v) => (typeof v === 'number' && !Number.isInteger(v)) ? Math.round(v * 1e6) / 1e6 : v;
  const fixture = {
    comment: 'Golden poses of the parts lab (version 5) for Tests/FigureRigTests. Written by tools/figure-rig/export_lab_poses.js; do not edit.',
    stepHz: STEP_HZ, sampleEvery: SAMPLE_EVERY, state: STATE,
    units: 'points: figure space, PSD px (origin at the ground under the hip, x forward, y down); *Deg, *Rad, *Units: lab space (y up, 1 unit = 240 px)',
    cases,
  };
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  fs.writeFileSync(OUT, JSON.stringify(fixture, round) + '\n');
  console.log(`${OUT} (${fs.statSync(OUT).size.toLocaleString()} bytes)`);
})().catch(e => { console.error(e); process.exit(1); });
