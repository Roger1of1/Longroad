// Tests of the pose maker (lab/pose-maker.js), its catalogue (clips/pose-recipes/ -> clips/poses.json) and its fitter.
//   node examples/character-parts-lab/tools/test_pose_maker.js            # Node only (about 40 s)
//   node examples/character-parts-lab/tools/test_pose_maker.js --page     # also the annotation page in Chromium (build/pose-fit.html)
//   node examples/character-parts-lab/tools/test_pose_maker.js --editor   # also builds the editor and drives it (editor_check.js), and the page
'use strict';
const assert = require('assert'), fs = require('fs'), path = require('path');
const { execFileSync } = require('child_process');
const L = require('./pose/lab.js');
const { syntheticPoints, jointError } = require('./pose.js');
const PM = L.PM, R = L.R;
const C = L.character(), pm = C.pm;
let n = 0;
const test = (name, fn) => { fn(); n++; console.log(`ok ${n} ${name}`); };
const cat = L.readCatalogue(), compiled = L.compileCatalogue(pm, cat);
const ORIGINAL = ['stand', 'sit', 'hand_head', 'arms_up', 'stand_relaxed', 'stand_tired', 'stand_alert', 'hands_behind', 'hands_on_hips', 'hands_clasped',
  'shade_eyes', 'point_ahead', 'wave_high', 'wave_low', 'nod_down', 'look_down', 'look_up_sky', 'look_back', 'shrug', 'deep_breath_in', 'wipe_brow', 'yawn_peak',
  'cheer', 'hands_on_knees', 'bend_forward', 'reach_ground', 'crouch', 'squat_tie', 'sit_upright', 'sit_lean_back', 'sit_elbows_on_knees', 'sit_legs_out',
  'sit_look_up', 'sit_look_down', 'ground_hug_knees'];

test('every pose in the catalogue compiles within the joint limits, in balance, on the ground or seat, with no unreachable target', () => {
  const bad = compiled.poses.filter(p => !compiled.reports[p.name].ok).map(p => `${p.name}: ${compiled.reports[p.name].errors.join('; ')}`);
  assert.deepStrictEqual(bad, []);
  for (const p of compiled.poses) {
    const r = compiled.reports[p.name];
    assert(!r.errors.some(e => /joint limit/.test(e)), `${p.name}: limits`);
    assert(r.balance && (r.balance.margin >= -0.02 || p.family === 'walking'), `${p.name}: balance ${JSON.stringify(r.balance)}`);
  }
  assert(compiled.poses.length >= 100 && compiled.poses.length <= 150, `${compiled.poses.length} poses`);
});

test('the catalogue keeps the 35 earlier poses, by recipe or captured as they were, with titles, families and every channel', () => {
  const names = new Set(compiled.poses.map(p => p.name));
  for (const n0 of ORIGINAL) assert(names.has(n0), `missing ${n0}`);
  const chans = R.RIG_CHANNELS.filter(c => !c.startsWith('root.'));
  for (const p of compiled.poses) {
    assert(/^[a-z][a-z0-9_]*$/.test(p.name) && p.title && /[一-鿿]/.test(p.title), `${p.name}: a Chinese title`);
    assert(L.FAMILIES.includes(p.family), `${p.name}: family ${p.family}`);
    assert(['stand', 'seated', 'crouch', 'ground'].includes(p.posture), `${p.name}: posture ${p.posture}`);
    assert(['recipe', 'captured', 'fitted'].includes(p.source), `${p.name}: source`);
    assert.deepStrictEqual(Object.keys(p.P).sort(), chans.slice().sort(), `${p.name}: channels`);
    assert(Object.values(p.P).every(Number.isFinite), `${p.name}: numbers`);
  }
  for (const f of L.FAMILIES) assert(compiled.poses.some(p => p.family === f), `family ${f} is empty`);
});

test('clips/poses.json is the compiled catalogue (node tools/pose.js compile), in the format the editor and the library page read', () => {
  const text = fs.readFileSync(L.POSES_FILE, 'utf8'), doc = JSON.parse(text);
  assert.strictEqual(text, L.posesJSON(compiled.poses, doc), 'stale: run node tools/pose.js compile');
  assert.strictEqual(doc.format, 'longroad-poses'); assert.strictEqual(doc.version, 1);
  // The editor's pose panel groups by posture and keeps name, title, posture, note and P (lab/editor-poses.js)
  for (const p of doc.poses) for (const k of ['name', 'title', 'posture', 'note', 'P']) assert(k in p, `${p.name}: ${k}`);
});

