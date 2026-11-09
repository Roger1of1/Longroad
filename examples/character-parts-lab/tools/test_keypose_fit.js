// Tests for the key pose from a sketch (tools/keypose.js; docs/research/2026-11-02-keypose-from-sketch.md): the sketch's preparation
// (light, ink, levelling), the fit on test sketches traced from her own figure with known changes (the numbers the research note
// quotes), the guarantees (no triangle turned over, seams held, offsets bounded), and the keyed clip (format version 5) against the
// clip it came from. Pure Node; the JPEG checks need ffmpeg and are skipped without it.
//   node examples/character-parts-lab/tools/test_keypose_fit.js [--verbose]
'use strict';
const fs = require('fs'), path = require('path'), assert = require('assert');
const { execFileSync } = require('child_process');
const ROOT = path.resolve(__dirname, '..');
const REPO = path.resolve(ROOT, '..', '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const KP = require('./keypose.js');
const I = require('./keypose/image.js');
const FIT = require('./keypose/fit.js');
const { createFigure } = require('./keypose/figure.js');
const { validate, lintClip } = require('./clip_check.js');
const MEDIA = path.join(REPO, 'docs', 'specs', 'ui-mocks', 'actions', 'keypose');
const verbose = process.argv.includes('--verbose');
let n = 0;
const test = (name, fn) => { fn(); n++; console.log(`ok ${n} ${name}`); };
const say = s => console.log(`   (${s})`);
const hasFFmpeg = (() => { try { execFileSync('ffmpeg', ['-version'], { stdio: 'pipe' }); return true; } catch (e) { return false; } })();
// The test sketches are traced from scratch_head at 1.0 s as it was when the research note measured them
// (docs/research/2026-11-02-keypose-from-sketch.md) and the committed media were made; Roger took its calmer variant on 4 November
// 2026, which is elsewhere at 1.0 s, so the sketches, the fits and the keyed clip use the frozen copy
const clips = Object.assign(KP.clipsOf(), {
  scratch_head: JSON.parse(fs.readFileSync(path.join(REPO, 'docs', 'specs', 'ui-mocks', 'actions', 'tuning-examples', 'sources', 'scratch_head.before-2026-11-04.json'), 'utf8')),
}), F = createFigure({ clips });

test('a pencil line on unevenly lit, grainy paper: the ink is found, and the ground line levels it', () => {
  // A drawing: three lines (one the ground, sloping 3°) of darkness 0.55, 2.4 px wide, on paper lit 35 % brighter at one corner,
  // with grain; turned by the ground line's slope it must come back level
  const w = 400, h = 300, img = I.grey(w, h), rng = R.mulberry32(5), clean = new Uint8Array(w * h);
  const slope = 3 * Math.PI / 180, line = (x, y) => Math.min(Math.abs(y - (250 + (x - 200) * Math.tan(slope))), Math.abs(x - 120), Math.abs(y - 0.6 * x - 20));
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const d = line(x + 0.5, y + 0.5), ink = d < 1.2 ? 0.55 : d < 1.8 ? 0.55 * (1.8 - d) / 0.6 : 0, light = 1 - 0.35 * (x / w + y / h) / 2;
    img.g[y * w + x] = Math.min(1, Math.max(0, (0.93 * (1 - ink) + 0.2 * ink) * light + 0.025 * (rng() - 0.5) * 2));
    clean[y * w + x] = d < 1.2 ? 1 : 0;
  }
  const S = I.prepSketch(img, {});
  let tp = 0, fp = 0, fn = 0;
  const dClean = I.distanceTo(clean, w, h), dInk = I.distanceTo(S.ink, w, h);
  for (let i = 0; i < w * h; i++) { if (S.ink[i] && dClean[i] <= 1) tp++; else if (S.ink[i]) fp++; if (clean[i] && dInk[i] > 1) fn++; }
  const nClean = clean.reduce((a, b) => a + b, 0);
  say(`ink: ${tp} px on the lines, ${fp} px off them, ${fn} of ${nClean} line px missed; threshold ${S.threshold.toFixed(2)}`);
  assert(fp < 0.01 * tp, `ink off the lines: ${fp}`);
  assert(fn < 0.03 * nClean, `line px missed: ${fn}`);
  const doc = { ground_line: [[40, 250 + (40 - 200) * Math.tan(slope)], [360, 250 + (360 - 200) * Math.tan(slope)]], points: { hip: [200, 150] } };
  const L = KP.levelled(img, doc, {});
  near(L.deg, -3, 1e-9, 'levelled by minus the slope');
  // after levelling, the ground line's ink lies on one row
  const rows = []; for (let x = 140; x <= 280; x += 20) { let best = -1; for (let y = 220; y < 290; y++) if (L.S.ink[y * w + x]) { best = y; break; } rows.push(best); }   // (clear of the other two lines)
  assert(Math.max(...rows) - Math.min(...rows) <= 2, `the levelled ground line spans rows ${Math.min(...rows)}..${Math.max(...rows)}`);
});
function near(a, b, eps, what) { assert(Math.abs(a - b) <= eps, `${what}: ${a} vs ${b}`); }

