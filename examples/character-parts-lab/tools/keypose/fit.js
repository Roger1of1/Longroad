// The keypose fit's second half (tools/keypose.js; docs/research/2026-11-02-keypose-from-sketch.md): with the skeleton already on
// the sketch, small corrective deformations of chosen parts so that each part's visible outline follows the sketch's lines where the
// rig alone cannot (a sleeve bunched at the elbow, a hand at another angle). A part's deformation is a lattice of control offsets
// over its drawn box (clip format version 5, `deform`; lab/rig.js latticeOffset): the rest points move, the rig skins them as before.
// The fit is an iterated closest-point match on the lattice:
//   1. pose the figure with the current offsets; find which outline points of each part a person sees as a line (figure.js);
//   2. for each, the sketch's line along its normal (the nearest ink within a search radius that shrinks each round, not ink another
//      part's outline explains better), and the person's outline hints for that part;
//   3. least squares on the control offsets: the points onto their lines (point to line, a little point to point), with
//      regularisation: second and first differences on the lattice (neighbours move together), a small pull to zero (bounded, rig
//      only where the sketch says nothing), and at every joint the part shares with another the two parts' offsets held together
//      near the pivot (nothing tears at a seam; a part that is not deformed holds its neighbour still there);
//   4. the step is halved until no triangle of the part's meshes (every attachment of the slot) turns over or squeezes below 0.3 of
//      its area, at rest or posed, and no vertex moves more than maxOffset.
// Pure Node, deterministic.
'use strict';
const I = require('./image.js');
const { groupOf } = require('./figure.js');

// tolerance: a pencil line has a width, and her outline anywhere within it matches it; residuals within `tolerance` sketch px of the
// stroke's middle count as none (otherwise the lattice follows the pencil's wobble: on a traced sketch with nothing to correct it
// moved the outline off the true line by about 1 PSD px)
const DEFAULTS = { iterations: 6, cell: 40, radius: 0.12, minRadius: 0.035, maxOffset: 28, smooth: 0.6, slope: 0.05, small: 0.02, seam: 3,
  hint: 10, pointToPoint: 0.15, robust: 0.5, minArea: 0.3, tolerance: 1 };
