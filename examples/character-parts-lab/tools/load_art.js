// The lab's art for the Node tools and the Chromium checks, as lab/build.py embeds it in the pages (ART):
//   parts:       the first PSD's parts (art/parts.json version 1) { name: { bbox } }
//   landmarks:   art/landmarks.json
//   attachments: version 1 part swaps, art/attachments/<part>@<name>.png { 'part:name': { bbox? } }
//   images:      rig v2 images by key (`slot` or `slot.attachment`): the step 2 art (art/parts.json version 2, art/<key>.png) over the
//                stand-ins (art/standins/parts.json, art/standins/<key>.png, standIn: true) { key: { bbox, standIn? } }
//   slots:       rig v2 slot manifests (default, attachments), the step 2 art's over the stand-ins'
// With { src: 'data' } every image also gets a data URL (src), for pages built in a browser.
//   const ART = require('./load_art.js').loadArt();
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');

function loadArt(opts) {
  const o = opts || {}, art = path.join(ROOT, 'art');
  const read = p => JSON.parse(fs.readFileSync(p, 'utf8'));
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
    out.slots = Object.assign({}, S.slots, meta.slots || {});
  }
  const ad = path.join(art, 'attachments');
  if (fs.existsSync(ad)) for (const f of fs.readdirSync(ad).sort()) if (/^[^@]+@[^@]+\.png$/.test(f)) {
    const [part, name] = f.slice(0, -4).split('@'), box = ((meta.attachments || {})[`${part}@${name}`] || {}).bbox;
    out.attachments[`${part}:${name}`] = { ...(box ? { bbox: box } : {}), ...src(path.join(ad, f)) };
  }
  return out;
}
module.exports = { loadArt, ROOT };
