// A Chromium page with the lab's rig and renderer (lab/rig.js, lab/figure-gl.js) and the art as lab/build.py embeds it, for render
// checks and stills from Node. Build-time tool: Playwright with Chromium (preinstalled in the cloud sessions).
//   const page = await openRigPage(browser, { w: 900, h: 1300 });
//   const px = await page.evaluate(spec => window.__rig.render(spec), { parts: 'v2', P: {...}, view: { scale: 240, ox: 450, oy: 1250 } });
// render(spec): spec.parts ('v1' or 'v2'), spec.skin ('mesh' or 'rigid'), spec.P (channels; the still stand's on level ground where
// absent), spec.J
// (joints instead of P), spec.order (names drawn, back to front; default the rig's), spec.swaps, spec.view { scale: device px per
// rig unit, ox, oy: the screen position of the rig's origin }, spec.png (return a PNG data URL too). Returns { w, h, alpha } with
// alpha a plain array (0..255, rows top to bottom) and joints in screen px. renderClip({ clip, t, parts, view, png }): a clip's pose
// at time t (the player's static evaluation) with its swaps and draw order.
'use strict';
const fs = require('fs'), path = require('path');
const { loadArt, ROOT } = require('./load_art.js');

function labScript(name) {
  const text = fs.readFileSync(path.join(ROOT, 'lab', name), 'utf8'), cut = text.indexOf("if (typeof module !== 'undefined')");
  return cut < 0 ? text : text.slice(0, cut);
}

async function openRigPage(browser, opts) {
  const o = Object.assign({ w: 900, h: 1300 }, opts || {});
  const page = await browser.newPage({ viewport: { width: o.w, height: o.h }, deviceScaleFactor: 1 });
  await page.setContent(`<!doctype html><html><body style="margin:0;background:transparent"><canvas id="c" width="${o.w}" height="${o.h}"></canvas></body></html>`);
  const ART = loadArt({ src: 'data' }), WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
  await page.addScriptTag({ content: `${labScript('rig.js')}\n${labScript('figure-gl.js')}\nwindow.__lab = { createRig, createActionPlayer, createFigureGL, orderParts };` });
  await page.evaluate(([ART, WALKS]) => {
    const canvas = document.getElementById('c');
    const cache = {};
    const setup = (parts, skin) => {
      const key = `${parts}:${skin}`;
      if (!cache[key]) {
        const rig = createRig(ART, WALKS, { parts, skin, posture: 'standing', walk: WALKS.chosen });
        rig.setSlope(0);   // the still stand on level ground (createRig starts on its 5° slope, which leans the stand 1.5°)
        const c = document.createElement('canvas'); c.width = canvas.width; c.height = canvas.height;
        cache[key] = { rig, c, fig: createFigureGL(c, ART, rig.meshes, { preserve: true }) };
      }
      return cache[key];
    };
    window.__rig = {
      ART, WALKS,
      ready() { return Object.values(cache).every(x => x.fig.ready()); },
      prepare(list) { for (const [p, s] of list) setup(p, s); },
      // A clip's pose at time t (the player's static evaluation, the editor's) drawn with its swaps and draw order:
      // spec.clip (a clip object), spec.t, spec.parts, spec.view, spec.png
      renderClip(spec) {
        const parts = spec.parts || 'v1', player = createActionPlayer(ART, WALKS, { clips: {}, parts, slope: spec.clip.stage ? spec.clip.stage.slope || 0 : 0 });
        const o = player.evalStatic(spec.clip, spec.t), { rig } = setup(parts, 'mesh');
        return this.render({ ...spec, J: o.J, swaps: o.swaps, order: o.order ? rig.orderFor(o.order) : null });
      },
      render(spec) {
        const { rig, c, fig } = setup(spec.parts || 'v1', spec.skin || 'mesh'), K = rig.kin;
        let J = spec.J;
        if (!J) { const base = K.decompose(rig.solve('standing', 0, true), 0); J = K.fk(Object.assign(base, spec.P || {})); K.scarf(J, J.chestF, 0, false, { tail: { x: 0, v: 0 }, lastChest: null, chestVel: { x: 0, y: 0 }, chestAcc: { x: 0, y: 0 } }, 0); }
        const B = rig.pose(J), v = spec.view;
        fig.draw(v.scale, v.ox, v.oy, spec.mode || 0, null, { swaps: spec.swaps || {}, order: spec.order || null, bones: B });
        const gl = fig.gl, w = c.width, h = c.height, buf = new Uint8Array(w * h * 4);
        gl.readPixels(0, 0, w, h, gl.RGBA, gl.UNSIGNED_BYTE, buf);
        const alpha = new Array(w * h);
        for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) alpha[y * w + x] = buf[((h - 1 - y) * w + x) * 4 + 3];
        const sc = p => ({ x: v.ox + p.x * v.scale, y: v.oy - p.y * v.scale });
        const out = { w, h, alpha, joints: { hip: sc(J.hip), waist: sc(J.spineMid), neck: sc(J.neck), head: sc(J.head) } };
        if (spec.png) out.png = c.toDataURL('image/png');
        return out;
      },
    };
  }, [ART, WALKS]);
  return page;
}
module.exports = { openRigPage, labScript };
