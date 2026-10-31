// Motion checks for the lab: per-joint velocity kinks over two walk cycles, and how far the IK leaves a foot short of its target
// (soft reach), for each walk parameter set (walk-variants.json). Needs Playwright with Chromium (preinstalled in the cloud sessions).
//   node examples/character-parts-lab/tools/check_motion.js examples/character-parts-lab/build/parts-lab.html [A B C]
// Kink ratio: the largest jump of velocity between 1/240 s steps over the median jump (hip height, knee x from the hip, ankle height).
const { chromium } = require('playwright');
const path = require('path');
const CASES = [
  ['young, Steady, 5° (normal walk)', { body: 0, spirit: 1 }, 5],
  ['young, Steady, 0°', { body: 0, spirit: 1 }, 0],
  ['level body, Steady, 5°', { body: 2, spirit: 1 }, 5],
  ['young, Go, 0°', { body: 0, spirit: 0 }, 0],
  ['old, Recover, 18°', { body: 4, spirit: 3 }, 18],
];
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
  await b.close();
})();
