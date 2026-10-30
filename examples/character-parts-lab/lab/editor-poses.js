// Action editor, the pose library: named poses saved from a frame, applied to the selected bones (or a body part) at the playhead,
// mirrored near <-> far, and blended between two poses with a slider; plus the breakdown slider (a new key part-way between the
// neighbouring keys). Starter poses come from the pose library clips/poses.json (build.py embeds it; clips/LIBRARY.md lists them),
// grouped by posture. Poses are kept in this device's browser with the editor's save, and can be exported and imported as JSON in
// the same format. A pose stores the solved pose (after IK) as channel values, without the root.
'use strict';

const POSES_FORMAT = 'longroad-poses';
// The pose library (clips/poses.json), filled in by build.py; null in a page built without it
const LIBRARY_POSES = /*POSES_JSON*/null;
// The panel's groups, by a pose's posture; poses without one (saved or imported) are the user's own
const POSE_GROUPS = [['stand', '站着'], ['crouch', '弯腰 · 蹲'], ['seated', '坐着'], ['ground', '地上'], [null, '自己存的']];
// Without the library: a clip and a time in it (skipped if the clip is missing). The library starts with these four.
const STARTER_POSES = [
  { name: 'stand', title: '站着', clip: null, t: 0 },
  { name: 'sit', title: '坐着', clip: 'sit_idle', t: 0.4 },
  { name: 'hand_head', title: '手扶头', clip: 'scratch_head', t: 1.0 },
  { name: 'arms_up', title: '双手举起', clip: 'stretch', t: 1.4 },
];

