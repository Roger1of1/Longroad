// The lab's art for the Node tools and the Chromium checks, as lab/build.py embeds it in the pages (ART):
//   parts:       the first PSD's parts (art/parts.json version 1) { name: { bbox } }
//   landmarks:   art/landmarks.json
//   attachments: version 1 part swaps, art/attachments/<part>@<name>.png { 'part:name': { bbox? } }
//   images:      rig v2 images by key (`slot` or `slot.attachment`): the step 2 art (art/parts.json version 2, art/<key>.png) over the
//                stand-ins (art/standins/parts.json, art/standins/<key>.png, standIn: true) { key: { bbox, standIn? } }, and over the
//                joint fills (the stand-ins' `fills`: her limbs with their covered ends filled, tools/art_fill.py; fill: true), which
//                rig v2 draws instead of the first PSD's part of the same name (version 1 keeps her part; tools/pose/lab.js, the
//                pose maker's art, leaves them out so its contact masks stay her drawing)
//   slots:       rig v2 slot manifests (default, attachments), the step 2 art's over the stand-ins'
// With { src: 'data' } every image also gets a data URL (src), for pages built in a browser.
//   const ART = require('./load_art.js').loadArt();
// With { character: id } it loads that body from characters/<id>/ (characters/index.json; docs/handoffs/characters.md) the same way,
// plus `character`: its character.json with `reference: { landmarks }`, the first PSD's landmarks, which the rig measures it against
// and the player retargets the clips by. The reference body itself ('young', in art/) loads exactly as without the option.
// With { override: dir } (or the environment variable LONGROAD_ART_OVERRIDE; { override: false } ignores it) a lab-only override
// in the stand-ins' format is laid over the art: dir/parts.json { images: { key: { bbox } }, slots: { slot: { default?,
// attachments } } } and dir/<key>.png. Its images win over the art and the stand-ins (marked override: true), its slots' attachments
// are added to the slots' lists (tools/optd/assemble.py writes one from generated parts, option D; never art/). Without either, the
// art loads exactly as before.
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');
const CHARACTERS = path.join(ROOT, 'characters');

const read = p => JSON.parse(fs.readFileSync(p, 'utf8'));
function loadDir(art, o) {
  const src = p => o.src === 'data' ? { src: 'data:image/png;base64,' + fs.readFileSync(p).toString('base64') } : {};
  const meta = read(path.join(art, 'parts.json'));
  const out = { parts: {}, landmarks: read(path.join(art, 'landmarks.json')), attachments: {}, images: {}, slots: {} };
  if (meta.version === 2) {
    for (const [k, m] of Object.entries(meta.images || {})) if (fs.existsSync(path.join(art, `${k}.png`))) out.images[k] = { bbox: m.bbox, ...src(path.join(art, `${k}.png`)) };
  } else {
    for (const [k, m] of Object.entries(meta.parts)) out.parts[k] = { bbox: m.bbox, ...src(path.join(art, `${k}.png`)) };
  }
  const sp = path.join(art, 'standins', 'parts.json');
  if (fs.existsSync(sp)) {
    const S = read(sp);
    for (const [k, m] of Object.entries(S.images)) if (!out.images[k]) out.images[k] = { bbox: m.bbox, standIn: true, ...src(path.join(art, 'standins', `${k}.png`)) };
    for (const [k, m] of Object.entries(S.fills || {})) if (!out.images[k]) out.images[k] = { bbox: m.bbox, standIn: true, fill: true, ...src(path.join(art, 'standins', `${k}.png`)) };
    out.slots = Object.assign({}, S.slots, meta.slots || {});
  }
  const ad = path.join(art, 'attachments');
  if (fs.existsSync(ad)) for (const f of fs.readdirSync(ad).sort()) if (/^[^@]+@[^@]+\.png$/.test(f)) {
    const [part, name] = f.slice(0, -4).split('@'), box = ((meta.attachments || {})[`${part}@${name}`] || {}).bbox;
    out.attachments[`${part}:${name}`] = { ...(box ? { bbox: box } : {}), ...src(path.join(ad, f)) };
  }
  return out;
}
// The registry (characters/index.json): { default, characters: [{ id, title, age, dir, testOnly? }] }; dir is relative to the lab
function characters() {
  const f = path.join(CHARACTERS, 'index.json');
  return fs.existsSync(f) ? read(f) : { default: 'young', characters: [{ id: 'young', dir: 'characters/young' }] };
}
function characterInfo(id) {
  const reg = characters(), e = reg.characters.find(c => c.id === id);
  if (!e) throw new Error(`no character "${id}" (characters/index.json lists ${reg.characters.map(c => c.id).join(', ')})`);
  const dir = path.join(ROOT, e.dir), info = read(path.join(dir, 'character.json'));
  return { entry: e, dir, info, art: path.resolve(dir, info.art || '.'), reference: id === reg.default };
}
function applyOverride(out, dir, o) {
  const meta = read(path.join(dir, 'parts.json'));
  const src = p => o.src === 'data' ? { src: 'data:image/png;base64,' + fs.readFileSync(p).toString('base64') } : {};
  for (const [k, m] of Object.entries(meta.images || {})) {
    const f = path.join(dir, `${k}.png`);
    if (fs.existsSync(f)) out.images[k] = { bbox: m.bbox, override: true, ...src(f) };
  }
  for (const [s, m] of Object.entries(meta.slots || {})) {
    const base = out.slots[s] || {};
    out.slots[s] = Object.assign({}, base, m.default !== undefined ? { default: m.default } : {},
      { attachments: [...new Set([...(base.attachments || []), ...(m.attachments || [])])] });
  }
  out.override = { dir, sets: meta.sets || {} };
  return out;
}
function loadArt(opts) {
  const o = opts || {};
  const ov = o.override === undefined ? process.env.LONGROAD_ART_OVERRIDE : o.override;
  if (!o.character) { const out = loadDir(path.join(ROOT, 'art'), o); return ov ? applyOverride(out, path.resolve(ov), o) : out; }
  const c = characterInfo(o.character);
  const out = loadDir(c.art, o);
  if (c.reference) return ov ? applyOverride(out, path.resolve(ov), o) : out;
  out.character = Object.assign({}, c.info, { reference: { landmarks: read(path.join(ROOT, 'art', 'landmarks.json')) } });
  return out;
}
module.exports = { loadArt, loadArtDir: loadDir, applyOverride, characters, characterInfo, ROOT, CHARACTERS };
