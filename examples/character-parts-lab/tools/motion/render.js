// The motion tools' images, from Node: a Chromium page (Playwright) with the lab's rig and renderer draws contact sheets, motion
// paths and GIF frames (tools/motion/page.js); ffmpeg makes the GIFs. Build-time only: Playwright with Chromium and ffmpeg, as
// tools/actions_review_media.js.
//   await render(items, { out: dir, base: 'sit_down', gif: 'scene' | 'plain' | 'none', sheet: true, paths: true })
//   items: [{ clips (name -> raw clip), name, label, play? (the clip the scene GIF starts: a seated clip's chain head) }]; opts.character:
//   the figure (characters/<id>/, docs/handoffs/characters.md); returns the written files.
'use strict';
const fs = require('fs'), os = require('os'), path = require('path');
const { execFileSync } = require('child_process');
const { loadArt, ROOT } = require('../load_art.js');
const { labScript } = require('../rig_page.js');
const REPO = path.resolve(ROOT, '..', '..');
const FPS = 30;
// The production backdrop, as lab/build.py BACKDROP embeds it
const BACKDROP = {
  sky: 'Sources/SceneRendering/Resources/watercolor-sky-clear.png', hill: 'Sources/SceneRendering/Resources/watercolor-hill.png',
  sun: 'Sources/SceneRendering/Resources/watercolor-sun.png', edge: 'App/Assets.xcassets/wash-edge.imageset/wash-edge@2x.png',
  rim: 'App/Assets.xcassets/wash-rim.imageset/wash-rim@2x.png', tourEdge: 'App/Assets.xcassets/tour-wash-edge.imageset/tour-wash-edge@2x.png',
  tourRim: 'App/Assets.xcassets/tour-wash-rim.imageset/tour-wash-rim@2x.png',
};
// The picture's styles from lab/actions-review.html, and a row of figures with captions
const PAGE = `<!doctype html><html><head><meta charset="utf-8"><style>
body { margin: 0; background: #F2EBDA; font: 16px/1.4 "WenQuanYi Zen Hei", sans-serif; color: #262C38; }
#row { display: inline-flex; gap: 14px; padding: 12px 14px 10px; background: #F2EBDA; }
figure { margin: 0; display: grid; gap: 6px; }
figcaption { font-size: 19px; font-weight: 700; color: #34498A; text-align: center; }
.pic { position: relative; width: 100%; aspect-ratio: 300 / 333; }
.pic.wide { aspect-ratio: 386 / 204; }
.pic canvas, .pic .rim { position: absolute; inset: 0; width: 100%; height: 100%; }
.pic .rim { background: #968A7E; mix-blend-mode: multiply; -webkit-mask: var(--rim-mask) 0 0 / 100% 100% no-repeat; mask: var(--rim-mask) 0 0 / 100% 100% no-repeat; }
.pic.wash { -webkit-mask: var(--edge-mask) 0 0 / 100% 100% no-repeat; mask: var(--edge-mask) 0 0 / 100% 100% no-repeat; }
.pic.plain { background: #F8F4EA; border: 1px solid #DED5BF; border-radius: 10px; overflow: hidden; }
.pic.plain .rim { display: none; }
</style></head><body><div id="row"></div></body></html>`;

async function openPage(browser, character) {
  const page = await browser.newPage({ viewport: { width: 1600, height: 1000 }, deviceScaleFactor: 1 });
  await page.setContent(PAGE);
  // character: the figure to draw (characters/<id>/, through load_art.js)
  const ART = loadArt({ src: 'data', ...(character ? { character } : {}) }), WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
  const BACK = Object.fromEntries(Object.entries(BACKDROP).map(([k, p]) => [k, 'data:image/png;base64,' + fs.readFileSync(path.join(REPO, p)).toString('base64')]));
  const own = name => { const t = fs.readFileSync(path.join(__dirname, name), 'utf8'), cut = t.indexOf("if (typeof module !== 'undefined')"); return cut < 0 ? t : t.slice(0, cut); };
  await page.addScriptTag({ content: [labScript('rig.js'), labScript('figure-gl.js'), labScript('scene.js'), own('record.js'), own('page.js'),
    `(function () { ${own('transitions.js')}\nwindow.__TR = { playScene, boundariesOf }; })();`].join('\n') });
  await page.evaluate(([A, W, B]) => installMotionPage(A, W, B), [ART, WALKS, BACK]);
  return page;
}
const writePNG = (file, dataURL) => fs.writeFileSync(file, Buffer.from(dataURL.split(',')[1], 'base64'));
function makeGIF(dir, file) {
  // One palette for the run; ordered dithering keeps still areas identical between frames (tools/actions_review_media.js)
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(FPS), '-i', path.join(dir, 'f%04d.png'), '-filter_complex',
    '[0:v]split[a][b];[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle',
    '-gifflags', '+transdiff', '-loop', '0', file]);
}