function createPoseLibrary(E, savedPoses) {
  const ui = E.ui, K = E.K;
  const lib = { poses: [], a: null, b: null, blend: 0.5, target: '全身', mirror: false, breakdown: 0.5 };
  const channelsOf = P => { const out = {}; for (const b of RIG_BONES) if (b !== 'root') for (const ch of E.chansOf(b)) out[`${b}.${ch}`] = E.round4(P[`${b}.${ch}`]); return out; };
  // The solved pose of a clip at a time, as channels (IK and pins included)
  const solvedAt = (c, t) => { const o = E.evalClip(c, t); return channelsOf(K.decompose(o.J, o.P['root.x'])); };
  if (LIBRARY_POSES && LIBRARY_POSES.format === POSES_FORMAT) {
    for (const p of LIBRARY_POSES.poses) lib.poses.push({ name: p.name, title: p.title, posture: p.posture, note: p.note, P: p.P, builtin: true });
  } else for (const s of STARTER_POSES) {
    const c = s.clip ? E.builtin[s.clip] : null;
    if (s.clip && !c) continue;
    try { lib.poses.push({ name: s.name, title: s.title, posture: s.clip === 'sit_idle' ? 'seated' : 'stand', P: solvedAt(c || { ...Object.values(E.builtin)[0], bones: {}, ik: {}, layer: { track: 'body', mode: 'override', mask: {} } }, s.t), builtin: true }); } catch (e) { /* a clip the rig no longer reads */ }
  }
  for (const p of (savedPoses || [])) if (p && p.name && p.P && !lib.poses.some(q => q.name === p.name)) lib.poses.push({ name: p.name, title: p.title || p.name, P: p.P });
  lib.a = lib.poses[0] ? lib.poses[0].name : null; lib.b = lib.poses[1] ? lib.poses[1].name : lib.a;
  const byName = n => lib.poses.find(p => p.name === n);

  // Which bones a pose goes onto
  function targetBones() {
    if (lib.target === '选中的') return [...new Set([...ui.boneSel, ui.bone].filter(b => b && b !== 'root'))];
    return (BONE_SETS[lib.target] || BONE_SETS.全身)();
  }
  const mirrored = P => { const out = {}; for (const [c, v] of Object.entries(P)) out[mirrorChannel(c)] = v; return out; };
  // Write channels of `bones` at the playhead, each angle taken the short way round from the current value
  function writePose(P, bones) {
    const cur = E.evalAt(ui.t), now = K.decompose(cur.J, cur.P['root.x']);
    for (const b of bones) for (const ch of E.chansOf(b)) {
      const c = `${b}.${ch}`; if (!(c in P)) continue;
      const v = ch === 'rot' ? E.wrapNear(P[c], cur.P[c] !== undefined ? cur.P[c] : now[c]) : P[c];
      E.writeChannel(['bones', b, ch], ui.t, E.round4(v));
    }
  }
  function apply(name, opts) {
    const p = byName(name); if (!p) return;
    const bones = (opts && opts.bones) || targetBones();
    if (!bones.length) { E.toast('先选骨头（在人物身上点关节，⇧ 多选），或选「全身」'); return; }
    E.beginEdit(); writePose(lib.mirror || (opts && opts.mirror) ? mirrored(p.P) : p.P, bones); E.commit();
    E.toast(`套用「${p.title}」${lib.mirror ? '（镜像）' : ''}`);
  }
  function blendPose(u) {
    const A = byName(lib.a), B = byName(lib.b); if (!A || !B) return null;
    const a = lib.mirror ? mirrored(A.P) : A.P, b = lib.mirror ? mirrored(B.P) : B.P, out = {};
    for (const c of Object.keys(a)) { if (!(c in b)) continue; const vb = c.endsWith('.rot') ? E.wrapNear(b[c], a[c]) : b[c]; out[c] = a[c] + (vb - a[c]) * u; }
    return out;
  }
  // Mirror the current frame: the near and far sides swap (all bones with a side)
  function mirrorCurrent() {
    const o = E.evalAt(ui.t), P = K.decompose(o.J, o.P['root.x']), M = mirrored(channelsOf(P));
    const sided = RIG_BONES.filter(b => /[01]$/.test(b));
    E.beginEdit(); writePose(M, sided); E.commit();
    E.toast('已镜像：近侧和远侧对调');
  }
  function saveCurrent(title) {
    const o = E.evalAt(ui.t), P = channelsOf(K.decompose(o.J, o.P['root.x']));
    const n = (title && title.trim()) || `${E.clip.title || E.clip.name} 第 ${E.frameOf(ui.t)} 帧`;
    let name = 'pose_' + Date.now().toString(36);
    lib.poses.push({ name, title: n, P }); lib.a = name;
    E.autosave(); E.refreshPanels(); E.toast(`已存进姿势库：${n}`);
    return name;
  }
  // Breakdown: every keyed channel of the target bones that has a key before and after the playhead gets a key at u between them
  function breakdown(u) {
    const bones = new Set(targetBones()), t = ui.t;
    let n = 0;
    for (const b of bones) for (const ch of E.chansOf(b)) {
      const keys = E.trackOf(['bones', b, ch], false); if (!keys) continue;
      const a = [...keys].reverse().find(k => k.t < t - 1e-6), c = keys.find(k => k.t > t + 1e-6);
      if (!a || !c) continue;
      E.writeChannel(['bones', b, ch], t, E.round4(a.v + (c.v - a.v) * u)); n++;
    }
    return n;
  }
  // A small stick-figure picture of a pose
  function thumb(P) {
    const cv = h('canvas', { width: 128, height: 152 }), c = cv.getContext('2d');
    const full = { 'root.x': 0, 'root.y': 0, ...P };
    for (const b of RIG_BONES) for (const ch of E.chansOf(b)) if (full[`${b}.${ch}`] === undefined) full[`${b}.${ch}`] = 0;
    const J = K.fk(full), pts = [J.hip, J.head, J.spineMid, ...J.leg.flatMap(L => [L.knee, L.ankle]), ...J.arm.flatMap(A => [A.elbow, A.wrist, A.hand])];
    const xs = pts.map(p => p.x), ys = pts.map(p => p.y), x0 = Math.min(...xs, -0.3), x1 = Math.max(...xs, 0.3), y0 = Math.min(...ys, 0), y1 = Math.max(...ys);
    const s = Math.min(112 / (x1 - x0), 136 / (y1 - y0 + 0.3)), ox = 64 - (x0 + x1) / 2 * s, oy = 144 + y0 * s;
    strokeSkeleton(c, J, p => ({ x: ox + p.x * s, y: oy - p.y * s }), css('--ink-2'), 4);
    return cv;
  }

  function panel(P) {
    P.replaceChildren();
    P.append(h('h3', {}, '姿势库'));
    P.append(h('p', { class: 'hint' }, '点一个姿势选中它（作为「姿势 A」）；「套用」把它放到播放头这一帧，只改下面选的身体部位。'));
    for (const [posture, label] of POSE_GROUPS) {
      const group = lib.poses.filter(p => (POSE_GROUPS.some(g => g[0] === p.posture) ? p.posture : null) === posture);
      if (!group.length) continue;
      if (lib.poses.length > 6) P.append(h('p', { class: 'hint' }, label));
      const grid = h('div', { class: 'poses' });
      for (const p of group) {
        const b = h('button', { type: 'button', class: 'pose', 'aria-pressed': String(lib.a === p.name), title: p.note ? `${p.title}：${p.note}` : p.title, onclick: () => { lib.a = p.name; panel(P); },
          ondblclick: () => apply(p.name) }, thumb(p.P), p.title);
        grid.append(b);
      }
      P.append(grid);
    }
    const chip = (label, on, fn, title) => h('button', { type: 'button', 'aria-pressed': on === null ? null : String(!!on), onclick: fn, title }, label);
    P.append(h('div', { class: 'chips' }, h('span', { class: 'hint' }, '套用到'), ...['全身', '上半身', '手臂', '腿', '头', '选中的'].map(t => chip(t, lib.target === t, () => { lib.target = t; panel(P); }))));
    P.append(h('div', { class: 'row' },
      h('button', { type: 'button', class: 'primary', onclick: () => apply(lib.a) }, '套用'),
      chip('镜像（近↔远）', lib.mirror, () => { lib.mirror = !lib.mirror; panel(P); }, '套用时把近侧和远侧对调'),
      h('button', { type: 'button', onclick: () => { const t = prompt('姿势的名字', `${E.clip.title || E.clip.name} 第 ${E.frameOf(ui.t)} 帧`); if (t !== null) saveCurrent(t); } }, '存这一帧'),
      h('button', { type: 'button', disabled: !byName(lib.a) || byName(lib.a).builtin, onclick: () => { lib.poses = lib.poses.filter(p => p.name !== lib.a); lib.a = lib.poses[0] && lib.poses[0].name; E.autosave(); panel(P); } }, '删除')));
    P.append(h('button', { type: 'button', onclick: mirrorCurrent, title: '把这一帧的姿势近侧和远侧对调' }, '把这一帧镜像（近↔远）'));
    // Blend
    P.append(h('h3', {}, '在两个姿势之间混合'));
    const sel = (cur, fn) => { const s = h('select', {}, lib.poses.map(p => h('option', { value: p.name, selected: p.name === cur }, p.title))); s.addEventListener('change', () => fn(s.value)); return s; };
    P.append(h('div', { class: 'row' }, h('label', {}, '姿势 A'), sel(lib.a, v => { lib.a = v; panel(P); })), h('div', { class: 'row' }, h('label', {}, '姿势 B'), sel(lib.b, v => { lib.b = v; })));
    const lab = h('label', {}, `混合 ${Math.round(lib.blend * 100)}%`), sl = h('input', { type: 'range', min: 0, max: 1, step: 0.01, value: lib.blend, id: 'poseBlend' });
    let live = false;
    sl.addEventListener('pointerdown', () => { if (!live) { E.beginEdit(); live = true; } });
    sl.addEventListener('input', () => {
      if (!live) { E.beginEdit(); live = true; }
      lib.blend = +sl.value; lab.textContent = `混合 ${Math.round(lib.blend * 100)}%`;
      const bp = blendPose(lib.blend); if (bp) writePose(bp, targetBones());
      E.requestDraw(); E.drawTimeline();
    });
    sl.addEventListener('change', () => { if (live) { live = false; E.commit(); } });
    P.append(h('div', { class: 'row' }, lab), sl);
    P.append(h('p', { class: 'hint' }, '0% 是 A，100% 是 B。拖动时直接打在播放头这一帧（自动打帧关着时按 K 才存）。'));
    // Breakdown
    P.append(h('h3', {}, '中间姿势（breakdown）'));
    const bl = h('label', {}, `偏向 ${Math.round(lib.breakdown * 100)}%`), bs = h('input', { type: 'range', min: 0, max: 1, step: 0.01, value: lib.breakdown, id: 'breakdown' });
    let bLive = false;
    bs.addEventListener('pointerdown', () => { if (!bLive) { E.beginEdit(); bLive = true; } });
    bs.addEventListener('input', () => {
      if (!bLive) { E.beginEdit(); bLive = true; }
      lib.breakdown = +bs.value; bl.textContent = `偏向 ${Math.round(lib.breakdown * 100)}%`;
      breakdown(lib.breakdown); E.requestDraw(); E.drawTimeline();
    });
    bs.addEventListener('change', () => { if (bLive) { bLive = false; E.commit(); } });
    P.append(h('div', { class: 'row' }, bl), bs);
    P.append(h('p', { class: 'hint' }, '在两个关键帧中间，给上面选的身体部位加一个关键帧：0% 和前一个关键帧一样，100% 和后一个一样，50% 正中间。往一边偏，动作就「先快后慢」或「先慢后快」。'));
    // Files
    P.append(h('h3', {}, '文件'));
    const fileIn = h('input', { type: 'file', accept: '.json,application/json', hidden: true });
    fileIn.addEventListener('change', async () => {
      const f = fileIn.files[0]; if (!f) return;
      try { const d = JSON.parse(await f.text()); if (d.format !== POSES_FORMAT) throw new Error('不是姿势库文件'); for (const p of d.poses) if (!byName(p.name)) lib.poses.push({ name: p.name, title: p.title, P: p.P }); E.autosave(); panel(P); E.toast(`读入 ${d.poses.length} 个姿势`); }
      catch (e) { E.toast(`打不开：${e.message}`); }
    });
    P.append(h('div', { class: 'row' }, h('button', { type: 'button', onclick: () => E.download('poses.json', E.prettyJSON({ format: POSES_FORMAT, version: 1, poses: lib.poses.filter(p => !p.builtin).map(p => ({ name: p.name, title: p.title, P: p.P })) })) }, '导出姿势库'),
      h('button', { type: 'button', onclick: () => fileIn.click() }, '导入'), fileIn));
    P.append(h('p', { class: 'hint' }, '自己存的姿势留在这台设备的浏览器里；换设备时用「导出」「导入」。自带的姿势来自 clips/poses.json，清单和说明在 clips/LIBRARY.md。'));
  }
  return {
    panel, apply, mirrorCurrent, saveCurrent, breakdown, blendPose, writePose,
    get state() { return lib; }, set(o) { Object.assign(lib, o); },
    saveData: () => lib.poses.filter(p => !p.builtin).map(p => ({ name: p.name, title: p.title, P: p.P })),
    names: () => lib.poses.map(p => p.name),
    pose: n => byName(n),
  };
}
