// A short GIF tour of the action editor for Roger, with Chinese captions, recorded from the built editor.
//   node examples/character-parts-lab/tools/editor_tour.js examples/character-parts-lab/build/action-editor.html docs/specs/ui-mocks/actions/editor-v2-tour.gif --only v2
//   node examples/character-parts-lab/tools/editor_tour.js examples/character-parts-lab/build/action-editor.html docs/specs/ui-mocks/actions/editor-v3-tour.gif --only v3
// v2: posing, the pose library, ghosts, paths, the graph, the timeline, the checker, the state machine, touch, help. v3 (31 October
// 2026): feet by stance and relative foot targets from either stand, one naming per clip, the version explained, the pose library's
// families and search, another body beside her. Without --only, both in a row. The page's own clock is stopped and the tour steps
// time itself, so the GIF is the same on every run. Build-time only: Playwright with Chromium and ffmpeg. Keep each GIF under 4 MB.
'use strict';
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs'), os = require('os'), path = require('path');
const [page, out, ...flags] = process.argv.slice(2);
const only = flags.includes('--only') ? flags[flags.indexOf('--only') + 1] : null;
const W = 1024, H = 720, FPS = 8;

(async () => {
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const ctx = await b.newContext({ viewport: { width: W, height: H }, deviceScaleFactor: 1, hasTouch: true });
  const p = await ctx.newPage();
  const errors = [];
  p.on('pageerror', e => errors.push(e.message));
  await p.goto('file://' + path.resolve(page));
  await p.waitForFunction(() => window.__editor && window.__editor.ready());
  await p.evaluate(() => document.fonts.ready);
  const E = (fn, arg) => p.evaluate(fn, arg);
  await p.addStyleTag({ content: `
    #tourcap { position: fixed; left: 50%; bottom: 12px; transform: translateX(-50%); z-index: 40; background: rgba(38,44,56,0.93); color: #fff;
      font: 600 21px/1.35 -apple-system, "PingFang SC", "Noto Sans CJK SC", sans-serif; padding: 8px 18px 9px; border-radius: 14px; max-width: 94%;
      text-align: center; box-shadow: 0 4px 18px rgba(0,0,0,0.25); white-space: nowrap; }
    #tourcap small { display: block; font-weight: 400; font-size: 15px; opacity: 0.86; }
    #tourcap b { color: #F3B08F; }
    #toast { display: none !important; }
    #tourdot { position: fixed; z-index: 39; width: 34px; height: 34px; margin: -17px 0 0 -17px; border-radius: 50%; background: rgba(194,86,46,0.28);
      border: 2px solid rgba(194,86,46,0.85); pointer-events: none; display: none; }` });
  await E(() => { const c = document.createElement('div'); c.id = 'tourcap'; document.body.append(c); const d = document.createElement('div'); d.id = 'tourdot'; document.body.append(d); });
  const cap = (title, sub) => E(([t, s]) => { document.getElementById('tourcap').innerHTML = `${t}${s ? `<small>${s}</small>` : ''}`; }, [title, sub || '']);
  const dot = q => E(v => { const d = document.getElementById('tourdot'); if (!v) { d.style.display = 'none'; return; } d.style.display = 'block'; d.style.left = `${v.x}px`; d.style.top = `${v.y}px`; }, q);
  // Stop the editor's clock: the tour moves time itself
  const still = () => E(() => { window.__editor.ui.playing = false; });
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'editor-tour-'));
  let n = 0, last = null;
  const frame = async (hold) => {
    const f = path.join(tmp, `f${String(n++).padStart(4, '0')}.png`);
    await p.screenshot({ path: f }); last = f;
    for (let i = 1; i < (hold || 1); i++) fs.copyFileSync(last, path.join(tmp, `f${String(n++).padStart(4, '0')}.png`));
  };
  const hold = s => frame(Math.round(s * FPS));
  const settle = () => p.waitForTimeout(60);
  const handle = name => E(nm => { const h = window.__editor.handles().find(x => x.bone === nm); return h && { x: h.sx, y: h.sy }; }, name);
  const stageBox = async () => p.locator('#cFg').boundingBox();
  const cdp = await ctx.newCDPSession(p);
  const touch = (type, list) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints: list.map((q, i) => ({ x: q.x, y: q.y, id: i + 1, radiusX: 6, radiusY: 6, force: 1 })) });

  if (only !== 'v3') {
  // 1. Title, the stretch playing
  await E(() => { window.__editor.open('stretch'); window.__editor.setView('dope'); window.__editor.openTab('pose'); });
  await still();
  await cap('动作编辑器 v2：给小人做动作的工作台', 'Mac 上的 Safari 和 iPad 都能用，全部中文');
  for (let f = 0; f <= 60; f += 3) { await E(t => window.__editor.seek(t), f / 30); await settle(); await frame(); }
  await hold(1);

  // 2. Posing with auto-key
  await E(() => { window.__editor.load({ format: 'longroad-clip', version: 1, name: 'wave', title: '挥手', duration: 1.5 }); window.__editor.seek(0.5); });
  await still();
  await cap('拖关节摆姿势：<b>自动打帧</b>', '「自动打帧」开着时，动过的骨头马上在这一帧打关键帧');
  await hold(1.2);
  let sb = await stageBox(), el = await handle('uarm0');
  await p.mouse.move(sb.x + el.x, sb.y + el.y); await p.mouse.down();
  for (let i = 1; i <= 10; i++) { const q = { x: sb.x + el.x + 7 * i, y: sb.y + el.y - 11 * i }; await p.mouse.move(q.x, q.y); await dot(q); await settle(); await frame(); }
  await p.mouse.up(); await dot(null);
  el = await handle('hand0');
  await p.mouse.move(sb.x + el.x, sb.y + el.y); await p.mouse.down();
  for (let i = 1; i <= 6; i++) { const q = { x: sb.x + el.x + 4 * i, y: sb.y + el.y - 6 * i }; await p.mouse.move(q.x, q.y); await dot(q); await settle(); await frame(); }
  await p.mouse.up(); await dot(null);
  await hold(1.2);

  // 3. Pose library: apply, mirror, blend
  await E(() => { window.__editor.openTab('poses'); window.__editor.seek(1.0); window.__editor.poseLib.set({ target: '手臂', a: 'stand', b: 'arms_up', mirror: false }); window.__editor.openTab('poses'); });
  await cap('<b>姿势库</b>：套用、镜像（近↔远）、两个姿势混合', '起始姿势取自现有片段：站着、坐着、手扶头、双手举起');
  await hold(1);
  await E(() => window.__editor.poseLib.apply('arms_up'));
  await settle(); await hold(1);
  await E(() => window.__editor.poseLib.mirrorCurrent());
  await settle(); await hold(1);
  await E(() => window.__editor.seek(0.2));
  for (let i = 0; i <= 12; i++) { await p.locator('#poseBlend').fill(String(Math.round(i / 12 * 100) / 100)); await settle(); await frame(); }
  await hold(0.8);

  // 4. Ghosts
  await E(() => { window.__editor.open('stretch'); window.__editor.openTab('stage'); Object.assign(window.__editor.ui.ghost, { on: true, mode: 'frames', before: 3, after: 3, step: 4, style: 'fill', opacity: 0.34 }); document.getElementById('tOnion').setAttribute('aria-pressed', 'true'); });
  await still();
  await cap('<b>洋葱皮</b>：前后几帧的影子', '红色是之前、绿色是之后，越远越淡；张数和间隔可调，片段接缝处也能看');
  for (let f = 18; f <= 54; f += 2) { await E(t => window.__editor.seek(t), f / 30); await settle(); await frame(); }
  await E(() => { window.__editor.ui.ghost.on = false; document.getElementById('tOnion').setAttribute('aria-pressed', 'false'); });

  // 5. Motion paths
  await E(() => { window.__editor.open('scratch_head'); Object.assign(window.__editor.ui.paths, { on: true, joints: ['hand0', 'head'], ticks: true }); document.getElementById('tPaths').setAttribute('aria-pressed', 'true'); window.__editor.ui.bone = 'farm0'; });
  await still();
  await cap('<b>轨迹</b>：每一帧一个点，看手是不是走弧线', '点挤在一起是慢、拉开是快；空心圈是关键帧，红圈是突然拐弯');
  for (let f = 0; f <= 66; f += 3) { await E(t => window.__editor.seek(t), f / 30); await settle(); await frame(); }
  await hold(0.8);
  await E(() => { window.__editor.ui.paths.on = false; document.getElementById('tPaths').setAttribute('aria-pressed', 'false'); });

  // 6. Graph editor: handles, then the velocity view
  await E(() => {
    window.__editor.load({ format: 'longroad-clip', version: 1, name: 'reach', title: '伸手', duration: 2, layer: { track: 'body', mode: 'override', mask: { uarm0: 1, farm0: 1 } },
      bones: { uarm0: { rot: [{ t: 0, v: 4 }, { t: 0.6, v: 70, ease: 'linear' }, { t: 1.2, v: 120 }, { t: 2, v: 4 }] }, farm0: { rot: [{ t: 0, v: 10 }, { t: 0.7, v: 60 }, { t: 1.4, v: 20 }, { t: 2, v: 10 }] } } });
    window.__editor.ui.bone = 'uarm0'; window.__editor.ui.boneSel = new Set(['uarm0', 'farm0']); window.__editor.openTab('curve'); window.__editor.setView('graph');
  });
  await still(); await p.waitForTimeout(120);
  await E(() => { window.__editor.graph.frameAll(); window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 2]]); });
  await cap('<b>曲线图</b>：几个通道一起看，拖小把手改快慢', '缓入、缓出、预备、冲过、回弹、定格一点就好；也能整体缩放时间和数值');
  await hold(1.2);
  const gb = await p.locator('#gcanvas').boundingBox();
  const hxy = await E(() => window.__editor.graph.handleXY(['bones', 'uarm0', 'rot'], 2, 'out'));
  await p.mouse.move(gb.x + hxy.x, gb.y + hxy.y); await p.mouse.down();
  for (let i = 1; i <= 10; i++) { const q = { x: gb.x + hxy.x + 3 * i, y: gb.y + hxy.y - 4 * i }; await p.mouse.move(q.x, q.y); await dot(q); await settle(); await frame(); }
  await p.mouse.up(); await dot(null);
  await hold(0.8);
  await E(() => window.__editor.graph.set({ vel: true }));
  await cap('<b>看速度</b>：速度突然跳的地方画红圈', '「匀速」的关键帧在这里一眼就看出来');
  await settle(); await hold(2.2);
  await E(() => { window.__editor.graph.set({ vel: false }); window.__editor.setView('dope'); });

  // 7. Dopesheet: groups, box select, stagger, stretch
  await E(() => {
    window.__editor.load({ format: 'longroad-clip', version: 1, name: 'arm_swing', title: '甩手', duration: 2, layer: { track: 'body', mode: 'override', mask: { shoulder0: 1, uarm0: 1, farm0: 1, hand0: 1 } },
      bones: { uarm0: { rot: [{ t: 0, v: 4 }, { t: 0.5, v: 80 }, { t: 1, v: 4 }] }, farm0: { rot: [{ t: 0, v: 10 }, { t: 0.5, v: 50 }, { t: 1, v: 10 }] }, hand0: { rot: [{ t: 0, v: 6 }, { t: 0.5, v: 30 }, { t: 1, v: 6 }] } } });
    Object.assign(window.__editor.ui.fold, { body: true, head: true, arms: false, legs: true, scarf: true, misc: true }); window.__editor.E.refreshAll(); window.__editor.openTab('clip');
  });
  await still();
  await cap('<b>关键帧表</b>：按身体部位分组（腿、手臂、身体、头、围巾）', '横着拖框选；「错开」让手比胳膊晚一两帧；「拉长」「压短」改节奏');
  await hold(1);
  const y0 = await E(() => window.__editor.rowY(['bones', 'uarm0', 'rot'])), y1 = await E(() => window.__editor.rowY(['bones', 'hand0', 'rot']));
  const rb = await p.locator('#rows').boundingBox();
  const xa = await E(t => window.__editor.timeX(t), 0.4), xb = await E(t => window.__editor.timeX(t), 0.6);
  await p.mouse.move(rb.x + xa, rb.y + y0 - 10); await p.mouse.down();
  for (let i = 1; i <= 6; i++) { await p.mouse.move(rb.x + xa + (xb - xa) * i / 6, rb.y + y0 - 10 + (y1 - y0 + 20) * i / 6); await settle(); await frame(); }
  await p.mouse.up();
  await hold(0.6);
  await p.click('#stagger'); await settle(); await hold(1.2);
  await E(() => window.__editor.selectKeys([[['bones', 'uarm0', 'rot'], 0], [['bones', 'uarm0', 'rot'], 1], [['bones', 'uarm0', 'rot'], 2], [['bones', 'farm0', 'rot'], 0], [['bones', 'farm0', 'rot'], 1], [['bones', 'farm0', 'rot'], 2], [['bones', 'hand0', 'rot'], 0], [['bones', 'hand0', 'rot'], 1], [['bones', 'hand0', 'rot'], 2]]));
  await settle(); await hold(0.6);
  await p.click('#retimeSlow'); await settle(); await hold(1.2);

  // 8. The checker
  await E(() => { const E2 = window.__editor.E; E2.edit(() => { const c = window.__editor.clip; c.bones.shin0 = { rot: [{ t: 0, v: 24 }, { t: 0.6, v: -25 }, { t: 1.2, v: 24 }] }; c.layer.mask.shin0 = 1; c.duration = 1; }); });
  await p.waitForTimeout(500);
  await E(() => window.__editor.openTab('check'));
  await cap('<b>检查</b>：脚滑、关节扭过头、缺图、帧超出结尾', '右上角显示有几个问题；点「看」跳到那一帧，红色的能一键修好');
  await settle(); await hold(2.2);
  await p.click('#panel-check button:has-text("删掉它们")'); await p.waitForTimeout(400); await hold(1);

  // 9. The state machine
  await E(() => { window.__editor.open('stretch'); window.__editor.setMode('states'); window.__editor.ui.playing = false; });
  await p.waitForTimeout(500);
  const sm = () => E(dt => window.__editor.statesMode.advance(dt), 1 / FPS);
  await cap('<b>状态机</b>：几个动作怎么接起来（Rive / Godot 的做法）', '按「坐下」：走着停下、坐到石头上、歇着；绿色按钮是现在有用的');
  for (let i = 0; i < 10; i++) { await sm(); await frame(); }
  await E(() => window.__editor.statesMode.fire('sit'));
  for (let i = 0; i < 44; i++) { await sm(); await frame(); }
  await cap('按「站起来」，再双击「走路」：自己找最近的路线走过去', '连线上能设交叉淡入、等落脚、能不能打断、随机权重；导出 states.json');
  await E(() => window.__editor.statesMode.fire('rise'));
  for (let i = 0; i < 22; i++) { await sm(); await frame(); }
  await E(() => window.__editor.statesMode.travel('walk'));
  for (let i = 0; i < 26; i++) { await sm(); await frame(); }
  await E(() => window.__editor.setMode('edit'));
  await still();

  // 10. Touch: big targets, pinch, long-press menu
  await E(() => { window.__editor.open('stretch'); window.__editor.seek(1.2); window.__editor.openTab('pose'); Object.assign(window.__editor.ui.cam, { zoom: 1, panX: 0, panY: 0 }); });
  await still();
  await cap('<b>iPad</b>：双指捏合放大，长按出菜单', '时间轴上双指左右滑能一帧一帧拖；按钮在触屏上更大');
  sb = await stageBox();
  await hold(0.6);
  const hp = await handle('uarm0');
  await touch('touchStart', [{ x: sb.x + hp.x, y: sb.y + hp.y }]); await dot({ x: sb.x + hp.x, y: sb.y + hp.y });
  await p.waitForTimeout(700); await touch('touchEnd', []); await dot(null);
  await settle(); await hold(2);
  await p.keyboard.press('Escape');
  const c0 = { x: sb.x + sb.width * 0.5, y: sb.y + sb.height * 0.45 };
  await touch('touchStart', [{ x: c0.x - 30, y: c0.y }, { x: c0.x + 30, y: c0.y }]);
  for (let i = 1; i <= 8; i++) { await touch('touchMove', [{ x: c0.x - 30 - 5 * i, y: c0.y }, { x: c0.x + 30 + 5 * i, y: c0.y }]); await settle(); await frame(); }
  await touch('touchEnd', []);
  await hold(1);
  await E(() => { Object.assign(window.__editor.ui.cam, { zoom: 1, panX: 0, panY: 0 }); window.__editor.draw(); });

  // 11. Help
  await p.click('#bHelp');
  await cap('右上角「?」：快捷键和「怎么做一个新动作」五步', '');
  await settle(); await hold(3);
  await p.keyboard.press('Escape');
  }

  if (only !== 'v2') {
  const ed = fn => E(fn);
  // v3.1 Title: kick_stone, the back foot by stance and relative
  await ed(() => { const x = window.__editor; x.setMode('edit'); x.open('kick_stone'); x.setView('dope'); x.openTab('pose'); x.front(0); Object.assign(x.ui.cam, { zoom: 1.2, panX: -30, panY: 0 }); });
  await still();
  await p.locator('#feetBox').scrollIntoViewIfNeeded();
  await cap('动作编辑器：会做<b>第 3 版的脚</b>了', '踢石子、迈一步：从脚原来站的地方动起来，不管哪只脚在前');
  for (let f = 0; f <= 54; f += 2) { await E(t => window.__editor.seek(t), f / 30); await settle(); await frame(); }
  await E(t => window.__editor.seek(t), 27 / 30); await settle();
  await cap('<b>相对当前位置</b>：菱形是起点，线是挪了多少，圆圈是目标', '拖圆圈改的是「挪了多少」，所以换个站姿也对');
  await hold(2.4);
  // v3.2 The stand toggle
  await p.click('#frontPill'); await still();
  await cap('右上角「<b>前脚</b>」点一下：前脚换成远侧', '同一个片段，这回踢的是另一只脚：两种站姿都要看一看');
  for (let f = 0; f <= 54; f += 2) { await E(t => window.__editor.seek(t), f / 30); await settle(); await frame(); }
  await p.click('#frontPill'); await still();
  // v3.3 Authoring: 前脚 · 后脚, pin the back foot, relative, drag the ring
  await ed(() => { const x = window.__editor; x.load({ format: 'longroad-clip', version: 1, name: 'step_try', title: '试一步', duration: 1.5 }); x.openTab('pose'); x.seek(0); });
  await still();
  await p.locator('#feetBox').scrollIntoViewIfNeeded();
  await cap('自己做：「脚按」选<b>前脚 · 后脚</b>，后脚「钉住」，勾「相对当前位置」', '一个空的新片段');
  await hold(0.8);
  await p.click('#feetBox [data-feet="stance"]'); await settle(); await hold(0.6);
  await p.click('#feetBox [data-eff="footBack"] [data-act="pin"]'); await settle(); await hold(0.6);
  await p.locator('#feetBox [data-rel="footBack"]').check(); await settle(); await hold(0.6);
  await p.click('#feetBox [data-eff="footBack"] [data-act="key"]');
  await E(() => window.__editor.seek(0.6)); await still(); await settle();
  await cap('拖圆圈：后脚往前迈、抬起来', '关键帧记的是「离起点多远」；片段自动变成第 3 版');
  const sb3 = await stageBox(), rg = await E(() => { const q = window.__editor.handles().find(x => x.kind === 'target' && x.eff === 'footBack'); return { x: q.sx, y: q.sy }; });
  await p.mouse.move(sb3.x + rg.x, sb3.y + rg.y); await p.mouse.down();
  for (let i = 1; i <= 10; i++) { const q = { x: sb3.x + rg.x + 5 * i, y: sb3.y + rg.y - 3 * i }; await p.mouse.move(q.x, q.y); await dot(q); await settle(); await frame(); }
  await p.mouse.up(); await dot(null);
  await p.locator('#feetBox').scrollIntoViewIfNeeded(); await settle(); await hold(1.4);
  // v3.4 One naming per clip
  await ed(() => { const x = window.__editor; x.load({ format: 'longroad-clip', version: 1, name: 'side_feet', title: '按近远叫的脚', duration: 1, ik: { foot0: { space: 'ground', weight: [{ t: 0, v: 1 }] } } }); x.openTab('pose'); });
  await still();
  await p.click('#feetBox [data-feet="stance"]');
  await p.locator('#feetNotice').scrollIntoViewIfNeeded(); await settle();
  await cap('一个片段只能用<b>一种叫法</b>：编辑器说清楚，一点就全部改好', '按现在的站姿：近脚 → 前脚、远脚 → 后脚');
  await hold(2.4);
  await p.click('#feetNotice [data-act="convert"]'); await settle(); await hold(1);
  // v3.5 The version of an opened file
  await ed(() => { const x = window.__editor; x.openRaw({ format: 'longroad-clip', version: 2, name: 'old_file', title: '旧文件', duration: 1, ik: { footBack: { space: 'ground', relative: true, x: [{ t: 0, v: 0 }, { t: 0.5, v: 0.2 }, { t: 1, v: 0 }], weight: [{ t: 0, v: 1 }] } } }); });
  await p.waitForTimeout(400);
  await E(() => window.__editor.openTab('check')); await still(); await settle();
  await cap('打开的文件<b>版本</b>不对：「检查」用中文说明，一点就改好', '版本跟着用到的写法自动走：按前后叫、相对当前位置是第 3 版');
  await hold(2.4);
  await p.click('#panel-check button:has-text("改成第 3 版")'); await p.waitForTimeout(400); await hold(1);
  // v3.6 The pose library
  await ed(() => { const x = window.__editor; x.open('sit_idle'); x.openTab('poses'); Object.assign(x.ui.cam, { zoom: 1, panX: 0, panY: 0 }); });
  await still(); await settle();
  await cap('<b>姿势库</b>：133 个姿势按种类放，点标题展开、收起', '上面的框能找：打「坐」「挥手」「kneel」；「等画」是要等画师画道具或手的');
  await hold(1.4);
  await p.fill('#poseFind', '坐'); await settle(); await hold(1.6);
  await p.fill('#poseFind', '挥手'); await settle(); await hold(1.2);
  await p.fill('#poseFind', '');
  // v3.7 Another body beside her
  await p.selectOption('#charSel', 'test_elder');
  await ed(() => { const x = window.__editor; x.open('sit_stretch_legs'); x.openTab('stage'); });
  await still(); await p.waitForTimeout(300);
  await cap('上面「人物」选别的人物：他<b>并排</b>站在她旁边，做同一帧', '片段只有一份，在她身上改；他自动按自己的身材套用（这里是测试用的老人）');
  for (let f = 0; f <= 96; f += 3) { await E(t => window.__editor.seek(t), f / 30); await settle(); await frame(); }
  await p.selectOption('#charSel', 'test_child');
  await ed(() => window.__editor.open('kick_stone')); await still(); await p.waitForTimeout(300);
  await cap('换成小孩：同一个踢石子，按他的腿长踢', '编辑的手柄只在她身上：在他身上拖，膝盖跟不上手指');
  for (let f = 0; f <= 60; f += 3) { await E(t => window.__editor.seek(t), f / 30); await settle(); await frame(); }
  await p.selectOption('#charSel', 'young');
  // v3.8 Help
  await p.click('#bHelp');
  await E(() => document.getElementById('helpFeet').scrollIntoView());
  await cap('「?」里有新的说明：脚、版本、换人物、姿势库', '');
  await settle(); await hold(3);
  }

  // GIF: one palette; ordered dithering keeps still areas identical between frames, so each frame stores only what changed
  fs.mkdirSync(path.dirname(path.resolve(out)), { recursive: true });
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(FPS), '-i', path.join(tmp, 'f%04d.png'), '-filter_complex',
    '[0:v]split[a][b];[a]palettegen=max_colors=96:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=5:diff_mode=rectangle',
    '-gifflags', '+transdiff', '-loop', '0', out]);
  fs.rmSync(tmp, { recursive: true, force: true });
  const size = fs.statSync(out).size;
  console.log(`${out}: ${n} frames, ${(n / FPS).toFixed(1)} s, ${(size / 1e6).toFixed(2)} MB${errors.length ? `; page errors: ${errors.join(' | ')}` : ''}`);
  await b.close();
  process.exit(size > 4e6 || errors.length ? 1 : 0);
})();