test('determinism: the same recipe compiles to the same channels, and a fresh pose maker gives the same catalogue', () => {
  const a = pm.compile({ name: 'x', base: 'seated', spine: 20, arms: { near: 'chin', far: 'thigh' } }), b = pm.compile({ name: 'x', base: 'seated', spine: 20, arms: { near: 'chin', far: 'thigh' } });
  assert.deepStrictEqual(a.P, b.P);
  const pm2 = PM.createPoseMaker(C.ART, C.WALKS, { masks: C.masks }), again = L.compileCatalogue(pm2, cat);
  assert.deepStrictEqual(again.poses, compiled.poses);
});

test('the stand recipe is the action player\'s still stand exactly', () => {
  const player = R.createActionPlayer(C.ART, C.WALKS, { clips: {} });
  const o = player.evalStatic({ format: 'longroad-clip', version: 1, name: 'stand', duration: 1 }, 0), D = player.rig.kin.decompose(o.J, 0);
  const P = compiled.poses.find(p => p.name === 'stand').P;
  for (const c of Object.keys(P)) assert(Math.abs(P[c] - D[c]) < 1e-3, `${c}: ${P[c]} vs ${D[c]}`);
});

test('recipes: inheritance, places, presets and the checks report what is wrong in words', () => {
  const lib = { recipes: compiled.recipes };
  const r = pm.compile({ name: 'y', from: 'elder_stand', head: { look: 20 } }, lib);
  const base = pm.compile(compiled.recipes.elder_stand, lib);
  assert.strictEqual(r.P['pelvis.rot'], base.P['pelvis.rot']); assert(r.P['neck.rot'] + r.P['head.rot'] < base.P['neck.rot'] + base.P['head.rot']);
  // A hand on the knee lands on it
  const k = pm.compile({ base: 'seated', arms: { near: 'knee' } }), J = pm.fk(k.P), knee = J.leg[0].knee, palm = pm.handTip(k.P, 0);
  assert(Math.hypot(palm.x - knee.x, palm.y - knee.y) < 0.6, 'the hand is at the knee');
  // Unreachable, broken-looking and face-covering poses are refused with a reason
  assert(pm.compile({ arms: { near: { at: [3, 4], space: 'ground' } } }).report.errors.some(e => /unreachable/.test(e)));
  assert(pm.compile({ arms: { near: { raise: 210, elbow: 4, wrist: -30 } } }).report.errors.some(e => /broken arm/.test(e)));
  assert(pm.compile({ arms: { near: { raise: 150, elbow: 40 } } }).report.errors.some(e => /covers/.test(e)));
  assert(pm.compile({ spine: 60, weight: 1, legs: { bend: 2 } }).report.ok, 'the balance moves the hip back under a deep bend');
  assert.throws(() => pm.compile({ arms: { near: 'wave_hands' } }), /unknown preset/);
  assert.throws(() => pm.compile({ base: { type: 'lie', on: 'side' } }), /side view/);
});