// The four test sketches (keypose.js PRESETS), drawn in memory (PNG) and fitted; the cases as the research note runs them
const CASES = {
  scratch_null: { clip: 'scratch_head', at: 1.0, parts: ['uarm_far', 'farm_far', 'hand_far'] },
  scratch_peak: { clip: 'scratch_head', at: 1.0, parts: ['uarm_far', 'farm_far', 'hand_far'], adopt: ['hand1.rot'] },
  scratch_elbow: { skeleton: 'fit', clip: 'scratch_head', at: 1.0, parts: ['uarm_far', 'farm_far', 'hand_far'] },
  crouch_knee: { clip: 'crouch_tie_shoe', at: 2.0, parts: ['thigh_near', 'shin_near'] },
};
const RUNS = {};
function fitCase(name) {
  if (RUNS[name]) return RUNS[name];
  const ts = KP.testSketch(F, name, null, clips), img = I.fromRGBA(ts.w, ts.h, ts.rgba);
  const run = KP.runFit(F, img, ts.landmarks, Object.assign({ truth: ts.truth, clips }, CASES[name]));
  return (RUNS[name] = { ts, run });
}
const line = (name, run) => {
  const D = run.report.deform;
  return D.slots.map(s => `${s} ${D.before[s].truth.median}/${D.before[s].truth.p90}/${D.before[s].truth.max} -> ${D.after[s].truth.median}/${D.after[s].truth.p90}/${D.after[s].truth.max}`).join('; ') +
    ` (true lines, PSD px, median/p90/max); largest vertex offset ${D.maxVertexOffset}`;
};
// The guarantees, checked from the result itself: every mesh of each deformed part (each attachment) keeps its triangles' orientation
// and at least 0.3 of their area at rest, the drawn mesh posed too (where the pose does not fold it); vertices within 28 px; at each
// joint between two deformed parts their offsets agree at the pivot, and at a joint with an undeformed part the offset is small there
function guarantees(run) {
  const { lats, D } = run.res, out = { flips: 0, squeezed: 0, most: 0, seam: 0 };
  const P0 = F.pose(run.frame.J, { view: run.frame.view, swaps: run.frame.swaps, order: run.frame.order });
  const P1 = F.pose(run.frame.J, { view: run.frame.view, swaps: run.frame.swaps, order: run.frame.order, deform: FIT.asDeform(lats, D) });
  for (const s of Object.keys(lats)) {
    const m0 = F.meshOf(s);
    for (const m of [m0, ...Object.values(m0.attachments || {}).filter(x => x !== m0)]) {
      const rp = F.restPx(m), off = rp.map(p => R.latticeOffset(lats[s], D[s], p[0], p[1]));
      for (const q of off) out.most = Math.max(out.most, Math.hypot(q[0], q[1]));
      for (let t = 0; t < m.idx.length; t += 3) {
        const [a, b, c] = [m.idx[t], m.idx[t + 1], m.idx[t + 2]], ar = (p, q, r) => (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0]);
        const A0 = ar(rp[a], rp[b], rp[c]), A1 = ar(...[a, b, c].map(k => [rp[k][0] + off[k][0], rp[k][1] + off[k][1]]));
        if (A1 / A0 < 0) out.flips++; else if (A1 / A0 < 0.3) out.squeezed++;
      }
    }
    const d0 = P0.drawn.find(x => x.slot === s), d1 = P1.drawn.find(x => x.slot === s), rp = F.restPx(d0.mesh), k2 = (run.frame.view.s / 240) ** 2;
    for (let t = 0; t < d0.mesh.idx.length; t += 3) {
      const [a, b, c] = [d0.mesh.idx[t], d0.mesh.idx[t + 1], d0.mesh.idx[t + 2]];
      const ar = q => (q[2 * b] - q[2 * a]) * (q[2 * c + 1] - q[2 * a + 1]) - (q[2 * b + 1] - q[2 * a + 1]) * (q[2 * c] - q[2 * a]);
      const Ar = Math.abs((rp[b][0] - rp[a][0]) * (rp[c][1] - rp[a][1]) - (rp[b][1] - rp[a][1]) * (rp[c][0] - rp[a][0])) * k2;
      if (Math.abs(ar(d0.pos)) >= Ar / 3 && ar(d1.pos) / ar(d0.pos) < 0) out.flips++;
    }
    for (const j of F.jointsOf(s)) {
      const mine = R.latticeOffset(lats[s], D[s], j.at[0], j.at[1]), other = lats[j.other] ? R.latticeOffset(lats[j.other], D[j.other], j.at[0], j.at[1]) : [0, 0];
      out.seam = Math.max(out.seam, Math.hypot(mine[0] - other[0], mine[1] - other[1]));
    }
  }
  return out;
}

