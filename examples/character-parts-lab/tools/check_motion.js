// Motion checks for the lab: per-joint velocity kinks over two walk cycles, and how far the IK leaves a foot short of its target
// (soft reach), for each walk parameter set (walk-variants.json); then the rig v2 waist in a render. Needs Playwright with Chromium
// (preinstalled in the cloud sessions).
//   node examples/character-parts-lab/tools/check_motion.js examples/character-parts-lab/build/parts-lab.html [A B C]
// Kink ratio: the largest jump of velocity between 1/240 s steps over the median jump (hip height, knee x from the hip, ankle height).
// Waist (rig v2, the stand-ins or the step 2 art): the pelvis and the chest alone, rendered at 1 PSD px per pixel with the chest
// bent forward and back at the waist; the overlap must stay closed: no pixel inside the body below 0.9 opacity, and on the stretched
// side the outline must not dip in at the waist (a notch deeper than 3 px against the chord either side). The same render with
// rigid skinning (no waist blend) must fail, to show the measure sees a gap. Exit status 1 if the waist check fails.
const { chromium } = require('playwright');
const path = require('path');
const { openRigPage } = require('./rig_page.js');
const CASES = [
  ['young, Steady, 5° (normal walk)', { body: 0, spirit: 1 }, 5],
  ['young, Steady, 0°', { body: 0, spirit: 1 }, 0],
  ['level body, Steady, 5°', { body: 2, spirit: 1 }, 5],
  ['young, Go, 0°', { body: 0, spirit: 0 }, 0],
  ['old, Recover, 18°', { body: 4, spirit: 3 }, 18],
];
const BENDS = [-25, -15, 20, 35, 45];   // chest.rot at the waist, degrees (+ forward)

// The waist in one render: the outline's notch on the stretched side and the lowest opacity inside the body near the waist
function waistMeasure(r, bend, scale) {
  const { w, h, alpha, joints: J } = r, A = (x, y) => { x = Math.round(x); y = Math.round(y); return x < 0 || y < 0 || x >= w || y >= h ? 0 : alpha[y * w + x]; };
  const unit = (a, b) => { const dx = b.x - a.x, dy = b.y - a.y, l = Math.hypot(dx, dy); return { x: dx / l, y: dy / l }; };
  const dp = unit(J.hip, J.waist), dc = unit(J.waist, J.neck), b = unit({ x: 0, y: 0 }, { x: dp.x + dc.x, y: dp.y + dc.y });
  const fwd = { x: -b.y, y: b.x }.x > 0 ? { x: -b.y, y: b.x } : { x: b.y, y: -b.x };   // square to the spine, towards the face (+x)
  const side = bend > 0 ? { x: -fwd.x, y: -fwd.y } : fwd;                               // the stretched side: the back when bending forward
  const S = Math.round(0.35 * scale), edge = [], inner = [];
  for (let s = -S; s <= S; s += 2) {
    const o = { x: J.waist.x + b.x * s, y: J.waist.y + b.y * s };
    let r = 0, lo = 255;
    while (r < 400 && A(o.x + side.x * r, o.y + side.y * r) >= 128) r++;
    for (let k = 0; k < r - 4; k++) lo = Math.min(lo, A(o.x + side.x * k, o.y + side.y * k));
    edge.push(r); inner.push(lo);
  }
  const n = edge.length;
  let notch = 0;
  for (let i = 0; i < n; i++) notch = Math.max(notch, edge[0] + (edge[n - 1] - edge[0]) * i / (n - 1) - edge[i]);
  return { notchPx: +notch.toFixed(1), innerMinAlpha: +(Math.min(...inner) / 255).toFixed(3) };
}

(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: 400, height: 760 } });
  await p.goto('file://' + path.resolve(process.argv[2])); await p.waitForTimeout(600);
  const r = await p.evaluate(([CASES, only]) => {
    const L = window.__lab, dt = 1 / 240;
    const out = {};
    for (const walk of only.length ? only : Object.keys(L.rig.VARIANTS)) {
      out[walk] = {};
      for (const [label, set, slope] of CASES) {
        Object.assign(L.state, { speed: 0, posture: 'walking', walk }, set); L.setSlope(slope); L.reset(); L.step(960, dt);
        const series = { hipY: [], kneeX: [], ankleY: [] }; let miss = 0;
        for (let i = 0; i < 600; i++) {
          L.step(1, dt); const J = L.solve('walking', 0, false);
          series.hipY.push(J.hip.y); series.kneeX.push(J.leg[0].knee.x - J.hip.x); series.ankleY.push(J.leg[0].ankle.y);
          for (const l of J.leg) miss = Math.max(miss, l.miss || 0);
        }
        const kink = a => { const v = []; for (let i = 1; i < a.length; i++) v.push((a[i] - a[i - 1]) / dt);
          const d = []; for (let i = 1; i < v.length; i++) d.push(Math.abs(v[i] - v[i - 1]));
          const s = [...d].sort((x, y) => x - y); return +(s[s.length - 1] / (s[s.length >> 1] + 1e-9)).toFixed(1); };
        out[walk][label] = { kinkRatio: Object.fromEntries(Object.entries(series).map(([k, a]) => [k, kink(a)])), footMissArtPx: +(miss * 240).toFixed(1) };
      }
    }
    return out;
  }, [CASES, process.argv.slice(3)]);
  console.log(JSON.stringify(r, null, 1));

  // Rig v2: the waist overlap in a render
  const page = await openRigPage(b, { w: 900, h: 1300 });
  await page.evaluate(() => window.__rig.prepare([['v2', 'mesh'], ['v2', 'rigid']]));
  await page.waitForFunction(() => window.__rig.ready());
  const view = { scale: 240, ox: 450, oy: 1250 }, waist = {};
  let bad = 0;
  for (const skin of ['mesh', 'rigid']) for (const bend of BENDS) {
    const rr = await page.evaluate(([skin, bend, view]) => window.__rig.render({ parts: 'v2', skin, P: { 'chest.rot': bend }, order: ['pelvis', 'chest'], view }), [skin, bend, view]);
    const m = waistMeasure(rr, bend, view.scale), ok = m.notchPx <= 3 && m.innerMinAlpha >= 0.9;
    waist[`${skin} ${bend}°`] = { ...m, closed: ok };
    if (skin === 'mesh' && !ok) bad++;
  }
  const control = BENDS.filter(x => Math.abs(x) >= 20).some(bend => !waist[`rigid ${bend}°`].closed);
  console.log('rig v2 waist (chest over pelvis, stand-ins or step 2 art):', JSON.stringify(waist, null, 1));
  console.log(`waist: ${bad ? `OPEN in ${bad} bend(s)` : 'closed at every bend'}; rigid control ${control ? 'opens a gap (the measure sees one)' : 'did NOT open a gap: the measure is blind'}`);
  await b.close();
  process.exit(bad || !control ? 1 : 0);
})();