test('retargeting: the recipes compile on another body (shorter legs, a longer torso, a larger head), mostly cleanly', () => {
  const LM = JSON.parse(JSON.stringify(C.ART.landmarks)), hip = LM.hip;
  const scale = (k, f, from) => { const o = LM[from]; LM[k] = [o[0] + (LM[k][0] - o[0]) * f, o[1] + (LM[k][1] - o[1]) * f]; };
  for (const [k, from] of [['kneeN', 'hip'], ['kneeF', 'hip']]) scale(k, 0.88, from);
  for (const s of ['N', 'F']) { const dk = [LM[`knee${s}`][0] - C.ART.landmarks[`knee${s}`][0], LM[`knee${s}`][1] - C.ART.landmarks[`knee${s}`][1]]; for (const k of [`ankle${s}`, `heel${s}`, `toe${s}`]) LM[k] = [LM[k][0] + dk[0], LM[k][1] + dk[1]]; }
  for (const k of ['neckBase', 'headBase', 'shoulderN', 'elbowN', 'wristN', 'shoulderF', 'elbowF', 'wristF', 'scarfKnot', 'scarfTip']) LM[k] = [LM[k][0], LM[k][1] - 30];
  void hip;
  const ART2 = Object.assign({}, C.ART, { landmarks: LM });
  const pm2 = PM.createPoseMaker(ART2, C.WALKS, {});
  // (no masks for a made-up body: a far hand that misses its place counts as an error, where on the lab's figure it is found hidden
  // behind the body; the far arm is drawn foreshortened, so far-hand places are the first to go out of reach)
  const out = L.compileCatalogue(pm2, cat), ok = out.poses.filter(p => out.reports[p.name].ok).length;
  const farOnly = out.poses.filter(p => !out.reports[p.name].ok && out.reports[p.name].errors.every(e => /the far hand misses/.test(e))).length;
  console.log(`   (another body: ${ok} of ${out.poses.length} poses pass every check; ${farOnly} more fail only on a far hand's reach)`);
  assert(ok + farOnly >= 0.9 * out.poses.length, `${ok} + ${farOnly} of ${out.poses.length}`);
  assert(out.poses.every(p => Object.values(p.P).every(Number.isFinite)));
});

const FIT = {};
test('the fitter recovers the catalogue from its own points: exact, with noise, and with hidden points', () => {
  const run = (noise, drop) => {
    const rows = compiled.poses.map(e => {
      const s = syntheticPoints(pm, e.P, { noise, drop, seed: 7 });
      const f = pm.fit(s.points, { ground: s.ground, posture: e.posture });
      return { name: e.name, rms: f.rms, ...jointError(pm, e.P, f.P, Object.keys(s.points)) };
    });
    const avg = k => rows.reduce((t, r) => t + r[k], 0) / rows.length, p90 = k => rows.map(r => r[k]).sort((a, b) => a - b)[Math.floor(rows.length * 0.9)];
    return { mean: +avg('mean').toFixed(2), p90: +p90('mean').toFixed(2), max: +Math.max(...rows.map(r => r.max)).toFixed(1), hipY: +avg('hipY').toFixed(2), rms: +avg('rms').toFixed(2) };
  };
  FIT.exact = run(0, []); FIT.noise3 = run(3, []); FIT.hidden = run(3, ['far_arm']);
  console.log(`   (joint error in PSD px, hips aligned: exact ${JSON.stringify(FIT.exact)}; 3 px noise ${JSON.stringify(FIT.noise3)}; 3 px noise, far arm hidden ${JSON.stringify(FIT.hidden)})`);
  assert(FIT.exact.mean < 4 && FIT.exact.p90 < 8, 'exact');
  assert(FIT.noise3.mean < 12 && FIT.noise3.p90 < 16, 'noise');
  assert(FIT.hidden.mean < 12, 'hidden far arm');
});

test('the fitter on the illustrator\'s drawing: her landmarks give back the drawn pose\'s joints', () => {
  const A = C.ART.landmarks, map = { neck: 'neckBase', shoulder_near: 'shoulderN', elbow_near: 'elbowN', wrist_near: 'wristN', shoulder_far: 'shoulderF', elbow_far: 'elbowF',
    wrist_far: 'wristF', hip: 'hip', knee_near: 'kneeN', ankle_near: 'ankleN', toe_near: 'toeN', knee_far: 'kneeF', ankle_far: 'ankleF', toe_far: 'toeF' };
  const pts = Object.fromEntries(Object.entries(map).map(([k, v]) => [k, A[v]]));
  const ground = Math.max(A.heelN[1], A.toeN[1]);
  const f = pm.fit(pts, { ground });
  // (24 px over a figure 1,170 px tall: the rig draws both shoulders at one point and the far limbs at their own lengths, so the
  // drawn far shoulder and far knee cannot be met exactly)
  console.log(`   (her drawing: rms ${f.rms.toFixed(1)} PSD px, ${f.scale.toFixed(1)} px per unit)`);
  assert(f.rms < 30, `rms ${f.rms}`);
  assert(Math.abs(f.scale - 240) < 12, `scale ${f.scale} px per unit (the art is 240)`);
  assert.strictEqual(f.posture, 'stand');
});

