// Action editor, the graph editor: the value of each channel over time, several channels at once, with the keys' Bézier handles.
// Curves stay within clip format v1 (clips/FORMAT.md): a segment's shape is its outgoing key's `ease` (smooth, linear, hold, a named
// Bézier or [x1, y1, x2, y2] normalised to the segment). Dragging a handle writes that array; with "把手连着" (aligned) the key's
// other handle turns with it, so the curve stays smooth through the key (the neighbouring segment becomes an explicit Bézier too).
// Concepts from the graph editors of Spine, Blender and Theatre.js; no code from any of them.
'use strict';

function createGraphEditor(E, cv, chanEl, barEl) {
  const g = { vis: new Set(), follow: true, norm: true, vel: false, aligned: true, view: null, drag: null, frozen: null, spikes: [] };
  const M = { l: 46, r: 10, t: 22, b: 8 };   // plot margins (the top strip is the time ruler)
  const cx = cv.getContext('2d');
  let w = 0, hh = 0;
  const ui = E.ui, FPS = E.FPS, hit = E.COARSE ? 15 : 9;
  // Format version 4: a cyclic loop's seam keys take their slope across the wrap, as the player samples them (rig.js clipSeam)
  const seam = () => clipSeam(E.clip);

  // ---------- Channels ----------
  const numericRows = () => channelRows(E.clip, E.K.MOVES, ui.feet).filter(r => !r.step);
  const keysOf = r => E.trackOf(r.path, false) || [];
  const colorOf = (() => { const ids = {}; let n = 0; return r => { const id = pathId(r.path); if (!(id in ids)) ids[id] = n++; return CURVE_COLORS[ids[id] % CURVE_COLORS.length]; }; })();
  function visibleRows() {
    const rows = numericRows().filter(r => keysOf(r).length);
    if (!g.follow) return rows.filter(r => g.vis.has(pathId(r.path)));
    const bones = new Set([...ui.boneSel, ui.bone].filter(Boolean));
    const selRow = ui.row ? pathId(ui.row) : null;
    const pick = rows.filter(r => (r.bone && bones.has(r.bone)) || pathId(r.path) === selRow || keysOf(r).some(k => ui.sel.has(k)) ||
      (r.eff || r.pin) && bones.has(E.limbBone(r.eff || r.pin)));   // a target's or a lock's channels with its limb (a foot by stance: the leg it is now)
    return pick.length ? pick : rows;
  }
  // The value range of each channel's curve (for "各自缩放", each curve fills the same height)
  function rangeOf(r) {
    const keys = keysOf(r); if (!keys.length) return { mid: 0, half: 1 };
    const end = Math.max(E.clip.duration, keys[keys.length - 1].t);
    let lo = Infinity, hi = -Infinity;
    for (let j = 0; j <= 160; j++) { const v = sampleKeys(keys, end * j / 160, seam()); lo = Math.min(lo, v); hi = Math.max(hi, v); }
    for (const k of keys) { lo = Math.min(lo, k.v); hi = Math.max(hi, k.v); }
    const minHalf = r.kind === 'rot' ? 2 : 0.02;
    return { mid: (lo + hi) / 2, half: Math.max(minHalf, (hi - lo) / 2) };
  }
  const ranges = () => g.frozen || Object.fromEntries(visibleRows().map(r => [pathId(r.path), rangeOf(r)]));
  // Plot units: the value itself, or normalised to -1..1 (each curve its own range)
  const toN = (r, v, R) => g.norm ? (v - R[pathId(r.path)].mid) / R[pathId(r.path)].half : v;
  const fromN = (r, n, R) => g.norm ? n * R[pathId(r.path)].half + R[pathId(r.path)].mid : n;
  const derivative = (keys, t) => { const d = 1 / 480; return (sampleKeys(keys, t + d, seam()) - sampleKeys(keys, t - d, seam())) / (2 * d); };

  // ---------- View ----------
  const X = t => M.l + (t - g.view.t0) / (g.view.t1 - g.view.t0) * (w - M.l - M.r);
  const T = x => g.view.t0 + (x - M.l) / (w - M.l - M.r) * (g.view.t1 - g.view.t0);
  const Y = n => M.t + (g.view.v1 - n) / (g.view.v1 - g.view.v0) * (hh - M.t - M.b);
  const N = y => g.view.v1 - (y - M.t) / (hh - M.t - M.b) * (g.view.v1 - g.view.v0);
  function frameAll() {
    const rows = visibleRows(), R = ranges(), end = Math.max(E.clip.duration, E.lastKeyTime(E.clip));
    let lo = Infinity, hi = -Infinity;
    for (const r of rows) {
      const keys = keysOf(r);
      for (let j = 0; j <= 200; j++) { const t = end * j / 200, n = g.vel ? velN(r, keys, t, R) : toN(r, sampleKeys(keys, t, seam()), R); lo = Math.min(lo, n); hi = Math.max(hi, n); }
    }
    if (!(hi > lo)) { lo = -1; hi = 1; }
    const pad = (hi - lo) * 0.1, tp = end * 0.03 + 1 / FPS;
    g.view = { t0: -tp, t1: end + tp, v0: lo - pad, v1: hi + pad };
    draw();
  }
  // Velocity in plot units: per second, scaled by the channel's own range when normalised
  const velN = (r, keys, t, R) => g.norm ? derivative(keys, t) / R[pathId(r.path)].half * 0.25 : derivative(keys, t);

  // ---------- Handles: a segment's Bézier in the value-time plane ----------
  // [x1, y1, x2, y2] for segment i -> i + 1, exact for every ease but hold (null): linear and smooth have Bézier forms with
  // x1 = 1/3 and x2 = 2/3, where x(s) = s, so y is the same cubic in time
  function bezierOf(keys, i) {
    const a = keys[i], b = keys[i + 1]; if (!b) return null;
    const e = a.ease === undefined ? 'smooth' : a.ease;
    if (e === 'hold') return null;
    if (Array.isArray(e)) return e.slice();
    if (CLIP_EASES[e]) return CLIP_EASES[e].slice();
    if (e === 'linear') return [1 / 3, 1 / 3, 2 / 3, 2 / 3];
    const dv = b.v - a.v, hseg = b.t - a.t;
    if (Math.abs(dv) < 1e-9) return [1 / 3, 0, 2 / 3, 1];
    return [1 / 3, keyTangent(keys, i, seam()) * hseg / (3 * dv), 2 / 3, 1 - keyTangent(keys, i + 1, seam()) * hseg / (3 * dv)];
  }
  const r4 = x => Math.round(x * 10000) / 10000;
  function handlePoints(keys, i) {   // the out handle of key i and the in handle of key i + 1, in (t, v)
    const bz = bezierOf(keys, i); if (!bz) return null;
    const a = keys[i], b = keys[i + 1], hseg = b.t - a.t, dv = b.v - a.v;
    return { out: { t: a.t + bz[0] * hseg, v: a.v + bz[1] * dv }, in: { t: a.t + bz[2] * hseg, v: a.v + bz[3] * dv } };
  }
  // Slope (value per second) a handle gives at its key
  const slopeOut = (keys, i, bz) => { const a = keys[i], b = keys[i + 1]; return bz[0] > 1e-6 ? bz[1] * (b.v - a.v) / (bz[0] * (b.t - a.t)) : null; };
  const slopeIn = (keys, i, bz) => { const a = keys[i], b = keys[i + 1]; return bz[2] < 1 - 1e-6 ? (1 - bz[3]) * (b.v - a.v) / ((1 - bz[2]) * (b.t - a.t)) : null; };
  // Drag handle `which` ('out' of key i, or 'in' of key i + 1) of segment i to (t, v); with aligned handles, the key's other
  // handle takes the same slope
  function setHandle(keys, i, which, t, v) {
    const a = keys[i], b = keys[i + 1], hseg = b.t - a.t, dv = b.v - a.v;
    const bz = bezierOf(keys, i); if (!bz) return;
    const x = Math.min(1, Math.max(0, (t - a.t) / hseg)), y = Math.abs(dv) > 1e-9 ? (v - a.v) / dv : null;
    if (which === 'out') { bz[0] = r4(x); if (y !== null) bz[1] = r4(y); } else { bz[2] = r4(x); if (y !== null) bz[3] = r4(y); }
    a.ease = bz;
    if (!g.aligned) return;
    if (which === 'out' && i > 0) {   // key i's in handle: the end of segment i - 1
      const s = slopeOut(keys, i, bz), pb = bezierOf(keys, i - 1), p = keys[i - 1];
      if (s !== null && pb && Math.abs(a.v - p.v) > 1e-9) { pb[3] = r4(1 - s * (1 - pb[2]) * (a.t - p.t) / (a.v - p.v)); p.ease = pb; }
    }
    if (which === 'in' && i + 2 < keys.length) {   // key i + 1's out handle: the start of segment i + 1
      const s = slopeIn(keys, i, bz), nb = bezierOf(keys, i + 1), n = keys[i + 2];
      if (s !== null && nb && Math.abs(n.v - b.v) > 1e-9) { nb[1] = r4(s * nb[0] * (n.t - b.t) / (n.v - b.v)); b.ease = nb; }
    }
  }

  // ---------- Spikes: where the velocity jumps (at keys) or peaks far above the channel's usual speed ----------
  function findSpikes(rows) {
    const out = [];
    for (const r of rows) {
      const keys = keysOf(r); if (keys.length < 2) continue;
      const thr = r.kind === 'rot' ? 60 : r.kind === 'move' ? 0.25 : 0.4, d = 1 / 240;
      for (let i = 1; i < keys.length - 1; i++) {
        const t = keys[i].t;
        if (keys[i - 1].ease === 'hold' && Math.abs(keys[i].v - keys[i - 1].v) > 1e-9) { out.push({ r, t, kind: 'jump' }); continue; }
        if (keys[i].ease === 'hold') continue;
        const vl = (sampleKeys(keys, t, seam()) - sampleKeys(keys, t - d, seam())) / d, vr = (sampleKeys(keys, t + d, seam()) - sampleKeys(keys, t, seam())) / d;
        if (Math.abs(vr - vl) > Math.max(thr, 0.5 * Math.max(Math.abs(vl), Math.abs(vr)))) out.push({ r, t, kind: 'kink', dv: vr - vl });
      }
      const end = keys[keys.length - 1].t, n = Math.max(30, Math.round(end * 60)), sp = [];
      for (let j = 0; j <= n; j++) sp.push(Math.abs(derivative(keys, keys[0].t + (end - keys[0].t) * j / n)));
      const mean = sp.reduce((s, x) => s + x, 0) / sp.length;
      let best = -1;
      for (let j = 0; j <= n; j++) if (sp[j] > Math.max(thr * 4, mean * 4.5) && (best < 0 || sp[j] > sp[best])) best = j;
      if (best >= 0) out.push({ r, t: keys[0].t + (end - keys[0].t) * best / n, kind: 'peak' });
    }
    return out;
  }

  // ---------- Drawing ----------
  function resize() {
    const dpr = E.dpr;
    w = cv.clientWidth; hh = cv.clientHeight;
    cv.width = Math.max(1, Math.round(w * dpr)); cv.height = Math.max(1, Math.round(hh * dpr));
    if (!cv.hidden && w > 0) { if (!g.view) frameAll(); else draw(); }
  }
  function niceStep(span, px) { const raw = span / Math.max(1, px / 40), p = Math.pow(10, Math.floor(Math.log10(raw))), m = raw / p; return (m < 1.5 ? 1 : m < 3.5 ? 2 : m < 7.5 ? 5 : 10) * p; }
  function draw() {
    if (cv.offsetParent === null || !w) return;
    if (!g.view) { frameAll(); return; }
    const dpr = E.dpr, clip = E.clip, rows = visibleRows(), R = ranges();
    cx.setTransform(dpr, 0, 0, dpr, 0, 0); cx.clearRect(0, 0, w, hh);
    cx.fillStyle = css('--paper'); cx.fillRect(M.l, M.t, w - M.l - M.r, hh - M.t - M.b);
    cx.font = '11px ' + css('--f');
    // Loop range, past the end
    const lo = ui.loopIn, hi = ui.loopOut === null ? clip.duration : ui.loopOut;
    cx.fillStyle = 'rgba(194,86,46,0.07)'; cx.fillRect(X(lo), M.t, X(hi) - X(lo), hh - M.t - M.b);
    cx.fillStyle = 'rgba(180,55,42,0.08)'; cx.fillRect(X(clip.duration), M.t, w, hh - M.t - M.b);
    // Grid: frames (ruler on top) and values
    cx.strokeStyle = css('--rule'); cx.fillStyle = css('--ink-3'); cx.lineWidth = 1;
    const fps = (w - M.l - M.r) / ((g.view.t1 - g.view.t0) * FPS), every = fps > 14 ? 1 : fps > 5 ? 5 : fps > 1.5 ? 15 : 30;
    for (let f = Math.ceil(g.view.t0 * FPS / every) * every; f <= g.view.t1 * FPS; f += every) {
      const x = X(f / FPS), major = f % FPS === 0;
      cx.globalAlpha = major ? 0.9 : 0.4; cx.beginPath(); cx.moveTo(x, M.t); cx.lineTo(x, hh - M.b); cx.stroke(); cx.globalAlpha = 1;
      if (major || every >= 5 || f % 5 === 0) cx.fillText(major ? `${f / FPS}s` : `${f}`, x + 2, 13);
    }
    const vs = niceStep(g.view.v1 - g.view.v0, hh - M.t - M.b);
    for (let v = Math.ceil(g.view.v0 / vs) * vs; v <= g.view.v1; v += vs) {
      const y = Y(v); cx.globalAlpha = Math.abs(v) < vs / 2 ? 0.9 : 0.35; cx.beginPath(); cx.moveTo(M.l, y); cx.lineTo(w - M.r, y); cx.stroke(); cx.globalAlpha = 1;
      cx.fillText(g.norm ? (g.vel ? '' : v.toFixed(1)) : (Math.abs(vs) < 0.1 ? v.toFixed(2) : v.toFixed(0)), 4, y + 4);
    }
    cx.fillText(g.vel ? (g.norm ? '速度（各自）' : '速度 /秒') : g.norm ? '各自缩放' : '数值', 4, 13);
    // Curves
    const t0 = Math.max(g.view.t0, 0), t1 = Math.min(g.view.t1, Math.max(clip.duration, E.lastKeyTime(clip)) + 0.5);
    for (const r of rows) {
      const keys = keysOf(r), col = colorOf(r);
      cx.strokeStyle = col; cx.lineWidth = 1.8; cx.beginPath();
      const n = Math.max(2, Math.round((X(t1) - X(t0)) / 2));
      for (let j = 0; j <= n; j++) { const t = t0 + (t1 - t0) * j / n, y = Y(g.vel ? velN(r, keys, t, R) : toN(r, sampleKeys(keys, t, seam()), R)); j ? cx.lineTo(X(t), y) : cx.moveTo(X(t), y); }
      cx.stroke();
    }
    // Keys and, for selected keys, their handles
    for (const r of rows) {
      const keys = keysOf(r), col = colorOf(r);
      keys.forEach((k, i) => {
        const x = X(k.t), y = Y(g.vel ? velN(r, keys, k.t, R) : toN(r, k.v, R)), sel = ui.sel.has(k);
        if (sel && !g.vel) {
          for (const [seg, which] of [[i, 'out'], [i - 1, 'in']]) {
            if (seg < 0) continue;
            const hp = handlePoints(keys, seg); if (!hp) continue;
            const q = hp[which], qx = X(q.t), qy = Y(toN(r, q.v, R));
            cx.strokeStyle = css('--ink-3'); cx.lineWidth = 1; cx.beginPath(); cx.moveTo(x, y); cx.lineTo(qx, qy); cx.stroke();
            cx.fillStyle = css('--sheet'); cx.strokeStyle = css('--accent'); cx.lineWidth = 1.6; cx.beginPath(); cx.arc(qx, qy, E.COARSE ? 7 : 4.5, 0, Math.PI * 2); cx.fill(); cx.stroke();
          }
        }
        const s = E.COARSE ? 7 : 5;
        cx.fillStyle = sel ? css('--key-sel') : col; cx.strokeStyle = css('--sheet'); cx.lineWidth = 1.5;
        cx.beginPath(); cx.moveTo(x, y - s); cx.lineTo(x + s, y); cx.lineTo(x, y + s); cx.lineTo(x - s, y); cx.closePath(); cx.fill(); cx.stroke();
      });
    }
    // Spikes: red rings (and ticks along the bottom)
    g.spikes = findSpikes(rows);
    cx.strokeStyle = css('--bad'); cx.lineWidth = 2;
    for (const s of g.spikes) {
      const keys = keysOf(s.r), x = X(s.t), y = Y(g.vel ? velN(s.r, keys, s.t, R) : toN(s.r, sampleKeys(keys, s.t, seam()), R));
      cx.beginPath(); cx.arc(x, y, 9, 0, Math.PI * 2); cx.stroke();
      cx.beginPath(); cx.moveTo(x, hh - M.b); cx.lineTo(x, hh - M.b - 7); cx.stroke();
    }
    // The selection box with its scale grips
    const box = selBox(rows, R);
    if (box && !g.vel) {
      cx.strokeStyle = css('--accent'); cx.lineWidth = 1; cx.setLineDash([4, 3]); cx.strokeRect(box.x0, box.y0, box.x1 - box.x0, box.y1 - box.y0); cx.setLineDash([]);
      cx.fillStyle = css('--accent');
      for (const gp of grips(box)) cx.fillRect(gp.x - 4, gp.y - 4, 8, 8);
    }
    if (g.drag && g.drag.kind === 'marquee' && g.drag.m) { const m = g.drag.m; cx.fillStyle = 'rgba(52,73,138,0.10)'; cx.strokeStyle = css('--pen'); cx.fillRect(m.x0, m.y0, m.x1 - m.x0, m.y1 - m.y0); cx.strokeRect(m.x0, m.y0, m.x1 - m.x0, m.y1 - m.y0); }
    // Playhead and the ruler strip
    const px = X(ui.t);
    cx.strokeStyle = css('--accent'); cx.lineWidth = 1.5; cx.beginPath(); cx.moveTo(px, 0); cx.lineTo(px, hh); cx.stroke(); cx.lineWidth = 1;
    cx.strokeStyle = css('--rule'); cx.beginPath(); cx.moveTo(0, M.t - 0.5); cx.lineTo(w, M.t - 0.5); cx.stroke();
    if (!rows.length) { cx.fillStyle = css('--ink-3'); cx.font = '13px ' + css('--f'); cx.fillText('这个片段还没有关键帧。先在人物身上摆姿势，或在左边勾选通道。', M.l + 12, M.t + 28); }
    const sp = barEl.querySelector('.spk'); if (sp) sp.textContent = g.spikes.length ? `速度跳变 ${g.spikes.length} 处` : '速度平顺';
  }
  // Selected keys of visible channels, in screen space
  function selKeys(rows) { const out = []; for (const r of rows) keysOf(r).forEach((k, i) => { if (ui.sel.has(k)) out.push({ r, k, i, keys: keysOf(r) }); }); return out; }
  function selBox(rows, R) {
    const s = selKeys(rows); if (s.length < 2) return null;
    const xs = s.map(q => X(q.k.t)), ys = s.map(q => Y(toN(q.r, q.k.v, R)));
    const b = { x0: Math.min(...xs) - 10, x1: Math.max(...xs) + 10, y0: Math.min(...ys) - 10, y1: Math.max(...ys) + 10 };
    return b.x1 - b.x0 > 24 || b.y1 - b.y0 > 24 ? b : null;
  }
  const grips = b => [{ side: 'left', x: b.x0, y: (b.y0 + b.y1) / 2 }, { side: 'right', x: b.x1, y: (b.y0 + b.y1) / 2 }, { side: 'top', x: (b.x0 + b.x1) / 2, y: b.y0 }, { side: 'bottom', x: (b.x0 + b.x1) / 2, y: b.y1 }];

  // ---------- Editing ----------
  function hitTest(p) {
    const rows = visibleRows(), R = ranges();
    if (!g.vel) for (const q of selKeys(rows)) for (const [seg, which] of [[q.i, 'out'], [q.i - 1, 'in']]) {
      if (seg < 0) continue;
      const hp = handlePoints(q.keys, seg); if (!hp) continue;
      const pt = hp[which];
      if (Math.hypot(X(pt.t) - p.x, Y(toN(q.r, pt.v, R)) - p.y) < hit) return { kind: 'handle', keys: q.keys, seg, which, r: q.r };
    }
    let best = null, bd = hit;
    for (const r of rows) keysOf(r).forEach(k => { const d = Math.hypot(X(k.t) - p.x, Y(g.vel ? velN(r, keysOf(r), k.t, R) : toN(r, k.v, R)) - p.y); if (d < bd) { bd = d; best = { kind: 'key', k, r }; } });
    if (best) return best;
    const box = !g.vel && selBox(rows, R);
    if (box) for (const gp of grips(box)) if (Math.abs(gp.x - p.x) < hit && Math.abs(gp.y - p.y) < hit) return { kind: 'scale', side: gp.side, box };
    return null;
  }
  // Scale the selected keys of the visible channels: time about pivot tp by kt, values about each channel's pivot (plot units) by kv
  function scaleSel(orig, kt, tp, kv, np, R) {
    for (const o of orig) {
      if (kt !== null) o.k.t = Math.max(0, E.snap(tp + (o.t - tp) * kt));
      if (kv !== null) o.k.v = r4(fromN(o.r, np + (toN(o.r, o.v, R) - np) * kv, R));
    }
  }
  attachGestures(cv, {
    down(p, ev) {
      if (p.y < M.t) { E.pause(); E.seek(T(p.x)); g.drag = { kind: 'scrub' }; return; }
      const ht = hitTest(p), add = ev.shiftKey || ev.metaKey || ev.ctrlKey, R = ranges();
      g.frozen = R;
      if (ht && ht.kind === 'handle') { E.pause(); E.beginEdit(); g.drag = { ...ht, moved: false }; return; }
      if (ht && ht.kind === 'scale') {
        E.pause(); E.beginEdit();
        const orig = selKeys(visibleRows()).map(q => ({ ...q, t: q.k.t, v: q.k.v }));
        const ts = orig.map(o => o.t), ns = orig.map(o => toN(o.r, o.v, R));
        g.drag = { kind: 'scale', side: ht.side, orig, tmin: Math.min(...ts), tmax: Math.max(...ts), nmin: Math.min(...ns), nmax: Math.max(...ns), moved: false };
        return;
      }
      if (ht && ht.kind === 'key') {
        if (!add && !ui.sel.has(ht.k)) ui.sel.clear();
        if (add && ui.sel.has(ht.k)) ui.sel.delete(ht.k); else ui.sel.add(ht.k);
        if (ht.r.bone) ui.bone = ht.r.bone;
        ui.row = ht.r.path;
        E.pause(); E.beginEdit();
        const vis = new Set(visibleRows().map(r => pathId(r.path)));
        g.drag = { kind: 'keys', p0: p, orig: [...ui.sel].map(k => { const path = E.pathOfKey(k); const r = path && numericRows().find(x => pathId(x.path) === pathId(path)); return { k, t: k.t, v: k.v, r: r && vis.has(pathId(r.path)) ? r : null }; }), moved: false, shift: ev.shiftKey };
        E.drawTimeline(); E.refreshPanels(); draw();
        return;
      }
      g.drag = { kind: 'marquee', p0: p, add };
    },
    move(p, ev) {
      const d = g.drag; if (!d) return;
      const R = ranges();
      if (d.kind === 'scrub') { E.seek(T(p.x)); return; }
      if (d.kind === 'marquee') { d.m = { x0: Math.min(d.p0.x, p.x), x1: Math.max(d.p0.x, p.x), y0: Math.min(d.p0.y, p.y), y1: Math.max(d.p0.y, p.y) }; draw(); return; }
      if (d.kind === 'handle') { setHandle(d.keys, d.seg, d.which, T(p.x), fromN(d.r, N(p.y), R)); d.moved = true; after(); return; }
      if (d.kind === 'scale') {
        if (d.side === 'left' || d.side === 'right') {
          const piv = d.side === 'left' ? d.tmax : d.tmin, edge = d.side === 'left' ? d.tmin : d.tmax;
          if (Math.abs(edge - piv) < 1e-9) return;
          scaleSel(d.orig, Math.max(0.05, Math.min(6, (T(p.x) - piv) / (edge - piv))), piv, null, 0, R);
        } else {
          const piv = d.side === 'top' ? d.nmin : d.nmax, edge = d.side === 'top' ? d.nmax : d.nmin;
          if (Math.abs(edge - piv) < 1e-9) return;
          scaleSel(d.orig, null, 0, Math.max(-4, Math.min(4, (N(p.y) - piv) / (edge - piv))), piv, R);
        }
        d.moved = true; after(); return;
      }
      if (d.kind === 'keys') {
        let dx = p.x - d.p0.x, dy = p.y - d.p0.y;
        if (d.shift || ev.shiftKey) { if (Math.abs(dx) > Math.abs(dy)) dy = 0; else dx = 0; }
        const dt = E.snap(T(d.p0.x + dx) - T(d.p0.x)), dn = N(d.p0.y + dy) - N(d.p0.y);
        const lo = Math.min(...d.orig.map(o => o.t));
        const ddt = Math.max(-lo, dt);
        for (const o of d.orig) { o.k.t = E.snap(o.t + ddt); if (o.r && !g.vel) o.k.v = r4(fromN(o.r, toN(o.r, o.v, R) + dn, R)); }
        d.moved = true; after();
      }
    },
    up(p, ev, info) {
      const d = g.drag; g.drag = null;
      if (!d) return;
      if (d.kind === 'marquee') {
        if (!d.add) ui.sel.clear();
        if (d.m && info.moved) {
          const R = ranges();
          for (const r of visibleRows()) for (const k of keysOf(r)) { const x = X(k.t), y = Y(g.vel ? velN(r, keysOf(r), k.t, R) : toN(r, k.v, R)); if (x >= d.m.x0 && x <= d.m.x1 && y >= d.m.y0 && y <= d.m.y1) ui.sel.add(k); }
        }
        g.frozen = null; E.drawTimeline(); E.refreshPanels(); draw(); return;
      }
      g.frozen = null;
      if (d.kind === 'scrub') return;
      if (d.moved) { if (d.kind !== 'handle') E.resortTracks(new Set((d.orig || []).map(o => o.k))); if (d.kind === 'scale') E.extendToFit(); E.commit(); }
      else E.commit();
    },
    cancel() { const d = g.drag; g.drag = null; g.frozen = null; if (d && (d.kind === 'keys' || d.kind === 'scale' || d.kind === 'handle')) E.cancelEdit(); draw(); },
    longPress(p) {
      const ht = hitTest(p), at = clientOf(cv, p);
      if (ht && ht.kind === 'key' && !ui.sel.has(ht.k)) { ui.sel.clear(); ui.sel.add(ht.k); E.drawTimeline(); draw(); }
      const ease = n => ({ label: `缓动：${EASE_LABELS[n]}`, run: () => E.setEase([...ui.sel], n), disabled: !ui.sel.size });
      showMenu(at.x, at.y, [ease('smooth'), ease('linear'), ease('inOut'), ease('backIn'), ease('backOut'), ease('backInOut'), ease('hold'), '-',
        { label: g.aligned ? '把手分开（各调各的）' : '把手连起来', run: () => { g.aligned = !g.aligned; toolbar(); } },
        { label: '全部显示', run: frameAll }, { label: '删除选中的关键帧', run: E.deleteSelected, danger: true, disabled: !ui.sel.size }], ui.sel.size ? `${ui.sel.size} 个关键帧` : '曲线图');
    },
    twoStart(gs) { this.v0 = { ...g.view }; this.horiz = gs.dx0 >= gs.dy0; },
    two(gs) {
      const v = this.v0, k = gs.dist0 / Math.max(1, gs.dist);
      const tm = v.t0 + (gs.mid0.x - M.l) / (w - M.l - M.r) * (v.t1 - v.t0), nm = v.v1 - (gs.mid0.y - M.t) / (hh - M.t - M.b) * (v.v1 - v.v0);
      const ts = this.horiz ? (v.t1 - v.t0) * k : v.t1 - v.t0, ns = this.horiz ? v.v1 - v.v0 : (v.v1 - v.v0) * k;
      const fx = (gs.mid.x - M.l) / (w - M.l - M.r), fy = (gs.mid.y - M.t) / (hh - M.t - M.b);
      g.view = { t0: tm - fx * ts, t1: tm + (1 - fx) * ts, v1: nm + fy * ns, v0: nm - (1 - fy) * ns };
      draw();
    },
    wheel(ev, p) {
      const v = g.view;
      if (ev.ctrlKey || ev.altKey) {
        const k = Math.exp(ev.deltaY * 0.004), tm = T(p.x), nm = N(p.y);
        if (ev.altKey) { v.v0 = nm + (v.v0 - nm) * k; v.v1 = nm + (v.v1 - nm) * k; } else { v.t0 = tm + (v.t0 - tm) * k; v.t1 = tm + (v.t1 - tm) * k; }
      } else {
        const dt = ev.deltaX / (w - M.l - M.r) * (v.t1 - v.t0), dn = -ev.deltaY / (hh - M.t - M.b) * (v.v1 - v.v0);
        v.t0 += dt; v.t1 += dt; v.v0 += dn; v.v1 += dn;
      }
      draw();
    },
  });
  function after() { E.requestDraw(); E.drawTimeline(); draw(); }

  // ---------- Toolbar and channel list ----------
  function toolbar() {
    barEl.replaceChildren();
    const chip = (label, on, fn, title) => h('button', { type: 'button', 'aria-pressed': on === null ? null : String(!!on), title, onclick: fn }, label);
    const eases = ['smooth', 'linear', 'in', 'out', 'inOut', 'backIn', 'backOut', 'backInOut', 'hold'];
    barEl.append(h('span', { class: 'lbl' }, '缓动'), ...eases.map(n => chip(EASE_LABELS[n], null, () => E.setEase([...ui.sel], n), `选中的关键帧都改成「${EASE_LABELS[n]}」`)));
    barEl.append(h('span', { class: 'sep' }));
    barEl.append(chip('全部显示', null, frameAll, '所有曲线放进来 (F)'),
      chip('看速度', g.vel, () => { g.vel = !g.vel; toolbar(); frameAll(); }, '画速度（每秒变化多少）：尖峰和断点就是动作突然加快或停住的地方'),
      chip('各自缩放', g.norm, () => { g.norm = !g.norm; toolbar(); frameAll(); }, '每条曲线各占满高度（单位不同的通道放在一起看）'),
      chip('跟着选中', g.follow, () => { g.follow = !g.follow; if (!g.follow) g.vis = new Set(visibleRows().map(r => pathId(r.path))); toolbar(); channels(); draw(); }, '只看选中的骨头和关键帧的曲线'),
      chip('把手连着', g.aligned, () => { g.aligned = !g.aligned; toolbar(); }, '拖一边的小把手，另一边跟着转，曲线在关键帧上保持顺滑'));
    barEl.append(h('span', { class: 'sep' }));
    const kt = h('input', { type: 'number', step: 0.1, value: 1, min: 0.05, max: 6, title: '时间倍数', 'aria-label': '时间倍数' });
    const kv = h('input', { type: 'number', step: 0.1, value: 1, min: -4, max: 4, title: '数值倍数', 'aria-label': '数值倍数' });
    barEl.append(h('span', { class: 'lbl' }, '时间×'), kt, h('span', { class: 'lbl' }, '数值×'), kv,
      chip('缩放选中', null, () => scaleNumeric(+kt.value, +kv.value), '时间以第一个选中的帧为起点；数值以选中的帧的中间为准'),
      h('span', { class: 'lbl spk' }, ''));
  }
  function scaleNumeric(kt, kv) {
    const R = ranges(), orig = selKeys(visibleRows()).map(q => ({ ...q, t: q.k.t, v: q.k.v }));
    if (orig.length < 2) { E.toast('先选两个以上的关键帧（在曲线图里框选）'); return; }
    E.beginEdit();
    const tp = Math.min(...orig.map(o => o.t));
    // Values about each channel's own middle
    const byRow = new Map(); for (const o of orig) { const id = pathId(o.r.path); if (!byRow.has(id)) byRow.set(id, []); byRow.get(id).push(o); }
    for (const list of byRow.values()) {
      const ns = list.map(o => toN(o.r, o.v, R)), np = (Math.min(...ns) + Math.max(...ns)) / 2;
      scaleSel(list, kt !== 1 ? kt : null, tp, kv !== 1 ? kv : null, np, R);
    }
    E.resortTracks(new Set(orig.map(o => o.k))); E.extendToFit(); E.commit();
  }
  function channels() {
    chanEl.replaceChildren();
    const vis = new Set(visibleRows().map(r => pathId(r.path)));
    const rows = numericRows().filter(r => keysOf(r).length);
    if (!rows.length) { chanEl.append(h('div', { class: 'g' }, '还没有关键帧')); return; }
    for (const part of BODY_PARTS) {
      const list = rows.filter(r => r.part === part.id); if (!list.length) continue;
      chanEl.append(h('div', { class: 'g' }, part.label));
      for (const r of list) {
        const id = pathId(r.path), cb = h('input', { type: 'checkbox', checked: vis.has(id) });
        cb.addEventListener('change', () => { if (g.follow) { g.follow = false; g.vis = new Set(vis); toolbar(); } if (cb.checked) g.vis.add(id); else g.vis.delete(id); frameAll(); channels(); });
        chanEl.append(h('label', {}, cb, h('span', { class: 'sw', style: `background:${colorOf(r)}` }), r.label));
      }
    }
  }
  function refresh() {
    if (cv.offsetParent === null) return;
    channels();
    if (g.clipName !== E.clip.name) { g.clipName = E.clip.name; frameAll(); } else draw();
  }
  toolbar();
  return {
    resize, draw, refresh, frameAll,
    followSelection() { if (g.follow && cv.offsetParent !== null) { channels(); frameAll(); } },
    get state() { return g; },
    visible: () => visibleRows().map(r => pathId(r.path)),
    // For the checks: screen positions of a key and of its handles, in the canvas's CSS px
    keyXY(path, i) { const r = numericRows().find(x => pathId(x.path) === pathId(path)), R = ranges(), k = keysOf(r)[i]; return { x: X(k.t), y: Y(toN(r, k.v, R)) }; },
    handleXY(path, seg, which) { const r = numericRows().find(x => pathId(x.path) === pathId(path)), R = ranges(), hp = handlePoints(keysOf(r), seg)[which]; return { x: X(hp.t), y: Y(toN(r, hp.v, R)) }; },
    bezierOf, spikes: () => g.spikes.map(s => ({ path: pathId(s.r.path), t: s.t, kind: s.kind })),
    set: o => { Object.assign(g, o); toolbar(); frameAll(); },
  };
}
