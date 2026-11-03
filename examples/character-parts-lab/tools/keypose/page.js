// The keypose tools' picture page, browser side (tools/keypose.js loads it into Chromium after lab/rig.js and lab/figure-gl.js): a
// sketch beside her figure fitted to it, the rig alone and the rig with the fitted deformation, and the same close up around the
// deformed parts. Text: English for agents, a Chinese line for Roger.
//   installKeyposePage(ART, WALKS); window.__keypose.sheet(spec) -> PNG data URL
/* global createActionPlayer, createFigureGL */
'use strict';
function installKeyposePage(ART, WALKS) {
  const player = createActionPlayer(ART, WALKS, { clips: {}, parts: 'v2' }), rig = player.rig;
  const gc = document.createElement('canvas'); gc.width = 8; gc.height = 8;
  const fig = createFigureGL(gc, ART, rig.meshes, { preserve: true });
  const PAPER = '#F8F4EA', INK = '#262C38', INK2 = '#5B6170', FONT = '"WenQuanYi Zen Hei", sans-serif';
  const load = src => new Promise((res, rej) => { const i = new Image(); i.onload = () => res(i); i.onerror = rej; i.src = src; });
  const text = (g, s, x, y, o) => { o = o || {}; g.font = `${o.weight || 500} ${o.size || 14}px ${FONT}`; g.fillStyle = o.color || INK; g.textAlign = o.align || 'left'; g.fillText(s, x, y); };
  // One panel at the sketch's own size: the sketch faint, her figure over it, the sketch's lines on top; dots: outline points
  function panel(sketch, inkImg, spec, deform, dots, color) {
    const c = document.createElement('canvas'); c.width = spec.w; c.height = spec.h;
    const g = c.getContext('2d');
    g.fillStyle = '#fff'; g.fillRect(0, 0, spec.w, spec.h);
    if (spec.figure === false) { g.drawImage(sketch, 0, 0); return c; }
    g.globalAlpha = 0.35; g.drawImage(sketch, 0, 0); g.globalAlpha = 1;
    if (gc.width !== spec.w || gc.height !== spec.h) { gc.width = spec.w; gc.height = spec.h; }
    const B = rig.pose(spec.J, deform);
    fig.draw(spec.view.s, spec.view.ox, spec.view.oy, 0, null, { swaps: spec.swaps || {}, order: spec.order ? rig.orderFor(spec.order) : null, bones: B });
    // (the view's turn, about the figure's origin: figure.js's view.rot)
    g.save(); g.globalAlpha = 0.8; g.translate(spec.view.ox, spec.view.oy); g.rotate(spec.view.rot || 0); g.translate(-spec.view.ox, -spec.view.oy); g.drawImage(gc, 0, 0); g.restore();
    g.drawImage(inkImg, 0, 0);
    if (dots) { g.fillStyle = color; for (const [x, y] of dots) { g.beginPath(); g.arc(x, y, Math.max(1.2, spec.w / 600), 0, 7); g.fill(); } }
    return c;
  }
  async function sheet(spec) {
    const sketch = await load(spec.sketch), inkImg = await load(spec.ink);
    while (!fig.ready()) await new Promise(r => setTimeout(r, 20));
    const A = panel(sketch, inkImg, Object.assign({}, spec, { figure: false })), B = panel(sketch, inkImg, spec, null, spec.before, '#D2342A'), C = panel(sketch, inkImg, spec, spec.deform, spec.after, '#2E7D6B');
    const PW = spec.panelW || 400, k = PW / spec.w, PH = Math.round(spec.h * k), pad = 16, top = 64;
    const [zx0, zy0, zx1, zy1] = spec.zoom, ZW = PW, zk = ZW / (zx1 - zx0), ZH = Math.round((zy1 - zy0) * zk);
    const out = document.createElement('canvas'); out.width = 3 * PW + 4 * pad; out.height = top + PH + 34 + ZH + 40 + pad;
    const g = out.getContext('2d');
    g.fillStyle = PAPER; g.fillRect(0, 0, out.width, out.height);
    text(g, spec.title || 'key pose from a sketch', pad, 26, { size: 18, weight: 600 });
    text(g, spec.subtitle || '', pad, 48, { size: 13, color: INK2 });
    const labels = spec.labels || ['the sketch (levelled, as the fit reads it)', 'her figure, the rig alone', 'the rig + the fitted deformation'];
    [A, B, C].forEach((cv, i) => {
      const x = pad + i * (PW + pad);
      g.drawImage(cv, x, top, PW, PH);
      g.strokeStyle = '#DED5BF'; g.strokeRect(x + 0.5, top + 0.5, PW - 1, PH - 1);
      text(g, labels[i], x, top + PH + 20, { size: 13 });
      // close up
      g.drawImage(cv, zx0, zy0, zx1 - zx0, zy1 - zy0, x, top + PH + 34, ZW, ZH);
      g.strokeRect(x + 0.5, top + PH + 34.5, ZW - 1, ZH - 1);
      if (spec.zoomLabels) text(g, spec.zoomLabels[i], x, top + PH + 34 + ZH + 20, { size: 13, color: INK2 });
    });
    return out.toDataURL('image/png');
  }
  window.__keypose = { ready: () => fig.ready(), sheet };
}
