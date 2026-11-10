// The keypose tools' figure (tools/keypose.js): her parts as the action player draws them (rig v2 slots, the player's final rig),
// placed on an image, with what a fit to a sketch needs: each painted part's outline in rest PSD px bound to its mesh, the figure's
// coverage per pixel (which part is on top, in draw order, by her own alpha), the parts' visible outlines, and the local map from a
// rest offset (PSD px) to image px at each vertex. Pure Node, deterministic.
//   const F = createFigure();                      // the reference figure (art/), the walks
//   const v = { s: 150, ox: 400, oy: 900, rot: 0 };   // image px per rig unit; image px of the rig's origin (y down on the image);
//                                                     // rot (optional, radians): the figure turned about its origin, clockwise on the image
//   const pose = F.pose(J, { view: v, deform, swaps, order });   // posed meshes in image px, the drawn meshes back to front
//   const lab = F.labels(pose, w, h);              // Int16Array: index into pose.drawn of the part on top, -1 none
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..', '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const { readPNG } = require('../pose/png.js');
const { loadArt } = require('../load_art.js');

const U = 240;
// Parts drawn as one surface: a line between two of them is a seam, not a line an illustrator draws (the sleeve across the elbow, the
// sweater across the waist, the trouser leg across the knee, the face and its features)
const GROUPS = { uarm_far: 'sleeve_far', farm_far: 'sleeve_far', uarm_near: 'sleeve_near', farm_near: 'sleeve_near', shoulder_near: 'sleeve_near',
  pelvis: 'sweater', chest: 'sweater', torso: 'sweater', thigh_far: 'leg_far', shin_far: 'leg_far', thigh_near: 'leg_near', shin_near: 'leg_near',
  shoe_far: 'shoe_far', toe_far: 'shoe_far', shoe_near: 'shoe_near', toe_near: 'shoe_near', face: 'face', eye: 'face', mouth: 'face', eye_hi: 'face',
  features: 'face', hair: 'hair', hair_tuft_back: 'hair', hair_tuft_front: 'hair', scarf_collar: 'scarf', scarf_tail: 'scarf' };
const groupOf = name => GROUPS[name] || name;

