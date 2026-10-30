// Motion tools for agents that change the figure's actions from a prompt in words (docs/handoffs/prompt-to-motion.md, the repo skill
// .claude/skills/figure-motion): edit a clip by intent, see it, measure it. A clip argument is a canonical clip's name (clips/) or a
// path to a clip file.
//
//   node tools/motion.js ops                                   # the operations and their arguments
//   node tools/motion.js poses                                 # the poses the pose operation knows
//   node tools/motion.js tune <clip> <op> [--arg value ...] [+ <op> ...] [--name new_name] [--out file.json] [--save-edits edits.json --prompt "…"]
//   node tools/motion.js apply <edits.json> [--out file.json]  # an edit list (format longroad-motion-edits): the prompt's changes in one file
//   node tools/motion.js stats <clip> [--json]                 # measures and animation checks, in plain words
//   node tools/motion.js check <clip>                          # the schema, the parser and clip_check's lints, with the canonical clips
//   node tools/motion.js preview <clip> [--out dir] [--gif scene|plain|none] [--label 文字] [--count 12]
//   node tools/motion.js compare <a> <b> [<c>] [--labels 原来,慢一点] [--out dir] [--name base] [--gif scene|plain|none] [--tall false]
//
// preview writes <name>.gif (the scene of the review GIFs: walk in, stop, act, walk on), <name>-sheet.png (a contact sheet: frames
// across the clip with onion skin) and <name>-paths.png (the paths of the head, hands, hip and ankles, and their speeds). compare
// writes the same side by side, its scenes in the Home picture's taller shape so the figure stays large (--tall false: the wide one);
// --gif plain draws the figures large on paper, from the clip's start. Default folder: build/motion/ (ignored by git). tune and apply
// print the result to stdout unless --out is given, and a one-line summary per operation to stderr. Needs Node; preview and compare
// also Playwright with Chromium, and ffmpeg.
'use strict';
const fs = require('fs'), path = require('path');
const { lab } = require('./motion/context.js');

const camel = s => s.replace(/-([a-z])/g, (_, ch) => ch.toUpperCase());
const parseValue = v => {
  if (v === undefined) return true;
  if (v === 'true' || v === 'false') return v === 'true';
  if (/^-?(\d+\.?\d*|\.\d+)(e-?\d+)?$/i.test(v)) return +v;
  if (/^[[{]/.test(v)) { try { return JSON.parse(v); } catch (e) { /* a string after all */ } }
  return v;
};
// argv -> { pos: [...], opts: { key: value } }; a `--key` with no value is true
function parseArgs(argv) {
  const pos = [], opts = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith('--')) { const k = camel(a.slice(2)), v = argv[i + 1] !== undefined && !argv[i + 1].startsWith('--') && argv[i + 1] !== '+' ? argv[++i] : undefined; opts[k] = parseValue(v); }
    else pos.push(a);
  }
  return { pos, opts };
}
const GLOBAL = ['out', 'name', 'saveEdits', 'title', 'note', 'prompt'];
const writeFile = (file, text) => { fs.mkdirSync(path.dirname(path.resolve(file)), { recursive: true }); fs.writeFileSync(file, text); console.error(`wrote ${file}`); };
function writeClip(L, clip, out) {
  const text = L.MT.clipJSON(clip);
  if (out) writeFile(out, text);
  else process.stdout.write(text);
}
function die(msg) { console.error(msg); process.exit(1); }

