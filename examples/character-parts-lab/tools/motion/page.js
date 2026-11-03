// The motion tools' preview page, browser side (tools/motion/render.js loads it into Chromium after lab/rig.js, lab/figure-gl.js,
// lab/scene.js and tools/motion/record.js): contact sheets, motion paths and the frames of the GIFs, drawn with the lab's own rig and
// renderer. Text on the images is English for agents (numbers, times); GIF captions are what the caller passes (Chinese for Roger).
//   installMotionPage(ART, WALKS, BACK);   window.__motion.sheet({ items: [{ clips, name, label }], ... }) -> PNG data URL
'use strict';
function installMotionPage(ART, WALKS, BACK) {
  const D2R = Math.PI / 180, U = 240;
  const PAPER = '#F8F4EA', INK = '#262C38', INK2 = '#5B6170', RULE = '#DED5BF', GROUND = 'rgba(58,44,38,0.85)';
  const COLORS = { head: '#C2562E', hand0: '#2F5AA8', hand1: '#7B4BA8', hip: '#2E7D6B', foot0: '#9A5B12', foot1: '#A83F7A' };
  const POINTS = [['head', 'head top', J => J.head], ['hand0', 'near hand', J => J.arm[0].hand], ['hand1', 'far hand', J => J.arm[1].hand],
    ['hip', 'hip', J => J.hip], ['foot0', 'near ankle', J => J.leg[0].ankle], ['foot1', 'far ankle', J => J.leg[1].ankle]];
  const R = { createActionPlayer, parseClip };
  const recs = [];
  // One recording per item, with a renderer of its own (a figure-gl on a shared GL canvas per recording)
  function prepare(items, opts) {
    recs.length = 0;
    for (const it of items) {
      const rec = recordClip(R, ART, WALKS, it.clips, it.name, Object.assign({ step: 8, parts: 'v2' }, opts || {}, it.player ? { player: it.player } : {}));
      const gc = document.createElement('canvas'); gc.width = 8; gc.height = 8;
      rec.gc = gc; rec.fig = createFigureGL(gc, ART, rec.player.rig.meshes, { preserve: true }); rec.label = it.label || it.name;
      rec.keyTimes = keyTimes(rec.clip); rec.events = rec.clip.events;
      recs.push(rec);
    }
    return recs.map(r => ({ name: r.name, chain: r.chain, frames: r.frames.length, start: r.start, end: r.end, duration: r.clip.duration, title: r.clip.title || '' }));
  }
  const ready = () => recs.every(r => r.fig.ready());
  function keyTimes(c) {
    const ts = new Set();
    for (const chans of Object.values(c.bones)) for (const keys of Object.values(chans)) keys.forEach(k => ts.add(Math.round(k.t * 30)));
    for (const s of Object.values(c.ik)) for (const ch of ['x', 'y', 'roll', 'rot', 'weight']) if (s[ch]) s[ch].forEach(k => ts.add(Math.round(k.t * 30)));
    return [...ts].sort((a, b) => a - b).map(f => f / 30);
  }
  // The frame of a recording nearest the clip's time t (clamped to the clip; frames before and after it with pre and post)
  function frameAt(rec, t) {
    let best = rec.start;
    for (let i = rec.start; i <= rec.end; i++) if (Math.abs(rec.frames[i].t - t) < Math.abs(rec.frames[best].t - t)) best = i;
    return best;
  }
  // World bounds of what the recordings show (rig units): the joints plus margins for the head, hands, feet and scarf
  function bounds(list, from, to) {
    let x0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const rec of list) for (let i = from(rec); i <= to(rec); i++) {
      const J = rec.frames[i].J;
      for (const p of [J.hip, J.head, J.neck, ...J.arm.flatMap(a => [a.elbow, a.hand]), ...J.leg.flatMap(l => [l.knee, l.ankle])]) { x0 = Math.min(x0, p.x); x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y); }
    }
    for (const rec of list) if (rec.seat) { x0 = Math.min(x0, rec.seat.x - rec.seat.depth); x1 = Math.max(x1, rec.seat.x); }
    return { x0: x0 - 0.75, x1: x1 + 0.75, y0: -0.25, y1: y1 + 0.85 };
  }
  // Draws a recording's frame i into the 2D context at a view { s: px per unit, ox, oy: screen point of world (0, ground 0) }, with
  // ghosts: [{ i, ink: [r, g, b], alpha }]
  function drawFigure(g, rec, i, view, w, h, ghosts, alpha) {
    const gc = rec.gc;
    if (gc.width !== w || gc.height !== h) { gc.width = w; gc.height = h; }
    const rig = rec.player.rig, oy = view.oy;
    let first = true;
    for (const gh of ghosts || []) {
      if (gh.i < 0 || gh.i >= rec.frames.length) continue;
      const F = rec.frames[gh.i], B = rig.pose(F.J, F.deform);
      rec.fig.draw(view.s, view.ox, oy, 2, gh.ink, { swaps: F.swaps, order: F.order ? rec.fig.orderFor(F.order) : null, bones: B, alpha: gh.alpha, clear: first });
      first = false;
    }
    const F = rec.frames[i], B = rig.pose(F.J, F.deform);
    rec.fig.draw(view.s, view.ox, oy, 0, null, { swaps: F.swaps, order: F.order ? rec.fig.orderFor(F.order) : null, bones: B, alpha: alpha === undefined ? 1 : alpha, clear: first });
    g.drawImage(gc, view.x || 0, view.y || 0);
  }
  function backdrop(g, x, y, w, h, view, rec) {
    g.fillStyle = PAPER; g.fillRect(x, y, w, h);
    const tan = Math.tan((rec.slope || 0) * D2R), gy = wx => view.y + view.oy - wx * tan * view.s;
    const wxAt = sx => (sx - view.x - view.ox) / view.s;
    if (rec.seat) {
      const S = rec.seat, top = gy(S.x) - S.height * view.s, xa = view.x + view.ox + (S.x - S.depth) * view.s, xb = view.x + view.ox + S.x * view.s;
      g.fillStyle = 'rgba(140,130,118,0.55)'; g.strokeStyle = 'rgba(58,44,38,0.6)'; g.lineWidth = 1;
      g.beginPath(); g.moveTo(xa, gy(S.x - S.depth)); g.lineTo(xa + 4, top + 2); g.lineTo(xb - 4, top); g.lineTo(xb, gy(S.x)); g.closePath(); g.fill(); g.stroke();
    }
    g.save(); g.beginPath(); g.rect(x, y, w, h); g.clip();
    g.strokeStyle = GROUND; g.lineWidth = 1.4; g.beginPath(); g.moveTo(x, gy(wxAt(x))); g.lineTo(x + w, gy(wxAt(x + w))); g.stroke();
    g.restore();
  }
  const label = (g, text, x, y, o) => { g.font = `${(o && o.weight) || 500} ${(o && o.size) || 13}px "Alegreya Sans", "WenQuanYi Zen Hei", sans-serif`; g.fillStyle = (o && o.color) || INK; g.textAlign = (o && o.align) || 'left'; g.textBaseline = 'alphabetic'; g.fillText(text, x, y); };
  // A small timeline under a cell: the clip's key times as ticks, its events as triangles, now as a dot
  function miniTimeline(g, x, y, w, rec, t, dur) {
    g.strokeStyle = RULE; g.lineWidth = 2; g.beginPath(); g.moveTo(x, y); g.lineTo(x + w, y); g.stroke();
    g.strokeStyle = INK2; g.lineWidth = 1;
    for (const k of rec.keyTimes) { const px = x + w * k / dur; g.beginPath(); g.moveTo(px, y - 3); g.lineTo(px, y + 3); g.stroke(); }
    g.fillStyle = '#C2562E';
    for (const e of rec.events) { const px = x + w * e.t / dur; g.beginPath(); g.moveTo(px, y + 4); g.lineTo(px - 3, y + 9); g.lineTo(px + 3, y + 9); g.closePath(); g.fill(); }
    if (t !== null) { g.fillStyle = INK; g.beginPath(); g.arc(x + w * Math.min(1, t / dur), y, 4, 0, 2 * Math.PI); g.fill(); }
  }

  // ---------- Contact sheet: a row per recording, `count` frames across the clip (or `times`), with onion skin ----------
  function sheet(spec) {
    const o = Object.assign({ count: 12, cols: 6, cellW: 230, cellH: 300, ghost: 3, title: '' }, spec || {});
    const dur = Math.max(...recs.map(r => r.clip.duration));
    const times = o.times || Array.from({ length: o.count }, (_, k) => dur * k / (o.count - 1));
    const rows = Math.ceil(times.length / o.cols), head = 54, rowLab = recs.length > 1 ? 24 : 0, pad = 10;
    const W = o.cols * o.cellW + 2 * pad, blockH = rowLab + rows * (o.cellH + 30);
    const H = head + recs.length * blockH + pad;
    const cv = document.createElement('canvas'); cv.width = W; cv.height = H;
    const g = cv.getContext('2d');
    g.fillStyle = '#F2EBDA'; g.fillRect(0, 0, W, H);
    label(g, o.title || recs.map(r => `${r.name}${r.clip.title ? ` (${r.clip.title})` : ''} ${r.clip.duration.toFixed(2)} s`).join('  vs  '), pad, 24, { size: 17, weight: 700 });
    label(g, `${times.length} frames at the same times in every row · onion skin: blue ${o.ghost} frames before, orange ${o.ghost} after · ticks: keys, triangles: events · chain: ${recs[0].chain.join(' > ')}`, pad, 44, { size: 12.5, color: INK2 });
    const B = bounds(recs, r => r.start, r => r.end), s = Math.min(o.cellW / (B.x1 - B.x0), (o.cellH - 8) / (B.y1 - B.y0));
    recs.forEach((rec, ri) => {
      const top = head + ri * blockH;
      if (rowLab) label(g, rec.label, pad, top + 17, { size: 15, weight: 700, color: '#34498A' });
      times.forEach((t, k) => {
        const cx = pad + (k % o.cols) * o.cellW, cy = top + rowLab + Math.floor(k / o.cols) * (o.cellH + 30);
        const view = { x: cx, y: cy, s, ox: (-B.x0) * s + (o.cellW - (B.x1 - B.x0) * s) / 2, oy: o.cellH - 8 + B.y0 * s };
        backdrop(g, cx + 1, cy, o.cellW - 2, o.cellH, view, rec);
        const past = t > rec.clip.duration + 1e-6, i = frameAt(rec, Math.min(t, rec.clip.duration));
        const ghosts = past ? [] : [{ i: i - o.ghost, ink: [0.18, 0.33, 0.75], alpha: 0.2 }, { i: i + o.ghost, ink: [0.92, 0.45, 0.12], alpha: 0.2 }];
        drawFigure(g, rec, i, view, o.cellW, o.cellH, ghosts, past ? 0.35 : 1);
        const ft = rec.frames[i].t;
        label(g, past ? `ended ${rec.clip.duration.toFixed(2)} s` : `${ft.toFixed(2)} s · f${Math.round(ft * 30)}`, cx + 8, cy + 18, { size: 13, weight: 700, color: past ? INK2 : INK });
        miniTimeline(g, cx + 10, cy + o.cellH + 12, o.cellW - 20, rec, past ? null : ft, dur);
      });
    });
    return cv.toDataURL('image/png');
  }

  // ---------- Motion paths: trajectories (a dot per 30 fps frame) over the start and end poses, and speed over time ----------
  function paths(spec) {
    const o = Object.assign({ title: '' }, spec || {});
    const W = 1440, rowH = 300, head = 58, n = recs.length, H = head + n * (rowH * 2 + 40);
    const cv = document.createElement('canvas'); cv.width = W; cv.height = H;
    const g = cv.getContext('2d');
    g.fillStyle = '#F2EBDA'; g.fillRect(0, 0, W, H);
    label(g, o.title || `motion paths: ${recs.map(r => r.name).join(' vs ')}`, 12, 26, { size: 17, weight: 700 });
    label(g, 'left: one dot per frame (close dots = slow), rings = key frames, square = start, triangle = end, faint figures = first and last frame · right: speed of each point (PSD px/s); grey bands = moves, lines = key times', 12, 46, { size: 12.5, color: INK2 });
    const B = bounds(recs, r => r.start, r => r.end);
    recs.forEach((rec, ri) => {
      const top = head + ri * (rowH * 2 + 40), pw = 640, ph = rowH * 2;
      if (n > 1) label(g, rec.label, 12, top + 16, { size: 15, weight: 700, color: '#34498A' });
      const s = Math.min(pw / (B.x1 - B.x0), (ph - 30) / (B.y1 - B.y0));
      const view = { x: 10, y: top + 22, s, ox: (-B.x0) * s + (pw - (B.x1 - B.x0) * s) / 2, oy: ph - 30 - 0.25 * s };
      backdrop(g, 10, top + 22, pw, ph - 10, view, rec);
      drawFigure(g, rec, rec.start, view, pw, ph - 10, [{ i: rec.end, ink: [0.36, 0.38, 0.44], alpha: 0.22 }], 0.28);
      const sc = p => ({ x: view.x + view.ox + p.x * s, y: view.y + view.oy - p.y * s });
      const keyF = new Set(rec.keyTimes.map(k => Math.round(k * 30)));
      for (const [id, name, get] of POINTS) {
        const col = COLORS[id], pts = [];
        for (let i = rec.start; i <= rec.end; i++) pts.push({ p: sc(get(rec.frames[i].J)), f: Math.round(rec.frames[i].t * 30) });
        g.strokeStyle = col; g.globalAlpha = 0.55; g.lineWidth = 1.3; g.beginPath(); pts.forEach((q, k) => k ? g.lineTo(q.p.x, q.p.y) : g.moveTo(q.p.x, q.p.y)); g.stroke(); g.globalAlpha = 1;
        g.fillStyle = col;
        for (const q of pts) { g.beginPath(); g.arc(q.p.x, q.p.y, 1.9, 0, 2 * Math.PI); g.fill(); }
        g.strokeStyle = col; g.lineWidth = 1.5;
        for (const q of pts) if (keyF.has(q.f)) { g.beginPath(); g.arc(q.p.x, q.p.y, 5, 0, 2 * Math.PI); g.stroke(); }
        const a = pts[0].p, z = pts[pts.length - 1].p;
        g.fillRect(a.x - 4, a.y - 4, 8, 8);
        g.beginPath(); g.moveTo(z.x, z.y - 6); g.lineTo(z.x - 5, z.y + 4); g.lineTo(z.x + 5, z.y + 4); g.closePath(); g.fill();
        label(g, name, z.x + 8, z.y - 6, { size: 12, weight: 700, color: col });
      }
      // Speed per point over the clip, small multiples
      const gx = pw + 40, gw = W - gx - 16, gh = (ph - 10) / POINTS.length, dur = rec.clip.duration;
      const tx = t => gx + gw * t / dur;
      POINTS.forEach(([id, name, get], k) => {
        const y0 = top + 22 + k * gh, sp = [];
        for (let i = rec.start + 1; i <= rec.end; i++) { const a = get(rec.frames[i - 1].J), b = get(rec.frames[i].J), dt = rec.frames[i].t - rec.frames[i - 1].t || 1 / 30; sp.push({ t: rec.frames[i].t, v: Math.hypot(b.x - a.x, b.y - a.y) / dt * U }); }
        const vmax = Math.max(60, ...sp.map(q => q.v));
        g.fillStyle = '#FBF8F0'; g.fillRect(gx, y0 + 2, gw, gh - 6);
        g.fillStyle = 'rgba(91,97,112,0.10)';
        for (const m of rec.moves || []) g.fillRect(tx(m.start), y0 + 2, tx(m.end) - tx(m.start), gh - 6);
        g.strokeStyle = 'rgba(91,97,112,0.25)'; g.lineWidth = 1;
        for (const kt of rec.keyTimes) { g.beginPath(); g.moveTo(tx(kt), y0 + 2); g.lineTo(tx(kt), y0 + gh - 4); g.stroke(); }
        g.strokeStyle = COLORS[id]; g.lineWidth = 1.8; g.beginPath();
        sp.forEach((q, j) => { const X = tx(q.t), Y = y0 + gh - 5 - (gh - 12) * q.v / vmax; j ? g.lineTo(X, Y) : g.moveTo(X, Y); }); g.stroke();
        const pk = sp.reduce((m, q) => q.v > m.v ? q : m, { v: 0, t: 0 });
        label(g, `${name}: peak ${Math.round(pk.v)} px/s at ${pk.t.toFixed(2)} s`, gx + 6, y0 + 16, { size: 12, weight: 700, color: COLORS[id] });
      });
      for (let t = 0; t <= dur + 1e-9; t += dur > 2.5 ? 0.5 : 0.25) label(g, `${t.toFixed(2)}`, tx(t), top + 22 + ph - 2, { size: 11, color: INK2, align: 'center' });
    });
    return cv.toDataURL('image/png');
  }
  const setMoves = list => list.forEach((m, k) => { if (recs[k]) recs[k].moves = m; });

  // ---------- The plain GIF: the recordings side by side on paper, from pre-roll to post-roll, in step ----------
  let strip = null;
  // focus (optional): [x0, y0, x1, y1], the world box to show (rig units, y up), a close-up instead of the whole action
  function stripSetup(spec) {
    const o = Object.assign({ cellW: 420, cellH: 470 }, spec || {});
    const B = o.focus ? { x0: o.focus[0], y0: o.focus[1], x1: o.focus[2], y1: o.focus[3] } : bounds(recs, () => 0, r => r.frames.length - 1);
    const s = Math.min(o.cellW / (B.x1 - B.x0), (o.cellH - 40) / (B.y1 - B.y0));
    const cv = document.createElement('canvas'); cv.width = o.cellW * recs.length; cv.height = o.cellH;
    const n = Math.max(...recs.map(r => r.frames.length));
    strip = { o, B, s, cv, n };
    return n;
  }
  function stripFrame(k) {
    const { o, B, s, cv } = strip, g = cv.getContext('2d');
    recs.forEach((rec, ri) => {
      const cx = ri * o.cellW, view = { x: cx, y: 0, s, ox: (-B.x0) * s + (o.cellW - (B.x1 - B.x0) * s) / 2, oy: o.cellH - 40 + B.y0 * s };
      backdrop(g, cx, 0, o.cellW, o.cellH, view, rec);
      const i = Math.min(k, rec.frames.length - 1), F = rec.frames[i];
      drawFigure(g, rec, i, view, o.cellW, o.cellH, [], 1);
      if (o.focus) { g.fillStyle = PAPER; g.fillRect(cx, o.cellH - 36, o.cellW, 36); }   // (a close-up fills the cell: a strip for the labels)
      label(g, rec.label, cx + 12, o.cellH - 14, { size: 18, weight: 700, color: '#34498A' });
      label(g, F.t === null ? '' : `${F.t.toFixed(2)} s`, cx + o.cellW - 12, o.cellH - 14, { size: 14, color: INK2, align: 'right' });
      if (ri) { g.fillStyle = RULE; g.fillRect(cx, 0, 2, o.cellH); }
    });
    return cv.toDataURL('image/png');
  }

  // ---------- The scene GIF: the lab's watercolor scenes side by side (walk in, stop, act, walk on), as the review GIFs ----------
  let scenes = [];
  function sceneSetup(items, spec) {
    const o = Object.assign({ width: 480, slope: 5, wide: true }, spec || {});
    const host = document.getElementById('row'); host.replaceChildren(); scenes = [];
    for (const it of items) {
      const fig = document.createElement('figure'), pic = document.createElement('div'), cap = document.createElement('figcaption');
      fig.style.width = `${o.width}px`; cap.textContent = it.label || it.name; fig.append(pic, cap); host.append(fig);
      const clips = {}; for (const [k, v] of Object.entries(it.clips)) clips[k] = parseClip(v);
      const opts = { clips, clip: it.play || it.name, slope: o.slope, wash: true, wide: o.wide, figFrac: 0.6, ground: 0.8, parts: 'v2', player: it.player };
      const scene = createActionScene(pic, ART, WALKS, BACK, opts);
      scene.restart(); scene.render(); scenes.push(scene);
      scene.count = () => sceneFrames(host, o.width, opts, 30);
    }
    return Math.max(...scenes.map(s => s.count()));
  }
  // Frames in one run of a scene: until the figure has walked out of the picture (the scene's own end), or, for a gesture played over
  // the walk (the figure never stops, so it never walks out in the scene's script), 1.2 s after the gesture has ended. Counted on a
  // twin scene of the same size, hidden and removed after (a restart gives the scene a new player its figure was not made for)
  function sceneFrames(host, width, opts, fps) {
    const fig = document.createElement('figure'), pic = document.createElement('div');
    fig.style.width = `${width}px`; fig.style.position = 'absolute'; fig.style.visibility = 'hidden'; fig.append(pic); host.append(fig);
    const twin = createActionScene(pic, ART, WALKS, BACK, opts);
    let n = 0, played = false, idle = null;
    while (n < fps * 40) {
      twin.advance(1 / fps); n++;
      const p = twin.player;
      if (twin.state.done) break;
      if (p.busy()) { played = true; idle = null; }
      else if (played && p.loco === 'walk') { if (idle === null) idle = n; if (n - idle >= fps * 1.2) break; }
    }
    fig.remove();
    return n;
  }
  const sceneReady = () => scenes.every(s => s.ready());
  function sceneAdvance(dt) { for (const s of scenes) { s.advance(dt); s.render(); } }
  const sceneState = () => scenes.map(s => ({ t: s.state.t, phase: s.state.phase, done: s.state.done, root: s.player.root, loco: s.player.loco, busy: s.player.busy(), tracks: s.player.tracks(), seat: s.player.seat }));

  // ---------- Transition strips: a clip's context replayed (tools/motion/transitions.js playScene), rows of frames over its boundaries
  // spec: { clips, name, scene: { kind }, rows: [{ label, times: [player seconds] }], cellW, cellH }; draws each frame with the one
  // before (blue) and after (orange) as ghosts, every row centred on its own figure at one scale
  let tstrip = null;
  function transitionsPrepare(spec) {
    const TRp = window.__TR, parsed = {};
    for (const [k, v] of Object.entries(spec.clips)) parsed[k] = parseClip(v);
    const rec = TRp.playScene({ R, ART, WALKS }, parsed, spec.name, spec.scene, {});
    const gc = document.createElement('canvas'); gc.width = 8; gc.height = 8;
    rec.gc = gc; rec.fig = createFigureGL(gc, ART, rec.player.rig.meshes, { preserve: true }); rec.seat = rec.player.seat;
    tstrip = { rec, spec };
    return { frames: rec.frames.length, T: rec.frames.length ? rec.frames[rec.frames.length - 1].T : 0 };
  }
  const transitionsReady = () => !tstrip || tstrip.rec.fig.ready();
  function transitionsDraw() {
    const { rec, spec } = tstrip, cellW = spec.cellW || 150, cellH = spec.cellH || 230, pad = 10, head = 22, cols = Math.max(...spec.rows.map(r => r.times.length));
    const W = pad * 2 + cols * cellW, H = pad + spec.rows.length * (head + cellH + 6);
    const cv = document.createElement('canvas'); cv.width = W; cv.height = H;
    const g = cv.getContext('2d'); g.fillStyle = '#F2EBDA'; g.fillRect(0, 0, W, H);
    const at = T => { let lo = 0, hi = rec.frames.length - 1; while (lo < hi) { const m = (lo + hi) >> 1; if (rec.frames[m].T < T - 1e-9) lo = m + 1; else hi = m; } return lo; };
    // one scale for every cell: the figure's height plus the raised hands, from the frames shown
    let y1 = 0;
    for (const r of spec.rows) for (const T of r.times) { const J = rec.frames[at(T)].J; y1 = Math.max(y1, J.head.y + 0.85, ...J.arm.map(a => a.hand.y + 0.3)); }
    const s = (cellH - 12) / (y1 + 0.3);
    spec.rows.forEach((r, ri) => {
      const top = pad + ri * (head + cellH + 6);
      label(g, r.label, pad, top + 15, { size: 13, weight: 700, color: '#34498A' });
      const idx = r.times.map(at), cx = idx.reduce((m, i) => m + rec.frames[i].J.hip.x, 0) / idx.length;
      idx.forEach((i, k) => {
        const x = pad + k * cellW, y = top + head;
        // the figure's hip (x = cx) in the cell's middle, the ground under it at the cell's foot
        const tan = Math.tan((rec.slope || 0) * D2R), view = { x, y, s, ox: cellW / 2 - (cx - 0.2) * s, oy: cellH - 10 + cx * tan * s };
        backdrop(g, x + 1, y, cellW - 2, cellH, view, rec);
        const ghosts = [{ i: i - 8, ink: [0.18, 0.33, 0.75], alpha: 0.22 }, { i: i + 8, ink: [0.92, 0.45, 0.12], alpha: 0.22 }];
        drawFigure(g, rec, i, view, cellW, cellH, ghosts, 1);
        label(g, `${rec.frames[i].T.toFixed(2)} s`, x + 6, y + 14, { size: 11, color: INK2 });
      });
    });
    return cv.toDataURL('image/png');
  }

  window.__motion = { prepare, ready, sheet, paths, setMoves, stripSetup, stripFrame, sceneSetup, sceneReady, sceneAdvance, sceneState, transitionsPrepare, transitionsReady, transitionsDraw,
    summary: () => recs.map(r => ({ name: r.name, start: r.start, end: r.end, frames: r.frames.length })) };
}
