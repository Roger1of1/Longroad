// Review GIFs for the actions, from the built actions review page (lab/build.py --actions), on a fixed 30 fps clock.
//   node examples/character-parts-lab/tools/actions_review_media.js docs/specs/ui-mocks/actions/actions-review.html docs/specs/ui-mocks/actions [clip ...]
// Writes action-<clip>.gif: one full run of the scene (walk in, stop, the clip and its chain, walk on) in the app's watercolor
// picture, 30 fps. The figure is off the picture at the loop's seam, so the GIF loops without a jump.
// Build-time tools only: Playwright with Chromium (preinstalled in the cloud sessions) and ffmpeg.
'use strict';
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs'), os = require('os'), path = require('path');

const [page, outDir, ...only] = process.argv.slice(2);
const FPS = 30, WIDTH = 640, DPR = 1.5;
const CLIPS = only.length ? only : ['sit_down', 'scratch_head', 'stretch'];

(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  for (const clip of CLIPS) {
    const p = await b.newPage({ viewport: { width: 1000, height: 900 }, deviceScaleFactor: DPR });
    await p.goto('file://' + path.resolve(page));
    await p.evaluate(() => document.fonts.ready);
    await p.evaluate(() => window.__review.manual());
    await p.evaluate(([c, w]) => window.__review.single(c, w), [clip, WIDTH]);
    await p.waitForFunction(() => window.__review.ready());
    const n = await p.evaluate(() => window.__review.frames());
    await p.evaluate(() => window.__review.advance(0));
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), `action-${clip}-`));
    for (let i = 0; i < n; i++) {
      await p.locator('#single figure').screenshot({ path: path.join(dir, `f${String(i).padStart(4, '0')}.png`) });
      await p.evaluate(dt => window.__review.advance(dt), 1 / FPS);
    }
    const gif = path.join(outDir, `action-${clip}.gif`);
    // One palette for the run; ordered dithering keeps the still backdrop identical between frames, so each frame stores only the
    // rectangle where the figure moved
    execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(FPS), '-i', path.join(dir, 'f%04d.png'), '-filter_complex',
      '[0:v]split[a][b];[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle',
      '-gifflags', '+transdiff', '-loop', '0', gif]);
    fs.rmSync(dir, { recursive: true, force: true });
    console.log(`${gif}: ${n} frames, ${(n / FPS).toFixed(2)} s, ${fs.statSync(gif).size.toLocaleString()} bytes`);
    await p.close();
  }
  await b.close();
})();