function createFigure(opts) {
  const o = Object.assign({ character: null }, opts || {});
  const ART = o.ART || loadArt(o.character ? { character: o.character } : {});
  const artDir = o.artDir || path.join(ROOT, 'art');
  const WALKS = o.WALKS || JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
  // The player's final rig (its options: rig v2 slots, hair bending, limb flex 0.8), and a player for frames of clips. The scarf's tail
  // as she painted it (springs.scarf.gravity 0): a sketch is fitted for its pose, and the app's tail, hanging down the back since
  // 9 November 2026 (lab/rig.js, scarf), would hide the far arm raised behind the neck from the fit
  const player = R.createActionPlayer(ART, WALKS, Object.assign({ clips: o.clips || {}, parts: 'v2', seed: 1, springs: { scarf: { gravity: 0 } } }, o.player || {}));
  const rig = player.rig, K = rig.kin, scarfCfg = player.springs().scarf;
  // Every mesh by slot and attachment, and its image's alpha (a key in ART.images, or a first-PSD part)
  const imgCache = {};
  function alphaOf(key) {
    if (imgCache[key]) return imgCache[key];
    const im = ART.images[key] || ART.parts[key];
    if (!im) throw new Error(`no image "${key}"`);
    const file = path.join(artDir, ART.images[key] && ART.images[key].standIn ? 'standins' : '', `${key}.png`);
    const p = readPNG(fs.readFileSync(file)), a = new Uint8Array(p.width * p.height);
    for (let i = 0; i < a.length; i++) a[i] = p.rgba[4 * i + 3];
    return (imgCache[key] = { w: p.width, h: p.height, a, bbox: im.bbox });
  }
  const slots = rig.meshes.map(m => m.name);
  const meshOf = (slot, att) => {
    const m = rig.meshes.find(x => x.name === slot);
    if (!m) return null;
    if (att && att !== 'none' && m.attachments && m.attachments[att]) return m.attachments[att];
    return m;
  };
  // A mesh's grid (rows of nx + 1 vertices), from its rest points
  const gridOf = m => { if (m._grid) return m._grid; const nx = m.rest.findIndex((v, k) => k > 0 && v.y !== m.rest[0].y) - 1; return (m._grid = { nx, ny: m.n / (nx + 1) - 1 }); };
  // A rest point (PSD px) as a triangle of the mesh and its weights [a, wa, b, wb, c, wc] (the mesh's two triangles a cell: a b c, b d c)
  function bind(m, px, py) {
    const [x0, y0, x1, y1] = alphaOf(m.image).bbox, { nx, ny } = gridOf(m);
    const fx = Math.min(nx - 1e-6, Math.max(0, (px - x0) / (x1 - x0) * nx)), fy = Math.min(ny - 1e-6, Math.max(0, (py - y0) / (y1 - y0) * ny));
    const i = Math.floor(fx), j = Math.floor(fy), u = fx - i, v = fy - j;
    const a = j * (nx + 1) + i, b = a + 1, c = a + nx + 1, d = c + 1;
    return u + v <= 1 ? [a, 1 - u - v, b, u, c, v] : [d, u + v - 1, c, 1 - u, b, 1 - v];
  }
  // The outline of a mesh's painted pixels (alpha >= 128): boundary pixels, one per `step` x `step` cell, with the outward normal
  // (against the alpha's gradient) in PSD px (y down), each bound to the mesh
  function outlineOf(m, step) {
    const key = `${m.image}:${step || 2}`;
    if (m._outline && m._outline.key === key) return m._outline.pts;
    const A = alphaOf(m.image), { w, h, a } = A, [x0, y0] = A.bbox, st = step || 2, at = (x, y) => (x < 0 || y < 0 || x >= w || y >= h ? 0 : a[y * w + x]);
    const pts = [], seen = new Set();
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      if (at(x, y) < 128) continue;
      if (at(x - 1, y) >= 128 && at(x + 1, y) >= 128 && at(x, y - 1) >= 128 && at(x, y + 1) >= 128) continue;
      const cell = `${Math.floor(x / st)},${Math.floor(y / st)}`;
      if (seen.has(cell)) continue;
      seen.add(cell);
      // the gradient of the alpha over a 5 x 5 window (Sobel-like), pointing inwards; the normal points out
      let gx = 0, gy = 0;
      for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { const v = at(x + dx, y + dy); gx += v * dx; gy += v * dy; }
      const l = Math.hypot(gx, gy) || 1;
      const r = [x0 + x + 0.5, y0 + y + 0.5];
      pts.push({ r, n: [-gx / l, -gy / l], tri: bind(m, r[0], r[1]) });
    }
    m._outline = { key, pts };
    return pts;
  }
  // Rest points of a mesh in PSD px (y down)
  const restPx = m => m._restPx || (m._restPx = m.rest.map(v => [v.x * U, -v.y * U]));
  // The figure posed in an image: J (the rig's joints), view { s, ox, oy }, deform (the player's frame.deform), swaps (in the slots'
  // names), order (a draw-order arrangement or null). Returns { drawn: [{ slot, mesh, pos (Float64Array image px), group }], view }.
  function pose(J, p) {
    p = p || {};
    const v = p.view, sw = p.swaps || {};
    rig.pose(J, p.deform || null);
    const names = p.order ? rig.orderFor(p.order) : rig.baseOrder();
    const drawn = [];
    for (const slot of names) {
      const att = sw[slot];
      if (att === 'none') continue;
      const m = meshOf(slot, att);
      if (!m) continue;
      const pos = new Float64Array(m.n * 2), c = Math.cos(v.rot || 0), sn = Math.sin(v.rot || 0);
      for (let k = 0; k < m.n; k++) { const x = m.pos[2 * k], y = m.pos[2 * k + 1]; pos[2 * k] = v.ox + v.s * (c * x + sn * y); pos[2 * k + 1] = v.oy + v.s * (sn * x - c * y); }
      drawn.push({ slot, mesh: m, pos, group: groupOf(slot), index: drawn.length });
    }
    return { drawn, view: v };
  }
  // Coverage: for each pixel, the index (into pose.drawn) of the part on top whose painted alpha there is at least 128, or -1
  // warp (optional): { slot: (x, y) => [x', y'] } moves a part's posed vertices in the image (the test sketches' changes to her shapes)
  function labels(P, w, h, warp) {
    const lab = new Int16Array(w * h).fill(-1);
    for (const d of P.drawn) {
      const m = d.mesh, A = alphaOf(m.image), pos = warp && warp[d.slot] ? warpPos(d.pos, warp[d.slot]) : d.pos, uv = m.uvs, idx = m.idx;
      for (let t = 0; t < idx.length; t += 3) {
        const ia = idx[t], ib = idx[t + 1], ic = idx[t + 2];
        const ax = pos[2 * ia], ay = pos[2 * ia + 1], bx = pos[2 * ib], by = pos[2 * ib + 1], cx = pos[2 * ic], cy = pos[2 * ic + 1];
        const area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
        if (Math.abs(area) < 1e-9) continue;
        const x0 = Math.max(0, Math.floor(Math.min(ax, bx, cx))), x1 = Math.min(w - 1, Math.ceil(Math.max(ax, bx, cx)));
        const y0 = Math.max(0, Math.floor(Math.min(ay, by, cy))), y1 = Math.min(h - 1, Math.ceil(Math.max(ay, by, cy)));
        for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
          const px = x + 0.5, py = y + 0.5;
          const wa = ((bx - px) * (cy - py) - (by - py) * (cx - px)) / area, wb = ((cx - px) * (ay - py) - (cy - py) * (ax - px)) / area, wc = 1 - wa - wb;
          if (wa < -1e-6 || wb < -1e-6 || wc < -1e-6) continue;
          const u = wa * uv[2 * ia] + wb * uv[2 * ib] + wc * uv[2 * ic], vv = wa * uv[2 * ia + 1] + wb * uv[2 * ib + 1] + wc * uv[2 * ic + 1];
          const tx = Math.min(A.w - 1, Math.max(0, Math.floor(u * A.w))), ty = Math.min(A.h - 1, Math.max(0, Math.floor(vv * A.h)));
          if (A.a[ty * A.w + tx] >= 128) lab[y * w + x] = d.index;
        }
      }
    }
    return lab;
  }
  const warpPos = (pos, f) => { const out = new Float64Array(pos.length); for (let k = 0; k < pos.length; k += 2) { const q = f(pos[k], pos[k + 1]); out[k] = q[0]; out[k + 1] = q[1]; } return out; };
  // A drawn part's outline in the image: each point's position (the mesh's triangle, as the art is drawn), its outward normal there,
  // and whether a person sees it as a line: the part itself just inside it (nothing drawn over it) and, just outside, something
  // that is not the same surface (GROUPS)
  function outlineIn(P, d, lab, w, h, pos) {
    const m = d.mesh, pts = outlineOf(m), q = pos || d.pos, rp = restPx(m), out = [];
    const at = (x, y) => { const X = Math.floor(x), Y = Math.floor(y); return X < 0 || Y < 0 || X >= w || Y >= h ? -1 : lab[Y * w + X]; };
    for (const o of pts) {
      const [a, wa, b, wb, c, wc] = o.tri;
      const x = wa * q[2 * a] + wb * q[2 * b] + wc * q[2 * c], y = wa * q[2 * a + 1] + wb * q[2 * b + 1] + wc * q[2 * c + 1];
      // the triangle's affine map (rest PSD px -> image px) carries the normal (inverse transpose)
      const ex = [rp[b][0] - rp[a][0], rp[b][1] - rp[a][1]], ey = [rp[c][0] - rp[a][0], rp[c][1] - rp[a][1]];
      const fx = [q[2 * b] - q[2 * a], q[2 * b + 1] - q[2 * a + 1]], fy = [q[2 * c] - q[2 * a], q[2 * c + 1] - q[2 * a + 1]];
      const det = ex[0] * ey[1] - ex[1] * ey[0];
      let nx = o.n[0], ny = o.n[1];
      if (Math.abs(det) > 1e-9) {
        // M = F E^-1; normal' = M^-T n
        const ei = [[ey[1] / det, -ey[0] / det], [-ex[1] / det, ex[0] / det]];
        const M = [[fx[0] * ei[0][0] + fy[0] * ei[1][0], fx[0] * ei[0][1] + fy[0] * ei[1][1]], [fx[1] * ei[0][0] + fy[1] * ei[1][0], fx[1] * ei[0][1] + fy[1] * ei[1][1]]];
        const md = M[0][0] * M[1][1] - M[0][1] * M[1][0];
        if (Math.abs(md) > 1e-12) { const t0 = (M[1][1] * o.n[0] - M[1][0] * o.n[1]) / md, t1 = (-M[0][1] * o.n[0] + M[0][0] * o.n[1]) / md; nx = t0; ny = t1; }
      }
      const l = Math.hypot(nx, ny) || 1; nx /= l; ny /= l;
      const inside = at(x - 1.5 * nx, y - 1.5 * ny), outside = at(x + 1.5 * nx, y + 1.5 * ny);
      const visible = inside === d.index && (outside < 0 || P.drawn[outside].group !== d.group);
      out.push({ x, y, nx, ny, visible, o });
    }
    return out;
  }
  // The joints (rest, PSD px) where a slot meets another, with the radius of the limb there (rig.joints, the slots' names)
  const jointsOf = slot => rig.joints.filter(j => j.parent === slot || j.child === slot).map(j => ({ other: j.parent === slot ? j.child : j.parent, at: [j.at.x * U, -j.at.y * U], radius: j.radius * U, joint: j.joint }));
  // A pose's joints as the player's still frames have them: channels (all but the root) -> J with the scarf at rest
  function jointsFrom(P) {
    const Pf = Object.assign({}, R.RIG_CHANNELS.reduce((a, c) => (a[c] = 0, a), {}), P, { 'root.x': 0, 'root.y': 0 });
    const J = K.fk(Pf);
    K.scarf(J, J.chestF, 0, false, K.scarfState(), 0, scarfCfg);
    return J;
  }
  return { ART, WALKS, player, rig, K, R, scarfCfg, alphaOf, meshOf, slots, outlineOf, restPx, gridOf, bind, pose, labels, outlineIn, jointsOf, jointsFrom, groupOf, U };
}
module.exports = { createFigure, GROUPS, groupOf, U };
