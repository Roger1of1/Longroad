// The pose maker's command line (clips/POSES.md): poses from a recipe in words, from points marked on a drawing, and the catalogue.
// Run from the repository root or the lab; images need Playwright with Chromium (preinstalled in the cloud sessions).
//
//   node tools/pose.js make <recipe.json | --inline '{...}'> [--character id] [--name n] [--out dir] [--skeleton]
//       compile a recipe, print its report, write <out>/<name>.pose.json and <out>/<name>.png (her art; default out build/poses)
//   node tools/pose.js check [name ...] [--character id]          compile the catalogue (or some poses) and print the reports
//   node tools/pose.js compile [--check]                            clips/pose-recipes/*.json -> clips/poses.json (--check: fail if stale)
//   node tools/pose.js sheet [--family f] [--character id] [--out dir] [--skeleton]   contact sheets (default docs/specs/ui-mocks/poses/)
//   node tools/pose.js list [--family f]                            the catalogue's poses by family
//   node tools/pose.js grid <image> [--step px] [--out file]        the drawing with a labelled grid, to read joint positions off it
//   node tools/pose.js fit <image> <landmarks.json> [--character id] [--name n] [--posture p] [--out dir]
//       a pose from points marked on a drawing: writes <name>.pose.json and <name>-overlay.png
//   node tools/pose.js overlay <image> <pose.json> [--out file]     the fitted figure over the drawing, with its skeleton and the points
//   node tools/pose.js save <pose.json | recipe.json> --family f [--name n] [--title t] [--tags a,b] [--note text]
//       into the catalogue (clips/pose-recipes/<family>.json), then compile clips/poses.json
//   node tools/pose.js landmarks <name> [--noise px] [--drop a,b] [--seed n] [--out file]   a catalogue pose's points (synthetic)
//   node tools/pose.js roundtrip [--noise px] [--drop a,b] [--family f] [--json]   the fitter on the catalogue's own points
'use strict';
const fs = require('fs'), path = require('path');
const L = require('./pose/lab.js');
const POSE_FORMAT = 'longroad-pose';

const argv = process.argv.slice(2), cmd = argv[0];
const flags = {}, pos = [];
for (let i = 1; i < argv.length; i++) {
  const a = argv[i];
  if (a.startsWith('--')) { const k = a.slice(2), v = argv[i + 1]; if (v === undefined || v.startsWith('--')) flags[k] = true; else { flags[k] = v; i++; } }
  else pos.push(a);
}
const die = msg => { console.error(`pose.js: ${msg}`); process.exit(2); };
const rel = p => path.relative(process.cwd(), p) || '.';
const OUT = flags.out && flags.out !== true ? path.resolve(flags.out) : path.join(L.ROOT, 'build', 'poses');
const readJSON = f => JSON.parse(fs.readFileSync(f, 'utf8'));
const writeJSON = (f, o) => { fs.mkdirSync(path.dirname(f), { recursive: true }); fs.writeFileSync(f, JSON.stringify(o, null, 1) + '\n'); };

