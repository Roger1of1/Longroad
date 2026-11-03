// Action editor, the checker: problems in a clip, found by playing it frame by frame through the player's static evaluation.
//   errors:   keys past the end (the file would not load), a version lower than the keys need (explained in words, with a fix),
//             anything else the format rejects
//   warnings: a foot sliding on the ground or a pinned foot that cannot reach its pin, a foot or hand below the ground, joint
//             angles outside their limits, a jump at a loop's seam or at a chain's seam (exit.next), a missing attachment,
//             keys off the 30 fps grid, a version higher than the keys need, leg keys in a clip that names its feet by stance
// Frames are checked over the still stand with the near foot in front, or the far one (ctx.front, the editor's 前脚 toggle).
//   notes:    a part's cut edge likely to show (approximate, from the angles that showed it on the current art), velocity
//             kinks at keys, long fades, a long clip nothing can interrupt
// The pure part (checkClip) runs in Node too: tools/editor_check.js checks the shipped clips with it. Limits are approximations
// measured on the current art and clips; a rig with joint limits of its own should replace JOINT_LIMITS.
'use strict';

// Degrees, in the clip's channel conventions (clips/FORMAT.md); uarm is taken in [-120, 240) so a raised arm reads 180
const JOINT_LIMITS = {
  pelvis: [-30, 75], chest: [-30, 40], neck: [-35, 40], head: [-45, 35],
  uarm0: [-80, 230], uarm1: [-80, 230], farm0: [-100, 150], farm1: [-100, 150], hand0: [-90, 80], hand1: [-90, 80],
  thigh0: [-60, 125], thigh1: [-60, 125], shin0: [-3, 150], shin1: [-3, 150], foot0: [-45, 50], foot1: [-45, 50], toe0: [-5, 60], toe1: [-5, 60],
};
const CHECK_PX = 240;   // PSD px per rig unit

// The keys a later format version added, in words (clipMinVersion's `uses`): what the 检查 panel says when a file's version is wrong
function versionUseText(u, names) {
  const en = e => (names.eff && names.eff[e]) || e, pn = p => (names.part && names.part[p]) || p;
  const FIXED = { 'tin/tout': '关键帧自己的斜率', 'layer.reference': '叠加的参照', order: '新的前后层次', pins: '脚锁', springs: '弹簧设置',
    'exit.next': '按权重随机接下一个', 'entry.posture': '开头的姿态（站或坐）', 'exit.posture': '结尾的姿态（站或坐）', 'ik.look': '看向（头看着一个点）' };
  if (FIXED[u]) return FIXED[u];
  let m = u.match(/^ik\.(\w+)\.relative$/);
  if (m) return `${en(m[1])}「相对当前位置」`;
  if ((m = u.match(/^ik\.(footFront|footBack)$/))) return `按前后叫的脚（${en(m[1])}）`;
  if ((m = u.match(/^pins\.(footFront|footBack)$/))) return `按前后叫的脚锁（${(names.pin && names.pin[m[1]]) || m[1]}）`;
  if ((m = u.match(/^ik\.(\w+)$/))) return `${en(m[1])}的新写法（跟着骨头、手的角度、够到手尖或肘朝哪边）`;
  if ((m = u.match(/^swaps\.(\w+)$/))) return `换图「${pn(m[1])}」（第二批画的部位）`;
  return u;
}

