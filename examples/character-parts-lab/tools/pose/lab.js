// The pose tools' data (tools/pose.js, tools/test_pose_maker.js): a character's art (the lab's figure, or one in characters/<id>/),
// the walks, the masks of the painted parts, a pose maker for it, and the catalogue (clips/pose-recipes/*.json -> clips/poses.json).
// Pure Node, no packages.
//   const L = require('./lab.js');
//   const C = L.character('default');            // { id, ART, WALKS, pm, masks, artDir }
//   const cat = L.readCatalogue();                // { files: [{ file, family, title, recipes }] }
//   const out = L.compileCatalogue(C.pm, cat);    // { poses, reports, recipes }
'use strict';
const fs = require('fs'), path = require('path');
const { readPNG } = require('./png.js');
const ROOT = path.resolve(__dirname, '..', '..');
const REPO = path.resolve(ROOT, '..', '..');
const PM = require(path.join(ROOT, 'lab', 'pose-maker.js'));
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const RECIPES_DIR = path.join(ROOT, 'clips', 'pose-recipes');
const POSES_FILE = path.join(ROOT, 'clips', 'poses.json');
const SHEETS_DIR = path.join(REPO, 'docs', 'specs', 'ui-mocks', 'poses');
const FAMILIES = ['standing', 'walking', 'sitting', 'crouching', 'reaching', 'gestures', 'emotions', 'resting', 'age'];
const read = p => JSON.parse(fs.readFileSync(p, 'utf8'));