function cmdOps(L) {
  for (const [name, op] of Object.entries(L.MT.OPS)) {
    console.log(`${name}: ${op.help}`);
    for (const [k, v] of Object.entries(op.args)) console.log(`    --${k.replace(/[A-Z]/g, m => '-' + m.toLowerCase())}  ${v}`);
  }
  console.log(`\nbody parts: ${Object.keys(L.MT.GROUPS).join(', ')} (aliases ${Object.entries(L.MT.ALIASES).map(([a, b]) => `${a}=${b}`).join(', ')}), a bone (${L.R.RIG_BONES.join(', ')}), or several joined by commas`);
}
function cmdPoses(L) {
  for (const [name, p] of Object.entries(L.ctx.poses)) console.log(`${name.padEnd(12)} ${p.title}  (${p.source})`);
  console.log('\nor "clip@t": the solved pose of any clip at a time, e.g. stretch@1.4');
}
// tune <clip> <op> [args] [+ <op> [args]] ...
function cmdTune(L, argv) {
  const [clipArg, ...rest] = argv;
  if (!clipArg) die('tune: which clip?');
  const groups = [[]]; for (const a of rest) { if (a === '+') groups.push([]); else groups[groups.length - 1].push(a); }
  const edits = [], global = {};
  for (const g of groups) {
    const { pos, opts } = parseArgs(g);
    for (const k of GLOBAL) if (k in opts) { global[k] = opts[k]; delete opts[k]; }
    if (!pos.length) continue;
    edits.push({ op: pos[0], ...opts });
  }
  if (global.name || global.title || global.note) edits.push({ op: 'rename', ...(global.name ? { name: global.name } : {}), ...(global.title ? { title: global.title } : {}), ...(global.note ? { note: global.note } : {}) });
  const { clip } = L.resolve(clipArg);
  const r = L.MT.applyEdits(clip, edits, L.ctx);
  r.summaries.forEach(s => console.error(`- ${s}`));
  if (global.saveEdits) {
    const doc = { format: L.MT.EDITS_FORMAT, version: 1, ...(global.prompt ? { prompt: String(global.prompt) } : {}), source: clipArg, edits };
    writeFile(global.saveEdits, L.MT.prettyJSON(doc));
  }
  writeClip(L, r.clip, global.out);
}
// An edit list: { format: "longroad-motion-edits", version: 1, prompt?, source, name?, title?, note?, edits: [{ op, ... }] }
function loadEdits(L, file) {
  const doc = JSON.parse(fs.readFileSync(file, 'utf8'));
  if (doc.format !== L.MT.EDITS_FORMAT) throw new Error(`${file}: format must be "${L.MT.EDITS_FORMAT}"`);
  const rel = path.resolve(path.dirname(file), doc.source || '');
  const { clip } = doc.source && doc.source.endsWith('.json') && fs.existsSync(rel) ? L.resolve(rel) : L.resolve(doc.source);
  const edits = doc.edits.slice();
  const ren = {}; for (const k of ['name', 'title', 'note']) if (doc[k] !== undefined) ren[k] = doc[k];
  if (Object.keys(ren).length) edits.push({ op: 'rename', ...ren });
  return { doc, clip, edits };
}
function cmdApply(L, argv) {
  const { pos, opts } = parseArgs(argv);
  if (!pos[0]) die('apply: which edit list?');
  const { doc, clip, edits } = loadEdits(L, pos[0]);
  if (doc.prompt) console.error(`prompt: ${doc.prompt}`);
  const r = L.MT.applyEdits(clip, edits, L.ctx);
  r.summaries.forEach(s => console.error(`- ${s}`));
  writeClip(L, r.clip, opts.out);
}
function cmdStats(L, argv) {
  const { pos, opts } = parseArgs(argv);
  const { clip } = L.resolve(pos[0]);
  const { clipStats, formatStats } = require('./motion/stats.js');
  const S = clipStats(L, clip);
  if (opts.json) console.log(JSON.stringify(S, (k, v) => typeof v === 'number' ? Math.round(v * 1000) / 1000 : v, 1));
  else console.log(formatStats(S));
}
function cmdCheck(L, argv) {
  const { pos } = parseArgs(argv);
  const { clip, file } = L.resolve(pos[0]);
  const { validate, lintClip } = require('./clip_check.js');
  const schema = JSON.parse(fs.readFileSync(path.join(L.CLIPS_DIR, 'clip.schema.json'), 'utf8'));
  const errs = validate(schema, clip);
  if (path.basename(file, '.json') !== clip.name) errs.push(`file name ${path.basename(file)} does not match name "${clip.name}" (fine for a variant kept outside clips/)`);
  let parsed = {};
  try { for (const [k, v] of Object.entries(L.setWith(clip))) parsed[k] = L.R.parseClip(v); } catch (e) { errs.push(e.message); }
  const lint = parsed[clip.name] ? lintClip(clip.name, parsed, L.ART, L.WALKS) : { errors: ['not parsed'], warnings: [] };
  console.log(`${errs.length ? 'schema/parse: ' + errs.join('; ') : 'schema and parser: ok'}`);
  console.log(`lints: ${lint.errors.length} errors, ${lint.warnings.length} warnings`);
  for (const e of lint.errors) console.log(`  error: ${e}`);
  for (const w of lint.warnings) console.log(`  warning: ${w}`);
  const bad = lint.errors.length + errs.filter(e => !/fine for a variant/.test(e)).length;
  process.exit(bad ? 1 : 0);
}
async function cmdPreview(L, argv, compare) {
  const { pos, opts } = parseArgs(argv);
  if (!pos.length) die(`${compare ? 'compare' : 'preview'}: which clip${compare ? 's' : ''}?`);
  if (compare && pos.length < 2) die('compare: give two or three clips');
  const labels = opts.labels ? String(opts.labels).split(',') : opts.label ? [String(opts.label)] : [];
  const items = pos.map((arg, k) => {
    const { clip, file } = L.resolve(arg);
    return { clips: L.setWith(clip), name: clip.name, label: labels[k] || path.basename(file, '.json'), file };
  });
  const base = opts.name || (compare ? `compare-${items.map(i => path.basename(i.file, '.json')).join('-')}` : path.basename(items[0].file, '.json'));
  const moves = items.map(i => L.MT.findMoves(i.clips[i.name], 'body'));
  const { render } = require('./motion/render.js');
  const out = opts.out || path.join(L.ROOT, 'build', 'motion');
  const r = await render(items.map(({ clips, name, label }) => ({ clips, name, label })), { out, base, gif: opts.gif || 'scene', count: opts.count || 12, moves, slope: opts.slope === undefined ? 5 : opts.slope,
    sheet: opts.sheet !== false, paths: opts.paths !== false, ...(opts.tall !== undefined ? { tall: opts.tall } : {}) });
  for (const f of r.written) console.log(f);
}

async function main() {
  const [cmd, ...argv] = process.argv.slice(2);
  const L = lab();
  switch (cmd) {
    case 'ops': return cmdOps(L);
    case 'poses': return cmdPoses(L);
    case 'tune': return cmdTune(L, argv);
    case 'apply': return cmdApply(L, argv);
    case 'stats': return cmdStats(L, argv);
    case 'check': return cmdCheck(L, argv);
    case 'preview': return cmdPreview(L, argv, false);
    case 'compare': return cmdPreview(L, argv, true);
    default: die('usage: node tools/motion.js ops | poses | tune | apply | stats | check | preview | compare (see the head of tools/motion.js)');
  }
}
if (require.main === module) main().catch(e => die(e.stack || String(e)));
module.exports = { parseArgs, loadEdits };
