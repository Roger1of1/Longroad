// Export one-second, 30-frame loops from the parts lab for the timer-font widget pipeline.
// Usage: node bake_loop.js <parts-lab.html> <banks.json> <out dir>
// Writes <out>/<bank id>/frame-00.png … frame-29.png (510 px, opaque) plus frame-30.png for the seam check.
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const [page, manifestPath, out] = process.argv.slice(2);
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
const N = manifest.framesPerLoop, EDGE = manifest.canvas, DPR = 1.5;
(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  for (const bank of manifest.banks) {
    const p = await b.newPage({ viewport: { width: 600, height: 900 }, deviceScaleFactor: DPR });
    await p.goto('file://' + path.resolve(page));
    await p.addStyleTag({ content: `#stage{width:${EDGE / DPR}px!important;height:${EDGE / DPR}px!important;border-radius:0!important} #hud{display:none} main{max-width:none}` });
    await p.waitForTimeout(600);
    await p.evaluate(([bank, slopes]) => {
      const L = window.__lab, s = L.state;
      Object.assign(s, { speed: 0, posture: bank.gait === 'run' ? 'running' : 'walking', body: bank.lab.body, spirit: bank.lab.spirit,
        skin: 'mesh', flex: 0.8, arms: 'v2', walk: bank.walk || 'A', secondary: true, view: 'anim', loopT: 1, bake: true, joints: false });
      s.slope = slopes.indexOf(bank.slopeDegrees); L.setSlope(bank.slopeDegrees);
      window.dispatchEvent(new Event('resize'));
      L.reset(); L.step(2400, 1 / 240);          // ten loops: springs settle into their periodic state
    }, [bank, [0, 5, 11, 18]]);
    const dir = path.join(out, bank.id); fs.mkdirSync(dir, { recursive: true });
    for (let i = 0; i <= N; i++) {
      await p.locator('#stage').screenshot({ path: path.join(dir, `frame-${String(i).padStart(2, '0')}.png`) });
      await p.evaluate(n => window.__lab.step(n, 1 / 240), 240 / N);
    }
    await p.close();
    console.log(bank.id, 'done');
  }
  await b.close();
})();
