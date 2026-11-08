// Checks the action editor (v2, and clip format version 3) the way a person would use it, and the pieces of it that run without a
// page.
//   node examples/character-parts-lab/tools/editor_check.js examples/character-parts-lab/build/action-editor.html [screenshot dir]
// 1. Node: clips/states.json against the clips and its format; the director (lab/editor-states.js) driving the action player
//    through scripted triggers (chains, travel, weighted choices, waits); the checker (lab/editor-check.js) on the shipped clips
//    and on planted problems (a version lower or higher than the keys need, leg keys under feet named by stance).
// 2. Desktop Chromium (1280 x 860, mouse): posing (FK, IK), keys on the timeline, curves, undo, copy and paste, export and import,
//    autosave, the reference video (made here with ffmpeg) and the preview (v1); then auto-key and key filters, the dopesheet
//    (groups, filters, summary row, box select, copy and paste of ranges, retime, nudge, ripple, stagger), the graph editor
//    (selection across channels, ease presets, aligned handles, scaling, frame all, velocity), motion paths, ghosts and seams,
//    the pose library (apply, mirror, blend, breakdown), the checker panel, the state machine (triggers, travel, editing,
//    export), right-click menus and the help overlay. Format version 3: every clip in clips/ opens, draws from either stand
//    and exports byte for byte; a clip authored with feet by stance, a relative target and a lock exports as version 3 and plays
//    the same through rig.js's player as in the editor, from either stand; converting the feet's naming, switching a target's
//    foot, the version explained and fixed; the pose library's families, search and 等画 marks; another body beside her.
// 3. Touch (iPad Pro 11 in landscape, then portrait; touch emulation): tap and drag a joint, pinch the stage and the timeline,
//    two-finger scrub, long-press menus on a joint, a key and a state, the graph's pinch, the triggers, hit targets of 44 px;
//    a relative foot target by touch, the stand toggle, the pose search.
// Build-time only: Playwright with Chromium, and ffmpeg for the test video. Exit status 1 on a failed check.
'use strict';
const { chromium, devices } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs'), os = require('os'), path = require('path');
const [page, shots] = process.argv.slice(2);
const ROOT = path.resolve(__dirname, '..');
let failed = 0;
const check = (ok, what) => { console.log(`${ok ? 'ok  ' : 'FAIL'} ${what}`); if (!ok) failed++; };
const near = (a, b, tol) => Math.abs(a - b) <= (tol === undefined ? 1e-6 : tol);
const wait = ms => new Promise(r => setTimeout(r, ms));

// =====================================================================================================================
// 1. Node: the state machine and the checker
// =====================================================================================================================
function nodeChecks() {
  console.log('-- node: states.json, the director, the checker');
  const R = require('../lab/rig.js'), S = require('../lab/editor-states.js'), C = require('../lab/editor-check.js');
  const read = (...p) => JSON.parse(fs.readFileSync(path.join(ROOT, ...p), 'utf8'));
  const ART = { parts: read('art', 'parts.json').parts, landmarks: read('art', 'landmarks.json') }, WALKS = read('walk-variants.json');
  const clips = {};
  for (const f of fs.readdirSync(path.join(ROOT, 'clips'))) if (f.endsWith('.json') && f !== 'clip.schema.json' && f !== 'states.json' && f !== 'poses.json') { const c = R.parseClip(read('clips', f)); clips[c.name] = c; }
  const raw = read('clips', 'states.json');
  let def = null;
  try { def = S.parseStates(raw, clips); check(true, `states.json parses against the clips (${Object.keys(def.states).length} states, ${def.transitions.length} transitions)`); }
  catch (e) { check(false, `states.json parses: ${e.message}`); return; }
  check(JSON.stringify(S.statesData(raw)) === JSON.stringify(raw), 'states.json is written in the editor\'s own shape (statesData round-trips it)');
  check(S.statesWarnings(def, clips).length === 0, `states.json has no warnings (${JSON.stringify(S.statesWarnings(def, clips))})`);
  const rejects = (mut, what) => { const d = JSON.parse(JSON.stringify(raw)); mut(d); let ok = false; try { S.parseStates(d, clips); } catch (e) { ok = true; } check(ok, `parseStates rejects ${what}`); };
  rejects(d => { d.extra = 1; }, 'an unknown key');
  rejects(d => { d.states.walk.clip = 'nope'; }, 'a state with both clip and locomotion');
  rejects(d => { d.states.sit_idle.clip = 'no_such_clip'; }, 'a missing clip');
  rejects(d => { d.transitions.push({ from: 'stand', to: 'walk', trigger: 'go', after: 2 }); }, 'after on a triggered transition');
  rejects(d => { d.transitions.push({ from: 'stand', to: 'walk', trigger: 'nope' }); }, 'an unknown trigger');
  rejects(d => { d.transitions.push({ from: 'stand', to: 'walk', trigger: 'go', weight: 0 }); }, 'a weight of 0');
  rejects(d => { d.initial = 'nowhere'; }, 'a missing initial state');

  // The director over the real player, stepping at 30 fps
  const run = (d, x, script, seconds) => {
    const player = R.createActionPlayer(ART, WALKS, { slope: 5, seed: 7, clips });
    const dir = S.createDirector(player, d, { x: x || 0, mulberry32: R.mulberry32 });
    dir.start();
    const log = [], plants = [];
    let t = 0;
    for (let i = 0; i < Math.round(seconds * 30); i++) {
      t = (i + 1) / 30;
      for (const [at, fn] of script) if (Math.abs(at - t) < 1 / 60) fn(dir);
      const F = dir.update(1 / 30);
      for (const e of F.events) { if (e.name === 'state') log.push({ t, to: e.to, how: e.how }); if (e.name === 'footPlant') plants.push(t); }
    }
    return { dir, log, plants, player };
  };
  const seq = r => r.log.map(e => e.to).join(' > ');
  let r = run(def, 0, [[1.0, d => d.fire('sit')], [7.0, d => d.fire('rise')]], 11);
  check(seq(r) === 'walk > sit_down > sit_idle > stand_up > stand', `sit, then rise: ${seq(r)}`);
  const idleAt = r.log.find(e => e.to === 'sit_idle');
  check(idleAt && idleAt.how === 'chain', 'sit_down hands over to sit_idle through the clip\'s own chain (exit.next)');
  check(r.player.loco === 'stand' && !r.player.busy(), 'after standing up the figure stands, with nothing playing');
  r = run(def, 0, [[1.0, d => d.fire('sit')], [6.0, d => d.travel('walk')]], 14);
  check(seq(r) === 'walk > sit_down > sit_idle > stand_up > stand > walk' && r.player.loco === 'walk', `travel from sitting to walking goes the shortest way: ${seq(r)}`);
  // canInterrupt false: "go" during the stretch waits until it has finished
  r = run(def, 0, [[0.5, d => d.fire('stop')], [3.0, d => d.fire('stretch')], [3.6, d => d.fire('go')]], 12);
  const st = r.log.find(e => e.to === 'stretch'), wk = r.log.filter(e => e.to === 'walk').pop();
  check(st && wk && wk.t - st.t >= clips.stretch.duration - clips.stretch.fade.out - 0.1, `"go" during the stretch waits for its end (${st && st.t.toFixed(2)} s -> ${wk && wk.t.toFixed(2)} s)`);
  // Weighted choices: the same seed gives the same picks; both picks occur
  const picks = seed => { const d = JSON.parse(JSON.stringify(def)); d.seed = seed; const out = []; for (let k = 0; k < 6; k++) { const rr = run(d, 0, [[0.4, x => x.fire('stop')], [2.5, x => x.fire('idle')]], 3); out.push(rr.log.map(e => e.to).filter(n => n === 'scratch' || n === 'stretch')[0]); d.seed++; } return out.join(','); };
  const p1 = picks(3), p2 = picks(3);
  check(p1 === p2 && p1.includes('scratch') && p1.includes('stretch'), `"idle" picks by weight, repeatably (${p1})`);
  // after: an automatic transition taken a set time after entering the state
  const timed = JSON.parse(JSON.stringify(raw)); timed.transitions.push({ from: 'stand', to: 'stretch', after: 1.5 });
  r = run(S.parseStates(timed, clips), 0, [[0.4, d => d.fire('stop')]], 6);
  const sd = r.log.find(e => e.to === 'stand'), sx = r.log.find(e => e.to === 'stretch');
  check(sd && sx && near(sx.t - sd.t, 1.5, 0.05), `after: 1.5 s in the stand, then the stretch (${sd && sx ? (sx.t - sd.t).toFixed(2) : '-'} s)`);
  // footPlant: a gesture that may start over the walk waits for the next foot plant
  const anyClips = { ...clips, wave_walk: R.parseClip({ ...JSON.parse(JSON.stringify(clips.scratch_head)), name: 'wave_walk', entry: { locomotion: 'any' } }) };
  const fp = { format: 'longroad-states', version: 1, initial: 'walk', triggers: { wave: {} }, states: { walk: { locomotion: 'walk' }, wave: { clip: 'wave_walk' } },
    transitions: [{ from: 'walk', to: 'wave', trigger: 'wave', footPlant: true }, { from: 'wave', to: 'walk' }] };
  {
    const player = R.createActionPlayer(ART, WALKS, { slope: 5, seed: 7, clips: anyClips });
    const dir = S.createDirector(player, S.parseStates(fp, anyClips), { mulberry32: R.mulberry32 });
    dir.start();
    let firedAt = null, startedAt = null, plantAt = null;
    for (let i = 1; i <= 60; i++) {
      const t = i / 30;
      if (i === 7) { dir.fire('wave'); firedAt = t; }
      const F = dir.update(1 / 30);
      for (const e of F.events) { if (e.name === 'footPlant' && firedAt !== null && plantAt === null) plantAt = t; if (e.name === 'clipStart' && e.source === 'wave_walk') startedAt = t; }
    }
    check(startedAt !== null && plantAt !== null && startedAt >= plantAt && startedAt - plantAt <= 1 / 15 + 1e-9, `footPlant: the gesture starts at the first foot plant after the trigger (plant ${plantAt && plantAt.toFixed(2)} s, start ${startedAt && startedAt.toFixed(2)} s)`);
  }

  // The checker: the shipped clips have no errors; planted problems are found
  const player = R.createActionPlayer(ART, WALKS, { slope: 0, clips: {} });
  const ctx = { R, player, lib: clips, attachments: new Set(), standIns: new Set(['features:eyesHalf', 'features:eyesClosed', 'eye_hi:eyesHalf']) };
  const shipped = Object.values(clips).map(c => [c.name, C.checkClip(c, ctx).filter(i => i.level === 'error')]);
  check(shipped.every(([, e]) => !e.length), `the shipped clips have no errors (${shipped.map(([n, e]) => `${n} ${e.length}`).join(', ')})`);
  const bad = R.parseClip({ format: 'longroad-clip', version: 1, name: 'bad', duration: 1,
    bones: { shin0: { rot: [{ t: 0, v: 24 }, { t: 0.5, v: -30 }, { t: 1, v: 24 }] }, thigh0: { rot: [{ t: 0, v: 18 }] } },
    ik: { foot1: { space: 'ground', weight: [{ t: 0, v: 1 }], x: [{ t: 0, v: -0.1 }, { t: 1, v: 0.4 }], y: [{ t: 0, v: 0 }] } },
    swaps: { hand_near: [{ t: 0.2, v: 'wave' }] } });
  bad.bones.uarm0 = { rot: [{ t: 0, v: 4 }, { t: 1.3, v: 40 }] };   // a key past the end (the editor allows it while editing)
  const kinds = new Set(C.checkClip(bad, ctx).map(i => i.kind));
  for (const [k, what] of [['pastEnd', 'a key past the end'], ['limit', 'a knee bent backwards'], ['slip', 'a foot sliding along the ground'], ['missingArt', 'a missing attachment']])
    check(kinds.has(k), `the checker finds ${what} (${k})`);

  // Format version 3 in the checker: the version against the keys, in words; leg keys under feet named by stance; the stand
  const names = { eff: { footBack: '后脚钉' } };
  const low = { ...clips.kick_stone, version: 2 };
  const lowIssue = C.checkClip(low, { ...ctx, names }).find(i => i.kind === 'version');
  check(lowIssue && lowIssue.level === 'error' && lowIssue.need === 3 && /第 2 版.*第 3 版.*按前后叫的脚（后脚钉）.*相对当前位置/.test(lowIssue.text),
    `a version lower than the keys need is an error, explained in words (${lowIssue && lowIssue.text})`);
  check(!C.checkClip(low, ctx).some(i => i.kind === 'invalid'), 'and is not reported again as a format problem');
  // (shrug: a version 1 clip; wave uses overlap, a version 4 key, since 4 November 2026)
  const high = { ...clips.shrug, version: 3 }, highIssue = C.checkClip(high, ctx).find(i => i.kind === 'version');
  check(highIssue && highIssue.level === 'warn' && highIssue.need === 1, `a version higher than the keys need is a warning with the fix to version 1 (${highIssue && highIssue.text})`);
  check(Object.values(clips).every(c => !C.checkClip(c, ctx).some(i => i.kind === 'version')), 'the shipped clips say the version their keys need');
  const legs = R.parseClip({ ...JSON.parse(JSON.stringify(clips.kick_stone)), bones: { ...clips.kick_stone.bones, thigh0: { rot: [{ t: 0, v: 18 }, { t: 1, v: 30 }] } },
    layer: { ...clips.kick_stone.layer, mask: { ...clips.kick_stone.layer.mask, thigh0: 1 } } });
  check(C.checkClip(legs, ctx).some(i => i.kind === 'stanceLeg'), 'leg keys under feet named by stance are a warning (the other stand would move the other leg)');
  const v3 = ['kick_stone', 'step_forward', 'step_back', 'shift_weight', 'sit_stretch_legs'];
  const slips = v3.flatMap(n => [0, 1].map(front => [n, front, C.checkClip(clips[n], { ...ctx, front }).filter(i => i.kind === 'slip' || i.level === 'error').length])).filter(([, , k]) => k);
  check(!slips.length, `the version 3 clips have no errors and no sliding feet from either stand (${slips.map(s => s.join(' ')).join(', ') || 'none'})`);
}