// ctx: { R: rig.js's exports, player, lib: clips by name, attachments: Set of 'part:name' drawn, standIns: Set of stand-ins,
// front: the still stand's front foot for the frames (0 near, the default, or 1 far), names: Chinese names for the texts }
function checkClip(clip, ctx) {
  const R = ctx.R, player = ctx.player, K = player.rig.kin, rig = player.rig, FPS = clip.fps || 30, out = [], front = ctx.front || 0;
  const add = (level, kind, text, f0, f1, extra) => out.push({ level, kind, text, f0, f1: f1 === undefined ? f0 : f1, ...(extra || {}) });
  const names = ctx.names || {}, bn = b => (names.bone && names.bone[b]) || b, pn = p => (names.part && names.part[p]) || p, an = a => (names.att && names.att[a]) || a;
  const tracks = [];
  for (const [b, chans] of Object.entries(clip.bones)) for (const [ch, keys] of Object.entries(chans)) tracks.push({ path: ['bones', b, ch], keys, num: true });
  for (const [e, s] of Object.entries(clip.ik)) for (const ch of R.CLIP_EFFECTORS_V2[e].channels) if (s[ch]) tracks.push({ path: ['ik', e, ch], keys: s[ch], num: true });
  for (const [f, keys] of Object.entries(clip.pins || {})) tracks.push({ path: ['pins', f], keys, num: true });
  for (const [p, keys] of Object.entries(clip.swaps)) tracks.push({ path: ['swaps', p], keys });
  if (clip.order.length) tracks.push({ path: ['order'], keys: clip.order });
  if (clip.events.length) tracks.push({ path: ['events'], keys: clip.events });

  // ---------- The file itself ----------
  const past = tracks.flatMap(tr => tr.keys.filter(k => k.t > clip.duration + 1e-9));
  if (past.length) {
    const f = Math.round(Math.max(...past.map(k => k.t)) * FPS);
    add('error', 'pastEnd', `${past.length} 个关键帧在结尾之后（最晚第 ${f} 帧，结尾是第 ${Math.round(clip.duration * FPS)} 帧）：导出前删掉，或把片段加长`, Math.round(clip.duration * FPS), f, { fix: ['dropPastEnd', 'lengthenToKeys'] });
  }
  // The version: the lowest that has every key the clip uses (FORMAT.md, "Versioning"). The editor keeps it so while editing, so a
  // mismatch comes from a file opened as it was written.
  const need = R.clipMinVersion(clip);
  if (need.version > clip.version) {
    const over = R.CLIP_VERSIONS.filter(v => v > clip.version).flatMap(v => need.byVersion[v] || []);
    add('error', 'version', `文件写的是第 ${clip.version} 版，却用了第 ${need.version} 版才有的写法：${[...new Set(over.map(u => versionUseText(u, names)))].join('、')}。只认第 ${clip.version} 版的播放器会把它读错，所以要写成第 ${need.version} 版`, 0, 0, { fix: ['setVersion'], need: need.version });
  } else if (need.version < clip.version) {
    add('warn', 'version', `文件写的是第 ${clip.version} 版，其实只用到第 ${need.version} 版的写法：写成第 ${need.version} 版，更旧的播放器也能读（改动片段时编辑器会自动改好）`, 0, 0, { fix: ['setVersion'], need: need.version });
  }
  try { R.parseClip({ ...clip, version: Math.max(clip.version, need.version), duration: Math.max(clip.duration, ...tracks.flatMap(tr => tr.keys.map(k => k.t))) }); }
  catch (e) { add('error', 'invalid', `格式问题：${e.message.replace(/^clip [^:]*: /, '')}`, 0); }
  // Feet named by stance leave their legs to the IK (FORMAT.md, "Feet by stance"): leg keys stay by side, so they would move the
  // other leg from the other stand
  const stance = [...Object.keys(clip.ik), ...Object.keys(clip.pins || {})].some(f => f === 'footFront' || f === 'footBack');
  const legKeys = Object.keys(clip.bones).filter(b => /^(thigh|shin|foot|toe)[01]$/.test(b) && clip.layer.mask[b] > 0);
  if (stance && legKeys.length) add('warn', 'stanceLeg', `脚按前后叫（前脚、后脚），腿却按近远打了关键帧：${legKeys.map(bn).join('、')}。站姿一换，动的就成了另一条腿：让脚的目标管腿，删掉这些关键帧`, 0, 0, { bone: legKeys[0] });
  if (clip.loop && clip.loop.end > clip.duration + 1e-9) add('error', 'loop', '循环的结尾在片段结尾之后', Math.round(clip.duration * FPS));
  const offGrid = tracks.flatMap(tr => tr.keys.filter(k => Math.abs(k.t * FPS - Math.round(k.t * FPS)) > 0.01));
  if (offGrid.length) add('warn', 'grid', `${offGrid.length} 个关键帧不在 30 帧的格子上（第 ${(offGrid[0].t * FPS).toFixed(2)} 帧）`, Math.round(offGrid[0].t * FPS));
  for (const [p, keys] of Object.entries(clip.swaps)) for (const k of keys) {
    if (!k.v || k.v === 'none') continue;
    const id = `${p}:${k.v}`;
    if (ctx.standIns && ctx.standIns.has(id)) add('info', 'standIn', `${pn(p)}「${an(k.v)}」用的是替身，等画`, Math.round(k.t * FPS));
    else if (!ctx.attachments || !ctx.attachments.has(id)) add('warn', 'missingArt', `缺图：${pn(p)}「${an(k.v)}」（先用原画代替）`, Math.round(k.t * FPS), undefined, { part: p });
  }
  if (clip.fade.in > clip.duration / 2 || clip.fade.out > clip.duration / 2) add('info', 'fade', `淡入或淡出比片段的一半还长（${clip.fade.in} / ${clip.fade.out} 秒）`, 0);
  if (!clip.loop && clip.duration > 2.5 && !clip.events.some(e => e.name === 'canInterrupt')) add('info', 'interrupt', `片段有 ${clip.duration.toFixed(1)} 秒，却没有「可以打断」事件：别的动作要等它做完`, 0);

  // ---------- Frame by frame ----------
  player.setSlope(clip.stage.slope);
  const seat = clip.stage.seat ? { ...clip.stage.seat } : null, end = Math.max(clip.duration, ...tracks.flatMap(tr => tr.keys.map(k => k.t)), 0);
  const nF = Math.round(end * FPS), frames = [];
  for (let f = 0; f <= nF; f++) { const o = player.evalStatic(clip, f / FPS, { seat, front }); frames.push({ f, J: o.J, P: o.P, S: K.decompose(o.J, o.P['root.x']) }); }
  const sides = R.stanceClip(clip, front);   // the feet by side for this stand (version 3 names them by stance too)
  const C = rig.consts, th = clip.stage.slope, gY = x => rig.groundY(x);
  const rot = (v, a) => { const c = Math.cos(a * Math.PI / 180), s = Math.sin(a * Math.PI / 180); return { x: v.x * c - v.y * s, y: v.x * s + v.y * c }; };
  // Runs of frames where cond(f) holds: [[f0, f1, worst], ...]
  const runs = (vals, minLen) => {
    const res = []; let s = -1, worst = 0;
    vals.forEach((v, i) => { if (v !== null && v !== false) { if (s < 0) { s = i; worst = 0; } worst = Math.max(worst, typeof v === 'number' ? v : 0); } else if (s >= 0) { if (i - s >= minLen) res.push([s, i - 1, worst]); s = -1; } });
    if (s >= 0 && vals.length - s >= minLen) res.push([s, vals.length - 1, worst]);
    return res;
  };
  for (const i of [0, 1]) {
    const side = i ? '远' : '近';
    // Sliding: the foot on the ground (its flat-heel point, which stays put through a roll, within 1 px of the ground: a stepping
    // foot about to land is not on it yet) moves between frames
    const cs = frames.map(fr => K.contactOf(fr.J.leg[i], th));
    const onGround = cs.map(c => c.y - gY(c.x) < 1 / CHECK_PX);
    const slide = frames.map((fr, j) => j > 0 && onGround[j] && onGround[j - 1] ? Math.abs(cs[j].x - cs[j - 1].x) : null);
    for (const [a, b] of runs(slide.map(d => d !== null && d > 0.0025 ? d : null), 1)) {
      const drift = Math.abs(cs[b].x - cs[Math.max(0, a - 1)].x) * CHECK_PX;
      if (drift < 1) continue;
      const pinned = sides.ik[`foot${i}`] && R.sampleKeys(sides.ik[`foot${i}`].weight, a / FPS) > 0.5;
      add('warn', 'slip', `${side}脚${pinned ? '钉住了却' : '踩在地上'}在滑（第 ${Math.max(0, a - 1)}–${b} 帧，滑了 ${drift.toFixed(1)} 像素）`, Math.max(0, a - 1), b, { bone: `foot${i}` });
    }
    // A pin it cannot reach
    for (const [a, b, worst] of runs(frames.map(fr => fr.J.leg[i].miss > 0.01 ? fr.J.leg[i].miss : null), 2))
      add('warn', 'reach', `${side}脚够不着它的钉子（第 ${a}–${b} 帧，差 ${(worst * CHECK_PX).toFixed(0)} 像素）：胯太远或太高`, a, b, { bone: `shin${i}` });
    // Below the ground: the heel or the toe tip
    const under = frames.map(fr => {
      const L = fr.J.leg[i], heel = { x: L.ankle.x - rot({ x: C.HEEL, y: C.ANK }, L.pitch).x, y: L.ankle.y - rot({ x: C.HEEL, y: C.ANK }, L.pitch).y };
      const toe = { x: L.ankle.x + rot({ x: C.BALL, y: -C.ANK }, L.pitch).x, y: L.ankle.y + rot({ x: C.BALL, y: -C.ANK }, L.pitch).y };   // the ball (the toe bends flat)
      const d = Math.max(gY(heel.x) - heel.y, gY(toe.x) - toe.y);
      return d > 0.015 ? d : null;
    });
    for (const [a, b, worst] of runs(under, 1)) add('warn', 'below', `${side}脚踩进地面里了（第 ${a}–${b} 帧，深 ${(worst * CHECK_PX).toFixed(0)} 像素）`, a, b, { bone: `foot${i}` });
    const handUnder = frames.map(fr => { const d = gY(fr.J.arm[i].hand.x) - fr.J.arm[i].hand.y; return d > 0.01 ? d : null; });
    for (const [a, b] of runs(handUnder, 1)) add('warn', 'below', `${side}手伸到地面下面了（第 ${a}–${b} 帧）`, a, b, { bone: `hand${i}` });
  }
  // Joint limits on the solved pose
  const ang = (S, b) => { let v = S[`${b}.rot`]; if (/^uarm/.test(b)) v = ((v + 120) % 360 + 360) % 360 - 120; return v; };
  for (const [b, [lo, hi]] of Object.entries(JOINT_LIMITS)) {
    if (!R.RIG_BONES.includes(b)) continue;
    const vals = frames.map(fr => { const v = ang(fr.S, b); return v < lo ? lo - v : v > hi ? v - hi : null; });
    for (const [a, c, worst] of runs(vals, 1)) {
      const v = ang(frames[a].S, b);
      add('warn', 'limit', `${bn(b)}扭过头了：${v.toFixed(0)}°，超出 ${lo}°…${hi}° ${worst.toFixed(0)}°（第 ${a}–${c} 帧）`, a, c, { bone: b });
    }
  }
  // Cut edges likely to show (angles at which the current art showed them)
  const edge = (cond, text, bone) => { for (const [a, b] of runs(frames.map(fr => cond(fr) ? true : null), 2)) add('info', 'edge', `${text}（估计，第 ${a}–${b} 帧）`, a, b, { bone }); };
  for (const i of [0, 1]) {
    const side = i ? '远' : '近';
    edge(fr => ang(fr.S, `uarm${i}`) > 120, `${side}手臂举得很高：袖子上端的圆头会露出来`, `uarm${i}`);
    edge(fr => fr.S[`thigh${i}.rot`] > 72, `${side}大腿抬平：大腿上端会露在外套下面`, `thigh${i}`);
    edge(fr => fr.S[`shin${i}.rot`] > 125, `${side}膝盖弯得很深：大腿后面会被挤扁`, `shin${i}`);
    edge(fr => fr.J.leg[i].pitch < th - 55, `${side}脚尖蹬得太狠：鞋会往里折`, `foot${i}`);
  }
  edge(fr => Math.abs(fr.S['head.rot'] + fr.S['neck.rot']) > 42, '头转得多：脖子的接缝可能露出来', 'neck');
  // Velocity kinks at keys (a key where the speed changes abruptly; smooth keys never do). Format version 4: a cyclic loop's seam keys
  // take their slope across the wrap, as the player samples them
  const seam = clip.loop && clip.loop.cyclic === true ? clip.loop : null;
  for (const tr of tracks) {
    if (!tr.num || tr.keys.length < 3 || tr.path[2] === 'weight') continue;
    const isRot = tr.path[2] === 'rot' || tr.path[2] === 'roll', thr = isRot ? 60 : 0.4, d = 1 / 240;
    for (let j = 1; j < tr.keys.length - 1; j++) {
      const k = tr.keys[j], p = tr.keys[j - 1];
      if (p.ease === 'hold' || k.ease === 'hold') continue;
      const vl = (R.sampleKeys(tr.keys, k.t, seam) - R.sampleKeys(tr.keys, k.t - d, seam)) / d, vr = (R.sampleKeys(tr.keys, k.t + d, seam) - R.sampleKeys(tr.keys, k.t, seam)) / d;
      if (Math.abs(vr - vl) > Math.max(thr, 0.6 * Math.max(Math.abs(vl), Math.abs(vr)))) {
        const name = tr.path[0] === 'bones' ? bn(tr.path[1]) : tr.path.join('.');
        add('info', 'kink', `${name}在第 ${Math.round(k.t * FPS)} 帧速度突变（${vl.toFixed(0)} → ${vr.toFixed(0)}${isRot ? '°' : ''}/秒）`, Math.round(k.t * FPS), undefined, { bone: tr.path[0] === 'bones' ? tr.path[1] : null });
      }
    }
  }
  // Seams: a loop's end against its start; the clip's ends against the stand or the chained clip
  const diffs = (A, B) => Object.keys(A).filter(c => c in B && !c.startsWith('root.') && (c.endsWith('.rot') ? Math.abs(A[c] - B[c]) > 6 : Math.abs(A[c] - B[c]) > 0.06));
  if (clip.loop) {
    const bad = [];
    for (const tr of tracks) {
      if (!tr.num) continue;
      const a = R.sampleKeys(tr.keys, clip.loop.start, seam), b = R.sampleKeys(tr.keys, clip.loop.end, seam), isRot = tr.path[2] === 'rot' || tr.path[2] === 'roll';
      const sa = (R.sampleKeys(tr.keys, clip.loop.start + 1 / 240, seam) - a) * 240, sb = (b - R.sampleKeys(tr.keys, clip.loop.end - 1 / 240, seam)) * 240;
      if (Math.abs(a - b) > (isRot ? 0.5 : 0.005) || Math.abs(sa - sb) > (isRot ? 25 : 0.2)) bad.push(tr.path[0] === 'bones' ? bn(tr.path[1]) : tr.path.join('.'));
    }
    if (bad.length) add('warn', 'loopSeam', `循环接缝会跳：${[...new Set(bad)].join('、')}（结尾的值或速度和开头不一样）`, Math.round(clip.loop.end * FPS));
  }
  const lib = ctx.lib || {}, mask = b => clip.layer.mask[b] > 0;
  const next = clip.exit.next && lib[clip.exit.next];
  const prev = Object.values(lib).find(c => c !== clip && c.name !== clip.name && c.exit && c.exit.next === clip.name);
  const solved = (c, t) => { player.setSlope(c.stage.slope); const o = player.evalStatic(c, t, { seat: c.stage.seat ? { ...c.stage.seat } : null, front }); return K.decompose(o.J, o.P['root.x']); };
  const stand = solved({ ...clip, bones: {}, ik: {} }, 0);
  const owned = cs => cs.filter(c => mask(c.split('.')[0]) && !/^(thigh|shin|foot|toe)/.test(c));
  if (next) {
    const d = diffs(frames[Math.round(clip.duration * FPS)].S, solved(next, 0)).filter(c => mask(c.split('.')[0]) || next.layer.mask[c.split('.')[0]] > 0);
    if (d.length) add('warn', 'chainSeam', `接到「${next.title || next.name}」时会跳：${[...new Set(d.map(c => bn(c.split('.')[0])))].join('、')}`, Math.round(clip.duration * FPS));
  } else if (clip.entry.locomotion === 'stand' && clip.layer.mode === 'override') {
    const d = owned(diffs(frames[Math.round(clip.duration * FPS)].S, stand));
    if (d.length) add('info', 'standSeam', `结尾和站姿差得多：${[...new Set(d.map(c => bn(c.split('.')[0])))].join('、')}（淡出时会看到滑动）`, Math.round(clip.duration * FPS));
  }
  if (!prev && clip.entry.locomotion === 'stand' && clip.layer.mode === 'override') {
    const d = owned(diffs(frames[0].S, stand));
    if (d.length) add('info', 'standSeam', `开头和站姿差得多：${[...new Set(d.map(c => bn(c.split('.')[0])))].join('、')}（淡入时会看到滑动）`, 0);
  }
  const order = { error: 0, warn: 1, info: 2 };
  return out.sort((a, b) => order[a.level] - order[b.level] || a.f0 - b.f0);
}

