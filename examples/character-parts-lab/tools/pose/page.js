// The pose tools' page, browser side (tools/pose/render.js loads it into Chromium after lab/rig.js and lab/figure-gl.js): poses drawn
// with each character's own art on paper, contact sheets, a drawing with a labelled grid, and a fitted figure over a drawing. Text on
// the pictures: the poses' Chinese titles for Roger, names and numbers in English for agents.
//   installPosePage([{ id, ART }], WALKS); window.__pose.sheet({ ... }) -> PNG data URL
/* global createRig, createFigureGL, swapsFor */
'use strict';
function installPosePage(chars, WALKS) {
  const PAPER = '#F8F4EA', INK = '#262C38', INK2 = '#5B6170', RULE = '#DED5BF', GROUND = 'rgba(58,44,38,0.8)', SEAT = 'rgba(150,140,126,0.7)';
  const NEAR = '#2F5AA8', FAR = '#8A4BB0', BODY = '#C2562E', MARK = '#D2342A', FONT = '"WenQuanYi Zen Hei", sans-serif';
  const C = {};
  for (const c of chars) {
    const rig = createRig(c.ART, WALKS, { parts: 'v2', posture: 'standing', walk: WALKS.chosen, breath: false, secondary: false });
    rig.setSlope(0);
    const gc = document.createElement('canvas'); gc.width = 8; gc.height = 8;
    C[c.id] = { rig, K: rig.kin, gc, fig: createFigureGL(gc, c.ART, rig.meshes, { preserve: true }) };
  }
  const ch = id => C[id || Object.keys(C)[0]] || (() => { throw new Error(`no character ${id}`); })();
  function jointsOf(c, P) {
    const J = c.K.fk(Object.assign({ 'root.x': 0, 'root.y': 0 }, P));
    c.K.scarf(J, J.chestF, 0, false, { tail: { x: 0, v: 0 }, lastChest: null, chestVel: { x: 0, y: 0 }, chestAcc: { x: 0, y: 0 } }, 0);
    return J;
  }
  // The figure's extent from its skinned parts (their boxes, so a little generous), and the seat's
  function boundsOf(c, J, seat) {
    c.rig.pose(J);
    let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
    for (const m of c.rig.meshes) for (let k = 0; k < m.n; k++) { const x = m.pos[2 * k], y = m.pos[2 * k + 1]; x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
    if (seat) { x0 = Math.min(x0, seat.x - seat.depth); x1 = Math.max(x1, seat.x + 0.1); }
    return { x0, x1, y0: Math.min(0, y0), y1 };
  }
  // The figure of a pose into a 2D context: view { s: px per unit, ox, oy: the context's px of the rig's origin }
  function figure(g, c, J, view, o) {
    const W = g.canvas.width, H = g.canvas.height;
    if (c.gc.width !== W || c.gc.height !== H) { c.gc.width = W; c.gc.height = H; }
    const B = c.rig.pose(J);
    const sw = o.swaps ? swapsFor(o.swaps, 'v2') : {};
    c.fig.draw(view.s, view.ox, view.oy, o.mode || 0, o.ink || null, { swaps: sw, order: o.order ? c.rig.orderFor(o.order) : null, bones: B, alpha: 1 });
    g.save(); g.globalAlpha = o.alpha === undefined ? 1 : o.alpha; g.drawImage(c.gc, 0, 0); g.restore();
  }
  function ground(g, view, x0, x1, slope) {
    const tan = Math.tan((slope || 0) * Math.PI / 180), sy = wx => view.oy - wx * tan * view.s, wx = sx => (sx - view.ox) / view.s;
    g.strokeStyle = GROUND; g.lineWidth = 1.4; g.beginPath(); g.moveTo(x0, sy(wx(x0))); g.lineTo(x1, sy(wx(x1))); g.stroke();
  }
  function seatShape(g, view, seat, slope) {
    const tan = Math.tan((slope || 0) * Math.PI / 180), gy = x => view.oy - x * tan * view.s, sx = x => view.ox + x * view.s;
    const a = seat.x - seat.depth, b = seat.x, top = gy(b) - seat.height * view.s;
    g.fillStyle = SEAT; g.strokeStyle = 'rgba(58,44,38,0.55)'; g.lineWidth = 1;
    g.beginPath(); g.moveTo(sx(a), gy(a)); g.lineTo(sx(a) + 3, top + 3); g.quadraticCurveTo(sx(a) + 6, top, sx(a) + 12, top);
    g.lineTo(sx(b) - 10, top); g.quadraticCurveTo(sx(b) - 3, top, sx(b) - 2, top + 5); g.lineTo(sx(b), gy(b)); g.closePath(); g.fill(); g.stroke();
  }
  const text = (g, s, x, y, o) => { o = o || {}; g.font = `${o.weight || 500} ${o.size || 13}px ${FONT}`; g.fillStyle = o.color || INK; g.textAlign = o.align || 'left'; g.textBaseline = o.base || 'alphabetic'; g.fillText(s, x, y); };
  const BONES = J => [[J.hip, J.spineMid, BODY], [J.spineMid, J.neck, BODY], [J.neck, J.headBase, BODY], [J.headBase, J.head, BODY],
    ...[0, 1].flatMap(i => [[J.arm[i].shoulder, J.arm[i].elbow, i ? FAR : NEAR], [J.arm[i].elbow, J.arm[i].wrist, i ? FAR : NEAR], [J.arm[i].wrist, J.arm[i].hand, i ? FAR : NEAR],
      [J.hip, J.leg[i].knee, i ? FAR : NEAR], [J.leg[i].knee, J.leg[i].ankle, i ? FAR : NEAR]])];
  function skeleton(g, J, view, o) {
    const S = p => ({ x: view.ox + p.x * view.s, y: view.oy - p.y * view.s });
    g.save(); g.lineCap = 'round'; g.globalAlpha = (o && o.alpha) || 0.9;
    for (const [a, b, col] of BONES(J)) { const A = S(a), B = S(b); g.strokeStyle = col; g.lineWidth = (o && o.width) || 2.5; g.beginPath(); g.moveTo(A.x, A.y); g.lineTo(B.x, B.y); g.stroke(); }
    for (const p of [J.hip, J.spineMid, J.neck, J.headBase, ...J.arm.flatMap(a => [a.shoulder, a.elbow, a.wrist]), ...J.leg.flatMap(l => [l.knee, l.ankle])]) { const A = S(p); g.fillStyle = '#fff'; g.beginPath(); g.arc(A.x, A.y, 3, 0, 7); g.fill(); g.strokeStyle = INK; g.lineWidth = 1; g.stroke(); }
    g.restore();
  }
  // One cell: the pose on paper, its ground (and seat), the title and name; flags as small marks in the corner
  function cell(g, x, y, w, h, it, sheet) {
    const c = ch(it.char), J = jointsOf(c, it.P), s = sheet.scale, labelH = sheet.labelH;
    g.save(); g.beginPath(); g.rect(x, y, w, h); g.clip();
    g.fillStyle = PAPER; g.fillRect(x, y, w, h);
    const bd = boundsOf(c, J, it.seat), cx = (bd.x0 + bd.x1) / 2;
    const ox = x + w / 2 - cx * s, oy = y + h - labelH - 10 + (it.lift || 0);
    const off = document.createElement('canvas'); off.width = w; off.height = h - labelH; const og = off.getContext('2d');
    const v = { s, ox: ox - x, oy: oy - y };
    if (it.seat) seatShape(og, v, it.seat, it.slope);
    ground(og, v, 0, w, it.slope);
    // A cane the art does not have yet: a dashed grey stand-in from the near hand to the ground, behind the figure
    if ((it.props || []).includes('cane')) {
      const w = J.arm[0].wrist, h = J.arm[0].hand, top = { x: w.x + (h.x - w.x) * 0.9, y: w.y + (h.y - w.y) * 0.9 }, tan = Math.tan((it.slope || 0) * Math.PI / 180);
      og.save(); og.strokeStyle = 'rgba(120,96,70,0.75)'; og.lineWidth = Math.max(2, s * 0.07); og.setLineDash([6, 4]); og.lineCap = 'round';
      og.beginPath(); og.moveTo(v.ox + top.x * s, v.oy - top.y * s); og.lineTo(v.ox + (top.x + 0.06) * s, v.oy - (top.x + 0.06) * tan * s); og.stroke(); og.restore();
    }
    figure(og, c, J, v, it);
    if (sheet.skeleton || it.skeleton) skeleton(og, J, v, { alpha: 0.75, width: 1.6 });
    g.drawImage(off, x, y);
    g.fillStyle = PAPER; g.fillRect(x, y + h - labelH, w, labelH);
    text(g, it.title || it.name, x + w / 2, y + h - labelH + 19, { size: 16, weight: 700, align: 'center', color: '#34498A' });
    text(g, it.name, x + w / 2, y + h - labelH + 36, { size: 11.5, align: 'center', color: INK2 });
    const flags = it.flags || [];
    flags.forEach((f, k) => { g.fillStyle = f.color || '#B5651D'; g.font = `600 11px ${FONT}`; g.textAlign = 'right'; g.fillText(f.text, x + w - 6, y + 15 + k * 14); });
    g.restore();
    g.strokeStyle = RULE; g.lineWidth = 1; g.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
  }
  function sheet(spec) {
    const items = spec.items, cols = spec.cols || Math.min(6, items.length), cw = spec.cellW || 230, chh = spec.cellH || 300, head = spec.title ? 46 : 0;
    const rows = Math.ceil(items.length / cols), gap = 8;
    const cv = document.createElement('canvas'); cv.width = cols * cw + (cols + 1) * gap; cv.height = head + rows * chh + (rows + 1) * gap;
    const g = cv.getContext('2d');
    g.fillStyle = '#F2EBDA'; g.fillRect(0, 0, cv.width, cv.height);
    if (spec.title) { text(g, spec.title, gap + 4, 30, { size: 22, weight: 700 }); if (spec.subtitle) text(g, spec.subtitle, cv.width - gap - 4, 30, { size: 13, align: 'right', color: INK2 }); }
    // One scale for the sheet, so sizes compare: the asked one, or smaller where the widest or tallest pose would not fit its cell
    let scale = spec.scale || 44;
    for (const it of items) { const c = ch(it.char), b = boundsOf(c, jointsOf(c, it.P), it.seat); scale = Math.min(scale, (cw - 16) / (b.x1 - b.x0), (chh - 44 - 18) / (b.y1 - b.y0)); }
    const sh = { scale, labelH: 44, skeleton: !!spec.skeleton };
    items.forEach((it, k) => cell(g, gap + (k % cols) * (cw + gap), head + gap + Math.floor(k / cols) * (chh + gap), cw, chh, it, sh));
    return cv.toDataURL('image/png');
  }
  // One pose, large: { char, P, swaps, order, seat, slope, w, h, scale, skeleton, title, name }
  function single(spec) {
    return sheet({ items: [spec], cols: 1, cellW: spec.w || 420, cellH: spec.h || 520, scale: spec.scale || 80, skeleton: spec.skeleton });
  }
  const loadImage = src => new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = src; });
  // A drawing with a labelled grid in its own pixel coordinates (x right, y down), zoomed so small drawings stay readable
  async function grid(spec) {
    const img = await loadImage(spec.image), z = spec.zoom || Math.max(1, Math.min(3, 1400 / Math.max(img.width, img.height)));
    const step = spec.step || (Math.max(img.width, img.height) > 1200 ? 50 : Math.max(img.width, img.height) > 500 ? 25 : 10), major = spec.major || step * 4;
    const pad = 44, cv = document.createElement('canvas'); cv.width = Math.round(img.width * z) + pad * 2; cv.height = Math.round(img.height * z) + pad * 2;
    const g = cv.getContext('2d');
    g.fillStyle = '#fff'; g.fillRect(0, 0, cv.width, cv.height);
    g.drawImage(img, pad, pad, img.width * z, img.height * z);
    g.save(); g.globalAlpha = 0.55;
    for (let x = 0; x <= img.width; x += step) { g.strokeStyle = x % major ? 'rgba(0,150,200,0.45)' : 'rgba(220,0,120,0.85)'; g.lineWidth = x % major ? 0.6 : 1.1; g.beginPath(); g.moveTo(pad + x * z, pad); g.lineTo(pad + x * z, pad + img.height * z); g.stroke(); }
    for (let y = 0; y <= img.height; y += step) { g.strokeStyle = y % major ? 'rgba(0,150,200,0.45)' : 'rgba(220,0,120,0.85)'; g.lineWidth = y % major ? 0.6 : 1.1; g.beginPath(); g.moveTo(pad, pad + y * z); g.lineTo(pad + img.width * z, pad + y * z); g.stroke(); }
    g.restore();
    for (let x = 0; x <= img.width; x += major) { text(g, String(x), pad + x * z, pad - 8, { size: 13, weight: 700, align: 'center', color: '#B0005E' }); text(g, String(x), pad + x * z, cv.height - pad + 18, { size: 13, weight: 700, align: 'center', color: '#B0005E' }); }
    for (let y = 0; y <= img.height; y += major) { text(g, String(y), pad - 6, pad + y * z + 4, { size: 13, weight: 700, align: 'right', color: '#B0005E' }); text(g, String(y), cv.width - pad + 6, pad + y * z + 4, { size: 13, weight: 700, color: '#B0005E' }); }
    // Marked points, if any (an earlier fit's landmarks)
    for (const [k, p] of Object.entries(spec.points || {})) { const X = pad + p[0] * z, Y = pad + p[1] * z; g.strokeStyle = MARK; g.lineWidth = 2; g.beginPath(); g.moveTo(X - 6, Y); g.lineTo(X + 6, Y); g.moveTo(X, Y - 6); g.lineTo(X, Y + 6); g.stroke(); text(g, k, X + 7, Y - 5, { size: 11, color: MARK, weight: 700 }); }
    text(g, `grid every ${step} px, labels every ${major} px (image px, x right, y down)`, pad, cv.height - 10, { size: 12, color: INK2 });
    return { url: cv.toDataURL('image/png'), width: img.width, height: img.height, step, major, zoom: z };
  }
  // The fitted figure over the drawing: { image, char, P, scale (px per unit), origin: { x, y } (image px of the rig's origin), points:
  // { name: [x, y] } marked, model: { name: { x, y } } (rig units), alpha, swaps, order, side: true for the drawing and the fit side by side }
  async function overlay(spec) {
    const img = await loadImage(spec.image), c = ch(spec.char), J = jointsOf(c, spec.P);
    const z = spec.zoom || Math.max(1, Math.min(2.5, 1100 / Math.max(img.width, img.height)));
    const W = Math.round(img.width * z), H = Math.round(img.height * z), cols = spec.side ? 2 : 1;
    const cv = document.createElement('canvas'); cv.width = W * cols + (cols - 1) * 10; cv.height = H + 30;
    const g = cv.getContext('2d');
    g.fillStyle = '#fff'; g.fillRect(0, 0, cv.width, cv.height);
    const view = { s: spec.scale * z, ox: spec.origin.x * z, oy: spec.origin.y * z };
    const panel = (dx, withFigure) => {
      const off = document.createElement('canvas'); off.width = W; off.height = H; const og = off.getContext('2d');
      og.drawImage(img, 0, 0, W, H);
      if (withFigure) {
        og.fillStyle = 'rgba(255,255,255,0.35)'; og.fillRect(0, 0, W, H);
        ground(og, view, 0, W, spec.slope);
        figure(og, c, J, view, { swaps: spec.swaps, order: spec.order, alpha: spec.alpha === undefined ? 0.6 : spec.alpha });
        skeleton(og, J, view, { alpha: 0.95, width: 2.2 });
        for (const [k, p] of Object.entries(spec.points || {})) {
          const X = p[0] * z, Y = p[1] * z, m = spec.model && spec.model[k === 'hip_near' || k === 'hip_far' ? 'hip' : k];
          if (m) { const MX = view.ox + m.x * view.s, MY = view.oy - m.y * view.s; og.strokeStyle = 'rgba(210,52,42,0.9)'; og.lineWidth = 1.2; og.beginPath(); og.moveTo(X, Y); og.lineTo(MX, MY); og.stroke(); }
          og.strokeStyle = MARK; og.lineWidth = 2; og.beginPath(); og.moveTo(X - 5, Y - 5); og.lineTo(X + 5, Y + 5); og.moveTo(X + 5, Y - 5); og.lineTo(X - 5, Y + 5); og.stroke();
        }
      }
      g.drawImage(off, dx, 0);
    };
    if (spec.side) { panel(0, false); panel(W + 10, true); } else panel(0, true);
    text(g, spec.caption || 'fit: the figure at 60 %, its skeleton (near blue, far purple), marked points as red crosses joined to the model\'s', 6, H + 20, { size: 12, color: INK2 });
    return cv.toDataURL('image/png');
  }
  window.__pose = { ready: () => Object.values(C).every(c => c.fig.ready()), sheet, single, grid, overlay,
    joints: (id, P) => { const J = jointsOf(ch(id), P); return { hip: J.hip, head: J.head }; } };
}
