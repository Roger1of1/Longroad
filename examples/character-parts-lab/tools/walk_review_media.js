// Review GIFs for the walk variants, from the built review page (lab/build.py --review), on a fixed 30 fps clock.
//   node examples/character-parts-lab/tools/walk_review_media.js docs/specs/ui-mocks/walk/walk-review.html docs/specs/ui-mocks/walk
// Writes walk-A.gif, walk-B.gif, walk-C.gif (one variant each, figure at 1.5x app scale, walking once across a Home-shaped
// picture; 1.5 pixels per point) and walk-ABC.gif (the three side by side at app scale, starting together, the slowest setting
// the loop; 1.25 pixels per point). The figure is off the picture at the loop's seam, so every GIF loops without a jump.
// Build-time tools only: Playwright with Chromium (preinstalled in the cloud sessions) and ffmpeg.
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs'), os = require('os'), path = require('path');

const [page, outDir] = process.argv.slice(2);
const FPS = 30;
const JOBS = [
  ...['A', 'B', 'C'].map(v => ({ name: `walk-${v}`, dpr: 1.5, set: { view: 'single', single: { variant: v, w: 482, figPt: 165 }, startAt: 'off' }, el: '#single figure', crossOf: 'single' })),
  { name: 'walk-ABC', dpr: 1.25, set: { view: 'three', startAt: 'off', wrap: false }, el: '#three', crossOf: 'slowest' },
];

(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  for (const job of JOBS) {
    const p = await b.newPage({ viewport: { width: 1000, height: 1100 }, deviceScaleFactor: job.dpr });
    await p.goto('file://' + path.resolve(page));
    await p.evaluate(() => document.fonts.ready);
    await p.evaluate(() => window.__review.manual());
    await p.evaluate(set => window.__review.set(set), job.set);
    await p.waitForFunction(() => window.__review.ready());
    await p.evaluate(() => window.__review.advance(0));
    // Frames until the (slowest) figure has walked off the picture on the right
    const seconds = await p.evaluate(which => {
      const R = window.__review;
      const ps = which === 'single' ? [R.panels.single] : R.panels.three;
      return Math.max(...ps.map(P => R.crossSeconds(P)));
    }, job.crossOf);
    const n = Math.round(seconds * FPS);
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), `${job.name}-`));
    for (let i = 0; i < n; i++) {
      await p.locator(job.el).screenshot({ path: path.join(dir, `f${String(i).padStart(4, '0')}.png`) });
      await p.evaluate(dt => window.__review.advance(dt), 1 / FPS);
    }
    const gif = path.join(outDir, `${job.name}.gif`);
    // One palette for the whole loop; ordered dithering keeps the still backdrop identical between frames, so each frame stores
    // only the rectangle where the figure moved (unchanged pixels are transparent)
    execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(FPS), '-i', path.join(dir, 'f%04d.png'), '-filter_complex',
      '[0:v]split[a][b];[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle',
      '-gifflags', '+transdiff', '-loop', '0', gif]);
    fs.rmSync(dir, { recursive: true, force: true });
    console.log(`${gif}: ${n} frames, ${(n / FPS).toFixed(2)} s, ${fs.statSync(gif).size.toLocaleString()} bytes`);
    await p.close();
  }
  await b.close();
})();