const r2 = x => Math.round(x * 100) / 100;
const kernel = t => { t = Math.abs(t); return t < 1 ? 2 / 3 - t * t + t * t * t / 2 : t < 2 ? (2 - t) * (2 - t) * (2 - t) / 6 : 0; };
// The non-zero lattice weights at a rest point (PSD px): [[control index, weight], ...]
function basis(L, x, y) {
  const b = L.box, nx = L.lattice[0], ny = L.lattice[1];
  const u = (x - b[0]) / (b[2] - b[0]) * (nx - 1), v = (y - b[1]) / (b[3] - b[1]) * (ny - 1), out = [];
  for (let j = Math.max(0, Math.floor(v) - 1); j <= Math.min(ny - 1, Math.floor(v) + 2); j++) {
    const wy = kernel(v - j); if (!wy) continue;
    for (let i = Math.max(0, Math.floor(u) - 1); i <= Math.min(nx - 1, Math.floor(u) + 2); i++) { const w = wy * kernel(u - i); if (w) out.push([j * nx + i, w]); }
  }
  return out;
}
// A lattice over a slot's images (every attachment's box, so a swap stays inside), one cell beyond them on each side so every painted
// point has its full four by four control points; about `cell` PSD px a cell, 2 to 8 cells across the art
function latticeFor(F, slot, cell) {
  const m = F.meshOf(slot), ms = [m, ...Object.values(m.attachments || {})];
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const k of ms) { const b = F.alphaOf(k.image).bbox; x0 = Math.min(x0, b[0]); y0 = Math.min(y0, b[1]); x1 = Math.max(x1, b[2]); y1 = Math.max(y1, b[3]); }
  const nx = Math.max(2, Math.min(8, Math.ceil((x1 - x0) / cell))), ny = Math.max(2, Math.min(8, Math.ceil((y1 - y0) / cell)));
  const hx = (x1 - x0) / nx, hy = (y1 - y0) / ny;
  return { box: [x0 - hx, y0 - hy, x1 + hx, y1 + hy].map(r2), lattice: [nx + 3, ny + 3] };
}
// A uniform shift of 1 PSD px in x or y over a slot (for the vertices' local maps): constant offsets over a box two cells larger
function unitShift(F, slot, axis) {
  const m = F.meshOf(slot), ms = [m, ...Object.values(m.attachments || {})];
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const k of ms) { const b = F.alphaOf(k.image).bbox; x0 = Math.min(x0, b[0]); y0 = Math.min(y0, b[1]); x1 = Math.max(x1, b[2]); y1 = Math.max(y1, b[3]); }
  const hx = (x1 - x0) / 3, hy = (y1 - y0) / 3;
  return [{ box: [x0 - 2 * hx, y0 - 2 * hy, x1 + 2 * hx, y1 + 2 * hy], lattice: [8, 8] }, Array.from({ length: 64 }, () => axis ? [0, 1] : [1, 0]), 1];
}
// Cholesky solve of a symmetric positive definite system (dense, n small)
function cholSolve(A, b) {
  const n = b.length, L = A.map(r => Float64Array.from(r));
  for (let j = 0; j < n; j++) {
    let s = L[j][j]; for (let k = 0; k < j; k++) s -= L[j][k] * L[j][k];
    if (s <= 1e-12) s = 1e-12;
    L[j][j] = Math.sqrt(s);
    for (let i = j + 1; i < n; i++) { let t = L[i][j]; for (let k = 0; k < j; k++) t -= L[i][k] * L[j][k]; L[i][j] = t / L[j][j]; }
  }
  const y = new Float64Array(n);
  for (let i = 0; i < n; i++) { let s = b[i]; for (let k = 0; k < i; k++) s -= L[i][k] * y[k]; y[i] = s / L[i][i]; }
  const x = new Float64Array(n);
  for (let i = n - 1; i >= 0; i--) { let s = y[i]; for (let k = i + 1; k < n; k++) s -= L[k][i] * x[k]; x[i] = s / L[i][i]; }
  return x;
}
const stats = arr => {
  if (!arr.length) return { n: 0, mean: null, median: null, p90: null, max: null };
  const s = arr.slice().sort((a, b) => a - b), q = p => s[Math.min(s.length - 1, Math.floor(p * s.length))];
  return { n: s.length, mean: r2(s.reduce((a, b) => a + b, 0) / s.length), median: r2(q(0.5)), p90: r2(q(0.9)), max: r2(s[s.length - 1]) };
};
const sampleF = (arr, w, h, x, y) => { const X = Math.min(w - 1, Math.max(0, Math.floor(x))), Y = Math.min(h - 1, Math.max(0, Math.floor(y))); return arr[Y * w + X]; };

