// Review media for the actions, from the built review pages (lab/build.py --actions), on a fixed 30 fps clock.
//   node examples/character-parts-lab/tools/actions_review_media.js docs/specs/ui-mocks/actions/actions-review.html docs/specs/ui-mocks/actions [clip ...]
//   node examples/character-parts-lab/tools/actions_review_media.js --library docs/specs/ui-mocks/actions/library.html docs/specs/ui-mocks/actions/library [clip ...]
// The first form writes action-<clip>.gif: one full run of the scene (walk in, stop, the clip and its chain, walk on) in the app's
// watercolor picture, 30 fps. The figure is off the picture at the loop's seam, so the GIF loops without a jump.
// --library writes, per clip of the motion library page (default: the library's clips that have no action-<clip>.gif yet),
// <clip>.gif: the clip from just before it starts to just after it ends, in the Home picture, standing (or seated) at both ends so the
// GIF loops on the same pose; and <clip>-sheet.png: ten frames evenly over the clip in a row (the contact sheet to judge it by).
// Build-time tools only: Playwright with Chromium (preinstalled in the cloud sessions) and ffmpeg.
'use strict';
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs'), os = require('os'), path = require('path');

const args = process.argv.slice(2);
const LIBRARY = args.includes('--library');
if (LIBRARY) args.splice(args.indexOf('--library'), 1);
const [page, outDir, ...only] = args;
const FPS = 30, WIDTH = 640, DPR = 1.5;
const CLIPS = only.length ? only : ['sit_down', 'scratch_head', 'stretch'];
// The library's capture: a picture this wide (CSS px), the frames kept before and after the clip, the frames in a contact sheet
const LIB = { width: 340, dpr: 1.25, before: 8, after: 12, sheet: 10, sheetHeight: 320, crop: 0.86, withGif: ['sit_down', 'scratch_head', 'stretch'] };

// One palette for the run; ordered dithering keeps the still backdrop identical between frames, so each frame stores only the
// rectangle where the figure moved
function gif(dir, file) {
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(FPS), '-i', path.join(dir, 'f%04d.png'), '-filter_complex',
    '[0:v]split[a][b];[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle',
    '-gifflags', '+transdiff', '-loop', '0', file]);
}

async function actions(b) {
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
    const file = path.join(outDir, `action-${clip}.gif`);
    gif(dir, file);
    fs.rmSync(dir, { recursive: true, force: true });
    console.log(`${file}: ${n} frames, ${(n / FPS).toFixed(2)} s, ${fs.statSync(file).size.toLocaleString()} bytes`);
    await p.close();
  }
}

async function library(b) {
  fs.mkdirSync(outDir, { recursive: true });
  const open = async clip => {
    const p = await b.newPage({ viewport: { width: 600, height: 700 }, deviceScaleFactor: LIB.dpr });
    await p.goto('file://' + path.resolve(page));
    await p.evaluate(() => document.fonts.ready);
    await p.evaluate(() => window.__library.manual());
    await p.evaluate(([c, w]) => window.__library.single(c, w), [clip, LIB.width]);
    await p.waitForFunction(() => window.__library.ready());
    return p;
  };
  let list = only;
  if (!list.length) {
    const p = await open('idle_breathe');
    list = (await p.evaluate(() => window.__library.items.map(x => x.clip))).filter(c => !LIB.withGif.includes(c));
    await p.close();
  }
  for (const clip of list) {
    // A dry run for the clip's own frames (deterministic: the same clock gives the same frames)
    let p = await open(clip);
    const info = await p.evaluate(() => { const L = window.__library, out = []; for (let i = 0; i < 30 * 45; i++) { L.advance(1 / 30); const f = L.info(); out.push(f.t); if (f.done) break; } return out; });
    await p.close();
    const inClip = info.map((t, i) => t === null ? -1 : i).filter(i => i >= 0);
    if (!inClip.length) { console.log(`${clip}: never played`); continue; }
    const i0 = inClip[0], i1 = inClip[inClip.length - 1], from = Math.max(0, i0 - LIB.before), to = Math.min(info.length - 1, i1 + LIB.after);
    const picks = [...Array(LIB.sheet)].map((_, k) => inClip[Math.round(k * (inClip.length - 1) / (LIB.sheet - 1))]);
    p = await open(clip);
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), `library-${clip}-`)), sheetDir = path.join(dir, 'sheet');
    fs.mkdirSync(sheetDir);
    for (let i = 0; i <= to; i++) {
      await p.evaluate(dt => window.__library.advance(dt), 1 / FPS);
      if (i < from) continue;
      const shot = path.join(dir, `f${String(i - from).padStart(4, '0')}.png`);
      await p.locator('#single figure').screenshot({ path: shot });
      const k = picks.indexOf(i);
      if (k >= 0) for (let j = k; j < picks.length; j++) if (picks[j] === i) fs.copyFileSync(shot, path.join(sheetDir, `s${String(j).padStart(2, '0')}.png`));
    }
    await p.close();
    const file = path.join(outDir, `${clip}.gif`), sheet = path.join(outDir, `${clip}-sheet.png`);
    gif(dir, file);
    // The sheet 320 px high with a 192-colour palette: small enough to keep in the repository, sharp enough to judge the poses
    execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', '1', '-i', path.join(sheetDir, 's%02d.png'), '-vf',
      `crop=iw*${LIB.crop}:ih:iw*${(1 - LIB.crop) / 2}:0,tile=${LIB.sheet}x1,scale=-2:${LIB.sheetHeight}:flags=lanczos,split[a][b];[a]palettegen=max_colors=192[p];[b][p]paletteuse=dither=bayer:bayer_scale=3`,
      '-frames:v', '1', sheet]);
    fs.rmSync(dir, { recursive: true, force: true });
    console.log(`${file}: ${to - from + 1} frames, ${((to - from + 1) / FPS).toFixed(2)} s, ${fs.statSync(file).size.toLocaleString()} bytes; ${sheet}`);
  }
}

(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  await (LIBRARY ? library(b) : actions(b));
  await b.close();
})();