test('pose_map.js still maps video joints (tools/test_pose_map.js passes)', () => {
  execFileSync(process.execPath, [path.join(__dirname, 'test_pose_map.js')], { stdio: 'pipe' });
});

if (process.argv.includes('--editor')) test('the action editor loads the compiled pose library (build.py, then editor_check.js)', () => {
  execFileSync('/usr/bin/python3', [path.join(L.ROOT, 'lab', 'build.py')], { stdio: 'pipe' });
  const out = execFileSync(process.execPath, [path.join(__dirname, 'editor_check.js'), path.join(L.ROOT, 'build', 'action-editor.html')], { encoding: 'utf8', maxBuffer: 1 << 24 });
  assert(/all checks passed/.test(out), out.split('\n').filter(l => !l.startsWith('ok')).join('\n'));
  console.log(`   (${out.split('\n').filter(l => l.startsWith('ok')).length} editor checks passed)`);
});
// The annotation page (build/pose-fit.html): points put in by its test hook give the same fit as the fitter in Node
async function pageTest() {
  execFileSync('/usr/bin/python3', [path.join(L.ROOT, 'lab', 'build.py')], { stdio: 'pipe' });
  const { chromium } = require('playwright');
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  try {
    const page = await b.newPage({ viewport: { width: 1200, height: 900 } }), errors = [];
    page.on('pageerror', e => errors.push(e.message));
    await page.goto('file://' + path.join(L.ROOT, 'build', 'pose-fit.html'));
    await page.waitForFunction(() => window.__poseFit && window.__poseFit.ready(), null, { timeout: 60000 });
    const e = compiled.poses.find(p => p.name === 'kneel_one'), s = syntheticPoints(pm, e.P, { scale: 100, ox: 300, oy: 520 });
    // A plain white image as the drawing (its pixels do not matter to the fit)
    await page.evaluate(() => { const c = document.createElement('canvas'); c.width = 600; c.height = 600; const g = c.getContext('2d'); g.fillStyle = '#fff'; g.fillRect(0, 0, 600, 600); return window.__poseFit.load(c.toDataURL()); });
    for (const k of L.PM.LANDMARKS) { if (s.points[k]) await page.evaluate(([x, y]) => window.__poseFit.click(x, y), s.points[k]); else await page.evaluate(() => window.__poseFit.skip()); }
    await page.evaluate(y => window.__poseFit.setGround(y), s.ground);
    const doc = await page.evaluate(() => window.__poseFit.doc()), f = await page.evaluate(() => { const r = window.__poseFit.fit(); return r && { rms: r.rms, P: r.P }; });
    assert.strictEqual(doc.format, 'longroad-pose-landmarks'); assert.deepStrictEqual(Object.keys(doc.points).sort(), Object.keys(s.points).sort());
    const node = pm.fit(doc.points, { ground: doc.ground });
    assert(f && Math.abs(f.rms - node.rms) < 0.05, `page fit ${f && f.rms} vs node ${node.rms}`);
    // A key pose's extras (tools/keypose.js): the ground line's two ends and outline hints, exported beside the points
    await page.evaluate(([a, c]) => window.__poseFit.setGroundLine(a, c), [[50, s.ground - 3], [550, s.ground + 3]]);
    await page.evaluate(() => { window.__poseFit.hint('farm_far', 100, 100); window.__poseFit.hint('farm_far', 110, 120); });
    const doc2 = await page.evaluate(() => window.__poseFit.doc());
    assert.deepStrictEqual(doc2.ground_line, [[50, s.ground - 3], [550, s.ground + 3]]);
    assert.strictEqual(doc2.ground, s.ground);
    assert.deepStrictEqual(doc2.outline, { farm_far: [[100, 100], [110, 120]] });
    assert.deepStrictEqual(errors, []);
    if (process.argv.includes('--shot')) await page.screenshot({ path: process.argv[process.argv.indexOf('--shot') + 1] });
  } finally { await b.close(); }
  n++; console.log(`ok ${n} the annotation page (build/pose-fit.html) exports the landmarks and fits as Node does`);
}
(async () => {
  if (process.argv.includes('--page') || process.argv.includes('--editor')) await pageTest();
  console.log(`${n} tests passed`);
})().catch(e => { console.error(e); process.exit(1); });
