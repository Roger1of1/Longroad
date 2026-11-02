// The keypose tools' images (tools/keypose.js; docs/research/2026-11-02-keypose-from-sketch.md): grey images as Float32Array
// (0 black .. 1 white, rows top to bottom), and what a pencil sketch on paper needs before a fit: the light flattened, the ink found,
// the drawing levelled by its ground line, a distance map to the nearest ink. Pure Node (zlib through tools/pose/png.js); a JPEG or
// another format is converted with ffmpeg when it is installed. No packages.
//   const I = require('./image.js');
//   const img = I.load('sketch.jpg');                 // { w, h, g: Float32Array } grey
//   const S = I.prepSketch(img, { rotate: -3.1 });     // { w, h, g, dark, ink, dist, ... } levelled, ink found
'use strict';
const fs = require('fs'), path = require('path'), os = require('os');
const { execFileSync } = require('child_process');
const { readPNG, writePNG } = require('../pose/png.js');

const D2R = Math.PI / 180;
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const grey = (w, h, v) => ({ w, h, g: new Float32Array(w * h).fill(v === undefined ? 1 : v) });
function fromRGBA(w, h, rgba) {
  const out = grey(w, h);
  for (let i = 0; i < w * h; i++) {
    const a = rgba[4 * i + 3] / 255, l = (0.299 * rgba[4 * i] + 0.587 * rgba[4 * i + 1] + 0.114 * rgba[4 * i + 2]) / 255;
    out.g[i] = l * a + (1 - a);   // transparent is white paper
  }
  return out;
}
function toRGBA(img, tint) {
  const out = new Uint8Array(img.w * img.h * 4), t = tint || [1, 1, 1];
  for (let i = 0; i < img.w * img.h; i++) { const v = clamp(img.g[i], 0, 1) * 255; out[4 * i] = v * t[0]; out[4 * i + 1] = v * t[1]; out[4 * i + 2] = v * t[2]; out[4 * i + 3] = 255; }
  return out;
}
// A PNG directly; anything else through ffmpeg (a phone's JPEG or HEIC) into a temporary PNG
function loadRGBA(file) {
  const buf = fs.readFileSync(file);
  if (buf.readUInt32BE(0) === 0x89504e47) return readPNG(buf);
  const tmp = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'keypose-')), 'in.png');
  try { execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', file, '-frames:v', '1', '-pix_fmt', 'rgba', tmp], { stdio: 'pipe' }); }
  catch (e) { throw new Error(`${file}: not a PNG, and ffmpeg could not read it (${(e.stderr || e.message).toString().trim().split('\n')[0]}); save it as PNG`); }
  const out = readPNG(fs.readFileSync(tmp));
  fs.rmSync(path.dirname(tmp), { recursive: true, force: true });
  return out;
}
const load = file => { const p = loadRGBA(file); return fromRGBA(p.width, p.height, p.rgba); };
const save = (file, img, tint) => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, writePNG(img.w, img.h, toRGBA(img, tint))); };
const saveRGBA = (file, w, h, rgba) => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, writePNG(w, h, rgba)); };
// A JPEG of an RGBA image through ffmpeg (the test sketches' "phone photo"), quality 2 (best) to 31
function saveJPEG(file, w, h, rgba, q) {
  const tmp = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'keypose-')), 'out.png');
  fs.writeFileSync(tmp, writePNG(w, h, rgba));
  execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', tmp, '-q:v', String(q || 4), file], { stdio: 'pipe' });
  fs.rmSync(path.dirname(tmp), { recursive: true, force: true });
}
// Bilinear sample (clamped to the edge; out of the image: fill, or with fill 'edge' the nearest edge pixel's value)
function sample(img, x, y, fill) {
  if (fill !== 'edge' && (x < -0.5 || y < -0.5 || x > img.w - 0.5 || y > img.h - 0.5)) return fill === undefined ? 1 : fill;
  const fx = clamp(x - 0.5, 0, img.w - 1), fy = clamp(y - 0.5, 0, img.h - 1), x0 = Math.floor(fx), y0 = Math.floor(fy);
  const x1 = Math.min(img.w - 1, x0 + 1), y1 = Math.min(img.h - 1, y0 + 1), u = fx - x0, v = fy - y0, g = img.g, w = img.w;
  return (g[y0 * w + x0] * (1 - u) + g[y0 * w + x1] * u) * (1 - v) + (g[y1 * w + x0] * (1 - u) + g[y1 * w + x1] * u) * v;
}
// The image turned by `deg` (counter-clockwise on screen is negative: screen y points down) about its centre, same size; outside the
// photo the paper at its nearest edge continues (a white fill would draw the photo's edge as a line). rotation: the map of a point
// into the turned image (fwd) and back
function rotation(w, h, deg) {
  const c = Math.cos(deg * D2R), s = Math.sin(deg * D2R), cx = w / 2, cy = h / 2;
  return { fwd: p => [cx + c * (p[0] - cx) - s * (p[1] - cy), cy + s * (p[0] - cx) + c * (p[1] - cy)], back: p => [cx + c * (p[0] - cx) + s * (p[1] - cy), cy - s * (p[0] - cx) + c * (p[1] - cy)] };
}
function rotate(img, deg, fill) {
  if (!deg) return { w: img.w, h: img.h, g: img.g.slice() };
  const out = grey(img.w, img.h), R = rotation(img.w, img.h, deg);
  for (let y = 0; y < img.h; y++) for (let x = 0; x < img.w; x++) { const q = R.back([x + 0.5, y + 0.5]); out.g[y * img.w + x] = sample(img, q[0], q[1], fill); }
  return out;
}
function mirror(img) { const out = grey(img.w, img.h); for (let y = 0; y < img.h; y++) for (let x = 0; x < img.w; x++) out.g[y * img.w + x] = img.g[y * img.w + img.w - 1 - x]; return out; }
// Box blur of radius r (separable, edges clamped)
function boxBlur(img, r) {
  if (r < 1) return { w: img.w, h: img.h, g: img.g.slice() };
  const { w, h } = img, tmp = new Float32Array(w * h), out = new Float32Array(w * h), n = 2 * r + 1;
  for (let y = 0; y < h; y++) { let s = 0; for (let k = -r; k <= r; k++) s += img.g[y * w + clamp(k, 0, w - 1)]; for (let x = 0; x < w; x++) { tmp[y * w + x] = s / n; s += img.g[y * w + clamp(x + r + 1, 0, w - 1)] - img.g[y * w + clamp(x - r, 0, w - 1)]; } }
  for (let x = 0; x < w; x++) { let s = 0; for (let k = -r; k <= r; k++) s += tmp[clamp(k, 0, h - 1) * w + x]; for (let y = 0; y < h; y++) { out[y * w + x] = s / n; s += tmp[clamp(y + r + 1, 0, h - 1) * w + x] - tmp[clamp(y - r, 0, h - 1) * w + x]; } }
  return { w, h, g: out };
}
// Brightest value within radius r (separable square window): the paper under a pencil line
function maxFilter(img, r) {
  const { w, h } = img, tmp = new Float32Array(w * h), out = new Float32Array(w * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let m = 0; for (let k = Math.max(0, x - r); k <= Math.min(w - 1, x + r); k++) m = Math.max(m, img.g[y * w + k]); tmp[y * w + x] = m; }
  for (let x = 0; x < w; x++) for (let y = 0; y < h; y++) { let m = 0; for (let k = Math.max(0, y - r); k <= Math.min(h - 1, y + r); k++) m = Math.max(m, tmp[k * w + x]); out[y * w + x] = m; }
  return { w, h, g: out };
}
// Exact Euclidean distance (px) from every pixel to the nearest pixel where mask[i] is set (Felzenszwalb and Huttenlocher)
function distanceTo(mask, w, h) {
  const INF = 1e12, f = new Float64Array(Math.max(w, h)), d = new Float64Array(Math.max(w, h)), v = new Int32Array(Math.max(w, h)), z = new Float64Array(Math.max(w, h) + 1);
  const g = new Float64Array(w * h);
  for (let i = 0; i < w * h; i++) g[i] = mask[i] ? 0 : INF;
  const pass = n => {
    let k = 0; v[0] = 0; z[0] = -INF; z[1] = INF;
    for (let q = 1; q < n; q++) {
      let s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]);
      while (s <= z[k]) { k--; s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2 * q - 2 * v[k]); }
      k++; v[k] = q; z[k] = s; z[k + 1] = INF;
    }
    k = 0;
    for (let q = 0; q < n; q++) { while (z[k + 1] < q) k++; d[q] = (q - v[k]) * (q - v[k]) + f[v[k]]; }
  };
  for (let x = 0; x < w; x++) { for (let y = 0; y < h; y++) f[y] = g[y * w + x]; pass(h); for (let y = 0; y < h; y++) g[y * w + x] = d[y]; }
  for (let y = 0; y < h; y++) { for (let x = 0; x < w; x++) f[x] = g[y * w + x]; pass(w); for (let x = 0; x < w; x++) g[y * w + x] = d[x]; }
  const out = new Float32Array(w * h);
  for (let i = 0; i < w * h; i++) out[i] = Math.sqrt(g[i]);
  return out;
}
// Connected components of a 0/1 mask (8-neighbours) smaller than minArea pixels are cleared (specks of paper grain)
function despeckle(mask, w, h, minArea) {
  const seen = new Uint8Array(w * h), stack = new Int32Array(w * h);
  for (let i = 0; i < w * h; i++) {
    if (!mask[i] || seen[i]) continue;
    let n = 0, top = 0; stack[top++] = i; seen[i] = 1; const comp = [];
    while (top) {
      const p = stack[--top]; comp.push(p); n++;
      const x = p % w, y = (p - x) / w;
      for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
        const X = x + dx, Y = y + dy; if (X < 0 || Y < 0 || X >= w || Y >= h) continue;
        const q = Y * w + X; if (mask[q] && !seen[q]) { seen[q] = 1; stack[top++] = q; }
      }
    }
    if (n < minArea) for (const p of comp) mask[p] = 0;
  }
  return mask;
}
// A float field (a distance map) at a point, bilinear, clamped to the edge
function field(arr, w, h, x, y) {
  const fx = clamp(x - 0.5, 0, w - 1), fy = clamp(y - 0.5, 0, h - 1), x0 = Math.floor(fx), y0 = Math.floor(fy), x1 = Math.min(w - 1, x0 + 1), y1 = Math.min(h - 1, y0 + 1), u = fx - x0, v = fy - y0;
  return (arr[y0 * w + x0] * (1 - u) + arr[y0 * w + x1] * u) * (1 - v) + (arr[y1 * w + x0] * (1 - u) + arr[y1 * w + x1] * u) * v;
}
const percentile = (arr, q) => { const s = Float32Array.from(arr).sort(); return s[Math.min(s.length - 1, Math.floor(q * s.length))]; };
// A pencil drawing on paper, photographed or scanned, ready for a fit:
// 1. grey; 2. levelled: turned by `rotate` degrees (the ground line's slope, tools/keypose.js), and mirrored when the drawing faces
//    left; 3. the light flattened: each pixel over the paper around it (the brightest value within `paper` px, smoothed), so an
//    uneven phone photo reads as even paper; 4. contrast: darkness 1 - that, stretched so the darkest 0.5 % of the drawing is 1;
//    5. ink: darkness above `threshold` (default: 0.35 of the stretched range, at least 0.12 before the stretch), specks under
//    `speck` px cleared; 6. the distance from each pixel to the nearest ink.
// Returns { w, h, g (levelled grey), dark (0..1), ink (0/1), dist (px), threshold, paper, inkShare }.
function prepSketch(img0, o) {
  o = o || {};
  let img = o.mirror ? mirror(img0) : img0;
  if (o.rotate) img = rotate(img, o.rotate, 'edge');
  const { w, h } = img;
  // where the turned image has no photo under it (and a few px in from the photo's edges): never ink
  const valid = new Uint8Array(w * h).fill(1), R0 = rotation(w, h, o.rotate || 0), m = 4;
  if (o.rotate) for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const q = R0.back([x + 0.5, y + 0.5]); if (q[0] < m || q[1] < m || q[0] > w - m || q[1] > h - m) valid[y * w + x] = 0; }
  const r = o.paper || Math.max(4, Math.round(Math.min(w, h) / 90));
  const bg = boxBlur(maxFilter(img, r), r);
  const dark = new Float32Array(w * h);
  for (let i = 0; i < w * h; i++) dark[i] = clamp(1 - img.g[i] / Math.max(0.05, bg.g[i]), 0, 1);
  const top = Math.max(0.15, percentile(dark, 0.995));
  for (let i = 0; i < w * h; i++) dark[i] = clamp(dark[i] / top, 0, 1);
  const threshold = o.threshold || Math.max(0.35, 0.12 / top);
  const ink = new Uint8Array(w * h);
  for (let i = 0; i < w * h; i++) ink[i] = dark[i] > threshold && valid[i] ? 1 : 0;
  despeckle(ink, w, h, o.speck === undefined ? 6 : o.speck);
  let n = 0; for (let i = 0; i < w * h; i++) n += ink[i];
  return { w, h, g: img.g, dark, ink, dist: distanceTo(ink, w, h), threshold, paper: r, inkShare: n / (w * h) };
}
module.exports = { grey, fromRGBA, toRGBA, load, loadRGBA, save, saveRGBA, saveJPEG, sample, field, rotate, rotation, mirror, boxBlur, maxFilter, distanceTo, despeckle, percentile, prepSketch };