// The deformation as the player's frame gives it (rig.pose's second argument)
function asDeform(lats, D) {
  const out = {};
  for (const [slot, L] of Object.entries(lats)) out[slot] = [[L, D[slot], 1]];
  return out;
}
// How well each part's visible outline lies on the sketch's lines: per part, the distance (PSD px) from each visible outline point to
// the nearest ink (and, given, to the true lines of a test sketch), with the deformation D (or none)
function measure(F, S, frame, slots, lats, D, truthDist) {
  const deform = D ? asDeform(lats, D) : null;
  const P = F.pose(frame.J, { view: frame.view, swaps: frame.swaps, order: frame.order, deform });
  const lab = F.labels(P, S.w, S.h), f = frame.view.s / F.U, out = {};
  for (const slot of slots) {
    const d = P.drawn.find(x => x.slot === slot);
    if (!d) continue;
    const pts = F.outlineIn(P, d, lab, S.w, S.h).filter(p => p.visible);
    out[slot] = { visible: pts.length, ink: stats(pts.map(p => I.field(S.dist, S.w, S.h, p.x, p.y) / f)) };
    if (truthDist) out[slot].truth = stats(pts.map(p => I.field(truthDist, S.w, S.h, p.x, p.y) / f));
  }
  return { parts: out, pose: P, labels: lab };
}
// Parts worth deforming (no slots given): every part with at least 15 visible outline points whose median distance to the sketch's
// lines is over `over` PSD px with the rig alone (not the face's features, the hair or the scarf, which springs move), with the other
// parts of its surface (the sleeve's two halves, the trouser leg's)
function choose(F, S, frame, over) {
  const skip = new Set(['eye', 'mouth', 'eye_hi', 'features', 'hair', 'hair_tuft_back', 'hair_tuft_front', 'scarf_tail', 'scarf_collar', 'face']);
  const m = measure(F, S, frame, F.slots.filter(s => !skip.has(s)), {}, null).parts;
  const pick = Object.entries(m).filter(([, v]) => v.visible >= 15 && v.ink.median > (over || 3)).map(([s]) => s);
  const all = new Set(pick);
  for (const s of pick) for (const t of F.slots) if (t !== s && groupOf(t) === groupOf(s) && m[t] && m[t].visible >= 5) all.add(t);
  return { slots: [...all], measured: m };
}
// The line along a visible outline point's normal: the nearest ink within R (inwards no further than half the part's own thickness
// there, so the line on its far side is not taken), not ink that another part's visible outline is nearer to (dOthers, optional); the
// signed distance to the stroke's middle along the normal, or null
function lineAlong(S, lab, p, index, R, dOthers) {
  const w = S.w, h = S.h;
  let inward = 0; while (inward < R && sampleF(lab, w, h, p.x - (inward + 1) * p.nx, p.y - (inward + 1) * p.ny) === index) inward++;
  const inLimit = Math.max(1.5, 0.5 * inward);
  for (let t = 0; t <= R; t += 0.5) {
    for (const sg of t === 0 ? [1] : [1, -1]) {
      if (sg < 0 && t > inLimit) continue;
      const x = p.x + sg * t * p.nx, y = p.y + sg * t * p.ny;
      if (!sampleF(S.ink, w, h, x, y)) continue;
      if (dOthers && sampleF(dOthers, w, h, x, y) < t - 0.5) continue;
      let e = t; while (e < t + 4 && sampleF(S.ink, w, h, p.x + sg * (e + 0.5) * p.nx, p.y + sg * (e + 0.5) * p.ny)) e += 0.5;
      return sg * (t + e) / 2;
    }
  }
  return null;
}
// Before any part is deformed: the whole figure's scale, turn and place refined so that the visible outlines of the parts that are
// not to be deformed lie on the sketch's lines (the clicked points place it to a few px, and the ground line levels it to a few
// tenths of a degree; the lines do better). Iterated, the search radius shrinking; each round's change limited to 3 % of scale, 1°
// and 5 % of a unit. Returns { view, before, after (median distance, PSD px), rounds }.
const REGISTER_SKIP = ['scarf_tail', 'hair_tuft_back', 'hair_tuft_front', 'eye', 'mouth', 'eye_hi', 'features'];
function register(F, S, frame, exclude, rounds) {
  const skip = new Set([...(exclude || []), ...REGISTER_SKIP]), w = S.w, h = S.h;
  let view = Object.assign({}, frame.view);
  const residualsAt = (v, R) => {
    const P = F.pose(frame.J, { view: v, swaps: frame.swaps, order: frame.order }), lab = F.labels(P, w, h), out = [];
    for (const d of P.drawn) {
      if (skip.has(d.slot)) continue;
      for (const p of F.outlineIn(P, d, lab, w, h)) { if (!p.visible) continue; const t = lineAlong(S, lab, p, d.index, R, null); if (t !== null) out.push({ p, t }); }
    }
    return out;
  };
  const med = rs => { const a = rs.map(r => Math.abs(r.t)).sort((x, y) => x - y); return a.length ? a[a.length >> 1] : null; };
  const f0 = view.s / F.U, first = residualsAt(view, 0.06 * view.s), hist = [];
  for (let it = 0; it < (rounds || 4); it++) {
    const R = Math.max(0.025, 0.06 * Math.pow(0.7, it)) * view.s, rs = residualsAt(view, R);
    const A = [0, 1, 2, 3].map(i => [0, 1, 2, 3].map(j => i === j ? 1e-6 : 0)), b = [0, 0, 0, 0];
    for (const { p, t } of rs) {
      const wt = Math.abs(t) < 0.5 * R ? 1 : 0.5 * R / Math.abs(t), dx = p.x - view.ox, dy = p.y - view.oy;
      // the point's motion along its normal per unit of scale, of turn (radians), of x and of y
      const a = [(p.nx * dx + p.ny * dy) / view.s, p.nx * -dy + p.ny * dx, p.nx, p.ny];
      for (let i = 0; i < 4; i++) { b[i] += wt * a[i] * t; for (let j = 0; j < 4; j++) A[i][j] += wt * a[i] * a[j]; }
    }
    const x = cholSolve(A, b), cl = (v, m) => Math.max(-m, Math.min(m, v));
    const ds = cl(x[0], 0.03 * view.s), dr = cl(x[1], Math.PI / 180), lim = 0.05 * view.s;
    // turning about the origin moves every point about it; the place stays where it is
    view = { s: view.s + ds, rot: (view.rot || 0) + dr, ox: view.ox + cl(x[2], lim), oy: view.oy + cl(x[3], lim) };
    hist.push({ round: it + 1, points: rs.length, ds: r2(ds), deg: r2(dr * 180 / Math.PI), dx: r2(x[2]), dy: r2(x[3]) });
  }
  const last = residualsAt(view, 0.06 * view.s), f1 = view.s / F.U;
  return { view, before: r2(med(first) / f0), after: r2(med(last) / f1), points: last.length, rounds: hist };
}
// The fit. frame: { J, view, swaps, order } (the skeleton on the sketch, in the sketch's levelled px); S: prepSketch's result;
// o: { slots, hints: { slot: [[x, y], ...] }, truthDist, ...DEFAULTS }. Returns { deform (clip format: { slot: { box, lattice,
// shapes: { [name]: offsets } } }), lats, D, report }.
function fitDeform(F, S, frame, opts) {
  const o = Object.assign({}, DEFAULTS, opts || {}), f = frame.view.s / F.U, w = S.w, h = S.h;
  let slots = o.slots && o.slots.length ? o.slots.slice() : null, auto = null;
  if (!slots) { auto = choose(F, S, frame, o.over); slots = auto.slots; }
  const lats = {}, base = {}, D = {};
  let N = 0;
  for (const s of slots) { lats[s] = latticeFor(F, s, o.cell); base[s] = N; N += 2 * lats[s].lattice[0] * lats[s].lattice[1]; D[s] = Array.from({ length: lats[s].lattice[0] * lats[s].lattice[1] }, () => [0, 0]); }
  const before = measure(F, S, frame, slots, lats, null, o.truthDist).parts;
  const history = [];
  // Basis at each slot's meshes' rest vertices, cached
  const vb = new Map();
  const vertexBasis = (slot, m) => { const k = `${slot}|${m.image}`; if (!vb.has(k)) vb.set(k, F.restPx(m).map(p => basis(lats[slot], p[0], p[1]))); return vb.get(k); };
  // Seam samples: per slot, per joint with another slot, rest points (pivot and two rings) and weights
  const seams = {};
  for (const s of slots) {
    seams[s] = [];
    for (const j of F.jointsOf(s)) {
      const pts = [[j.at, 4]];
      for (const [k, wt] of [[0.35, 1], [0.7, 0.5]]) for (let a = 0; a < 8; a++) pts.push([[j.at[0] + Math.cos(a * Math.PI / 4) * k * j.radius, j.at[1] + Math.sin(a * Math.PI / 4) * k * j.radius], wt]);
      seams[s].push({ other: j.other, joint: j.joint, pts });
    }
  }
  const vertexOffsetsOf = (slot, m, Dslot) => vertexBasis(slot, m).map(bs => { let x = 0, y = 0; for (const [c, wt] of bs) { x += wt * Dslot[c][0]; y += wt * Dslot[c][1]; } return [x, y]; });
  // Triangles turned over or squeezed: at rest (every mesh of the slot) and posed (the drawn mesh)
  function bad(Dc, P0, Pc) {
    for (const s of slots) {
      const m0 = F.meshOf(s), ms = [m0, ...Object.values(m0.attachments || {}).filter(x => x !== m0)];
      for (const m of ms) {
        const rp = F.restPx(m), off = vertexOffsetsOf(s, m, Dc[s]);
        let most = 0;
        for (const q of off) most = Math.max(most, Math.hypot(q[0], q[1]));
        if (most > o.maxOffset) return `${s}: a vertex moves ${most.toFixed(1)} px`;
        for (let t = 0; t < m.idx.length; t += 3) {
          const [a, b, c] = [m.idx[t], m.idx[t + 1], m.idx[t + 2]];
          const ar = (p, q2, r) => (q2[0] - p[0]) * (r[1] - p[1]) - (q2[1] - p[1]) * (r[0] - p[0]);
          const A0 = ar(rp[a], rp[b], rp[c]), A1 = ar([rp[a][0] + off[a][0], rp[a][1] + off[a][1]], [rp[b][0] + off[b][0], rp[b][1] + off[b][1]], [rp[c][0] + off[c][0], rp[c][1] + off[c][1]]);
          if (A1 / A0 < o.minArea) return `${s}: a triangle at rest squeezed to ${(A1 / A0).toFixed(2)}`;
        }
      }
      // posed: a triangle the pose leaves healthy (at least a third of its area at rest; in a fold, where the limb's bend already
      // overlaps her paint, the pose decides) must not turn over or squeeze below minArea of its posed area
      const d0 = P0.drawn.find(x => x.slot === s), d1 = Pc.drawn.find(x => x.slot === s);
      if (!d0 || !d1) continue;
      const rp = F.restPx(d0.mesh), k2 = (frame.view.s / F.U) ** 2;
      for (let t = 0; t < d0.mesh.idx.length; t += 3) {
        const [a, b, c] = [d0.mesh.idx[t], d0.mesh.idx[t + 1], d0.mesh.idx[t + 2]];
        const ar = q => (q[2 * b] - q[2 * a]) * (q[2 * c + 1] - q[2 * a + 1]) - (q[2 * b + 1] - q[2 * a + 1]) * (q[2 * c] - q[2 * a]);
        const Ar = Math.abs((rp[b][0] - rp[a][0]) * (rp[c][1] - rp[a][1]) - (rp[b][1] - rp[a][1]) * (rp[c][0] - rp[a][0])) * k2;
        const A0 = ar(d0.pos), A1 = ar(d1.pos);
        if (Math.abs(A0) >= Ar / 3 && A1 / A0 < o.minArea) return `${s}: a posed triangle ${A1 / A0 < 0 ? 'turned over' : 'squeezed'}`;
      }
    }
    return null;
  }
  const P00 = F.pose(frame.J, { view: frame.view, swaps: frame.swaps, order: frame.order });
  const zeroPos = Object.fromEntries(P00.drawn.map(d => [d.slot, d.pos]));
  let it = 0, lastStep = 0, refused = [];
  for (; it < o.iterations; it++) {
    const R = Math.max(o.minRadius, o.radius * Math.pow(0.75, it)) * frame.view.s;
    const deform = asDeform(lats, D);
    const P = F.pose(frame.J, { view: frame.view, swaps: frame.swaps, order: frame.order, deform });
    const lab = F.labels(P, w, h);
    // The vertices' local maps (image px per PSD px of rest offset), by a shift of 1 px in x and in y
    const jac = {};
    for (const s of slots) {
      const d = P.drawn.find(x => x.slot === s); if (!d) continue;
      const shifted = axis => { const df = asDeform(lats, D); df[s] = df[s].concat([unitShift(F, s, axis)]); return F.pose(frame.J, { view: frame.view, swaps: frame.swaps, order: frame.order, deform: df }).drawn.find(x => x.slot === s).pos; };
      const px = shifted(0), py = shifted(1);
      jac[s] = { d, jx: px.map((v, k) => v - d.pos[k]), jy: py.map((v, k) => v - d.pos[k]) };
    }
    // Ink another visible part explains: per deformed part, the distance from each pixel to the nearest visible outline point of any
    // other part (a line nearer another part's outline than to this point is that part's line)
    const outl = P.drawn.map(d => F.outlineIn(P, d, lab, w, h));
    const dOthersOf = {};
    for (const s of slots) {
      const mask = new Uint8Array(w * h);
      P.drawn.forEach((d, i) => { if (d.slot === s) return; for (const p of outl[i]) if (p.visible) { const X = Math.floor(p.x), Y = Math.floor(p.y); if (X >= 0 && Y >= 0 && X < w && Y < h) mask[Y * w + X] = 1; } });
      dOthersOf[s] = I.distanceTo(mask, w, h);
    }
    // Normal equations
    const M = Array.from({ length: N }, () => new Float64Array(N)), b = new Float64Array(N);
    const addRow = (idx, a, rhs, wt) => {
      for (let i = 0; i < idx.length; i++) { b[idx[i]] += wt * a[i] * rhs; for (let j = 0; j < idx.length; j++) M[idx[i]][idx[j]] += wt * a[i] * a[j]; }
    };
    // A point of slot s (triangle tri of its drawn mesh) as a linear function of the slot's control offsets: for image axis x or y,
    // the coefficients on each control's dx and dy (image px per PSD px)
    const pointRow = (s, tri) => {
      const J = jac[s], vbs = vertexBasis(s, J.d.mesh), coef = new Map();
      for (const [v, bw] of [[tri[0], tri[1]], [tri[2], tri[3]], [tri[4], tri[5]]]) {
        if (!bw) continue;
        for (const [c, nw] of vbs[v]) {
          const e = coef.get(c) || [0, 0, 0, 0], k = bw * nw;
          e[0] += k * J.jx[2 * v]; e[1] += k * J.jy[2 * v]; e[2] += k * J.jx[2 * v + 1]; e[3] += k * J.jy[2 * v + 1];
          coef.set(c, e);
        }
      }
      return coef;   // c -> [dX/ddx, dX/ddy, dY/ddx, dY/ddy]
    };
    const curD = (s, c) => D[s][c];
    let matched = 0;
    const info = {};
    for (const s of slots) {
      const J = jac[s]; if (!J) continue;
      const pts = outl[J.d.index], dOthers = dOthersOf[s];
      let nMatch = 0, nVis = 0;
      for (const p of pts) {
        if (!p.visible) continue;
        nVis++;
        let hit = lineAlong(S, lab, p, J.d.index, R, dOthers);
        if (hit === null) continue;
        hit = Math.sign(hit) * Math.max(0, Math.abs(hit) - o.tolerance);
        nMatch++;
        const tx = p.x + hit * p.nx, ty = p.y + hit * p.ny;
        const wt = Math.abs(hit) < o.robust * R ? 1 : o.robust * R / Math.abs(hit);
        const coef = pointRow(s, p.o.tri), idx = [], aN = [], aX = [], aY = [];
        let predN = 0, predX = 0, predY = 0;
        for (const [c, e] of coef) {
          idx.push(base[s] + 2 * c, base[s] + 2 * c + 1);
          aN.push((p.nx * e[0] + p.ny * e[2]) / f, (p.nx * e[1] + p.ny * e[3]) / f);
          aX.push(e[0] / f, e[1] / f); aY.push(e[2] / f, e[3] / f);
          const dc = curD(s, c);
          predN += (p.nx * e[0] + p.ny * e[2]) / f * dc[0] + (p.nx * e[1] + p.ny * e[3]) / f * dc[1];
          predX += e[0] / f * dc[0] + e[1] / f * dc[1]; predY += e[2] / f * dc[0] + e[3] / f * dc[1];
        }
        addRow(idx, aN, (p.nx * (tx - p.x) + p.ny * (ty - p.y)) / f + predN, wt);
        addRow(idx, aX, (tx - p.x) / f + predX, wt * o.pointToPoint);
        addRow(idx, aY, (ty - p.y) / f + predY, wt * o.pointToPoint);
      }
      // Hints: each pulls the nearest outline point of the part (visible ones first) onto it
      let nHint = 0;
      for (const hp of (o.hints && o.hints[s]) || []) {
        let best = null, bd = Infinity;
        for (const p of pts) { const dd = Math.hypot(p.x - hp[0], p.y - hp[1]) + (p.visible ? 0 : 0.05 * frame.view.s); if (dd < bd) { bd = dd; best = p; } }
        if (!best || bd > 0.25 * frame.view.s) continue;
        nHint++;
        const coef = pointRow(s, best.o.tri), idx = [], aX = [], aY = [];
        let predX = 0, predY = 0;
        for (const [c, e] of coef) { idx.push(base[s] + 2 * c, base[s] + 2 * c + 1); aX.push(e[0] / f, e[1] / f); aY.push(e[2] / f, e[3] / f); const dc = curD(s, c); predX += e[0] / f * dc[0] + e[1] / f * dc[1]; predY += e[2] / f * dc[0] + e[3] / f * dc[1]; }
        addRow(idx, aX, (hp[0] - best.x) / f + predX, o.hint);
        addRow(idx, aY, (hp[1] - best.y) / f + predY, o.hint);
      }
      matched += nMatch;
      info[s] = { visible: nVis, matched: nMatch, hints: nHint };
    }
    // Regularisation on each lattice: second and first differences along both axes, a small pull to zero
    for (const s of slots) {
      const [nx, ny] = lats[s].lattice, id = (i, j, k) => base[s] + 2 * (j * nx + i) + k;
      for (let k = 0; k < 2; k++) for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
        addRow([id(i, j, k)], [1], 0, o.small);
        if (i + 1 < nx) addRow([id(i, j, k), id(i + 1, j, k)], [-1, 1], 0, o.slope);
        if (j + 1 < ny) addRow([id(i, j, k), id(i, j + 1, k)], [-1, 1], 0, o.slope);
        if (i + 2 < nx) addRow([id(i, j, k), id(i + 1, j, k), id(i + 2, j, k)], [1, -2, 1], 0, o.smooth);
        if (j + 2 < ny) addRow([id(i, j, k), id(i, j + 1, k), id(i, j + 2, k)], [1, -2, 1], 0, o.smooth);
      }
      // Seams: this part's offset against the other part's (0 when that part is not deformed) at the joint's samples
      for (const sm of seams[s]) {
        const other = slots.includes(sm.other) ? sm.other : null;
        if (other && other < s) continue;   // each pair once
        for (const [r, wt] of sm.pts) {
          const ba = basis(lats[s], r[0], r[1]), bo = other ? basis(lats[other], r[0], r[1]) : [];
          for (let k = 0; k < 2; k++) {
            const idx = [...ba.map(([c]) => base[s] + 2 * c + k), ...bo.map(([c]) => base[other] + 2 * c + k)];
            const a = [...ba.map(([, v]) => v), ...bo.map(([, v]) => -v)];
            addRow(idx, a, 0, o.seam * wt);
          }
        }
      }
    }
    const x = cholSolve(M, b);
    const Dn = {};
    for (const s of slots) Dn[s] = D[s].map((_, c) => [x[base[s] + 2 * c], x[base[s] + 2 * c + 1]]);
    // Halve the step until nothing turns over, squeezes or moves too far
    let alpha = 1, why = null, Dc = null;
    for (let tries = 0; tries < 6; tries++, alpha /= 2) {
      Dc = {};
      for (const s of slots) Dc[s] = D[s].map((p, c) => [p[0] + alpha * (Dn[s][c][0] - p[0]), p[1] + alpha * (Dn[s][c][1] - p[1])]);
      const Pc = F.pose(frame.J, { view: frame.view, swaps: frame.swaps, order: frame.order, deform: asDeform(lats, Dc) });
      why = bad(Dc, { drawn: P00.drawn.map(d => ({ ...d, pos: zeroPos[d.slot] })) }, Pc);
      if (!why) break;
      refused.push(`round ${it + 1}: ${why} at step ${alpha}`);
    }
    if (why) { history.push({ round: it + 1, radius: r2(R / f), matched, step: 0, info }); break; }
    let step = 0;
    for (const s of slots) for (let c = 0; c < D[s].length; c++) step = Math.max(step, Math.hypot(Dc[s][c][0] - D[s][c][0], Dc[s][c][1] - D[s][c][1]));
    for (const s of slots) D[s] = Dc[s];
    lastStep = step;
    history.push({ round: it + 1, radius: r2(R / f), matched, step: r2(step), alpha, info });
    if (step < 0.05) { it++; break; }
  }
  const after = measure(F, S, frame, slots, lats, D, o.truthDist);
  // The clip format's deformation: one shape per part (offsets rounded to 0.01 px)
  const deform = {};
  let maxVertex = 0;
  for (const s of slots) {
    deform[s] = { box: lats[s].box, lattice: lats[s].lattice, shapes: { [o.shape || 'sketch']: D[s].map(p => [r2(p[0]), r2(p[1])]) } };
    const m0 = F.meshOf(s);
    for (const m of [m0, ...Object.values(m0.attachments || {})]) for (const q of vertexOffsetsOf(s, m, D[s])) maxVertex = Math.max(maxVertex, Math.hypot(q[0], q[1]));
  }
  const report = { slots, auto: auto ? Object.fromEntries(Object.entries(auto.measured).map(([k, v]) => [k, v.ink.median])) : null, rounds: history, refused,
    before: before, after: after.parts, maxVertexOffset: r2(maxVertex), lastStep: r2(lastStep) };
  return { deform, lats, D, report, pose: after.pose, labels: after.labels };
}
module.exports = { fitDeform, register, lineAlong, measure, choose, latticeFor, basis, kernel, asDeform, DEFAULTS, cholSolve, stats };
