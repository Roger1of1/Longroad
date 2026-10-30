// Action editor, what is drawn over the figure while editing: onion skins (ghosts) and motion paths.
//   Ghosts: by keys or every k-th frame, N before and N after, tinted (before reddish, after greenish) and fading with distance;
//   at a chain's seams the previous clip's last pose and the next clip's (exit.next) first pose; optionally the stand pose.
//   Motion paths: the trajectory of a joint over the loop range with one dot per 30 fps frame, so the spacing shows (dots close
//   together = slow); keys are rings; sharp turns in the arc are marked. Concepts from Blender's motion paths and Grease Pencil
//   onion skins, and Spine's ghosting; no code from them.
'use strict';

// ---------- Ghosts ----------
// The times to ghost around the playhead: [{ t, side: -1 | 1, d: 1.. }] (d = distance, 1 nearest)
function ghostTimes(E) {
  const ui = E.ui, G = ui.ghost, t = ui.t, FPS = E.FPS, out = [], end = E.clip.duration;
  if (G.mode === 'keys') {
    const ts = E.allKeyTimes();
    const before = ts.filter(x => x < t - 1e-6).reverse().slice(0, G.before), after = ts.filter(x => x > t + 1e-6).slice(0, G.after);
    before.forEach((x, i) => out.push({ t: x, side: -1, d: i + 1 })); after.forEach((x, i) => out.push({ t: x, side: 1, d: i + 1 }));
  } else {
    for (let i = 1; i <= G.before; i++) { const x = t - i * G.step / FPS; if (x >= -1e-6) out.push({ t: Math.max(0, x), side: -1, d: i }); }
    for (let i = 1; i <= G.after; i++) { const x = t + i * G.step / FPS; if (x <= end + 1e-6) out.push({ t: Math.min(end, x), side: 1, d: i }); }
  }
  return out;
}
// The chain around the clip: the clip that hands over to this one (its exit.next names this clip) and this clip's exit.next
function chainNeighbours(E) {
  const c = E.clip, prev = Object.values(E.lib).find(x => x !== c && x.exit && x.exit.next === c.name) || null;
  const next = c.exit.next && E.lib[c.exit.next] && E.lib[c.exit.next] !== c ? E.lib[c.exit.next] : null;
  return { prev, next };
}
// Where a neighbour's pose sits relative to this clip: the chain keeps the figure where it is (FORMAT.md, root.x anchors)
const rootAt = (c, t) => c.bones.root && c.bones.root.x ? sampleKeys(c.bones.root.x, t) : 0;
function drawGhosts(E, fig, gl, V) {
  const ui = E.ui, G = ui.ghost, rig = E.rig, list = ghostTimes(E);
  const prevCol = hexRGB(css('--prev')), nextCol = hexRGB(css('--next')), standCol = hexRGB(css('--ink-3'));
  let cleared = false, n = 0;
  const one = (o, col, alpha, dx) => {
    const Bn = rig.pose(o.J), sx = (dx || 0) * V.s * E.dpr, sy = -(dx || 0) * Math.tan(E.clip.stage.slope * Math.PI / 180) * V.s * E.dpr;
    if (G.style === 'lines') { drawStick(E, o.J, V, `rgba(${col.map(c => Math.round(c * 255)).join(',')},${Math.min(1, alpha * 2.2)})`, dx || 0); n++; return; }
    fig.draw(gl.scale, gl.ox + sx, gl.oy + sy, 2, col, { clear: !cleared, alpha, swaps: o.swaps, order: o.order ? fig.orderFor(CLIP_ORDERS[o.order]) : null, bones: Bn });
    cleared = true; n++;
  };
  if (G.stand) one(E.evalClip({ ...E.clip, bones: {}, ik: {}, swaps: {}, order: [] }, 0), standCol, G.opacity * 0.7);
  // Farthest first, so the nearest ghosts sit on top
  for (const g of [...list].sort((a, b) => b.d - a.d)) {
    const fade = 1 - (g.d - 1) / (Math.max(G.before, G.after) + 1);
    one(E.evalAt(g.t), g.side < 0 ? prevCol : nextCol, G.opacity * Math.max(0.25, fade));
  }
  // Chain seams: near the start, the previous clip's end; near the end, the next clip's start
  if (G.seams) {
    const { prev, next } = chainNeighbours(E), near = 3 / E.FPS, c = E.clip;
    if (prev && ui.t <= near + 1e-6) one(E.evalClip(prev, prev.duration), prevCol, G.opacity * 1.3, rootAt(c, 0) - rootAt(prev, prev.duration));
    if (next && ui.t >= c.duration - near - 1e-6) one(E.evalClip(next, 0), nextCol, G.opacity * 1.3, rootAt(c, c.duration) - rootAt(next, 0));
  }
  E.player.setSlope(E.clip.stage.slope);   // a neighbour clip may have had another slope
  E.drawStats.ghosts = n;
  return cleared;
}
// A stick figure (ghosts drawn as lines, the pose library's thumbnails): on the stage's overlay canvas, or into any 2-D context
function drawStick(E, J, V, color, dx) {
  const c = document.getElementById('cFg').getContext('2d');
  const tan = Math.tan(E.clip.stage.slope * Math.PI / 180);
  const S = p => ({ x: V.ox + (p.x + dx) * V.s, y: V.oy - (p.y + dx * tan) * V.s });
  strokeSkeleton(c, J, S, color, 2.4);
}
function strokeSkeleton(c, J, S, color, width) {
  c.save(); c.strokeStyle = color; c.lineWidth = width; c.lineCap = 'round'; c.lineJoin = 'round';
  const path = pts => { c.beginPath(); pts.forEach((p, i) => { const q = S(p); i ? c.lineTo(q.x, q.y) : c.moveTo(q.x, q.y); }); c.stroke(); };
  for (const i of [1, 0]) { const L = J.leg[i], A = J.arm[i]; path([J.hip, L.knee, L.ankle]); path([A.shoulder, A.elbow, A.wrist, A.hand]); }
  path([J.hip, J.spineMid, J.neck, J.headBase]);
  const hb = S(J.headBase), hd = S(J.head), r = Math.max(3, Math.hypot(hd.x - hb.x, hd.y - hb.y) * 1.25);
  c.beginPath(); c.arc((hb.x + hd.x) / 2 + (hd.x - hb.x) * 0.4, (hb.y + hd.y) / 2 + (hd.y - hb.y) * 0.4, r, 0, Math.PI * 2); c.stroke();
  c.restore();
}
function ghostSettings(E, P) {
  const ui = E.ui, G = ui.ghost;
  const set = (k, v) => { G[k] = v; E.autosave(); E.requestDraw(); E.refreshPanels(); };
  const chip = (label, on, fn) => h('button', { type: 'button', 'aria-pressed': String(!!on), onclick: fn }, label);
  P.append(h('h3', {}, '洋葱皮（前后的影子）'));
  P.append(h('div', { class: 'chips' }, chip('打开', G.on, () => { document.getElementById('tOnion').click(); }),
    chip('按关键帧', G.mode === 'keys', () => set('mode', 'keys')), chip('按帧', G.mode === 'frames', () => set('mode', 'frames')),
    chip('剪影', G.style === 'fill', () => set('style', 'fill')), chip('线条', G.style === 'lines', () => set('style', 'lines'))));
  const range = (label, k, lo, hi, step) => {
    const r = h('input', { type: 'range', min: lo, max: hi, step, value: G[k] }), lab = h('label', {}, `${label} ${G[k]}`);
    r.addEventListener('input', () => { G[k] = +r.value; lab.textContent = `${label} ${G[k]}`; E.requestDraw(); E.autosave(); });
    return h('div', { class: 'row' }, lab, r);
  };
  P.append(range('之前几张', 'before', 0, 6, 1), range('之后几张', 'after', 0, 6, 1));
  if (G.mode === 'frames') P.append(range('隔几帧', 'step', 1, 8, 1));
  P.append(range('浓淡', 'opacity', 0.1, 0.6, 0.02));
  P.append(h('div', { class: 'chips' }, chip('接缝（前后片段）', G.seams, () => set('seams', !G.seams)), chip('站姿', G.stand, () => set('stand', !G.stand))));
  const { prev, next } = chainNeighbours(E);
  P.append(h('p', { class: 'hint' }, `红色是之前，绿色是之后，越远越淡。「接缝」：在开头三帧显示${prev ? `「${prev.title || prev.name}」的最后一帧` : '前一个片段的最后一帧（现在没有片段接到这里）'}，在结尾三帧显示${next ? `「${next.title || next.name}」的第一帧` : '下一个片段的第一帧（这个片段没有「接着放」）'}，看两段接得上不上。`));
}

