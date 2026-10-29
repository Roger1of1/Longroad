// Drives the built action editor in Chromium the way a person would and checks the results: posing by dragging a joint (FK) and a
// hand (IK), keys on the timeline (add, select, drag, delete), the curve editor, undo and redo, copy and paste of a pose, export and
// import, the autosave, the reference video (made here with ffmpeg) and the preview in context.
//   node examples/character-parts-lab/tools/editor_check.js examples/character-parts-lab/build/action-editor.html [screenshot dir]
// Build-time only: Playwright with Chromium, and ffmpeg for the test video. Exit status 1 on a failed check.
'use strict';
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs'), os = require('os'), path = require('path');
const [page, shots] = process.argv.slice(2);
let failed = 0;
const check = (ok, what) => { console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}`); if (!ok) failed++; };

(async () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'editor-check-'));
  const video = path.join(tmp, 'actor.webm');
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'lavfi', '-i', 'testsrc=size=320x240:rate=30', '-t', '3', '-c:v', 'libvpx', '-b:v', '200k', video]);
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const ctx = await b.newContext({ viewport: { width: 1280, height: 860 }, acceptDownloads: true });
  const p = await ctx.newPage();
  const errors = [];
  p.on('pageerror', e => errors.push(e.message));
  await p.goto('file://' + path.resolve(page));
  await p.waitForFunction(() => window.__editor && window.__editor.ready());
  const E = (fn, arg) => p.evaluate(fn, arg);
  // A fresh clip
  await p.click('#bNew');
  check(await E(() => window.__editor.clip.name === 'new_clip'), 'new clip');
  await E(() => window.__editor.seek(0.5));
  // Drag the near elbow (turns the near upper arm) on the stage
  const stage = await p.locator('#cFg').boundingBox();
  const handle = name => E(n => { const h = window.__editor.handles().find(x => x.bone === n); return h && { x: h.sx, y: h.sy }; }, name);
  const el = await handle('uarm0');
  await p.mouse.move(stage.x + el.x, stage.y + el.y); await p.mouse.down();
  await p.mouse.move(stage.x + el.x + 60, stage.y + el.y - 70, { steps: 6 }); await p.mouse.up();
  const k1 = await E(() => { const c = window.__editor.clip; return c.bones.uarm0 && c.bones.uarm0.rot; });
  check(k1 && k1.length === 1 && Math.abs(k1[0].t - 0.5) < 1e-6 && k1[0].v > 30, `FK drag keys the upper arm at 0.5 s (${k1 && k1[0].v})`);
  check(await E(() => window.__editor.clip.layer.mask.uarm0 === 1), 'the dragged bone joins the mask');
  // Undo and redo
  await p.click('#bUndo');
  check(await E(() => !window.__editor.clip.bones.uarm0), 'undo removes the key');
  await p.click('#bRedo');
  check(await E(() => !!window.__editor.clip.bones.uarm0), 'redo brings it back');
  // IK drag of the near hand writes upper-arm and forearm rotations
  await p.click('#pIK');
  await E(() => window.__editor.seek(1.0));
  const wr = await handle('farm0');
  await p.mouse.move(stage.x + wr.x, stage.y + wr.y); await p.mouse.down();
  await p.mouse.move(stage.x + wr.x + 40, stage.y + wr.y - 120, { steps: 6 }); await p.mouse.up();
  const ik = await E(() => { const c = window.__editor.clip; return [c.bones.uarm0.rot.length, c.bones.farm0 && c.bones.farm0.rot.length]; });
  check(ik[0] === 2 && ik[1] === 1, `IK drag keys the upper arm and forearm at 1.0 s (${ik})`);
  await p.click('#pFK');
  // Timeline: select the key at 1.0 s on the upper-arm row and drag it 6 frames later
  const row = await E(() => window.__editor.rowY(['bones', 'uarm0', 'rot']));
  let rows = await p.locator('#rows').boundingBox();
  const x1 = await E(t => window.__editor.timeX(t), 1.0), x2 = await E(t => window.__editor.timeX(t), 1.2);
  await p.mouse.move(rows.x + x1, rows.y + row); await p.mouse.down();
  await p.mouse.move(rows.x + x2, rows.y + row, { steps: 5 }); await p.mouse.up();
  const moved = await E(() => window.__editor.clip.bones.uarm0.rot.map(k => +k.t.toFixed(4)));
  check(moved.includes(1.2) && !moved.includes(1), `dragging a key moves it to 1.2 s (${moved})`);
  // Curve: pick an ease preset for the selected key, then drag a Bézier handle
  await p.click('#tabs [data-tab="curve"]');
  await p.click('#panel-curve button:has-text("缓入缓出")');
  check(await E(() => window.__editor.clip.bones.uarm0.rot[0].ease === 'inOut' || window.__editor.clip.bones.uarm0.rot.some(k => k.ease === 'inOut')), 'ease preset');
  const cv = await p.locator('#curve').boundingBox();
  await p.mouse.move(cv.x + cv.width * 0.35, cv.y + cv.height * 0.75); await p.mouse.down();
  await p.mouse.move(cv.x + cv.width * 0.3, cv.y + cv.height * 0.2, { steps: 4 }); await p.mouse.up();
  check(await E(() => window.__editor.clip.bones.uarm0.rot.some(k => Array.isArray(k.ease))), 'dragging a curve handle makes a custom Bézier');
  // Double-tap an empty spot of the head row: a key with the pose's value
  await p.click('#tabs [data-tab="pose"]');
  const hy = await E(() => window.__editor.rowY(['bones', 'head', 'rot'])), hx = await E(t => window.__editor.timeX(t), 0.8);
  rows = await p.locator('#rows').boundingBox();
  await p.mouse.dblclick(rows.x + hx, rows.y + hy);
  check(await E(() => { const k = window.__editor.clip.bones.head; return k && k.rot.length === 1 && Math.abs(k.rot[0].t - 0.8) < 1e-6; }), 'double-tap keys a row');
  // Delete the selected key
  await E(() => window.__editor.selectKey(['bones', 'head', 'rot'], 0));
  await p.click('#kDel');
  check(await E(() => !window.__editor.clip.bones.head), 'delete');
  // Copy a pose at 0.5 s and paste it at 1.5 s
  await E(() => window.__editor.seek(0.5)); await p.keyboard.press('Control+c');
  await E(() => window.__editor.seek(1.5)); await p.keyboard.press('Control+v');
  check(await E(() => window.__editor.clip.bones.uarm0.rot.some(k => Math.abs(k.t - 1.5) < 1e-6)), 'copy and paste a pose');
  // Export, then import the file back
  await p.click('#tabs [data-tab="clip"]');
  const [dl] = await Promise.all([p.waitForEvent('download'), p.click('#bExport')]);
  const file = path.join(tmp, await dl.suggestedFilename()); await dl.saveAs(file);
  const exported = JSON.parse(fs.readFileSync(file, 'utf8'));
  check(exported.format === 'longroad-clip' && exported.bones.uarm0, `export writes ${path.basename(file)}`);
  exported.name = 'reimported'; fs.writeFileSync(file, JSON.stringify(exported));
  await p.setInputFiles('#fileIn', file);
  await p.waitForFunction(() => window.__editor.clip.name === 'reimported');
  check(true, 'import reads it back');
  // Autosave survives a reload
  await p.waitForTimeout(700);
  await p.reload();
  await p.waitForFunction(() => window.__editor && window.__editor.ready());
  check(await E(() => !!window.__editor.lib.reimported && window.__editor.clip.name === 'reimported'), 'autosave restores the library after a reload');
  // Every built-in clip opens and round-trips through the editor's JSON unchanged
  const rt = await E(() => Object.keys(window.__editor.builtin).map(n => { const c = window.__editor.builtin[n]; return [n, JSON.stringify(window.__editor.parseClip(JSON.parse(window.__editor.clipJSON(c)))) === JSON.stringify(c)]; }));
  check(rt.every(([, ok]) => ok), `built-in clips round-trip (${rt.map(([n, ok]) => n + (ok ? '' : ' CHANGED')).join(', ')})`);
  // Reference video: load, show at half opacity, follow the timeline
  await E(() => window.__editor.open('stretch'));
  await p.click('#tabs [data-tab="video"]');
  await p.setInputFiles('#panel-video input[type=file]', video);
  await p.waitForFunction(() => document.getElementById('refvid').readyState >= 2);
  await E(() => window.__editor.seek(1.0)); await p.waitForTimeout(300);
  const vt = await E(() => document.getElementById('refvid').currentTime);
  check(Math.abs(vt - 1.0) < 0.05, `the video follows the timeline (${vt.toFixed(3)} s at 1.0 s)`);
  if (shots) { fs.mkdirSync(shots, { recursive: true }); await p.screenshot({ path: path.join(shots, 'editor-video.png') }); }
  // Onion skin and the preview in context
  await p.click('#tOnion');
  if (shots) { await E(() => window.__editor.seek(1.2)); await p.waitForTimeout(200); await p.screenshot({ path: path.join(shots, 'editor-onion.png') }); }
  await p.click('#mPreview');
  await p.waitForFunction(() => window.__editor.scene && window.__editor.scene.ready());
  await p.waitForTimeout(1500);
  check(await E(() => window.__editor.scene.frame.J.hip.x > -20), 'the preview runs');
  if (shots) await p.screenshot({ path: path.join(shots, 'editor-preview.png') });
  check(!errors.length, `no page errors${errors.length ? ': ' + errors.join(' | ') : ''}`);
  await b.close();
  fs.rmSync(tmp, { recursive: true, force: true });
  process.exit(failed ? 1 : 0);
})();