test('scratch_null (the clip\'s own pose at 1.0 s, traced): the fit levels and places it, and the deformation stays near nothing', () => {
  const { ts, run } = fitCase('scratch_null'), D = run.report.deform;
  say(`levelled ${run.report.level}° (photo turned ${ts.truth.photo.rotate}°); clicks within ${run.report.landmarkRms} PSD px rms; outlines to the lines after registration median ${run.report.register.after} PSD px`);
  say(line('scratch_null', run));
  near(run.report.level, -ts.truth.photo.rotate, 0.5, 'levelling');
  assert(D.maxVertexOffset <= 3, `a deformation of ${D.maxVertexOffset} px where there is nothing to correct`);
  for (const s of D.slots) assert(D.after[s].truth.median <= D.before[s].truth.median + 0.3 && D.after[s].truth.p90 <= D.before[s].truth.p90 + 0.5, `${s} got worse`);
});

test('scratch_peak (a sleeve bunched, the hand curled 14° further): the hand\'s angle adopted, the sleeve\'s shape fitted', () => {
  const { run } = fitCase('scratch_peak'), D = run.report.deform, g = guarantees(run);
  say(`adopted ${JSON.stringify(run.report.clip.adopted)} (drawn: +14°); ${line('scratch_peak', run)}; flips ${g.flips}, squeezed ${g.squeezed}, seam ${g.seam.toFixed(2)} px`);
  near(run.report.clip.adopted['hand1.rot'], 14, 3, 'the hand\'s angle from the clicks');
  for (const s of ['uarm_far', 'farm_far']) {
    assert(D.after[s].truth.max <= 0.6 * D.before[s].truth.max, `${s}: worst ${D.before[s].truth.max} -> ${D.after[s].truth.max}`);
    assert(D.after[s].truth.p90 <= 3.5, `${s}: p90 ${D.after[s].truth.p90}`);
  }
  assert.strictEqual(g.flips, 0); assert.strictEqual(g.squeezed, 0);
  assert(g.most <= 28 + 1e-9, `offset ${g.most}`);
  assert(g.seam <= 2, `a seam opens by ${g.seam} px`);
  assert.deepStrictEqual(D.refused, []);
});

test('scratch_elbow (the far elbow bent 20° further, the sleeve bunched): the skeleton from the clicks, then the shape', () => {
  const { ts, run } = fitCase('scratch_elbow'), D = run.report.deform, pm = require(path.join(ROOT, 'lab', 'pose-maker.js')).createPoseMaker(F.ART, F.WALKS, {});
  const e = KP.skeletonError(pm, ts.truth.P, run.fitted.P), g = guarantees(run);
  say(`skeleton against the truth: joints ${e.jointMean} PSD px on average (worst ${e.jointMax}); uarm1 ${e.angles['uarm1.rot']}°, farm1 ${e.angles['farm1.rot']}°, hand1 ${e.angles['hand1.rot']}°`);
  say(`${line('scratch_elbow', run)}; flips ${g.flips}, seam ${g.seam.toFixed(2)} px`);
  assert(e.jointMean < 6, `joints ${e.jointMean}`);
  for (const c of ['uarm1.rot', 'farm1.rot', 'hand1.rot', 'pelvis.rot', 'chest.rot']) assert(Math.abs(e.angles[c]) < 4, `${c} off by ${e.angles[c]}°`);
  for (const s of ['farm_far', 'hand_far']) assert(D.after[s].truth.max <= 0.45 * D.before[s].truth.max, `${s}: worst ${D.before[s].truth.max} -> ${D.after[s].truth.max}`);
  assert.strictEqual(g.flips, 0); assert(g.seam <= 2);
});