// ---------- Motion paths ----------
const PATH_JOINTS = {
  hand0: { label: '近手', at: J => J.arm[0].wrist }, hand1: { label: '远手', at: J => J.arm[1].wrist },
  foot0: { label: '近脚', at: J => J.leg[0].ankle }, foot1: { label: '远脚', at: J => J.leg[1].ankle },
  head: { label: '头', at: J => J.head }, hip: { label: '胯', at: J => J.hip },
  elbow0: { label: '近肘', at: J => J.arm[0].elbow }, knee0: { label: '近膝', at: J => J.leg[0].knee },
};
// The joint a bone moves (its far end): what "选中的关节" traces
function jointOfBone(b) {
  if (!b) return null;
  const i = b.slice(-1);
  if (/^(hand|farm)[01]$/.test(b)) return `hand${i}`;
  if (/^uarm[01]$/.test(b)) return i === '0' ? 'elbow0' : 'hand1';
  if (/^(shin|foot|toe)[01]$/.test(b)) return `foot${i}`;
  if (/^thigh[01]$/.test(b)) return i === '0' ? 'knee0' : 'foot1';
  if (b === 'neck' || b === 'head' || b === 'chest') return 'head';
  return 'hip';
}
let pathCache = { key: null, data: null };
function pathData(E) {
  const ui = E.ui, FPS = E.FPS, c = E.clip;
  const ids = [...new Set(ui.paths.joints.map(j => j === 'sel' ? jointOfBone(ui.bone) || 'hand0' : j))].filter(j => PATH_JOINTS[j]);
  const lo = ui.loop ? ui.loopIn : 0, hi = ui.loop && ui.loopOut !== null ? ui.loopOut : c.duration;
  const f0 = Math.round(lo * FPS), f1 = Math.round(hi * FPS);
  const key = JSON.stringify(c) + ids.join() + f0 + ':' + f1 + (ui.pending.size ? JSON.stringify([...ui.pending.values()]) + ui.t : '');
  if (pathCache.key === key) return pathCache.data;
  const frames = [];
  for (let f = f0; f <= f1; f++) frames.push({ f, J: E.evalAt(f / FPS).J });
  const keyed = new Set(E.allKeyTimes().map(t => E.frameOf(t)));
  const data = ids.map(id => {
    const pts = frames.map(({ f, J }) => ({ f, ...PATH_JOINTS[id].at(J), key: keyed.has(f) }));
    // Sharp turns: the direction changes by more than 75 degrees between frames that both move
    const breaks = [];
    for (let i = 1; i < pts.length - 1; i++) {
      const a = { x: pts[i].x - pts[i - 1].x, y: pts[i].y - pts[i - 1].y }, b = { x: pts[i + 1].x - pts[i].x, y: pts[i + 1].y - pts[i].y };
      const la = Math.hypot(a.x, a.y), lb = Math.hypot(b.x, b.y);
      if (la < 0.006 || lb < 0.006) continue;
      if ((a.x * b.x + a.y * b.y) / (la * lb) < Math.cos(75 * Math.PI / 180)) breaks.push(i);
    }
    return { id, pts, breaks };
  });
  pathCache = { key, data };
  return data;
}
let pathHits = [];
function drawMotionPaths(E, c, V) {
  const data = pathData(E), cur = E.frameOf(E.ui.t), prev = css('--prev'), next = css('--next'), bad = css('--bad'), ink = css('--ink-2');
  pathHits = [];
  let dots = 0;
  for (const P of data) {
    const S = P.pts.map(p => ({ ...E.toScreen(p, V), f: p.f, key: p.key }));
    c.save(); c.globalAlpha = 0.55; c.strokeStyle = ink; c.lineWidth = 1.2; c.beginPath();
    S.forEach((q, i) => i ? c.lineTo(q.x, q.y) : c.moveTo(q.x, q.y)); c.stroke(); c.restore();
    for (const q of S) {
      const col = q.f < cur ? prev : q.f > cur ? next : css('--accent');
      c.fillStyle = col; c.strokeStyle = col;
      c.beginPath();
      if (q.f === cur) { c.arc(q.x, q.y, 5, 0, Math.PI * 2); c.fill(); }
      else if (q.key) { c.lineWidth = 1.6; c.arc(q.x, q.y, 4.2, 0, Math.PI * 2); c.stroke(); }
      else { c.arc(q.x, q.y, 2.1, 0, Math.PI * 2); c.fill(); }
      if (E.ui.paths.ticks && q.key) { c.font = '10px ' + css('--f'); c.fillText(String(q.f), q.x + 5, q.y - 5); }
      pathHits.push(q); dots++;
    }
    for (const i of P.breaks) { const q = S[i]; c.strokeStyle = bad; c.lineWidth = 2; c.beginPath(); c.arc(q.x, q.y, 7, 0, Math.PI * 2); c.stroke(); }
    const last = S[S.length - 1];
    if (last) { c.fillStyle = ink; c.font = '11px ' + css('--f'); c.fillText(PATH_JOINTS[P.id].label, last.x + 7, last.y + 12); }
  }
  E.drawStats.pathDots = dots;
}
// The frame of the path dot under a point (CSS px of the stage), or null
function hitPathDot(E, p) {
  let best = null, bd = E.COARSE ? 16 : 9;
  for (const q of pathHits) { const d = Math.hypot(q.x - p.x, q.y - p.y); if (d < bd) { bd = d; best = q.f; } }
  return best;
}
function pathSettings(E, P) {
  const ui = E.ui, T = ui.paths;
  const toggle = id => { const s = new Set(T.joints); if (s.has(id)) s.delete(id); else s.add(id); T.joints = [...s]; E.autosave(); E.requestDraw(); E.refreshPanels(); };
  P.append(h('h3', {}, '运动轨迹（手走弧线）'));
  P.append(h('div', { class: 'chips' }, h('button', { type: 'button', 'aria-pressed': String(T.on), onclick: () => document.getElementById('tPaths').click() }, '打开'),
    h('button', { type: 'button', 'aria-pressed': String(T.joints.includes('sel')), onclick: () => toggle('sel') }, '选中的关节'),
    ...Object.entries(PATH_JOINTS).map(([id, j]) => h('button', { type: 'button', 'aria-pressed': String(T.joints.includes(id)), onclick: () => toggle(id) }, j.label)),
    h('button', { type: 'button', 'aria-pressed': String(T.ticks), onclick: () => { T.ticks = !T.ticks; E.autosave(); E.requestDraw(); E.refreshPanels(); } }, '关键帧编号')));
  P.append(h('p', { class: 'hint' }, '每一帧一个点：点挤在一起是慢，点拉开是快；空心圈是关键帧；红圈是轨迹突然拐弯的地方（手脚该走弧线）。范围是时间尺上的循环区间。点一个点跳到那一帧。'));
}