// =====================================================================================================================
// 2. Desktop
// =====================================================================================================================
async function desktop(b, tmp, video) {
  console.log('-- desktop (1280 x 860, mouse)');
  const ctx = await b.newContext({ viewport: { width: 1280, height: 860 }, acceptDownloads: true });
  const p = await ctx.newPage();
  const errors = [];
  p.on('pageerror', e => errors.push(e.message));
  await p.goto('file://' + path.resolve(page));
  await p.waitForFunction(() => window.__editor && window.__editor.ready());
  const E = (fn, arg) => p.evaluate(fn, arg);
  const drag = async (box, from, to, steps) => { await p.mouse.move(box.x + from.x, box.y + from.y); await p.mouse.down(); await p.mouse.move(box.x + to.x, box.y + to.y, { steps: steps || 6 }); await p.mouse.up(); };
  const handle = name => E(n => { const h = window.__editor.handles().find(x => x.bone === n); return h && { x: h.sx, y: h.sy }; }, name);
  // A point on the rows canvas: the row is scrolled into view first, then the canvas is measured
  const rowPoint = async (pp, t) => { const y = await E(q => window.__editor.rowY(q), pp); const bb = await p.locator('#rows').boundingBox(); return { x: bb.x + await E(tt => window.__editor.timeX(tt), t), y: bb.y + y }; };
  const groupPoint = async (id, x) => { const y = await E(q => window.__editor.groupY(q), id); const bb = await p.locator('#rows').boundingBox(); return { x: bb.x + x, y: bb.y + y }; };
  const keysOf = (b2, ch) => E(([x, c]) => { const k = window.__editor.clip.bones[x]; return k && k[c] ? k[c].map(q => ({ t: +q.t.toFixed(4), v: q.v, ease: q.ease })) : []; }, [b2, ch || 'rot']);

  // ---------- v1: posing, keys, curves, files, video, preview ----------
  await p.click('#bNew');
  check(await E(() => window.__editor.clip.name === 'new_clip'), 'new clip');
  await E(() => window.__editor.seek(0.5));
  const stage = await p.locator('#cFg').boundingBox();
  let el = await handle('uarm0');
  await drag(stage, el, { x: el.x + 60, y: el.y - 70 });
  const k1 = await keysOf('uarm0');
  check(k1.length === 1 && near(k1[0].t, 0.5) && k1[0].v > 30, `FK drag keys the upper arm at 0.5 s (${k1[0] && k1[0].v})`);
  check(await E(() => window.__editor.clip.layer.mask.uarm0 === 1), 'the dragged bone joins the mask');
  await p.click('#bUndo');
  check(await E(() => !window.__editor.clip.bones.uarm0), 'undo removes the key');
  await p.click('#bRedo');
  check(await E(() => !!window.__editor.clip.bones.uarm0), 'redo brings it back');
  await p.click('#pIK');
  await E(() => window.__editor.seek(1.0));
  const wr = await handle('farm0');
  await drag(stage, wr, { x: wr.x + 40, y: wr.y - 120 });
  const ik = await E(() => { const c = window.__editor.clip; return [c.bones.uarm0.rot.length, c.bones.farm0 && c.bones.farm0.rot.length]; });
  check(ik[0] === 2 && ik[1] === 1, `IK drag keys the upper arm and forearm at 1.0 s (${ik})`);
  await p.click('#pFK');
  const row = await E(() => window.__editor.rowY(['bones', 'uarm0', 'rot']));
  let rows = await p.locator('#rows').boundingBox();
  const x1 = await E(t => window.__editor.timeX(t), 1.0), x2 = await E(t => window.__editor.timeX(t), 1.2);
  await drag(rows, { x: x1, y: row }, { x: x2, y: row }, 5);
  const moved = (await keysOf('uarm0')).map(k => k.t);
  check(moved.includes(1.2) && !moved.includes(1), `dragging a key moves it to 1.2 s (${moved})`);
  await p.click('#tabs [data-tab="curve"]');
  await p.click('#panel-curve button:has-text("缓入缓出")');
  check((await keysOf('uarm0')).some(k => k.ease === 'inOut'), 'ease preset');
  const cv = await p.locator('#curve').boundingBox();
  await drag(cv, { x: cv.width * 0.35, y: cv.height * 0.75 }, { x: cv.width * 0.3, y: cv.height * 0.2 }, 4);
  check((await keysOf('uarm0')).some(k => Array.isArray(k.ease)), 'dragging a curve handle makes a custom Bézier');
  await p.click('#tabs [data-tab="pose"]');
  const hy = await E(() => window.__editor.rowY(['bones', 'head', 'rot'])), hx = await E(t => window.__editor.timeX(t), 0.8);
  rows = await p.locator('#rows').boundingBox();
  await p.mouse.dblclick(rows.x + hx, rows.y + hy);
  check(await E(() => { const k = window.__editor.clip.bones.head; return k && k.rot.length === 1 && Math.abs(k.rot[0].t - 0.8) < 1e-6; }), 'double-tap keys a row');
  await E(() => window.__editor.selectKey(['bones', 'head', 'rot'], 0));
  await p.click('#kDel');
  check(await E(() => !window.__editor.clip.bones.head), 'delete');
  await E(() => { window.__editor.ui.sel.clear(); window.__editor.seek(0.5); }); await p.keyboard.press('Control+c');
  await E(() => window.__editor.seek(1.5)); await p.keyboard.press('Control+v');
  check((await keysOf('uarm0')).some(k => near(k.t, 1.5)), 'copy and paste a pose');
  await p.click('#tabs [data-tab="clip"]');
  const [dl] = await Promise.all([p.waitForEvent('download'), p.click('#bExport')]);
  const file = path.join(tmp, await dl.suggestedFilename()); await dl.saveAs(file);
  const exported = JSON.parse(fs.readFileSync(file, 'utf8'));
  check(exported.format === 'longroad-clip' && exported.bones.uarm0, `export writes ${path.basename(file)}`);
  exported.name = 'reimported'; fs.writeFileSync(file, JSON.stringify(exported));
  await p.setInputFiles('#fileIn', file);
  await p.waitForFunction(() => window.__editor.clip.name === 'reimported');
  check(true, 'import reads it back');
  await p.waitForTimeout(700);
  await p.reload();
  await p.waitForFunction(() => window.__editor && window.__editor.ready());
  check(await E(() => !!window.__editor.lib.reimported && window.__editor.clip.name === 'reimported'), 'autosave restores the library after a reload');
  // Every built-in clip opens and its JSON is byte for byte the file in clips/
  const files = Object.fromEntries(fs.readdirSync(path.join(ROOT, 'clips')).filter(f => f.endsWith('.json') && f !== 'clip.schema.json' && f !== 'states.json' && f !== 'poses.json').map(f => [f.slice(0, -5), fs.readFileSync(path.join(ROOT, 'clips', f), 'utf8')]));
  const out = await E(() => Object.fromEntries(Object.keys(window.__editor.builtin).map(n => [n, window.__editor.clipJSON(window.__editor.builtin[n])])));
  check(Object.keys(files).every(n => out[n] === files[n]), `built-in clips export exactly as their files (${Object.keys(files).filter(n => out[n] !== files[n]).join(', ') || 'all equal'})`);
  await E(() => window.__editor.open('stretch'));
  await p.click('#tabs [data-tab="video"]');
  await p.setInputFiles('#panel-video input[type=file]', video);
  await p.waitForFunction(() => document.getElementById('refvid').readyState >= 2);
  await E(() => window.__editor.seek(1.0)); await p.waitForTimeout(300);
  const vt = await E(() => document.getElementById('refvid').currentTime);
  check(Math.abs(vt - 1.0) < 0.05, `the video follows the timeline (${vt.toFixed(3)} s at 1.0 s)`);
  if (shots) { fs.mkdirSync(shots, { recursive: true }); await p.screenshot({ path: path.join(shots, 'editor-video.png') }); }
  await E(() => { document.getElementById('refvid').removeAttribute('src'); window.__editor.ui.video.show = false; });
  await p.click('#mPreview');
  await p.waitForFunction(() => window.__editor.scene && window.__editor.scene.ready());
  await p.waitForTimeout(1500);
  check(await E(() => window.__editor.scene.frame.J.hip.x > -20), 'the preview runs');
  await p.click('#mEdit');

  // ---------- A clip with known keys for the v2 tools ----------
  const TEST = { format: 'longroad-clip', version: 1, name: 'v2_test', title: '测试', duration: 2,
    layer: { track: 'body', mode: 'override', mask: { uarm0: 1, farm0: 1, hand0: 1, chest: 1 } },
    bones: { uarm0: { rot: [{ t: 0, v: 4 }, { t: 0.5, v: 60 }, { t: 1, v: 120 }] }, farm0: { rot: [{ t: 0, v: 10 }, { t: 0.5, v: 40 }, { t: 1, v: 20 }] },
      hand0: { rot: [{ t: 0, v: 6 }, { t: 0.5, v: 20 }, { t: 1, v: 6 }] }, chest: { rot: [{ t: 0, v: 0, ease: 'linear' }, { t: 1, v: 60, ease: 'linear' }, { t: 2, v: 0 }] } } };
  const fresh = () => E(c => { window.__editor.load(c); window.__editor.ui.sel.clear(); window.__editor.seek(0); }, TEST);
  await fresh();

  // ---------- Auto-key off: changes wait (orange) until K ----------
  await p.click('#tabs [data-tab="pose"]');
  await p.click('#tAuto');
  check(await E(() => window.__editor.ui.autoKey === false), 'auto-key turns off');
  await E(() => window.__editor.seek(0.7));
  el = await handle('uarm0');
  await drag(stage, el, { x: el.x + 50, y: el.y + 40 });
  check((await keysOf('uarm0')).length === 3 && await E(() => window.__editor.ui.pending.size > 0), 'with auto-key off, posing waits instead of keying');
  check(await E(() => document.getElementById('hud').textContent.includes('没打关键帧')), 'the waiting change is shown on the stage');
  await p.keyboard.press('k');
  check((await keysOf('uarm0')).some(k => near(k.t, 0.7)) && await E(() => window.__editor.ui.pending.size === 0), 'K keys the waiting change');
  el = await handle('farm0');
  await drag(stage, el, { x: el.x - 30, y: el.y + 30 });
  await E(() => window.__editor.seek(1.5));
  check(!(await keysOf('farm0')).some(k => near(k.t, 0.7)) && await E(() => window.__editor.ui.pending.size === 0), 'moving to another frame drops a waiting change');
  await p.click('#tAuto');
  // Key filters: with rotation off, a turned bone waits even with auto-key on
  await p.click('#kfRot');
  await E(() => window.__editor.seek(0.3));
  el = await handle('farm0');
  await drag(stage, el, { x: el.x + 30, y: el.y - 30 });
  check(!(await keysOf('farm0')).some(k => near(k.t, 0.3)) && await E(() => window.__editor.ui.pending.size > 0), 'key filter: rotation off keeps a turn from keying');
  await p.click('#kfRot'); await E(() => window.__editor.seek(0));

  // ---------- Dopesheet ----------
  await fresh();
  const groups = await E(() => window.__editor.rows().filter(r => r.group).map(r => r.group));
  check(['all', 'body', 'head', 'arms', 'legs', 'scarf', 'misc'].every(g => groups.includes(g)), `rows grouped by body part with a summary row (${groups})`);
  await p.selectOption('#tlFilter', 'ik');
  check(await E(() => window.__editor.rows().filter(r => r.path).every(r => r.path.startsWith('ik.'))), 'the IK filter shows only IK rows');
  await p.selectOption('#tlFilter', 'keyed');
  check(await E(() => window.__editor.rows().filter(r => r.path).map(r => r.path).sort().join() === 'bones.chest.rot,bones.farm0.rot,bones.hand0.rot,bones.uarm0.rot'), 'the keyed filter shows only rows with keys');
  await p.selectOption('#tlFilter', 'all');
  // Fold a group by tapping its label
  let gp = await groupPoint('arms', 40);
  await p.mouse.click(gp.x, gp.y);
  check(await E(() => window.__editor.ui.fold.arms === true && !window.__editor.rows().some(r => r.path === 'bones.uarm0.rot')), 'tapping a group folds it');
  // The summary mark of the folded group takes all its keys at that frame
  gp = await groupPoint('arms', await E(t => window.__editor.timeX(t), 0.5));
  await p.mouse.click(gp.x, gp.y);
  check(await E(() => window.__editor.ui.sel.size === 3), 'tapping a group\'s summary mark selects its keys at that frame');
  gp = await groupPoint('arms', 40);
  await p.mouse.click(gp.x, gp.y);
  // Box select across rows
  const yA = await E(() => window.__editor.rowY(['bones', 'uarm0', 'rot'])), yH = await E(() => window.__editor.rowY(['bones', 'hand0', 'rot']));
  rows = await p.locator('#rows').boundingBox();
  await drag(rows, { x: await E(t => window.__editor.timeX(t), 0.4), y: yA - 8 }, { x: await E(t => window.__editor.timeX(t), 1.1), y: yH + 8 }, 8);
  const boxSel = await E(() => [...window.__editor.ui.sel].map(k => +k.t.toFixed(4)));
  check(boxSel.length === 6 && boxSel.every(t => t >= 0.4 && t <= 1.1), `box select takes the keys inside (${boxSel.length})`);
  // Copy the range and paste it at 1.2 s (the clip grows to hold it)
  await p.click('#rangeCopy');
  await E(() => window.__editor.seek(1.2));
  await p.click('#rangePaste');
  check((await keysOf('uarm0')).map(k => k.t).join() === '0,0.5,1,1.2,1.7' && await E(() => window.__editor.clip.duration === 2), `paste a range of keys at the playhead (${(await keysOf('uarm0')).map(k => k.t)})`);
  // Retime by a factor, from the first selected key
  await fresh();
  await E(() => window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 1], [['bones', 'uarm0', 'rot'], 2]]));
  await p.fill('#retimeK', '2'); await p.click('#retimeApply');
  check((await keysOf('uarm0')).map(k => k.t).join() === '0,0.5,1.5', `retime ×2 stretches the selection (${(await keysOf('uarm0')).map(k => k.t)})`);
  // Retime by dragging the selection box's right grip
  await fresh();
  await E(() => window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 0], [['bones', 'uarm0', 'rot'], 2]]));
  const ry = await E(() => window.__editor.rowY(['bones', 'uarm0', 'rot']));
  rows = await p.locator('#rows').boundingBox();
  const gx = await E(t => window.__editor.timeX(t), 1) + 9, gx2 = await E(t => window.__editor.timeX(t), 1.5) + 9;
  await drag(rows, { x: gx, y: ry }, { x: gx2, y: ry }, 6);
  check((await keysOf('uarm0')).map(k => k.t).join() === '0,0.5,1.5', `dragging the box's grip stretches the timing (${(await keysOf('uarm0')).map(k => k.t)})`);
  // Nudge by a frame
  await E(() => window.__editor.selectKeys([[['bones', 'farm0', 'rot'], 1]]));
  await p.keyboard.press('.');
  check(near((await keysOf('farm0'))[1].t, 0.5333, 1e-3), 'nudge moves a key one frame later');
  await p.keyboard.press(',');
  check(near((await keysOf('farm0'))[1].t, 0.5, 1e-3), 'and back');
  // Ripple insert and delete after the playhead
  await fresh();
  await E(() => window.__editor.seek(0.2));
  await p.click('#rippleIns');
  check((await keysOf('uarm0')).map(k => k.t).join() === '0,0.5333,1.0333' && near(await E(() => window.__editor.clip.duration), 2.0333, 1e-3), 'ripple insert moves later keys and lengthens the clip');
  await p.click('#rippleDel');
  check((await keysOf('uarm0')).map(k => k.t).join() === '0,0.5,1' && near(await E(() => window.__editor.clip.duration), 2, 1e-3), 'ripple delete moves them back');
  // Stagger down the arm
  await E(() => window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 1], [['bones', 'farm0', 'rot'], 1], [['bones', 'hand0', 'rot'], 1]]));
  await p.click('#stagger');
  check([await keysOf('uarm0'), await keysOf('farm0'), await keysOf('hand0')].map(k => k[1].t).join() === '0.5,0.5333,0.5667', 'stagger: shoulder to hand, one frame each');
  // A right-click menu on a key
  await fresh();
  const kp = await rowPoint(['bones', 'farm0', 'rot'], 0.5);
  await p.mouse.click(kp.x, kp.y, { button: 'right' });
  check(await p.locator('.menu').isVisible() && (await p.locator('.menu').textContent()).includes('复制帧'), 'right-click on a key opens its menu');
  await p.click('.menu button.danger');
  const left = await keysOf('farm0');
  check(left.length === 2 && !left.some(k => near(k.t, 0.5)), `the menu deletes the key (${left.map(k => k.t)})`);
  if (shots) { await E(() => window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 1], [['bones', 'hand0', 'rot'], 2]])); await p.screenshot({ path: path.join(shots, 'v2-dopesheet.png') }); }

  // ---------- Graph editor ----------
  await fresh();
  await E(() => { window.__editor.ui.bone = 'uarm0'; window.__editor.ui.boneSel = new Set(['uarm0', 'farm0']); });
  await p.click('#vGraph');
  await p.waitForTimeout(150);
  await E(() => window.__editor.graph.frameAll());
  check(await E(() => { const v = window.__editor.graph.visible(); return v.includes('bones.uarm0.rot') && v.includes('bones.farm0.rot'); }), 'the graph shows the selected bones\' curves');
  const gbox = await p.locator('#gcanvas').boundingBox();
  const kxy = await E(() => window.__editor.graph.keyXY(['bones', 'uarm0', 'rot'], 1));
  await p.mouse.click(gbox.x + kxy.x, gbox.y + kxy.y);
  check(await E(() => window.__editor.ui.sel.size === 1 && [...window.__editor.ui.sel][0] === window.__editor.clip.bones.uarm0.rot[1]), 'tapping a key in the graph selects it');
  // Marquee across both channels around 0.5 s
  const a = await E(() => window.__editor.graph.keyXY(['bones', 'uarm0', 'rot'], 1)), c2 = await E(() => window.__editor.graph.keyXY(['bones', 'farm0', 'rot'], 1));
  await drag(gbox, { x: Math.min(a.x, c2.x) - 14, y: 30 }, { x: Math.max(a.x, c2.x) + 14, y: gbox.height - 12 }, 6);
  check(await E(() => window.__editor.ui.sel.has(window.__editor.clip.bones.uarm0.rot[1]) && window.__editor.ui.sel.has(window.__editor.clip.bones.farm0.rot[1])), 'box select in the graph takes keys of several channels');
  await p.click('#gbar button:has-text("回弹")');
  check((await keysOf('uarm0'))[1].ease === 'backInOut' && (await keysOf('farm0'))[1].ease === 'backInOut', 'an ease preset applies to every selected key');
  // Drag the out handle of uarm0's middle key: its segment becomes a Bézier, and (aligned) the slope stays continuous at the key
  await E(() => { window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 1]]); window.__editor.clip.bones.uarm0.rot[1].ease = undefined; delete window.__editor.clip.bones.uarm0.rot[1].ease; window.__editor.graph.refresh(); });
  const hxy = await E(() => window.__editor.graph.handleXY(['bones', 'uarm0', 'rot'], 1, 'out'));
  await drag(gbox, hxy, { x: hxy.x + 25, y: hxy.y - 30 }, 5);
  const seg = await keysOf('uarm0');
  check(Array.isArray(seg[1].ease) && Array.isArray(seg[0].ease), `dragging a handle writes Bézier eases on both sides of the key (${JSON.stringify(seg.map(k => k.ease))})`);
  const slopes = await E(() => { const k = window.__editor.clip.bones.uarm0.rot, t = k[1].t, d = 1e-4; const f = x => window.__editor.E.player && sampleAt(x); function sampleAt(x) { return window.__editor.pose(x).P['uarm0.rot']; } return [(f(t) - f(t - d)) / d, (f(t + d) - f(t)) / d]; });
  check(near(slopes[0], slopes[1], Math.max(2, Math.abs(slopes[0]) * 0.03)), `aligned handles keep the curve smooth through the key (${slopes.map(s => s.toFixed(1))} °/s)`);
  // Velocity view: the linear key in the chest is a kink
  await E(() => { window.__editor.ui.boneSel = new Set(['chest']); window.__editor.ui.bone = 'chest'; window.__editor.ui.sel.clear(); window.__editor.graph.followSelection(); });
  await p.click('#gbar button:has-text("看速度")');
  check(await E(() => window.__editor.graph.state.vel && window.__editor.graph.spikes().some(s => s.path === 'bones.chest.rot' && Math.abs(s.t - 1) < 1e-6)), 'the velocity view marks the linear key as a jump in speed');
  if (shots) await p.screenshot({ path: path.join(shots, 'v2-graph-velocity.png') });
  await p.click('#gbar button:has-text("看速度")');
  // Scale the selected keys in time and value
  await E(() => { window.__editor.ui.boneSel = new Set(['uarm0']); window.__editor.ui.bone = 'uarm0'; window.__editor.graph.followSelection(); window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 0], [['bones', 'uarm0', 'rot'], 1], [['bones', 'uarm0', 'rot'], 2]]); });
  const nums = p.locator('#gbar input[type=number]');
  await nums.nth(0).fill('0.5'); await nums.nth(1).fill('0.5');
  await p.click('#gbar button:has-text("缩放选中")');
  const sc = await keysOf('uarm0');
  check(sc.map(k => k.t).join() === '0,0.2667,0.5' && near(sc[0].v, 33, 0.01) && near(sc[2].v, 91, 0.01), `scaling keys in time and value (${sc.map(k => `${k.t}:${k.v}`)})`);
  await E(() => window.__editor.graph.set({ view: { t0: 0.4, t1: 0.6, v0: 0, v1: 1 } }));
  check(await E(() => { const v = window.__editor.graph.state.view; return v.t0 < 0 && v.t1 > 2; }), 'frame all fits the whole clip');
  if (shots) { await E(() => window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 1]])); await p.waitForTimeout(100); await p.screenshot({ path: path.join(shots, 'v2-graph.png') }); }
  await p.click('#vDope');

  // ---------- Motion paths ----------
  await fresh();
  await E(() => { window.__editor.ui.bone = 'farm0'; window.__editor.ui.paths.joints = ['sel', 'head']; window.__editor.ui.loop = true; window.__editor.ui.loopIn = 0; window.__editor.ui.loopOut = null; });
  await p.click('#tPaths');
  await E(() => window.__editor.draw());
  check(await E(() => window.__editor.drawStats.pathDots === 2 * 61), `motion paths: one dot per frame for each joint (${await E(() => window.__editor.drawStats.pathDots)})`);
  const dot = await E(() => window.__editor.pathHits().find(q => q.f === 20));
  await p.mouse.click(stage.x + dot.x, stage.y + dot.y);
  check(await E(() => Math.round(window.__editor.ui.t * 30) === 20), 'tapping a path dot jumps to its frame');
  if (shots) await p.screenshot({ path: path.join(shots, 'v2-paths.png') });
  await p.click('#tPaths');

  // ---------- Ghosts ----------
  await E(() => Object.assign(window.__editor.ui.ghost, { mode: 'frames', before: 2, after: 2, step: 3, seams: true, stand: false }));
  await p.click('#tOnion');
  await E(() => { window.__editor.seek(0.5); window.__editor.draw(); });
  check(await E(() => window.__editor.drawStats.ghosts === 4), 'ghosts: two before and two after, every third frame');
  await E(() => { window.__editor.ui.ghost.mode = 'keys'; window.__editor.ui.ghost.before = 1; window.__editor.ui.ghost.after = 1; window.__editor.draw(); });
  check(await E(() => window.__editor.drawStats.ghosts === 2), 'ghosts by keys: the previous and next key');
  await E(() => { window.__editor.open('sit_idle'); window.__editor.seek(0); window.__editor.draw(); });
  check(await E(() => window.__editor.drawStats.ghosts === 2), 'at the start of sit_idle, the seam ghost of sit_down\'s last frame (and the next key)');
  if (shots) { await E(() => { window.__editor.open('stretch'); Object.assign(window.__editor.ui.ghost, { mode: 'frames', before: 3, after: 3, step: 4 }); window.__editor.seek(1.2); window.__editor.draw(); }); await p.waitForTimeout(100); await p.screenshot({ path: path.join(shots, 'v2-ghosts.png') }); }
  await p.click('#tOnion');

  // ---------- Pose library ----------
  await fresh();
  await p.click('#tabs [data-tab="poses"]');
  check(await E(() => ['stand', 'sit', 'hand_head', 'arms_up'].every(n => window.__editor.poseLib.names().includes(n))), 'starter poses: stand, sit, hand at head, arms up');
  check(await p.locator('#panel-poses .pose').count() >= 4, 'the pose library shows thumbnails');
  await E(() => window.__editor.seek(1.5));
  await E(() => window.__editor.poseLib.set({ target: '手臂', mirror: false }));
  await E(() => window.__editor.poseLib.apply('arms_up'));
  const up = await E(() => window.__editor.poseLib.pose('arms_up').P['uarm0.rot']);
  const got = await E(() => window.__editor.pose(1.5).P['uarm0.rot']);
  check(near(((got - up) % 360 + 540) % 360 - 180, 0, 0.01), `applying "arms up" to the arms keys them at the playhead (${got.toFixed(1)}°)`);
  check(!(await E(() => window.__editor.clip.bones.thigh0)), 'and leaves the legs alone');
  const before = await E(() => { const o = window.__editor.pose(1.5); return [o.P['uarm0.rot'], o.P['uarm1.rot'], o.P['farm0.rot'], o.P['farm1.rot']]; });
  await p.click('#panel-poses button:has-text("把这一帧镜像")');
  const after = await E(() => { const o = window.__editor.pose(1.5); return [o.P['uarm0.rot'], o.P['uarm1.rot'], o.P['farm0.rot'], o.P['farm1.rot']]; });
  const wrapd = x => ((x % 360) + 540) % 360 - 180;
  check(near(wrapd(after[0] - before[1]), 0, 0.5) && near(wrapd(after[1] - before[0]), 0, 0.5) && near(wrapd(after[2] - before[3]), 0, 0.5), 'mirror swaps the near and far arm');
  await E(() => { window.__editor.poseLib.set({ a: 'stand', b: 'arms_up', target: '手臂' }); window.__editor.openTab('poses'); window.__editor.seek(0.3); });
  await p.locator('#poseBlend').fill('0.5');
  const bl = await E(() => { const L = window.__editor.poseLib, a2 = L.pose('stand').P['uarm0.rot'], b2 = L.pose('arms_up').P['uarm0.rot']; return [window.__editor.pose(0.3).P['uarm0.rot'], a2, b2]; });
  check(near(bl[0], bl[1] + (wrapd(bl[2] - bl[1])) * 0.5, 0.05), `blending two poses at 50% (${bl.map(x => x.toFixed(1))})`);
  await fresh();
  await E(() => { window.__editor.poseLib.set({ target: '手臂' }); window.__editor.openTab('poses'); window.__editor.seek(0.2); });
  await p.locator('#breakdown').fill('0.25');
  const bd = await keysOf('uarm0');
  check(bd.some(k => near(k.t, 0.2) && near(k.v, 4 + (60 - 4) * 0.25, 0.01)), `breakdown at 25% between the neighbouring keys (${JSON.stringify(bd.find(k => near(k.t, 0.2)))})`);
  const pn = await E(() => window.__editor.poseLib.saveCurrent('测试姿势'));
  check(await E(n => window.__editor.poseLib.names().includes(n), pn), 'save the current frame as a pose');
  if (shots) await p.screenshot({ path: path.join(shots, 'v2-poses.png') });

  // ---------- Checker ----------
  await fresh();
  await E(() => { const E2 = window.__editor.E; E2.edit(() => { window.__editor.clip.bones.shin0 = { rot: [{ t: 0, v: 24 }, { t: 0.5, v: -30 }, { t: 1, v: 24 }] }; window.__editor.clip.layer.mask.shin0 = 1; window.__editor.clip.duration = 0.8; }); });
  await p.waitForTimeout(500);
  await p.click('#checkPill');
  const issues = await E(() => window.__editor.checker.issues.map(i => i.kind));
  check(issues.includes('pastEnd') && issues.includes('limit'), `the checker lists keys past the end and a knee bent backwards (${[...new Set(issues)]})`);
  check(await E(() => document.querySelector('#tabs [data-tab="check"] .badge') !== null), 'the 检查 tab shows a count');
  await p.click('#bExport');
  check(await E(() => window.__editor.ui.tab === 'check'), 'export is blocked while there is an error, and opens the checker');
  if (shots) await p.screenshot({ path: path.join(shots, 'v2-check.png') });
  await p.click('#panel-check button:has-text("删掉它们")');
  await p.waitForTimeout(400);
  check(await E(() => !window.__editor.checker.issues.some(i => i.kind === 'pastEnd') && window.__editor.E.clipError() === null), 'the fix removes the keys past the end');

  // ---------- State machine ----------
  await p.click('#mStates');
  await p.waitForTimeout(600);
  check(await E(() => window.__editor.statesMode.director.state === 'walk'), 'the state machine starts walking');
  check(await p.locator('#panel-states .trig button').count() === 7, 'a button for each trigger');
  await p.click('#panel-states .trig button:has-text("坐下")');
  await p.waitForFunction(() => window.__editor.statesMode.director.state === 'sit_idle', null, { timeout: 15000 });
  check(true, 'the 坐下 trigger walks, stops, sits down and rests (sit_idle)');
  check(await E(() => document.getElementById('smcap').textContent.includes('坐着歇')), 'the caption names the state');
  if (shots) await p.screenshot({ path: path.join(shots, 'v2-states.png') });
  const sm = await p.locator('#smgraph').boundingBox();
  const wn = await E(() => window.__editor.statesMode.nodeXY('walk'));
  await p.mouse.dblclick(sm.x + wn.x, sm.y + wn.y);
  await p.waitForFunction(() => window.__editor.statesMode.director.state === 'walk', null, { timeout: 15000 });
  check(true, 'double-tapping 走路 travels there (stand up, stand, walk)');
  // Edit a transition: select its label, set a crossfade
  const ei = await E(() => window.__editor.statesMode.raw.transitions.findIndex(t => t.from === 'stand' && t.to === 'stretch' && t.trigger === 'stretch'));
  const exy = await E(i => window.__editor.statesMode.edgeXY(i), ei);
  await p.mouse.click(sm.x + exy.x, sm.y + exy.y);
  check(await p.locator('#panel-states h3:has-text("连线")').count() === 1, 'tapping a transition shows its settings');
  const xf = p.locator('#panel-states input[placeholder="片段自己的"]');
  await xf.fill('0.45'); await xf.press('Enter'); await xf.dispatchEvent('change');
  check(await E(i => window.__editor.statesMode.raw.transitions[i].crossfade === 0.45, ei), 'the crossfade is saved on the transition');
  const [sdl] = await Promise.all([p.waitForEvent('download'), p.click('#panel-states button:has-text("导出 states.json")')]);
  const sfile = path.join(tmp, 'states.json'); await sdl.saveAs(sfile);
  const S = require('../lab/editor-states.js');
  let ok = false; try { const d = S.parseStates(fs.readFileSync(sfile, 'utf8')); ok = d.transitions[ei].crossfade === 0.45; } catch (e) { /* fails below */ }
  check(ok, 'the exported states.json parses and keeps the edit');
  await p.click('#mEdit');

  await versionThree(p, E, files, tmp, handle, drag);

  // ---------- Help ----------
  await p.click('#bHelp');
  check(await p.locator('#help').isVisible() && await p.locator('#help ol li').count() === 5 && (await p.locator('#help').textContent()).includes('怎么做一个新动作'), 'the help overlay shows the five steps');
  const helpFeet = await p.locator('#helpFeet').textContent();
  check(['前脚 · 后脚', '相对当前位置', '换人物', '等画'].every(w => helpFeet.includes(w)), 'the help explains the feet by stance, relative targets, the other body and the pose library');
  if (shots) await p.screenshot({ path: path.join(shots, 'v2-help.png') });
  await p.keyboard.press('Escape');
  check(!(await p.locator('#help').isVisible()), 'Escape closes it');
  await p.keyboard.press('?');
  check(await p.locator('#help').isVisible(), '? opens it');
  await p.keyboard.press('Escape');
  check(!errors.length, `no page errors${errors.length ? ': ' + errors.join(' | ') : ''}`);
  await ctx.close();
}