test('crouch_knee (crouch_tie_shoe, the near trouser leg bunched below the knee): the next action fits the same way', () => {
  const { run } = fitCase('crouch_knee'), D = run.report.deform, g = guarantees(run);
  say(`${line('crouch_knee', run)}; flips ${g.flips}, seam ${g.seam.toFixed(2)} px`);
  assert(D.after.shin_near.truth.max <= 0.45 * D.before.shin_near.truth.max, `shin: ${D.before.shin_near.truth.max} -> ${D.after.shin_near.truth.max}`);
  assert.strictEqual(g.flips, 0); assert(g.seam <= 2);
});

test('the fit without the outline hints and without the registration: what each step brings (scratch_peak)', () => {
  const { ts } = fitCase('scratch_peak'), img = I.fromRGBA(ts.w, ts.h, ts.rgba), D = fitCase('scratch_peak').run.report.deform;
  const noHints = KP.runFit(F, img, ts.landmarks, Object.assign({ truth: ts.truth, hints: false, clips }, CASES.scratch_peak)).report.deform;
  const noReg = KP.runFit(F, img, ts.landmarks, Object.assign({ truth: ts.truth, register: false, clips }, CASES.scratch_peak)).report.deform;
  const f = r => `farm_far ${r.after.farm_far.truth.median}/${r.after.farm_far.truth.p90}/${r.after.farm_far.truth.max}, uarm_far ${r.after.uarm_far.truth.median}/${r.after.uarm_far.truth.p90}/${r.after.uarm_far.truth.max}`;
  say(`all: ${f(D)}; no hints: ${f(noHints)}; no registration: ${f(noReg)}`);
  assert(noHints.after.farm_far.truth.max <= 0.75 * noHints.before.farm_far.truth.max, 'the lines alone still pull the sleeve');
});

