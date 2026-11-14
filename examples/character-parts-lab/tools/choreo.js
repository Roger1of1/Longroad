// Compiles a choreography sheet (format longroad-choreo) into a clip (format longroad-clip, version 3).
//
//   node tools/choreo.js <sheet.json> [--out clip.json] [--check]
//
// The beat sheets of motion.js (docs/handoffs/prompt-to-motion.md) compile standing and seated gestures; they cannot start a clip from
// the stand and end it on the ground with hip, foot and hand targets in ground space (sit_ground_down, sit_ground_up). Those two are
// keyed by hand, and a hand-keyed JSON is hard to read and to change. A choreo sheet keeps what a person needs to read: the beats
// (a name, a time, what the body does), and every channel as a short list of [time, value] pairs grouped by beat. The compiler only
// assembles the clip: times snap to the 30 fps grid, keys are checked for order, `same` copies a bone channel's keys from a time
// on into an IK channel (the hip's target is the hip's own keys), and nothing is added or smoothed. Deterministic: the same sheet
// gives the same bytes.
//
// Sheet:
//   format, version 1, name, title, note, duration, fps (30)
//   beats      [{ t, name, what }]                      documentation, checked to be in time order and inside the clip
//   clip       { fade, entry, exit, layer, stage, loop, events, pins, springs }   copied into the clip (events' times snap too)
//   bones      { "<bone>.<channel>": [[t, v], ...] }    e.g. "hip.x", "pelvis.rot"
//   ik         { "<effector>": { space, reach?, fold?, <channel>: [[t, v], ...] | { "same": "<bone>.<channel>", "from": t, "until": t },
//                                 weight: [[t, v], ...] } }
//   swaps      { "<part>": [[t, value|null], ...] }
//   order      [[t, value|null], ...]
'use strict';
const fs = require('fs'), path = require('path');

const FPS = 30;
const snap = (t, fps) => Math.round(Math.round(t * fps) / fps * 10000) / 10000;
const keys = (list, fps, where, duration) => {
  let last = -1;
  return list.map(([t, v]) => {
    const s = snap(t, fps);
    if (s <= last) throw new Error(`${where}: key at ${t} is not after the previous one (${last})`);
    if (s > duration + 1e-6) throw new Error(`${where}: key at ${t} is after the clip's end (${duration})`);
    last = s;
    return { t: s, v };
  });
};

function compile(sheet) {
  if (sheet.format !== 'longroad-choreo' || sheet.version !== 1) throw new Error('not a longroad-choreo version 1 sheet');
  const fps = sheet.fps || FPS, duration = snap(sheet.duration, fps);
  let prev = -1;
  for (const b of sheet.beats || []) {
    if (b.t < prev) throw new Error(`beat ${b.name} is out of order`);
    if (b.t > duration) throw new Error(`beat ${b.name} is after the clip's end`);
    prev = b.t;
  }
  const clip = {
    $schema: './clip.schema.json', format: 'longroad-clip', version: 3, name: sheet.name, title: sheet.title, note: sheet.note,
    duration, fps, loop: null, ...sheet.clip,
  };
  if (clip.events) clip.events = clip.events.map(e => ({ ...e, t: snap(e.t, fps) }));
  clip.bones = {};
  for (const [id, list] of Object.entries(sheet.bones || {})) {
    const [bone, channel] = id.split('.');
    (clip.bones[bone] = clip.bones[bone] || {})[channel] = keys(list, fps, `bones.${id}`, duration);
  }
  clip.ik = {};
  for (const [name, spec] of Object.entries(sheet.ik || {})) {
    const out = {};
    for (const [field, value] of Object.entries(spec)) {
      if (Array.isArray(value)) out[field] = keys(value, fps, `ik.${name}.${field}`, duration);
      else if (value && value.same) {
        const [bone, channel] = value.same.split('.');
        const source = clip.bones[bone] && clip.bones[bone][channel];
        if (!source) throw new Error(`ik.${name}.${field}: no bone channel ${value.same}`);
        out[field] = source.filter(k => k.t >= snap(value.from || 0, fps) && k.t <= (value.until === undefined ? 1e9 : snap(value.until, fps))).map(k => ({ ...k }));
      } else out[field] = value;
    }
    clip.ik[name] = out;
  }
  clip.swaps = {};
  for (const [part, list] of Object.entries(sheet.swaps || {})) clip.swaps[part] = keys(list, fps, `swaps.${part}`, duration);
  clip.order = sheet.order ? keys(sheet.order, fps, 'order', duration) : [];
  // key order of the file: the header, then bones, ik, swaps, order, events (the order the library's clips use)
  const ordered = {};
  for (const k of ['$schema', 'format', 'version', 'name', 'title', 'note', 'duration', 'fps', 'loop', 'layer', 'fade', 'entry', 'exit', 'stage',
    'bones', 'ik', 'swaps', 'order', 'events', 'pins', 'springs']) if (clip[k] !== undefined) ordered[k] = clip[k];
  for (const k of Object.keys(clip)) if (ordered[k] === undefined) ordered[k] = clip[k];
  return ordered;
}

// One key per line, as the library's clips are written
const write = clip => JSON.stringify(clip, null, 2)
  .replace(/\{\n\s+"t": ([-0-9.e]+),\n\s+"v": ([^\n]+?)\n\s+\}/g, '{ "t": $1, "v": $2 }')
  .replace(/\{\n\s+"t": ([-0-9.e]+),\n\s+"v": ([^\n]+?),\n\s+"ease": ([^\n]+?)\n\s+\}/g, '{ "t": $1, "v": $2, "ease": $3 }')
  + '\n';

if (require.main === module) {
  const args = process.argv.slice(2), file = args.find(a => !a.startsWith('--'));
  if (!file) { console.error('usage: node tools/choreo.js <sheet.json> [--out clip.json]'); process.exit(2); }
  const out = args.includes('--out') ? args[args.indexOf('--out') + 1] : null;
  const text = write(compile(JSON.parse(fs.readFileSync(file, 'utf8'))));
  if (out) fs.writeFileSync(out, text); else process.stdout.write(text);
}
module.exports = { compile, write };