// A character's art as lab/build.py and tools/load_art.js give the lab's own (art/parts.json version 1 parts or version 2 images,
// stand-ins, attachments), from its art folder. { src: 'data' } adds data URLs for pages.
function loadArtFrom(dir, opts) {
  const o = opts || {};
  const src = p => o.src === 'data' ? { src: 'data:image/png;base64,' + fs.readFileSync(p).toString('base64') } : {};
  const meta = read(path.join(dir, 'parts.json'));
  const out = { parts: {}, landmarks: read(path.join(dir, 'landmarks.json')), attachments: {}, images: {}, slots: {} };
  if (meta.version === 2) {
    for (const [k, m] of Object.entries(meta.images || {})) if (fs.existsSync(path.join(dir, `${k}.png`))) out.images[k] = { bbox: m.bbox, ...src(path.join(dir, `${k}.png`)) };
  } else for (const [k, m] of Object.entries(meta.parts)) out.parts[k] = { bbox: m.bbox, ...src(path.join(dir, `${k}.png`)) };
  const sp = path.join(dir, 'standins', 'parts.json');
  if (fs.existsSync(sp)) {
    const S = read(sp);
    for (const [k, m] of Object.entries(S.images)) if (!out.images[k]) out.images[k] = { bbox: m.bbox, standIn: true, ...src(path.join(dir, 'standins', `${k}.png`)) };
    out.slots = Object.assign({}, S.slots, meta.slots || {});
  }
  const ad = path.join(dir, 'attachments');
  if (fs.existsSync(ad)) for (const f of fs.readdirSync(ad).sort()) if (/^[^@]+@[^@]+\.png$/.test(f)) {
    const [part, name] = f.slice(0, -4).split('@'), box = ((meta.attachments || {})[`${part}@${name}`] || {}).bbox;
    out.attachments[`${part}:${name}`] = { ...(box ? { bbox: box } : {}), ...src(path.join(ad, f)) };
  }
  return out;
}
// Where a character's art is: the lab's figure ('default', 'hiker' or none), or characters/<id>/ (its own art/ folder or the folder
// itself, holding parts.json and landmarks.json)
function artDirOf(id) {
  if (!id || id === 'default' || id === 'hiker') return path.join(ROOT, 'art');
  const base = path.join(ROOT, 'characters', id), tries = [path.join(base, 'art'), base];
  for (const d of tries) if (fs.existsSync(path.join(d, 'parts.json')) && fs.existsSync(path.join(d, 'landmarks.json'))) return d;
  const have = fs.existsSync(path.join(ROOT, 'characters')) ? fs.readdirSync(path.join(ROOT, 'characters')).filter(f => !f.startsWith('.')) : [];
  throw new Error(`no character "${id}": looked for parts.json and landmarks.json in ${tries.map(d => path.relative(ROOT, d)).join(' and ')}` +
    (have.length ? ` (characters: ${have.join(', ')})` : ' (characters/ is empty or missing)'));
}
// Points inside each part's painted pixels (alpha >= 128) on a grid of `step` PSD px: the masks the pose maker's checks use
function masksOf(ART, dir, step) {
  const s = step || 4, out = {};
  const files = {};
  for (const k of Object.keys(ART.parts || {})) files[k] = path.join(dir, `${k}.png`);
  for (const [k, m] of Object.entries(ART.images || {})) files[k] = path.join(dir, m.standIn ? 'standins' : '', `${k}.png`);
  for (const [k, file] of Object.entries(files)) {
    if (!fs.existsSync(file)) continue;
    const box = ((ART.parts || {})[k] || (ART.images || {})[k]).bbox, img = readPNG(fs.readFileSync(file)), pts = [];
    for (let y = Math.floor(s / 2); y < img.height; y += s) for (let x = Math.floor(s / 2); x < img.width; x += s) if (img.rgba[(y * img.width + x) * 4 + 3] >= 128) pts.push([box[0] + x, box[1] + y]);
    out[k] = pts;
  }
  return out;
}
const cache = {};
function character(id, opts) {
  const key = (id || 'default') + JSON.stringify(opts || {});
  if (cache[key]) return cache[key];
  const artDir = artDirOf(id), ART = loadArtFrom(artDir), WALKS = read(path.join(ROOT, 'walk-variants.json'));
  const masks = masksOf(ART, artDir);
  const pm = PM.createPoseMaker(ART, WALKS, Object.assign({ masks }, opts || {}));
  cache[key] = { id: id || 'default', ART, WALKS, pm, masks, artDir };
  return cache[key];
}
// The catalogue's recipe files, in the families' order
function readCatalogue(dir) {
  const d = dir || RECIPES_DIR, files = [];
  for (const f of fs.readdirSync(d).filter(f => f.endsWith('.json')).sort((a, b) => (FAMILIES.indexOf(a.slice(0, -5)) + 1 || 99) - (FAMILIES.indexOf(b.slice(0, -5)) + 1 || 99) || a.localeCompare(b))) {
    const doc = read(path.join(d, f));
    if (doc.format !== PM.RECIPES_FORMAT) throw new Error(`${f}: format must be ${PM.RECIPES_FORMAT}`);
    if (doc.family !== f.slice(0, -5)) throw new Error(`${f}: family "${doc.family}" must match the file name`);
    files.push(Object.assign({ file: path.join(d, f) }, doc));
  }
  return { files };
}
function compileCatalogue(pm, cat, opts) { return PM.compileCatalogue(pm, cat.files, opts); }
// clips/poses.json as the editor and the library page read it (format longroad-poses, version 1), one pose a line
function posesJSON(poses, existing) {
  const head = { format: PM.POSES_FORMAT, version: 1, title: (existing && existing.title) || '姿势库',
    note: 'Named key poses of the figure for the action editor (姿势库), the motion tools and the pose maker, compiled from clips/pose-recipes/ by ' +
      '`node tools/pose.js compile` (clips/POSES.md). Each P holds every channel but root, solved (IK applied) as the editor stores a pose, in the rig\'s ' +
      'units and degrees (clips/FORMAT.md, "Skeleton"). posture: stand, seated (on `seat`, else the stone of clips/sit_down.json, x -0.45, height 0.75), crouch ' +
      'or ground. family and source (recipe, captured, fitted) are the catalogue\'s; swaps and order, where given, are the hands, eyes and draw order the pose is ' +
      'meant with (for pictures; the editor applies the channels only); waits names art the pose waits for; slope, a pose made on a slope.' };
  const lines = poses.map(p => '    ' + JSON.stringify(p, null, 1).replace(/\n\s*/g, ' ').replace(/\[ /g, '[').replace(/ \]/g, ']').replace(/\{ /g, '{ ').replace(/ \}/g, ' }'));
  return '{\n' + Object.entries(head).map(([k, v]) => `  ${JSON.stringify(k)}: ${JSON.stringify(v)},`).join('\n') + '\n  "poses": [\n' + lines.join(',\n') + '\n  ]\n}\n';
}
// A recipe file as written back by `save`: the header, then one recipe a line block (two-space indent, compact values)
function recipesJSON(doc) {
  const { file, ...rest } = doc; void file;
  const head = Object.fromEntries(Object.entries(rest).filter(([k]) => k !== 'recipes'));
  const rec = rest.recipes.map(r => '    ' + JSON.stringify(r));
  return '{\n' + Object.entries(head).map(([k, v]) => `  ${JSON.stringify(k)}: ${JSON.stringify(v)},`).join('\n') + '\n  "recipes": [\n' + rec.join(',\n') + '\n  ]\n}\n';
}
module.exports = { ROOT, REPO, R, PM, RECIPES_DIR, POSES_FILE, SHEETS_DIR, FAMILIES, loadArtFrom, artDirOf, masksOf, character, readCatalogue, compileCatalogue, posesJSON, recipesJSON, read };