// =====================================================================================================================
// 2b. Desktop: clip format version 3 (feet by stance, relative foot targets, locks), the version, the pose library, other bodies
// =====================================================================================================================
async function versionThree(p, E, files, tmp, handle, drag) {
  console.log('-- desktop: format version 3, the pose library, another body');
  const R = require('../lab/rig.js');
  const read = (...q) => JSON.parse(fs.readFileSync(path.join(ROOT, ...q), 'utf8'));
  const keys = (e, ch) => E(([a, c]) => { const s = window.__editor.clip.ik[a]; return s && s[c] ? s[c].map(k => ({ t: +k.t.toFixed(4), v: k.v })) : []; }, [e, ch]);
  const shot = async name => { if (!shots) return; await p.waitForTimeout(400); await p.screenshot({ path: path.join(shots, name) }); };   // after the checker's pause
  const contact = (front, t, leg) => E(([f, tt, i]) => { const ed = window.__editor; ed.front(f); const K = ed.player.rig.kin, c = K.contactOf(ed.pose(tt).J.leg[i], ed.clip.stage.slope); return { x: c.x, y: c.y, roll: c.roll }; }, [front, t, leg]);

  // ---------- Every clip opens, draws from either stand and exports as its file ----------
  const opened = await E(fl => {
    const ed = window.__editor, bad = [];
    for (const n of Object.keys(fl)) {
      try {
        ed.open(n);
        for (const f of [1, 0]) { ed.front(f); ed.seek(Math.min(0.9, ed.clip.duration)); ed.draw(); }
        if (ed.clipJSON(ed.clip) !== fl[n]) bad.push(`${n} (opened)`);
        ed.E.edit(() => {});
        if (ed.clipJSON(ed.clip) !== fl[n]) bad.push(`${n} (after an edit)`);
      } catch (err) { bad.push(`${n}: ${err.message}`); }
    }
    return bad;
  }, files);
  check(!opened.length, `every clip in clips/ opens, draws from either stand and exports byte for byte, also after an edit (${opened.join(', ') || `${Object.keys(files).length} clips`})`);
  check(['kick_stone', 'step_forward', 'step_back', 'shift_weight', 'sit_stretch_legs'].every(n => files[n] && JSON.parse(files[n]).version === 3), 'they include the five version 3 clips');

  // kick_stone: the back foot's relative target, from either stand; its start is the stand's back foot. Its follow-through key
  // (0.75, 0.24) is at 1.0 s since Roger took the soft-keys kick (4 November 2026; 0.9 s before)
  await E(() => { const ed = window.__editor; ed.open('kick_stone'); ed.front(0); ed.seek(1.0); ed.openTab('pose'); });
  const kh = await E(() => window.__editor.handles().filter(q => q.kind === 'target').map(q => `${q.eff}${q.rel ? ' rel' : ''} ${q.bone}`));
  check(kh.includes('footBack rel shin1'), `kick_stone's relative back-foot target is drawn and dragged on the far leg when the near foot leads (${kh})`);
  for (const front of [0, 1]) {
    const tg = await E(f => { const ed = window.__editor; ed.front(f); ed.seek(1.0); return ed.target('footBack'); }, front);
    const moved = await contact(front, 1.0, 1 - front), start = await contact(front, 0, 1 - front);
    check(near(tg.cap.x, -0.22, 1e-3) && near(tg.cap.y, 0, 1e-6) && near(tg.pos.x - tg.cap.x, 0.75, 1e-6) && near(tg.pos.y - tg.cap.y, 0.24, 1e-6),
      `front ${front}: the target is drawn at the back foot's start plus the keyed offset (start ${tg.cap.x.toFixed(3)}, offset ${(tg.pos.x - tg.cap.x).toFixed(3)}, ${(tg.pos.y - tg.cap.y).toFixed(3)})`);
    check(near((moved.x - start.x) * 240, 0.75 * 240, 0.5) && near(moved.x, tg.pos.x, 0.5 / 240), `front ${front}: the ${front ? 'near' : 'far'} foot kicks 0.75 forward from where it stood (${((moved.x - start.x) * 240).toFixed(1)} px)`);
  }
  check(await E(() => !document.getElementById('frontPill').hidden && document.getElementById('frontPill').textContent === '前脚：远侧'), 'the stage shows the stand toggle on a version 3 clip');
  await E(() => { window.__editor.front(0); Object.assign(window.__editor.ui.cam, { zoom: 1.25, panX: -40, panY: 0 }); window.__editor.draw(); });
  await p.locator('#feetBox').scrollIntoViewIfNeeded();
  await shot('v3-feet.png');
  await E(() => { window.__editor.front(1); window.__editor.draw(); });
  await p.locator('#feetBox').scrollIntoViewIfNeeded();
  await shot('v3-feet-far.png');
  await E(() => { window.__editor.front(0); Object.assign(window.__editor.ui.cam, { zoom: 1, panX: 0, panY: 0 }); });

  // ---------- Authoring: the upper body keyed, the back foot by stance and relative, a lock on the front foot ----------
  await p.click('#bNew');
  await p.click('#tabs [data-tab="pose"]');
  await p.click('#panel-pose .chips button:has-text("上半身")');
  await p.locator('#panel-pose .maskgrid label:has-text("胯") input').check();
  await p.click('#kPose');   // every masked bone keyed at 0: the clip owns the whole upper body, as the player will play it
  await E(() => window.__editor.seek(0.8));
  let el = await handle('hip');
  let stage = await p.locator('#cFg').boundingBox();
  await drag(stage, el, { x: el.x + 3, y: el.y + 2 }, 3);
  await p.click('#feetBox [data-feet="stance"]');
  check(await E(() => window.__editor.ui.feet === 'stance') && await p.locator('#feetBox [data-eff="footBack"]').count() === 1 && await p.locator('#feetBox [data-eff="foot0"]').count() === 0,
    'choosing 前脚 · 后脚 lists the front and back foot');
  await E(() => window.__editor.seek(0));
  await p.click('#feetBox [data-eff="footBack"] [data-act="pin"]');
  await p.locator('#feetBox [data-rel="footBack"]').check();
  await p.click('#feetBox [data-eff="footBack"] [data-act="key"]');
  const k0 = [...await keys('footBack', 'x'), ...await keys('footBack', 'y'), ...await keys('footBack', 'roll')];
  check(await E(() => window.__editor.clip.ik.footBack.relative === true) && k0.length === 3 && k0.every(k => k.t === 0 && Math.abs(k.v) < 1e-3),
    `a relative target keyed where the foot stands has offsets 0 (${k0.map(k => k.v)})`);
  await E(() => window.__editor.seek(0.6));
  const ring = await E(() => { const q = window.__editor.handles().find(x => x.kind === 'target' && x.eff === 'footBack'); return q && { x: q.sx, y: q.sy }; });
  stage = await p.locator('#cFg').boundingBox();
  await drag(stage, ring, { x: ring.x + 40, y: ring.y - 24 }, 6);
  const tg = await E(() => window.__editor.target('footBack')), kx = await keys('footBack', 'x'), ky = await keys('footBack', 'y');
  const at06 = (list) => (list.find(k => near(k.t, 0.6, 1e-3)) || {}).v;
  check(near(tg.cap.x, -0.22, 1e-3) && at06(kx) > 0.5 && near(at06(kx), tg.pos.x - tg.cap.x, 1e-3) && at06(ky) > 0.3 && near(at06(ky), tg.pos.y - tg.cap.y, 1e-3),
    `dragging the target keys its offset from the start, not its position (${at06(kx)}, ${at06(ky)})`);
  const rollIn = p.locator('#feetBox [data-vals="footBack"] input').nth(2);
  await rollIn.fill('12'); await rollIn.dispatchEvent('change');
  await E(() => window.__editor.seek(1.2));
  for (const i of [0, 1, 2]) { const inp = p.locator('#feetBox [data-vals="footBack"] input').nth(i); await inp.fill('0'); await inp.dispatchEvent('change'); }
  await E(() => window.__editor.seek(0));
  await p.click('#feetBox [data-pin="footFront"] [data-act="lock"]');
  const made = await E(() => { const c = window.__editor.clip; return { v: c.version, ik: Object.keys(c.ik), pins: Object.keys(c.pins || {}), roll: c.ik.footBack.roll.map(k => k.v) }; });
  check(made.v === 3 && made.ik.join() === 'footBack' && made.pins.join() === 'footFront' && made.roll.join() === '0,12,0', `the clip says version 3, as its keys need (${JSON.stringify(made)})`);
  await E(() => { const ed = window.__editor; ed.ui.fold.legs = false; ed.E.refreshAll(); });
  const rowIds = await E(() => window.__editor.rows().filter(r => r.path).map(r => r.path));
  await p.selectOption('#tlFilter', 'ik');
  const ikRows = await E(() => window.__editor.rows().filter(r => r.path).map(r => r.path));
  await p.selectOption('#tlFilter', 'all');
  check(['ik.footBack.x', 'ik.footBack.roll', 'pins.footFront'].every(r => rowIds.includes(r)) && ['ik.footFront.weight', 'pins.footBack'].every(r => ikRows.includes(r)) &&
    !ikRows.some(r => /foot[01]/.test(r)), 'the timeline lists the feet by stance and their locks (and not by side)');
  await E(() => { window.__editor.ui.fold.legs = true; window.__editor.E.refreshAll(); });
  // From either stand the back foot moves by the offsets from where it stood
  for (const front of [0, 1]) {
    const a = await contact(front, 0, 1 - front), b = await contact(front, 0.6, 1 - front), f0 = await contact(front, 0, front), f1 = await contact(front, 0.6, front);
    check(near(b.x - a.x, at06(kx), 1e-3) && near(b.y - a.y, at06(ky), 1e-3) && near(b.roll - a.roll, 12, 0.05) && near(f1.x, f0.x, 1e-6),
      `front ${front}: the ${front ? 'near' : 'far'} foot moves by the offsets, the other stays (${(b.x - a.x).toFixed(3)}, ${(b.y - a.y).toFixed(3)}, ${(b.roll - a.roll).toFixed(1)}°)`);
  }
  await E(() => window.__editor.front(0));
  // Export, then play the file through rig.js's player: every joint as the editor shows it, from either stand
  const [dl] = await Promise.all([p.waitForEvent('download'), p.click('#bExport')]);
  const file = path.join(tmp, 'v3-authored.json'); await dl.saveAs(file);
  const text = fs.readFileSync(file, 'utf8'), raw = JSON.parse(text);
  let parsed = null; try { parsed = R.parseClip(raw); } catch (err) { /* below */ }
  check(parsed && raw.version === 3 && /"footBack": \{\n {6}"space": "ground",\n {6}"relative": true,/.test(text) && raw.pins && raw.pins.footFront,
    'the export is a version 3 file rig.js reads, the target written as the shipped clips write theirs');
  const ART = { parts: read('art', 'parts.json').parts, landmarks: read('art', 'landmarks.json') }, WALKS = read('walk-variants.json');
  const pts = J => [J.hip, J.spineMid, J.neck, J.head, ...J.leg.flatMap(L => [L.knee, L.ankle]), ...J.arm.flatMap(A => [A.elbow, A.wrist, A.hand])].map(q => [q.x, q.y]);
  const times = []; for (let f = 10; f <= 35; f++) times.push(f / 30);
  for (const front of [0, 1]) {
    const shown = await E(([f, ts]) => { const ed = window.__editor; ed.front(f); return ts.map(t => { const J = ed.pose(t).J; return [J.hip, J.spineMid, J.neck, J.head, ...J.leg.flatMap(L => [L.knee, L.ankle]), ...J.arm.flatMap(A => [A.elbow, A.wrist, A.hand])].map(q => [q.x, q.y]); }); }, [front, times]);
    const pl = R.createActionPlayer(ART, WALKS, { clips: { [parsed.name]: parsed }, breathing: false, blinks: false, secondary: false, seed: 1 });
    pl.startStanding(0, front); pl.update(1 / 240); pl.play(parsed.name);
    let worst = 0, j = 0;
    for (let i = 1; i <= Math.round(times[times.length - 1] * 240); i++) {
      const F = pl.update(1 / 240);
      if (j < times.length && i === Math.round(times[j] * 240)) { const a = pts(F.J); a.forEach((q, n) => { worst = Math.max(worst, Math.hypot(q[0] - shown[j][n][0], q[1] - shown[j][n][1]) * 240); }); j++; }
    }
    check(j === times.length && worst < 0.01, `front ${front}: the exported clip plays the same through rig.js's player as in the editor (worst joint ${worst.toFixed(4)} px over ${j} frames)`);
  }
  await E(() => window.__editor.front(0));

  // ---------- One naming per clip: convert, switch a target's foot, refuse a mix ----------
  await E(() => { const ed = window.__editor; ed.load({ format: 'longroad-clip', version: 1, name: 'side_feet', duration: 1, ik: { foot0: { space: 'ground', weight: [{ t: 0, v: 1 }] } } }); ed.openTab('pose'); });
  await p.click('#feetBox [data-feet="stance"]');
  const notice = await p.locator('#feetNotice').textContent().catch(() => '');
  check(notice.includes('只能用一种') && notice.includes('近脚 → 前脚'), 'asking for 前脚 · 后脚 on a clip that names its feet by side explains the rule and offers to convert');
  await p.locator('#feetNotice').scrollIntoViewIfNeeded();
  await shot('v3-feet-convert.png');
  await p.click('#feetNotice [data-act="convert"]');
  check(await E(() => { const c = window.__editor.clip; return Object.keys(c.ik).join() === 'footFront' && c.version === 3 && !document.getElementById('feetNotice'); }), 'converting renames 近脚钉 to 前脚钉 (the near foot leads) and the clip becomes version 3');
  await p.selectOption('#feetBox [data-which="footFront"]', 'footBack');
  check(await E(() => Object.keys(window.__editor.clip.ik).join() === 'footBack'), 'a target switches to the other foot of the same naming');
  await p.click('#feetBox [data-pin="footFront"] [data-act="lock"]');
  await p.selectOption('#feetBox [data-which="footBack"]', 'foot0');
  const refuse = await p.locator('#feetNotice').textContent().catch(() => '');
  check(refuse.includes('不能单独改成'), 'switching one target to the other naming while a lock names a foot is refused, with the offer to convert all');
  await p.click('#feetNotice [data-act="keep"]');
  check(await E(() => { const c = window.__editor.clip; return Object.keys(c.ik).join() === 'footBack' && Object.keys(c.pins).join() === 'footFront'; }), '不改 leaves the clip as it was');
  await p.click('#feetBox [data-feet="side"]');
  await p.click('#feetNotice [data-act="convert"]');
  check(await E(() => { const c = window.__editor.clip; return Object.keys(c.ik).join() === 'foot1' && Object.keys(c.pins).join() === 'foot0' && c.version === 2; }),
    'converting back to 近侧 · 远侧 renames the target and the lock, and the version drops to 2 (the lock)');

  // ---------- The version of an opened file ----------
  const vlow = path.join(tmp, 'v_low.json');
  fs.writeFileSync(vlow, JSON.stringify({ format: 'longroad-clip', version: 2, name: 'v_low', duration: 1,
    ik: { footBack: { space: 'ground', relative: true, x: [{ t: 0, v: 0 }, { t: 0.5, v: 0.2 }, { t: 1, v: 0 }], y: [{ t: 0, v: 0 }, { t: 0.5, v: 0.15 }, { t: 1, v: 0 }], weight: [{ t: 0, v: 1 }] } } }));
  await p.setInputFiles('#fileIn', vlow);
  await p.waitForFunction(() => window.__editor.clip.name === 'v_low');
  await p.waitForTimeout(450);
  const vi = await E(() => window.__editor.checker.issues.find(i => i.kind === 'version'));
  check(vi && vi.level === 'error' && vi.text.includes('第 3 版') && vi.text.includes('按前后叫的脚'), `a file that says version 2 but uses version 3 keys opens, and 检查 explains it (${vi && vi.text})`);
  await p.click('#bExport');
  check(await E(() => window.__editor.ui.tab === 'check'), 'its export waits for the fix');
  await shot('v3-version.png');
  await p.click('#panel-check button:has-text("改成第 3 版")');
  await p.waitForTimeout(400);
  check(await E(() => window.__editor.clip.version === 3 && !window.__editor.checker.issues.some(i => i.kind === 'version') && window.__editor.E.clipError() === null), 'the fix sets version 3');
  const vhigh = path.join(tmp, 'v_high.json');
  fs.writeFileSync(vhigh, JSON.stringify({ format: 'longroad-clip', version: 3, name: 'v_high', duration: 1, bones: { neck: { rot: [{ t: 0, v: 0 }, { t: 0.5, v: 8 }, { t: 1, v: 0 }] } } }));
  await p.setInputFiles('#fileIn', vhigh);
  await p.waitForFunction(() => window.__editor.clip.name === 'v_high');
  await p.waitForTimeout(450);
  const vh = await E(() => window.__editor.checker.issues.find(i => i.kind === 'version'));
  check(vh && vh.level === 'warn' && vh.text.includes('只用到第 1 版'), `a file that says a higher version than it needs gets a warning (${vh && vh.text})`);
  await E(() => window.__editor.openTab('check'));
  await p.click('#panel-check button:has-text("改成第 1 版")');
  check(await E(() => window.__editor.clip.version === 1), 'and the fix to version 1');
  await E(() => { window.__editor.open('kick_stone'); window.__editor.openTab('clip'); });
  const vline = await p.locator('#clipVersion').textContent();
  check(vline.includes('第 3 版') && vline.includes('按前后叫的脚') && vline.includes('相对当前位置'), `the 片段 panel shows the version and what needs it (${vline})`);

  // ---------- The pose library: families, search, 等画, thumbnails ----------
  const lib = read('clips', 'poses.json').poses, waiting = lib.filter(q => q.waits).length;
  await p.click('#tabs [data-tab="poses"]');
  await p.fill('#poseFind', '');
  const fams = await p.locator('#panel-poses .famHead').evaluateAll(els => els.map(x => x.dataset.family));
  check(['standing', 'walking', 'sitting', 'crouching', 'reaching', 'gestures', 'emotions', 'resting', 'age'].every(f => fams.includes(f)), `the poses are grouped in the nine families (${fams})`);
  check(await p.locator('#panel-poses .poses[data-family="standing"] .pose canvas').count() === lib.filter(q => q.family === 'standing').length, 'an open family shows each pose with a thumbnail');
  await p.click('#panel-poses .famHead[data-family="standing"]');
  check(await p.locator('#panel-poses .poses[data-family="standing"]').count() === 0, 'tapping a family\'s title folds it');
  for (const f of fams) if (await p.locator(`#panel-poses .poses[data-family="${f}"]`).count() === 0) await p.click(`#panel-poses .famHead[data-family="${f}"]`);
  check(await p.locator('#panel-poses .pose .wait').count() === waiting && waiting > 0, `poses that wait for art are marked 等画 (${await p.locator('#panel-poses .pose .wait').count()} of ${waiting})`);
  await p.fill('#poseFind', 'kneel');
  const kneel = await p.locator('#panel-poses .pose').evaluateAll(els => els.map(x => x.dataset.pose));
  const want = lib.filter(q => [q.name, q.title, ...(q.tags || [])].join(' ').toLowerCase().includes('kneel')).map(q => q.name);
  check(kneel.length > 0 && kneel.sort().join() === want.sort().join(), `searching "kneel" finds the poses named or tagged so (${kneel})`);
  await p.fill('#poseFind', '挥手');
  const wave = await p.locator('#panel-poses .pose').evaluateAll(els => els.map(x => x.dataset.pose));
  check(wave.includes('wave_high') && wave.includes('wave_low') && wave.length < 6, `searching 挥手 finds the waves by their Chinese titles (${wave})`);
  await p.fill('#poseFind', '坐');
  await p.click('#panel-poses .pose[data-pose="sit_read_book"]');
  check((await p.locator('#poseInfo').textContent()).includes('等画：一本书'), 'the chosen pose says what art it waits for');
  await shot('v3-poses.png');
  await p.fill('#poseFind', '');

  // ---------- Another body beside her ----------
  const others = await E(() => [...document.querySelectorAll('#charSel option')].map(o => o.value));
  if (others.includes('test_elder')) {
    await E(() => { window.__editor.open('sit_stretch_legs'); window.__editor.seek(1.0); window.__editor.openTab('stage'); });
    await p.selectOption('#charSel', 'test_elder');
    await p.waitForTimeout(300);
    const c1 = await E(() => window.__editor.companion());
    check(c1 && c1.id === 'test_elder' && await E(() => !document.getElementById('cGl2').hidden), 'picking another body in 人物 stands it beside her while editing');
    await shot('v3-companion.png');
    const c0 = await E(() => { window.__editor.seek(0.2); return window.__editor.companion(); });
    check(Math.hypot(c0.ankle.x - c1.ankle.x, c0.ankle.y - c1.ankle.y) > 0.1, `it does the same frame as she does (its near ankle at ${c0.ankle.x.toFixed(2)} at 0.2 s, ${c1.ankle.x.toFixed(2)} at 1.0 s, as the legs stretch out)`);
    check(await E(() => window.__editor.handles().every(q => q.sx < window.__editor.companion().x - 30)), 'the handles stay on her: she is the one edited');
    for (const id of ['test_child', 'test_elder', 'test_child', 'test_elder']) await p.selectOption('#charSel', id);
    check(await E(() => window.__editor.companion().id === 'test_elder' && document.querySelectorAll('#stage canvas').length === 4),
      'switching bodies back and forth reuses each body\'s renderer (one canvas in the stage for the other body)');
    await p.click('#compToggle');
    check(await E(() => window.__editor.companion() === null), '「并排看」 turns it off');
    await p.click('#compToggle');
    await p.selectOption('#charSel', 'young');
    check(await E(() => window.__editor.companion() === null), 'back on her own body, nobody stands beside her');
  } else check(false, 'the test bodies are in the 人物 list');
}

// =====================================================================================================================
// 3. Touch (iPad)
// =====================================================================================================================
async function touch(b, device, label) {
  console.log(`-- touch (${label})`);
  const ctx = await b.newContext({ ...device, deviceScaleFactor: 1 });
  const p = await ctx.newPage();
  const errors = [];
  p.on('pageerror', e => errors.push(e.message));
  await p.goto('file://' + path.resolve(page));
  await p.waitForFunction(() => window.__editor && window.__editor.ready());
  const E = (fn, arg) => p.evaluate(fn, arg);
  const cdp = await ctx.newCDPSession(p);
  const pts = list => list.map((q, i) => ({ x: q.x, y: q.y, id: i + 1, radiusX: 6, radiusY: 6, force: 1 }));
  const tStart = list => cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: pts(list) });
  const tMove = list => cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: pts(list) });
  const tEnd = () => cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  const swipe = async (from, to, steps) => { await tStart(from); for (let s = 1; s <= steps; s++) await tMove(from.map((q, i) => ({ x: q.x + (to[i].x - q.x) * s / steps, y: q.y + (to[i].y - q.y) * s / steps }))); await tEnd(); };
  const longPress = async q => { await tStart([q]); await wait(750); await tEnd(); };
  const abs = async (sel, q) => { const bb = await p.locator(sel).boundingBox(); return { x: bb.x + q.x, y: bb.y + q.y }; };

  check(await E(() => window.__editor.coarse && document.documentElement.classList.contains('touch')), 'the page knows it is on a touch screen');
  // Hit targets: every visible button in the bars is at least 44 px tall
  const small = await E(() => [...document.querySelectorAll('#top button, #transport button, #tlbar button, #tabs button')].filter(b2 => b2.offsetParent !== null).map(b2 => [b2.textContent.trim(), b2.getBoundingClientRect().height]).filter(([, hh]) => hh < 43.5));
  check(!small.length, `buttons are at least 44 px tall (${small.map(([t, hh]) => `${t} ${hh}`).join(', ') || 'all'})`);
  await E(() => { window.__editor.open('stretch'); window.__editor.seek(1.0); });
  if (shots) await p.screenshot({ path: path.join(shots, `touch-${label}.png`) });
  // Tap a joint, then drag it
  await E(() => window.__editor.open('scratch_head'));
  await E(() => { window.__editor.load({ format: 'longroad-clip', version: 1, name: 'touch_test', duration: 1.5 }); window.__editor.seek(0.5); });
  const hp = await E(() => { const h = window.__editor.handles().find(x => x.bone === 'uarm0'); return { x: h.sx, y: h.sy }; });
  const at = await abs('#cFg', hp);
  await p.touchscreen.tap(at.x, at.y);
  check(await E(() => window.__editor.ui.bone === 'uarm0'), 'a tap selects a joint');
  await swipe([at], [{ x: at.x + 60, y: at.y - 60 }], 8);
  check(await E(() => { const k = window.__editor.clip.bones.uarm0; return k && k.rot.length === 1; }), 'a one-finger drag poses the arm and keys it');
  // Pinch the stage
  const z0 = await E(() => window.__editor.ui.cam.zoom), sc = await p.locator('#cFg').boundingBox();
  const c = { x: sc.x + sc.width * 0.3, y: sc.y + sc.height * 0.3 };
  await swipe([{ x: c.x - 40, y: c.y }, { x: c.x + 40, y: c.y }], [{ x: c.x - 110, y: c.y }, { x: c.x + 110, y: c.y }], 10);
  const z1 = await E(() => window.__editor.ui.cam.zoom);
  check(z1 > z0 * 2, `pinching the stage zooms in (${z0.toFixed(2)} -> ${z1.toFixed(2)})`);
  await E(() => Object.assign(window.__editor.ui.cam, { zoom: 1, panX: 0, panY: 0 }));
  // Pinch the timeline, then scrub it with two fingers
  const rb = await p.locator('#rows').boundingBox(), ry = rb.y + 40;
  const pps0 = await E(() => window.__editor.ui.tl.pps);
  await swipe([{ x: rb.x + 300, y: ry }, { x: rb.x + 400, y: ry }], [{ x: rb.x + 220, y: ry }, { x: rb.x + 480, y: ry }], 10);
  const pps1 = await E(() => window.__editor.ui.tl.pps);
  check(pps1 > pps0 * 1.8, `pinching the timeline zooms time (${pps0.toFixed(0)} -> ${pps1.toFixed(0)} px/s)`);
  await E(() => { window.__editor.E.ui.tl.fit = true; window.__editor.E.refreshAll(); window.__editor.seek(0.2); });
  const t0 = await E(() => window.__editor.ui.t);
  await swipe([{ x: rb.x + 300, y: ry }, { x: rb.x + 300, y: ry + 30 }], [{ x: rb.x + 520, y: ry }, { x: rb.x + 520, y: ry + 30 }], 10);
  const t1 = await E(() => window.__editor.ui.t);
  check(t1 > t0 + 0.2, `a two-finger swipe scrubs (${t0.toFixed(2)} -> ${t1.toFixed(2)} s)`);
  // Long press on a key: its menu
  await E(() => window.__editor.seek(0));
  const ky = await E(() => window.__editor.rowY(['bones', 'uarm0', 'rot'])), kx = await E(t => window.__editor.timeX(t), 0.5);
  await longPress(await abs('#rows', { x: kx, y: ky }));
  check(await p.locator('.menu').isVisible() && (await p.locator('.menu').textContent()).includes('复制帧'), 'a long press on a key opens its menu');
  await p.locator('.menu button:has-text("缓动：冲过")').tap();
  check(await E(() => window.__editor.clip.bones.uarm0.rot[0].ease === 'backOut'), 'the menu sets the ease');
  // Long press on a joint: mirror and more
  const hp2 = await E(() => { const h = window.__editor.handles().find(x => x.bone === 'farm0'); return { x: h.sx, y: h.sy }; });
  await longPress(await abs('#cFg', hp2));
  check(await p.locator('.menu').isVisible() && (await p.locator('.menu').textContent()).includes('镜像'), 'a long press on a joint opens its menu');
  if (shots) await p.screenshot({ path: path.join(shots, `touch-${label}-menu.png`) });
  await p.locator('.menu button:has-text("选中整条胳膊")').tap();
  check(await E(() => ['shoulder0', 'uarm0', 'farm0', 'hand0'].every(x => window.__editor.ui.boneSel.has(x))), 'the menu selects the whole arm');
  // The graph: pinch zooms
  await p.locator('#vGraph').tap();
  await p.waitForTimeout(150);
  const gb = await p.locator('#gcanvas').boundingBox();
  const span0 = await E(() => { const v = window.__editor.graph.state.view; return v.t1 - v.t0; });
  const gc = { x: gb.x + gb.width / 2, y: gb.y + gb.height / 2 };
  await swipe([{ x: gc.x - 40, y: gc.y }, { x: gc.x + 40, y: gc.y }], [{ x: gc.x - 120, y: gc.y }, { x: gc.x + 120, y: gc.y }], 8);
  const span1 = await E(() => { const v = window.__editor.graph.state.view; return v.t1 - v.t0; });
  check(span1 < span0 * 0.5, `pinching the graph zooms time (${span0.toFixed(2)} -> ${span1.toFixed(2)} s)`);
  await p.locator('#vDope').tap();
  // The state machine: tap a trigger; long press on a state
  await p.locator('#mStates').tap();
  await p.waitForTimeout(500);
  await p.locator('#panel-states .trig button:has-text("停下")').tap();
  await p.waitForFunction(() => window.__editor.statesMode.director.state === 'stand' && !window.__editor.statesMode.director.entering, null, { timeout: 15000 });
  check(true, 'tapping 停下 stops the walk on a foot plant');
  const sn = await E(() => window.__editor.statesMode.nodeXY('stretch'));
  await longPress(await abs('#smgraph', sn));
  check(await p.locator('.menu').isVisible() && (await p.locator('.menu').textContent()).includes('走到这里'), 'a long press on a state opens its menu');
  await p.locator('.menu button:has-text("走到这里")').tap();
  await p.waitForFunction(() => window.__editor.statesMode.director.state === 'stretch', null, { timeout: 15000 });
  check(true, 'the menu sends the figure to the stretch');
  if (shots) { await p.waitForTimeout(900); await p.screenshot({ path: path.join(shots, `touch-${label}-states.png`) }); }
  await p.locator('#mEdit').tap();
  // Version 3 by touch: feet by stance, a relative target dragged with a finger, the stand toggle, big enough targets
  await E(() => { const ed = window.__editor; ed.load({ format: 'longroad-clip', version: 1, name: 'touch_v3', duration: 1.2 }); ed.front(0); ed.openTab('pose'); ed.seek(0); });
  await p.locator('#feetBox [data-feet="stance"]').tap();
  await p.locator('#feetBox [data-eff="footBack"] [data-act="pin"]').tap();
  await p.locator('#feetBox [data-rel="footBack"]').tap();
  check(await E(() => { const s = window.__editor.clip.ik.footBack; return s && s.relative === true && window.__editor.clip.version === 3; }), 'taps make the back foot\'s target relative (version 3)');
  const smallFeet = await E(() => [...document.querySelectorAll('#feetBox button')].map(b2 => [b2.textContent.trim(), b2.getBoundingClientRect().height]).filter(([, hh]) => hh < 43.5));
  check(!smallFeet.length, `the feet's buttons are at least 44 px tall (${smallFeet.map(([t, hh]) => `${t} ${hh}`).join(', ') || 'all'})`);
  await E(() => window.__editor.seek(0.5));
  await p.locator('#stagewrap').scrollIntoViewIfNeeded();   // portrait: the panel is below the stage
  const rq = await E(() => { const q = window.__editor.handles().find(x => x.kind === 'target' && x.eff === 'footBack'); return q && { x: q.sx, y: q.sy }; });
  const ra = await abs('#cFg', rq);
  await swipe([ra], [{ x: ra.x + 40, y: ra.y - 30 }], 8);
  const tx = await E(() => { const k = window.__editor.clip.ik.footBack.x; return k ? k.map(q => q.v) : []; });
  check(tx.length === 1 && tx[0] > 0.3, `a finger drags the relative target: its offset is keyed (${tx})`);
  if (shots) { await p.locator('#feetBox').scrollIntoViewIfNeeded(); await p.screenshot({ path: path.join(shots, `touch-${label}-feet.png`) }); }
  // A tap while the drag above still has momentum only stops it, with no click (pointerdown and pointerup reach the pill, click
  // does not; about one run in four): let it settle first, as a finger would
  await p.waitForTimeout(600);
  await p.locator('#frontPill').tap();
  const switched = await p.waitForFunction(() => window.__editor.ui.front === 1 && window.__editor.handles().some(x => x.kind === 'target' && x.bone === 'shin0'), null, { timeout: 3000 }).then(() => true, () => false);
  const why = switched ? '' : await E(() => { const e = window.__editor, r = document.querySelector('#frontPill').getBoundingClientRect(), top = document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2);
    return ` (front ${e.ui.front}, targets ${e.handles().filter(x => x.kind === 'target').map(x => x.eff + ':' + x.bone).join(' ')}, pill at ${Math.round(r.x)},${Math.round(r.y)} under ${top && (top.id || top.className || top.tagName)})`; });
  check(switched, 'tapping 前脚 switches the stand: the near foot is now the back one' + why);
  await p.locator('#frontPill').tap();
  // The pose search by touch
  await p.locator('#tabs [data-tab="poses"]').tap();
  await p.locator('#poseFind').tap();
  await p.keyboard.type('坐');
  check(await p.locator('#panel-poses .pose[data-pose="sit_read_book"]').count() === 1, 'the pose search works with the on-screen keyboard');
  await p.locator('#poseFind').fill('');
  await p.locator('#tabs [data-tab="pose"]').tap();
  // Help by tap
  await p.locator('#bHelp').tap();
  check(await p.locator('#help').isVisible(), 'the help opens with a tap');
  await p.locator('#helpClose').tap();
  check(!errors.length, `no page errors${errors.length ? ': ' + errors.join(' | ') : ''}`);
  await ctx.close();
}

(async () => {
  nodeChecks();
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'editor-check-'));
  const video = path.join(tmp, 'actor.webm');
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-f', 'lavfi', '-i', 'testsrc=size=320x240:rate=30', '-t', '3', '-c:v', 'libvpx', '-b:v', '200k', video]);
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  if (shots) fs.mkdirSync(shots, { recursive: true });
  try {
    await desktop(b, tmp, video);
    await touch(b, devices['iPad Pro 11 landscape'], 'ipad-landscape');
    await touch(b, devices['iPad Pro 11'], 'ipad-portrait');
  } catch (e) { check(false, `the run finished (${e.message.split('\n')[0]})`); }
  await b.close();
  fs.rmSync(tmp, { recursive: true, force: true });
  console.log(failed ? `${failed} check(s) failed` : 'all checks passed');
  process.exit(failed ? 1 : 0);
})();
