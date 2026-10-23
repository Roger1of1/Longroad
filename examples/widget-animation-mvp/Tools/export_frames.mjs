// Headless frame export from source-renderer.html.
//
//   node Tools/export_frames.mjs [outDir]
//       Original behaviour: the 30 fixed-runner frames as runner-00.png … runner-29.png
//       (default outDir Resources/Frames).
//   node Tools/export_frames.mjs --banks Tools/banks.json --out build/banks [--only id,id] [--sheets dir]
//       Every bank in the manifest: frames as <out>/<bank id>/frame-00.png …, one contact sheet per bank
//       in --sheets (if given), and a cross-check that the poses the page draws equal the poses
//       slope-rig.js computes in Node (the rig check_contact.mjs measures), and that the drawn road marks
//       move in x exactly like the planted heel (one stride per loop), so the foot cannot skate.
//
// Playwright: set PLAYWRIGHT_MODULE_PATH to a global install (for example
// $(npm root -g)/playwright) when it is not installed next to this script; CHROME_PATH selects a
// specific Chromium binary.
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import fs from 'node:fs/promises';
import path from 'node:path';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT_MODULE_PATH || 'playwright');
const rig = require('./slope-rig.js');
const project = fileURLToPath(new URL('..', import.meta.url));
const args = process.argv.slice(2);
const opt = name => { const i = args.indexOf(name); return i >= 0 && i + 1 < args.length ? args[i + 1] : null; };

const browser = await chromium.launch(process.env.CHROME_PATH ? { executablePath: process.env.CHROME_PATH } : {});
try {
  const page = await browser.newPage({ viewport: { width: 600, height: 620 }, deviceScaleFactor: 1 });
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  await page.goto(new URL('source-renderer.html', import.meta.url).href);
  await page.waitForFunction(() => window.rendererReady === true);

  if (!opt('--banks')) {
    const output = args[0] ? path.resolve(args[0]) : path.join(project, 'Resources/Frames');
    await fs.mkdir(output, { recursive: true });
    for (let i = 0; i < 30; i++) {
      const png = await page.evaluate(index => {
        window.renderFrame(index);
        return document.querySelector('canvas').toDataURL('image/png').split(',')[1];
      }, i);
      await fs.writeFile(path.join(output, `runner-${String(i).padStart(2, '0')}.png`), Buffer.from(png, 'base64'));
    }
    console.log(`Exported 30 fixed-runner frames to ${output}`);
  } else {
    const manifest = JSON.parse(await fs.readFile(path.resolve(opt('--banks')), 'utf8'));
    const only = opt('--only') ? new Set(opt('--only').split(',')) : null;
    const out = path.resolve(opt('--out') || path.join(project, 'build/banks'));
    const sheets = opt('--sheets') ? path.resolve(opt('--sheets')) : null;
    if (sheets) await fs.mkdir(sheets, { recursive: true });
    const frames = manifest.framesPerLoop;
    let worstPoseError = 0, worstMarkError = 0;
    for (const bank of manifest.banks) {
      if (only && !only.has(bank.id)) continue;
      const dir = path.join(out, bank.id);
      await fs.mkdir(dir, { recursive: true });
      if (!bank.legacy) {
        // The catalog copies these axes from the manifest, so a bank the rig cannot draw that way must not be exported.
        if ((bank.bodyTier ?? 2) !== 2 || bank.cane === true || bank.spirit != null) {
          throw new Error(`${bank.id}: slope-rig.js has no body, cane or spirit input (it draws the level body, no cane, one fixed pose)`);
        }
        await page.evaluate(cfg => window.configureScene(cfg), { gait: bank.gait, slopeDegrees: bank.slopeDegrees, sky: bank.sky, frames });
      }
      for (let i = 0; i < frames; i++) {
        const [png, pose] = await page.evaluate(([index, legacy]) => {
          const P = legacy ? (window.renderFrame(index), null) : window.renderSceneFrame(index);
          return [document.querySelector('canvas').toDataURL('image/png').split(',')[1], P];
        }, [i, !!bank.legacy]);
        await fs.writeFile(path.join(dir, `frame-${String(i).padStart(2, '0')}.png`), Buffer.from(png, 'base64'));
        if (pose) {
          if (!Number.isFinite(pose.roadMarkX)) throw new Error(`${bank.id} frame ${i}: the page did not report roadMarkX`);
          const ref = rig.pose(bank.gait, bank.slopeDegrees, i / frames);
          for (const side of ['near', 'far']) for (const k of ['ankle', 'knee', 'heel', 'toe']) {
            const a = pose.legs[side][k], b = ref.legs[side][k];
            worstPoseError = Math.max(worstPoseError, Math.hypot(a.x - b.x, a.y - b.y));
          }
          // The rig scrolls a world-fixed road point by -stride in x per loop (heel x = c0 - stride * p).
          worstMarkError = Math.max(worstMarkError, Math.abs(pose.roadMarkX - (-ref.stride * i / frames)));
        }
      }
      if (sheets && !bank.legacy) {
        const sheet = await page.evaluate(() => window.contactSheet(6, 140).split(',')[1]);
        await fs.writeFile(path.join(sheets, `${bank.id}.png`), Buffer.from(sheet, 'base64'));
      }
      console.log(`${bank.id}: ${frames} frames -> ${dir}`);
    }
    console.log(`Page poses vs Node rig: max difference ${worstPoseError.toExponential(2)} units`);
    console.log(`Road marks vs planted heel scroll: max difference ${worstMarkError.toExponential(2)} units`);
    // Written as !(x <= limit) so that NaN from a missing field fails too.
    if (!(worstPoseError <= 1e-9)) throw new Error('the page draws different poses than slope-rig.js computes');
    if (!(worstMarkError <= 1e-9)) throw new Error('the road marks do not scroll at the planted heel speed');
  }
  if (errors.length) throw new Error(`page errors: ${errors.join('; ')}`);
} finally {
  await browser.close();
}