test('format version 5 in a clip: the keyed scratch (one shape, keyed at 1.0 s) lints clean, moves no joint but the adopted hand, and plays smoothly', () => {
  const run = fitCase('scratch_peak').run;
  const kp = { name: 'scratch_peak', deform: run.res.deform, clip: run.report.clip };
  const c = KP.keyClip(clips.scratch_head, kp, { at: 1.0, from: 0.4333, hold: 2.0333, to: 2.3333, name: 'scratch_head_keyed', title: '挠头（照草图）' });
  assert.strictEqual(c.version, 5);
  const schema = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', 'clip.schema.json'), 'utf8'));
  assert.deepStrictEqual(validate(schema, JSON.parse(JSON.stringify(c))), []);
  const set = { ...clips, scratch_head_keyed: c }, parsed = Object.fromEntries(Object.entries(set).map(([k, v]) => [k, R.parseClip(v)]));
  const lint = lintClip('scratch_head_keyed', parsed, F.ART, F.WALKS), lint0 = lintClip('scratch_head', parsed, F.ART, F.WALKS);
  assert.deepStrictEqual(lint.errors, []);
  assert.deepStrictEqual(lint.warnings, lint0.warnings, 'the same warnings as scratch_head');
  // every key but hand1.rot's as in scratch_head; hand1.rot's offset by the adopted angle on the deformation's curve
  for (const [b, chans] of Object.entries(clips.scratch_head.bones)) for (const [ch, keys] of Object.entries(chans)) {
    if (`${b}.${ch}` === 'hand1.rot') continue;
    assert.deepStrictEqual(c.bones[b][ch], keys, `${b}.${ch}`);
  }
  const d = run.report.clip.adopted['hand1.rot'], w = [{ t: 0.4333, v: 0 }, { t: 1, v: 1 }, { t: 2.0333, v: 1 }, { t: 2.3333, v: 0 }];
  // (exactly at the keys; between them the moved keys' own tangents keep it within a degree of the curve)
  for (const t of [0.2, 0.7, 1.0, 1.5, 2.2, 2.6]) near(R.sampleKeys(c.bones.hand1.rot, t), R.sampleKeys(clips.scratch_head.bones.hand1.rot, t) + d * R.sampleKeys(w, t), 1, `hand1.rot at ${t} s`);
  // the deformed parts' vertices at 240 Hz, substep by substep against the original: the deformation's own keys (0.43, 1.0, 2.03 and
  // 2.33 s) add no kink there, and nowhere is a velocity change much sharper than the original's at the same moment (the hand, curled
  // 14° further, swings its fingertips a little wider at the scratch's own keys)
  const parts = ['uarm_far', 'farm_far', 'hand_far'], a = KP.vertexMotion(F, set, 'scratch_head_keyed', parts, 300), b = KP.vertexMotion(F, set, 'scratch_head', parts, 300);
  for (const s of parts) {
    let worstRatio = 0, atKeys = 0;
    for (let k = 0; k < Math.min(a[s].change.length, b[s].change.length); k++) {
      const t = (k + 2) / 240, ca = a[s].change[k], cb = b[s].change[k];
      if (ca > 100) worstRatio = Math.max(worstRatio, ca / Math.max(cb, 50));
      if ([0.4333, 1.0, 2.0333, 2.3333].some(tk => Math.abs(t - tk) < 0.03)) atKeys = Math.max(atKeys, ca - cb);
    }
    say(`${s}: pops (300 px/s) keyed ${a[s].pops}, original ${b[s].pops}; at the deformation's keys at most ${atKeys.toFixed(1)} px/s more than the original; sharpest change against the original's ${worstRatio.toFixed(2)}x`);
    assert(atKeys < 30, `${s}: a kink at the deformation's keys (${atKeys} px/s)`);
    assert(worstRatio < 1.3, `${s}: a change ${worstRatio}x the original's`);
    assert(a[s].pops <= b[s].pops + 1, `${s}: new pops`);
  }
});

test('the committed media: the keyed clip is the committed keypose keyed again, and the committed sketches fit as committed', () => {
  const kp = JSON.parse(fs.readFileSync(path.join(MEDIA, 'scratch_peak.keypose.json'), 'utf8'));
  const committed = fs.readFileSync(path.join(MEDIA, 'scratch_head_keyed.json'), 'utf8');
  const MT = require(path.join(ROOT, 'lab', 'motion-tune.js'));
  const again = MT.clipJSON(KP.keyClip(clips.scratch_head, kp, { at: 1.0, from: 0.4333, hold: 2.0333, to: 2.3333, name: 'scratch_head_keyed', title: '挠头（照草图：袖子堆起、手更弯）' }));
  assert.strictEqual(again, committed, 'node tools/keypose.js key scratch_head … reproduces scratch_head_keyed.json');
  if (!hasFFmpeg) { say('no ffmpeg: the JPEG sketches are not refitted'); return; }
  // the JPEG (a phone photo's format) decodes through ffmpeg; a decoder can differ in the last bit, so the offsets are compared loosely
  const img = I.load(path.join(MEDIA, 'scratch_peak.jpg')), doc = JSON.parse(fs.readFileSync(path.join(MEDIA, 'scratch_peak.landmarks.json'), 'utf8'));
  const run = KP.runFit(F, img, doc, Object.assign({ clips }, CASES.scratch_peak));
  let worst = 0;
  for (const [s, d] of Object.entries(kp.deform)) d.shapes.sketch.forEach((o, i) => { const q = run.res.deform[s].shapes.sketch[i]; worst = Math.max(worst, Math.hypot(o[0] - q[0], o[1] - q[1])); });
  say(`refitted from the JPEG: control offsets within ${worst.toFixed(2)} px of the committed fit`);
  assert(worst <= 0.75, `the committed fit is not what the JPEG gives now (${worst} px)`);
});

if (verbose) for (const [k, v] of Object.entries(RUNS)) console.log(k, JSON.stringify(v.run.report.deform.rounds));
console.log(`${n} tests passed`);