// ---------- In the editor: run after edits, show in the 检查 tab, mark the ruler ----------
function createChecker(E) {
  let issues = [], key = null;
  const ctx = () => ({ R: { parseClip, sampleKeys, clipMinVersion, stanceClip, CLIP_VERSIONS, CLIP_EFFECTORS, CLIP_EFFECTORS_V2, RIG_BONES }, player: E.player, lib: E.lib,
    attachments: new Set(Object.entries(E.ART.attachments || {}).filter(([, a]) => !a.standIn).map(([k]) => k)),
    standIns: new Set(Object.entries(E.ART.attachments || {}).filter(([, a]) => a.standIn).map(([k]) => k)),
    front: E.ui.front, names: { bone: BONE_NAMES, part: PART_NAMES, att: ATT_NAMES, eff: EFF_NAMES, pin: PIN_NAMES } });
  function run() {
    const k = JSON.stringify(E.clip) + Object.keys(E.ART.attachments || {}).length + Object.keys(E.lib).join() + E.ui.front;
    if (k === key) return issues;
    key = k;
    try { issues = checkClip(E.clip, ctx()); } catch (e) { issues = [{ level: 'error', kind: 'crash', text: `检查出错：${e.message}`, f0: 0, f1: 0 }]; }
    E.player.setSlope(E.clip.stage.slope);
    return issues;
  }
  const counts = () => ({ error: issues.filter(i => i.level === 'error').length, warn: issues.filter(i => i.level === 'warn').length, info: issues.filter(i => i.level === 'info').length });
  // A fix: its button's label (a function of the issue where it depends on it) and what it does
  const FIX = { dropPastEnd: ['删掉它们', () => E.dropPastEnd()], lengthenToKeys: ['把片段加长', () => E.lengthenToKeys()],
    setVersion: [it => `改成第 ${it.need} 版`, () => E.fixVersion()] };
  function panel(P) {
    P.replaceChildren();
    run();
    const c = counts();
    P.append(h('h3', {}, '检查'));
    const stand = E.movesFeetV3(E.clip) ? `按「前脚是${E.ui.front ? '远侧' : '近侧'}」的站姿检查。` : '';
    P.append(h('p', { class: 'hint' }, issues.length ? `${c.error} 个错误 · ${c.warn} 个提醒 · ${c.info} 个说明。点「看」跳到那一帧；时间尺下面的红、黄小条也标着这些地方。${stand}` : `没发现问题。${stand}`));
    const list = h('div', { class: 'issues' });
    for (const it of issues) {
      const look = h('button', { type: 'button', onclick: () => { E.pause(); E.seek(it.f0 / E.FPS); if (it.bone) E.selectBone(it.bone, false); E.refreshPanels(); E.requestDraw(); } }, '看');
      const label = f => typeof FIX[f][0] === 'function' ? FIX[f][0](it) : FIX[f][0];
      list.append(h('div', { class: `issue ${it.level}` }, h('div', { class: 't' }, it.text),
        h('div', { class: 'row' }, look, ...(it.fix || []).map(f => h('button', { type: 'button', onclick: FIX[f][1] }, label(f))))));
    }
    P.append(list);
    P.append(h('p', { class: 'hint' }, '红点：导出前必须改。黄点：动作看起来会不对（脚滑、关节扭过头、接缝跳）。灰点：说明（缺的画、可能露出的接缝，是估计）。'));
  }
  return { run, counts, panel, get issues() { return issues; }, marks: () => issues.filter(i => i.level !== 'info').map(i => ({ level: i.level, f0: i.f0, f1: i.f1 })) };
}
if (typeof module !== 'undefined') module.exports = { checkClip, JOINT_LIMITS };