async function render(items, opts) {
  // tall: the Home picture's shape (300 x 333) instead of the wide one, so a figure in a side-by-side row stays large enough to judge
  const o = Object.assign({ out: '.', base: items.map(i => i.name).join('-vs-'), gif: 'scene', sheet: true, paths: true, count: 12, slope: 5, moves: null, title: '',
    tall: items.length > 1 }, opts || {});
  fs.mkdirSync(o.out, { recursive: true });
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const written = [];
  try {
    const page = await openPage(browser, o.character);
    const info = await page.evaluate(([its, p]) => window.__motion.prepare(its, p), [items.map(i => ({ clips: i.clips, name: i.name, label: i.label, player: i.player })), { pre: 0.4, post: 0.6 }]);
    await page.waitForFunction(() => window.__motion.ready());
    if (o.moves) await page.evaluate(m => window.__motion.setMoves(m), o.moves);
    if (o.sheet) {
      const file = path.join(o.out, `${o.base}-sheet.png`);
      writePNG(file, await page.evaluate(s => window.__motion.sheet(s), { count: o.count, title: o.title, times: o.times || null }));
      written.push(file);
    }
    if (o.paths) {
      const file = path.join(o.out, `${o.base}-paths.png`);
      writePNG(file, await page.evaluate(s => window.__motion.paths(s), { title: o.title }));
      written.push(file);
    }
    if (o.gif !== 'none') {
      const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'motion-gif-')), file = path.join(o.out, `${o.base}.gif`);
      if (o.gif === 'plain') {
        // (a close-up: smaller cells, the figure fills them)
        const n = await page.evaluate(s => window.__motion.stripSetup(s), o.focus ? { cellW: 320, cellH: 360, focus: o.focus }
          : { cellW: items.length > 2 ? 340 : 420, cellH: items.length > 2 ? 400 : 470 });
        for (let k = 0; k < n; k++) writePNG(path.join(dir, `f${String(k).padStart(4, '0')}.png`), await page.evaluate(i => window.__motion.stripFrame(i), k));
      } else {
        const width = o.width || (o.tall ? (items.length > 2 ? 330 : 380) : items.length > 1 ? 470 : 600);
        const n = await page.evaluate(([its, s]) => window.__motion.sceneSetup(its, s), [items.map(i => ({ clips: i.clips, name: i.name, label: i.label, play: i.play, player: i.player })), { width, slope: o.slope, wide: !o.tall }]);
        await page.waitForFunction(() => window.__motion.sceneReady());
        await page.evaluate(() => window.__motion.sceneAdvance(0));
        const row = page.locator('#row');
        for (let k = 0; k < n; k++) {
          await row.screenshot({ path: path.join(dir, `f${String(k).padStart(4, '0')}.png`) });
          await page.evaluate(dt => window.__motion.sceneAdvance(dt), 1 / FPS);
        }
      }
      makeGIF(dir, file);
      fs.rmSync(dir, { recursive: true, force: true });
      written.push(file);
    }
    return { written, info };
  } finally { await browser.close(); }
}
// Transition strips (tools/motion.js audit --transitions --strips): per item { clips, name, scene, rows: [{ label, times }], file }, a
// PNG of each row's frames over a boundary, the clip played in its context as the audit played it
async function renderStrips(items, opts) {
  const o = Object.assign({ cellW: 150, cellH: 230 }, opts || {});
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const written = [];
  try {
    const page = await openPage(browser, o.character);
    for (const it of items) {
      await page.evaluate(s => window.__motion.transitionsPrepare(s), { clips: it.clips, name: it.name, scene: it.scene, rows: it.rows, cellW: o.cellW, cellH: o.cellH });
      await page.waitForFunction(() => window.__motion.transitionsReady());
      fs.mkdirSync(path.dirname(it.file), { recursive: true });
      writePNG(it.file, await page.evaluate(() => window.__motion.transitionsDraw()));
      written.push(it.file);
    }
    return { written };
  } finally { await browser.close(); }
}
module.exports = { render, renderStrips, openPage };