function printReport(name, res) {
  const r = res.report;
  console.log(`${r.ok ? 'ok  ' : 'FAIL'} ${name} (${res.posture}${res.seat ? `, seat height ${(+res.seat.height).toFixed(2)}` : ''})` +
    (r.balance ? `: balance margin ${Math.round(r.balance.margin * 240)} px on ${r.balance.on.join(', ')}` : ''));
  for (const e of r.errors) console.log(`  error: ${e}`);
  for (const w of r.warnings) console.log(`  warning: ${w}`);
  if (!flags.quiet) for (const n of r.notes) console.log(`  note: ${n}`);
}
function catalogue(charId) {
  const C = L.character(charId), cat = L.readCatalogue();
  const out = L.compileCatalogue(C.pm, cat);
  return { C, cat, ...out };
}
function itemOf(e, report) {
  const flagsOf = [];
  if (report && report.errors.length) flagsOf.push({ text: `✖ ${report.errors.length}`, color: '#C0392B' });
  if (report && report.warnings.length) flagsOf.push({ text: `! ${report.warnings.length}` });
  if (e.waits) flagsOf.push({ text: '等画', color: '#7A6A2E' });
  if (e.source && e.source !== 'recipe') flagsOf.push({ text: e.source === 'captured' ? '原有' : '描摹', color: '#5B6170' });
  return { P: e.P, seat: e.seat, slope: e.slope, swaps: e.swaps, order: e.order, props: e.props, title: e.title, name: e.name, flags: flagsOf };
}
async function pictures(chars, fn) { const { withPage } = require('./pose/render.js'); return withPage(chars.map(c => ({ id: c.id, ART: L.loadArtFrom(c.artDir, { src: 'data' }) })), fn); }
const mulberry32 = a => () => { a = (a + 0x6D2B79F5) >>> 0; let t = Math.imul(a ^ (a >>> 15), a | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
const gauss = rng => { const u = Math.max(1e-12, rng()), v = rng(); return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v); };
// A pose's points as a drawing of it would have them: image px at `scale` px per unit, the ground at y = 900, noise and dropped points
function syntheticPoints(pm, P, o) {
  const M = pm.landmarks(P), rng = mulberry32(o.seed || 1), s = o.scale || 150, ox = o.ox || 500, oy = o.oy || 900, drop = new Set(o.drop || []);
  const pts = {};
  for (const k of L.PM.LANDMARKS) {
    if (drop.has(k) || (drop.has('far_arm') && /_far$/.test(k) && /shoulder|elbow|wrist|hand/.test(k))) continue;
    const p = M[k];
    pts[k] = [+(ox + s * p.x + (o.noise ? o.noise * gauss(rng) : 0)).toFixed(1), +(oy - s * p.y + (o.noise ? o.noise * gauss(rng) : 0)).toFixed(1)];
  }
  return { points: pts, ground: oy };
}
// Two poses compared: the landmarks' distances in PSD px with the hips laid over each other (a drawing shows the body's shape, not
// where the rig's root is), and the hip's height above the ground
function jointError(pm, P, Q, keys) {
  const A = pm.landmarks(P), B = pm.landmarks(Q), ks = keys || L.PM.LANDMARKS;
  const d = ks.map(k => Math.hypot((A[k].x - A.hip.x) - (B[k].x - B.hip.x), (A[k].y - A.hip.y) - (B[k].y - B.hip.y)) * 240);
  return { mean: d.reduce((s, x) => s + x, 0) / d.length, max: Math.max(...d), hipY: Math.abs(A.hip.y - B.hip.y) * 240 };
}

const commands = {
  async make() {
    let recipe;
    if (flags.inline) recipe = JSON.parse(flags.inline);
    else if (pos[0]) recipe = readJSON(pos[0]);
    else die('make: give a recipe file or --inline \'{...}\'');
    if (flags.name) recipe.name = flags.name;
    recipe.name = recipe.name || 'pose';
    const { C, recipes, poses } = catalogue(flags.character);
    const lib = { recipes, poses: Object.fromEntries(poses.map(p => [p.name, p.P])) };
    const res = C.pm.compile(recipe, lib);
    printReport(recipe.name, res);
    const doc = { format: POSE_FORMAT, version: 1, name: recipe.name, title: recipe.title || recipe.name, character: C.id, source: 'recipe', recipe,
      posture: res.posture, ...(res.seat ? { seat: res.seat } : {}), ...(res.slope ? { slope: res.slope } : {}), ...(res.order ? { order: res.order } : {}), ...(recipe.swaps ? { swaps: recipe.swaps } : {}),
      P: res.P, report: { ok: res.report.ok, errors: res.report.errors, warnings: res.report.warnings, notes: res.report.notes, balance: res.report.balance } };
    const file = path.join(OUT, `${recipe.name}.pose.json`), png = path.join(OUT, `${recipe.name}.png`);
    writeJSON(file, doc);
    await pictures([C], async page => {
      const { writeDataURL } = require('./pose/render.js');
      writeDataURL(png, await page.evaluate(s => window.__pose.single(s), Object.assign(itemOf(doc, res.report), { char: C.id, skeleton: !!flags.skeleton, scale: +(flags.scale || 80) })));
    });
    console.log(`wrote ${rel(file)} and ${rel(png)}`);
    process.exitCode = res.report.ok ? 0 : 1;
  },
  check() {
    const { reports, poses } = catalogue(flags.character);
    const only = new Set(pos);
    let bad = 0, warn = 0;
    for (const e of poses) {
      if (only.size && !only.has(e.name)) continue;
      const r = reports[e.name];
      if (!r.ok) bad++; warn += r.warnings.length;
      if (!r.ok || r.warnings.length || only.size || flags.verbose) printReport(e.name, { report: r, posture: e.posture, seat: e.seat });
    }
    console.log(`${poses.length} poses: ${bad} failing, ${warn} warnings`);
    process.exitCode = bad ? 1 : 0;
  },
  compile() {
    const { poses, reports } = catalogue(flags.character);
    const existing = fs.existsSync(L.POSES_FILE) ? readJSON(L.POSES_FILE) : null;
    const text = L.posesJSON(poses, existing);
    const bad = poses.filter(p => !reports[p.name].ok).map(p => p.name);
    if (flags.check) {
      const same = existing && fs.readFileSync(L.POSES_FILE, 'utf8') === text;
      console.log(same ? `ok   clips/poses.json is up to date (${poses.length} poses)` : 'FAIL clips/poses.json is stale: run node tools/pose.js compile');
      process.exitCode = same && !bad.length ? 0 : 1;
    } else { fs.writeFileSync(L.POSES_FILE, text); console.log(`wrote ${rel(L.POSES_FILE)}: ${poses.length} poses`); }
    if (bad.length) { console.log(`failing checks: ${bad.join(', ')}`); process.exitCode = 1; }
  },
  list() {
    const { poses } = catalogue(flags.character);
    for (const fam of L.FAMILIES) {
      const list = poses.filter(p => p.family === fam && (!flags.family || flags.family === fam)); if (!list.length) continue;
      console.log(`${fam} (${list.length})`);
      for (const p of list) console.log(`  ${p.name.padEnd(26)} ${p.title}${p.source !== 'recipe' ? ` [${p.source}]` : ''}${p.waits ? ` [waits: ${p.waits}]` : ''}`);
    }
  },
  async sheet() {
    const { C, poses, reports, cat } = catalogue(flags.character);
    const fams = flags.family && flags.family !== true ? [flags.family] : L.FAMILIES;
    const dir = flags.out && flags.out !== true ? path.resolve(flags.out) : L.SHEETS_DIR;
    const titles = Object.fromEntries(cat.files.map(f => [f.family, f.title]));
    await pictures([C], async page => {
      const { writeDataURL } = require('./pose/render.js');
      if (flags.names) {
        // A sheet of named poses (any families), for a closer look: --names a,b,c [--scale px-per-unit]
        const names = String(flags.names).split(','), list = names.map(n => poses.find(p => p.name === n) || die(`sheet: no pose "${n}"`));
        const items = list.map(e => Object.assign(itemOf(e, reports[e.name]), { char: C.id }));
        const file = flags.out && flags.out !== true && flags.out.endsWith('.png') ? path.resolve(flags.out) : path.join(OUT, 'sheet.png');
        writeDataURL(file, await page.evaluate(s => window.__pose.sheet(s), { items, cols: Math.min(+(flags.cols || 4), items.length), cellW: +(flags.cellw || 360), cellH: +(flags.cellh || 440), scale: +(flags.scale || 70), skeleton: !!flags.skeleton }));
        console.log(`wrote ${rel(file)}`);
        return;
      }
      for (const fam of fams) {
        const list = poses.filter(p => p.family === fam); if (!list.length) continue;
        const items = list.map(e => Object.assign(itemOf(e, reports[e.name]), { char: C.id }));
        const wide = fam === 'resting';
        const url = await page.evaluate(s => window.__pose.sheet(s), { items, cols: wide ? 5 : 6, cellW: wide ? 300 : 220, cellH: 290, scale: 44, skeleton: !!flags.skeleton,
          title: `${titles[fam] || fam} · ${fam} (${list.length})`, subtitle: `clips/pose-recipes/${fam}.json · ${C.id === 'default' ? 'the hiker' : C.id} · 30 October 2026` });
        const file = path.join(dir, `${fam}${C.id === 'default' ? '' : '-' + C.id}.png`);
        writeDataURL(file, url);
        console.log(`wrote ${rel(file)} (${list.length} poses)`);
      }
    });
  },
  async grid() {
    if (!pos[0]) die('grid: give an image');
    const img = path.resolve(pos[0]), { dataURLOf, writeDataURL } = require('./pose/render.js');
    const file = flags.out && flags.out !== true ? path.resolve(flags.out) : path.join(OUT, path.basename(img).replace(/\.\w+$/, '') + '-grid.png');
    const C = L.character();
    await pictures([C], async page => {
      const r = await page.evaluate(s => window.__pose.grid(s), { image: dataURLOf(img), step: flags.step ? +flags.step : undefined, major: flags.major ? +flags.major : undefined,
        points: flags.points ? readJSON(flags.points).points : undefined });
      writeDataURL(file, r.url);
      console.log(`wrote ${rel(file)}: ${r.width} x ${r.height} px, grid every ${r.step} px, labels every ${r.major}, shown at ${r.zoom.toFixed(2)}x`);
    });
  },
  async fit() {
    if (!pos[0] || !pos[1]) die('fit: give an image and a landmarks file');
    const img = path.resolve(pos[0]), lm = readJSON(pos[1]), points = lm.points || lm;
    const C = L.character(flags.character), name = flags.name || path.basename(img).replace(/\.\w+$/, '').replace(/[^a-z0-9]+/gi, '_').toLowerCase();
    const f = C.pm.fit(points, { ground: lm.ground, posture: flags.posture || lm.posture });
    console.log(`fit ${name}: rms ${f.rms.toFixed(1)} px over ${Object.keys(points).length} points, ${f.scale.toFixed(1)} px per unit, posture ${f.posture}`);
    for (const e of f.residuals.slice().sort((a, b) => b.px - a.px).slice(0, 5)) console.log(`  ${e.name}: ${e.px.toFixed(1)} px`);
    printReport(name, { report: f.report, posture: f.posture, seat: f.seat });
    const doc = { format: POSE_FORMAT, version: 1, name, title: flags.title || name, character: C.id, source: 'fitted', posture: f.posture, ...(f.seat ? { seat: f.seat } : {}),
      P: f.P, fit: { image: path.relative(L.REPO, img), landmarks: path.relative(L.REPO, path.resolve(pos[1])), points, ground: lm.ground, scale: f.scale, origin: f.origin, rms: f.rms },
      report: { ok: f.report.ok, errors: f.report.errors, warnings: f.report.warnings, notes: f.report.notes } };
    const file = path.join(OUT, `${name}.pose.json`);
    writeJSON(file, doc);
    await overlayOf(C, img, doc, path.join(OUT, `${name}-overlay.png`));
    console.log(`wrote ${rel(file)}`);
  },
  async overlay() {
    if (!pos[0] || !pos[1]) die('overlay: give an image and a pose file (from fit)');
    const doc = readJSON(pos[1]), C = L.character(flags.character || doc.character);
    if (!doc.fit) die('overlay: the pose file has no fit (scale, origin); make one with fit');
    await overlayOf(C, path.resolve(pos[0]), doc, flags.out && flags.out !== true ? path.resolve(flags.out) : path.join(OUT, `${doc.name}-overlay.png`));
  },
  save() {
    if (!pos[0]) die('save: give a pose file (from make or fit) or a recipe file');
    const fam = flags.family; if (!fam || !L.FAMILIES.includes(fam)) die(`save: --family one of ${L.FAMILIES.join(', ')}`);
    const doc = readJSON(pos[0]);
    let entry;
    if (doc.format === POSE_FORMAT && doc.source === 'fitted') entry = { name: doc.name, title: doc.title, source: 'fitted', posture: doc.posture, ...(doc.seat ? { seat: doc.seat } : {}), P: doc.P, fit: { image: doc.fit.image, landmarks: doc.fit.landmarks, rms: doc.fit.rms } };
    else entry = clone(doc.format === POSE_FORMAT ? doc.recipe : doc);
    if (flags.name) entry.name = flags.name;
    if (flags.title) entry.title = flags.title;
    if (flags.tags) entry.tags = String(flags.tags).split(',').map(s => s.trim()).filter(Boolean);
    if (flags.note) entry.note = flags.note;
    if (!/^[a-z][a-z0-9_]*$/.test(entry.name || '')) die(`save: a lower_snake_case --name (got "${entry.name}")`);
    if (!entry.title) die('save: a --title (Chinese) for people');
    const file = path.join(L.RECIPES_DIR, `${fam}.json`), cat = fs.existsSync(file) ? readJSON(file) : { format: L.PM.RECIPES_FORMAT, version: 1, family: fam, title: fam, recipes: [] };
    for (const f of fs.readdirSync(L.RECIPES_DIR)) if (f !== `${fam}.json` && f.endsWith('.json') && readJSON(path.join(L.RECIPES_DIR, f)).recipes.some(r => r.name === entry.name)) die(`save: "${entry.name}" is already in ${f}`);
    const at = cat.recipes.findIndex(r => r.name === entry.name);
    if (at >= 0) cat.recipes[at] = entry; else cat.recipes.push(entry);
    fs.writeFileSync(file, L.recipesJSON(cat));
    console.log(`${at >= 0 ? 'replaced' : 'added'} ${entry.name} in ${rel(file)}`);
    commands.compile();
  },
  landmarks() {
    const { C, poses } = catalogue(flags.character);
    const e = poses.find(p => p.name === pos[0]); if (!e) die(`landmarks: no pose "${pos[0]}"`);
    const s = syntheticPoints(C.pm, e.P, { noise: +(flags.noise || 0), drop: flags.drop ? String(flags.drop).split(',') : [], seed: +(flags.seed || 1) });
    const doc = { format: L.PM.LANDMARKS_FORMAT, version: 1, note: `synthetic points of ${e.name} (noise ${flags.noise || 0} px)`, ground: s.ground, points: s.points };
    if (flags.out && flags.out !== true) { writeJSON(path.resolve(flags.out), doc); console.log(`wrote ${flags.out}`); } else console.log(JSON.stringify(doc, null, 1));
  },
  roundtrip() {
    const { C, poses } = catalogue(flags.character);
    const noise = +(flags.noise || 0), drop = flags.drop ? String(flags.drop).split(',') : [];
    const rows = [];
    for (const e of poses) {
      if (flags.family && e.family !== flags.family) continue;
      const s = syntheticPoints(C.pm, e.P, { noise, drop, seed: 7 });
      const f = C.pm.fit(s.points, { ground: s.ground, posture: e.posture });
      const err = jointError(C.pm, e.P, f.P, Object.keys(s.points));   // over the points the drawing shows
      const ang = ['pelvis.rot', 'chest.rot', 'uarm0.rot', 'farm0.rot', 'uarm1.rot', 'farm1.rot', 'thigh0.rot', 'shin0.rot', 'thigh1.rot', 'shin1.rot'].map(c => Math.abs(((f.P[c] - e.P[c]) % 360 + 540) % 360 - 180));
      rows.push({ name: e.name, rms: f.rms, mean: err.mean, max: err.max, hipY: err.hipY, angMean: ang.reduce((a, b) => a + b, 0) / ang.length, angMax: Math.max(...ang) });
    }
    const avg = k => rows.reduce((s, r) => s + r[k], 0) / rows.length, pct = (k, q) => rows.map(r => r[k]).sort((a, b) => a - b)[Math.min(rows.length - 1, Math.floor(q * rows.length))];
    const sum = { poses: rows.length, noise, drop, fitRmsPx: +avg('rms').toFixed(2), jointMeanPx: +avg('mean').toFixed(2), jointP90Px: +pct('mean', 0.9).toFixed(2), jointMaxPx: +Math.max(...rows.map(r => r.max)).toFixed(1),
      hipHeightPx: +avg('hipY').toFixed(2), angleMeanDeg: +avg('angMean').toFixed(2), angleP90Deg: +pct('angMean', 0.9).toFixed(2), worst: rows.slice().sort((a, b) => b.mean - a.mean).slice(0, 4).map(r => `${r.name} ${r.mean.toFixed(1)} px`) };
    if (flags.json) console.log(JSON.stringify({ summary: sum, rows }, null, 1));
    else {
      console.log(`roundtrip over ${sum.poses} poses (noise ${noise} px at 150 px per unit, the figure ${Math.round(150 * 4.87)} px tall${drop.length ? `; dropped ${drop.join(', ')}, measured on the points left` : ''}):`);
      console.log(`  fit rms ${sum.fitRmsPx} px; joints recovered within ${sum.jointMeanPx} PSD px on average with the hips laid over each other (90th percentile ${sum.jointP90Px}, worst joint ${sum.jointMaxPx}); hip height within ${sum.hipHeightPx} px`);
      console.log(`  main angles within ${sum.angleMeanDeg}° on average (90th percentile ${sum.angleP90Deg}°); worst poses: ${sum.worst.join(', ')}`);
    }
    return sum;
  },
};
const clone = o => JSON.parse(JSON.stringify(o));
async function overlayOf(C, img, doc, file) {
  const { dataURLOf, writeDataURL } = require('./pose/render.js');
  const model = C.pm.landmarks(Object.assign({}, doc.P, { 'hip.y': doc.P['hip.y'] }));
  await pictures([C], async page => {
    writeDataURL(file, await page.evaluate(s => window.__pose.overlay(s), { image: dataURLOf(img), char: C.id, P: doc.P, scale: doc.fit.scale, origin: doc.fit.origin,
      points: doc.fit.points, model, swaps: doc.swaps, order: doc.order, side: true, caption: `${doc.name}: rms ${doc.fit.rms.toFixed(1)} px · the drawing, and the fitted figure over it (skeleton: near blue, far purple; marked points red)` }));
  });
  console.log(`wrote ${rel(file)}`);
}
if (require.main === module) {
  if (!commands[cmd]) { console.log(fs.readFileSync(__filename, 'utf8').split('\n').filter(l => l.startsWith('//')).map(l => l.slice(3)).join('\n')); process.exit(cmd ? 2 : 0); }
  Promise.resolve().then(() => commands[cmd]()).catch(e => { console.error(`pose.js ${cmd}: ${flags.verbose ? e.stack : e.message}`); process.exit(1); });
}
module.exports = { syntheticPoints, jointError, commands };
