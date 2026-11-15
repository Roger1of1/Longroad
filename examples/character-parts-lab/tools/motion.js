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
//   node tools/motion.js compose <beats.json> [--style old] [--out file.json]   # a beat sheet (longroad-motion-beats) -> a new clip (+ its chain)
//   node tools/motion.js style <clip> --style old,tired [--amount 1] [--out file.json]   # an age, energy or mood over a whole clip
//   node tools/motion.js styles                                # the styles and their amounts
//   node tools/motion.js make <beats.json | clip | edits.json> [--style old,tired] [--amount 1] [--character <id>] [--variants 3]
//        [--against <clip>] [--labels A,B] [--out dir] [--name slug] [--gif scene|plain|none] [--paths] [--preview false]
//                                                              # compose (or take the clip), style, check, stats, pictures; a plain report
//   node tools/motion.js audit [<clip> ...]                    # the side-view checks (default: clips/ and the worked examples)
//   node tools/motion.js audit --transitions [<clip> ...] [--json] [--min 1] [--top 4] [--strips dir]
//                                                              # every clip played in context (walk in, stop, act, walk on; over the walk;
//                                                              # sit down, rest, act, stand up) and its boundaries measured, ranked by how
//                                                              # visible the worst problem is (tools/motion/transitions.js); --strips: a
//                                                              # PNG per clip and context, a row of frames over each boundary
//   node tools/motion.js smooth [<clip> ...] [--out scores.json] [--compare old.json] [--top 15] [--md] [--pacing]
//        [--shimmer probe.json] [--ablation false]
//                                                              # the player's smoothness (tools/motion/smoothness.js): pops, C1 breaks,
//                                                              # jerk, foot skate, jitter, swaps and eyes per clip and per transition;
//                                                              # --out: the raw scores (format longroad-smoothness), --compare: what
//                                                              # moved against an earlier file; --pacing: the 30 fps frame-pacing
//                                                              # model; --shimmer: the app probe's strip numbers (app-probe run.sh shimmer)
//
// preview writes <name>.gif (the scene of the review GIFs: walk in, stop, act, walk on), <name>-sheet.png (a contact sheet: frames
// across the clip with onion skin) and <name>-paths.png (the paths of the head, hands, hip and ankles, and their speeds). compare
// writes the same side by side, its scenes in the Home picture's taller shape so the figure stays large (--tall false: the wide one);
// --gif plain draws the figures large on paper, from the clip's start; with --focus x0,y0,x1,y1 (rig units from the clip's start, y up)
// it draws only that box, a close-up (the arm of a scratch: --focus -0.9,3.7,1.1,5.7). Default folder: build/motion/ (ignored by
// git). tune and apply print the result to stdout unless --out is given, and a one-line summary per operation to stderr. make writes into build/motion/<name>/
// by default: the clip(s), <name>.gif and <name>-sheet.png (with variants or --against: <name>-compare.gif and -sheet.png), and prints one
// paragraph per clip ending in a verdict (ready to show, look closely, fix first). --character <id> picks the figure
// (tools/motion/context.js lab({ character }); docs/handoffs/characters.md).
// --player '<json>' (audit --transitions, smooth, preview, compare): options for the players they make, e.g. '{"gapFades":false}';
// compare --players '[{...}, {...}]': per clip, so one clip can be shown with a player option off and on side by side.
// Needs Node; preview, compare and make's pictures also Playwright with Chromium, and ffmpeg.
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
const readJSON = file => JSON.parse(fs.readFileSync(file, 'utf8'));
// The operations' context plus what compose needs: the canonical clips and the pose library's swaps, draw order and postures
function composeCtx(L) {
  if (L.composeCtx) return L.composeCtx;
  const poseExtras = {}, pf = path.join(L.CLIPS_DIR, 'poses.json');
  if (fs.existsSync(pf)) {
    const d = readJSON(pf);
    const list = Array.isArray(d.poses) ? d.poses : Object.entries(d.poses || {}).map(([name, p]) => ({ name, ...p }));
    for (const p of list) if (p.name) poseExtras[p.name] = { swaps: p.swaps, order: p.order, posture: p.posture };
  }
  // Where sit_idle's hands rest at its start, in the thighs' spaces (a seated sheet's resting contacts; the hand's end, as reach: hand)
  let seatedHands = null;
  if (L.clips.sit_idle) {
    const player = L.R.createActionPlayer(L.ART, L.WALKS, { clips: {} }), K = player.rig.kin, J = player.evalStatic(L.clips.sit_idle, 0).J;
    const r4 = x => Math.round(x * 1e4) / 1e4;
    seatedHands = [0, 1].map(h => {
      const B = K.boneFrame(`thigh${h}`, J), p = J.arm[h].hand, d = { x: p.x - B.o.x, y: p.y - B.o.y };
      return { space: `thigh${h}`, x: r4(d.x * B.f.x + d.y * B.f.y), y: r4(d.x * B.u.x + d.y * B.u.y), fold: 'forward' };
    });
  }
  L.composeCtx = { ...L.ctx, clips: L.clips, poseExtras, seatedHands };
  return L.composeCtx;
}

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
// A variant file's chain: the clip files beside it whose exit.next leads to it (a composed seated clip's sit, <name>_in.json), so that
// stats, check, preview and audit play it as the app would
function chainBeside(L, clip, file) {
  const dir = path.dirname(file), out = [];
  if (!file || path.resolve(dir) === path.resolve(L.CLIPS_DIR) || !fs.existsSync(dir)) return out;
  for (const f of fs.readdirSync(dir).filter(f => f.endsWith('.json') && !/\.(edits|beats)\.json$/.test(f)).sort()) {
    if (path.resolve(dir, f) === path.resolve(file)) continue;
    let x; try { x = readJSON(path.join(dir, f)); } catch (e) { continue; }
    if (x.format === L.R.CLIP_FORMAT && x.name !== clip.name && x.exit && [].concat(x.exit.next || []).some(n => (n.name || n) === clip.name)) out.push(x);
  }
  return out;
}
function cmdStats(L, argv) {
  const { pos, opts } = parseArgs(argv);
  const { clip, file } = L.resolve(pos[0]);
  const { clipStats, formatStats } = require('./motion/stats.js');
  // (a seated clip no clip chains into is measured as the app plays it, after its sit chain's sit down and rest: seatedLeadIn)
  const S = clipStats(L, clip, { clips: seatedLeadIn(L.setWith(...chainBeside(L, clip, file), clip), clip.name).clips });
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
  try { for (const [k, v] of Object.entries(L.setWith(...chainBeside(L, clip, file), clip))) parsed[k] = L.R.parseClip(v); } catch (e) { errs.push(e.message); }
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
  // --player <json>: player options for every item; --players <json list>: per item (a player option off and on, side by side)
  const players = Array.isArray(opts.players) ? opts.players : null;
  const items = pos.map((arg, k) => {
    const { clip, file } = L.resolve(arg), lead = seatedLeadIn(L.setWith(...chainBeside(L, clip, file), clip), clip.name);
    const player = Object.assign({}, opts.player && typeof opts.player === 'object' ? opts.player : {}, players && players[k] ? players[k] : {});
    return { clips: lead.clips, name: clip.name, label: labels[k] || path.basename(file, '.json'), file, play: lead.play, player };
  });
  const base = opts.name || (compare ? `compare-${items.map(i => path.basename(i.file, '.json')).join('-')}` : path.basename(items[0].file, '.json'));
  const moves = items.map(i => L.MT.findMoves(i.clips[i.name], 'body'));
  const { render } = require('./motion/render.js');
  const out = opts.out || path.join(L.ROOT, 'build', 'motion');
  const r = await render(items.map(({ clips, name, label, play }) => ({ clips, name, label, play })), { out, base, gif: opts.gif || 'scene', count: opts.count || 12, moves, slope: opts.slope === undefined ? 5 : opts.slope,
    sheet: opts.sheet !== false, paths: opts.paths !== false, ...(opts.tall !== undefined ? { tall: opts.tall } : {}), ...(opts.width ? { width: +opts.width } : {}),
    ...(opts.focus ? { focus: String(opts.focus).split(',').map(Number) } : {}), ...(L.character ? { character: L.character } : {}) });
  for (const f of r.written) console.log(f);
}

// compose <beats.json>: the clip (stdout, or --out) and its chained clips beside it
function cmdCompose(L, argv) {
  const { pos, opts } = parseArgs(argv);
  if (!pos[0]) die('compose: which beat sheet?');
  const sheet = readJSON(pos[0]);
  if (opts.style) sheet.style = [...[].concat(sheet.style || []), ...String(opts.style).split(',')];
  const r = L.MT.compose(sheet, composeCtx(L));
  r.summaries.forEach(x => console.error(`- ${x}`));
  writeClip(L, r.clip, opts.out);
  for (const x of r.extras) {
    if (opts.out) writeFile(path.join(path.dirname(opts.out), `${x.name}.json`), L.MT.clipJSON(x));
    else console.error(`(the chained clip ${x.name} is not written without --out)`);
  }
}
function cmdStyle(L, argv) {
  const { pos, opts } = parseArgs(argv);
  if (!pos[0] || !opts.style) die('style: node tools/motion.js style <clip> --style old[,tired] [--amount 1] [--out file.json]');
  const { clip } = L.resolve(pos[0]);
  const r = L.MT.apply(clip, { op: 'style', style: String(opts.style), ...(opts.amount !== undefined ? { amount: opts.amount } : {}) }, composeCtx(L));
  console.error(`- ${r.summary}`);
  writeClip(L, { ...r.clip, name: opts.name || (r.changed ? `${clip.name}_${String(opts.style).replace(/,/g, '_')}` : clip.name) }, opts.out);
}
function cmdStyles(L) {
  for (const [name, S] of Object.entries(L.MT.STYLES)) {
    const p = [];
    if (S.time) p.push(`time x${S.time}`);
    if (S.amplitude) p.push(`range x${S.amplitude}`);
    if (S.armAmplitude) p.push(`arm gestures x${S.armAmplitude}`);
    if (S.armCap) p.push(`raised arms under ${S.armCap}°`);
    if (S.ease) p.push(`ease ${S.ease}`);
    if (S.delay) p.push(`head ${S.delay} frames late`);
    if (S.holds) p.push(`+${S.holds.add} s holds after moves of size ${S.holds.size}+`);
    if (S.posture) p.push(`posture ${Object.entries(S.posture).map(([k, v]) => `${k} ${v > 0 ? '+' : ''}${v}`).join(', ')}`);
    if (S.eye) p.push(`eye ${S.eye}`);
    console.log(`${name.padEnd(7)} ${S.group.padEnd(7)} ${S.title}  ${p.length ? p.join('; ') : S.note}`);
  }
  console.log('\nsources: docs/handoffs/prompt-to-motion.md, "Styles"');
}
// A make input: a beat sheet, an edit list, a clip file or a canonical clip's name
function loadInput(L, arg) {
  if (arg && arg.endsWith('.json') && fs.existsSync(arg)) {
    const doc = readJSON(arg);
    if (doc.format === L.MT.BEATS_FORMAT) return { kind: 'beats', doc, file: path.resolve(arg) };
    if (doc.format === L.MT.EDITS_FORMAT) { const { clip, edits } = loadEdits(L, arg); return { kind: 'edits', doc, clip: L.MT.applyEdits(clip, edits, composeCtx(L)).clip, file: path.resolve(arg) }; }
  }
  const { clip, file } = L.resolve(arg);
  return { kind: 'clip', clip, file };
}
// The schema, the parser and clip_check's lints for a clip played with its chained clips
function checkClip(L, clip, extras) {
  const { validate, lintClip } = require('./clip_check.js');
  const problems = validate(readJSON(path.join(L.CLIPS_DIR, 'clip.schema.json')), JSON.parse(L.MT.clipJSON(clip)));
  const parsed = {};
  try { for (const [k, v] of Object.entries(L.setWith(clip, ...(extras || [])))) parsed[k] = L.R.parseClip(v); } catch (e) { problems.push(e.message); }
  const lint = parsed[clip.name] ? lintClip(clip.name, parsed, L.ART, L.WALKS) : { errors: ['not parsed'], warnings: [] };
  return { problems, lint };
}
// The clip a scene starts from: the head of a seated clip's chain (its sit), as recordClip finds it
function chainHead(clips, name) {
  const nextsOf = x => Array.isArray(x.exit && x.exit.next) ? x.exit.next.map(n => n.name) : x.exit && x.exit.next ? [x.exit.next] : [];
  let head = name;
  for (let k = 0; k < 8 && clips[head].entry && clips[head].entry.posture === 'seated'; k++) {
    const pred = Object.keys(clips).find(n => nextsOf(clips[n]).includes(head));
    if (!pred) break;
    head = pred;
  }
  return head;
}
// A seated clip that no clip chains into (the library's seated actions, the reading on the ground) plays as the app plays it
// (FigureActionStage: its sit chain's sit down, a rest on the chain's loop, the clip, then the loop and the stand up by its own exit;
// on the stone sit_down and sit_idle, on the ground sit_ground_down and sit_ground_idle: clip_check.js SEAT_CHAINS), not crossfaded
// in from the stand: the scene and the sheets get copies of the sit down and the rest chained into it (<name>_sit, <name>_rest).
// Returns { clips, play: the clip the scene starts }
function seatedLeadIn(clips, name) {
  const c = clips[name], copy = x => JSON.parse(JSON.stringify(x));
  const [down, idle] = c && c.stage ? require('./clip_check.js').seatChainOf(c) : ['sit_down', 'sit_idle'];
  if (!c || !c.entry || c.entry.posture !== 'seated' || chainHead(clips, name) !== name || !clips[down] || !clips[idle]) return { clips, play: chainHead(clips, name) };
  const rest = { ...copy(clips[idle]), name: `${name}_rest`, exit: { ...clips[idle].exit, next: name } };
  const sit = { ...copy(clips[down]), name: `${name}_sit`, exit: { ...clips[down].exit, next: rest.name } };
  return { clips: { ...clips, [sit.name]: sit, [rest.name]: rest }, play: sit.name };
}
// make --variants for a beat sheet: amounts and seeds of the compiler's options
const SHEET_VARIANTS = [
  { label: 'A', note: 'as written', o: {} },
  { label: 'B', note: 'livelier: anticipation and follow-through x1.75, one more frame of overlap', o: { anticipation: 1.75, followThrough: 1.75, overlap: 1, seed: 1 } },
  { label: 'C', note: 'calmer: half the anticipation and follow-through, moving holds drifting x1.5', o: { anticipation: 0.5, followThrough: 0.5, drift: 1.5, seed: 2 } },
];
function sheetVariant(MT, sheet, v) {
  const s = JSON.parse(JSON.stringify(sheet));
  if (!Object.keys(v.o).length) return s;
  const o = Object.assign({}, MT.COMPOSE_DEFAULTS, s.options || {}), r4 = x => Math.round(x * 1e4) / 1e4;
  for (const k of ['anticipation', 'followThrough', 'drift']) if (v.o[k]) o[k] = r4(o[k] * v.o[k]);
  if (v.o.overlap) o.overlap += v.o.overlap;
  if (v.o.seed) o.seed += v.o.seed;
  s.options = Object.fromEntries(Object.entries(o).filter(([k, x]) => x !== MT.COMPOSE_DEFAULTS[k] || (sheet.options && k in sheet.options)));
  return s;
}
// make: from a sentence's beat sheet (or a clip) to a verdict in one command: compose, style, check, stats, pictures, a plain report
async function cmdMake(L, argv, character) {
  const { pos, opts } = parseArgs(argv);
  if (!pos[0]) die('make: node tools/motion.js make <beats.json | clip | edits.json> [--style old] [--variants 3] [--character id]');
  const ctx = composeCtx(L), MT = L.MT, input = loadInput(L, pos[0]);
  const styles = opts.style ? String(opts.style).split(',').filter(Boolean) : [];
  const n = Math.max(1, Math.min(3, opts.variants === true ? 3 : +(opts.variants || 1)));
  const made = [];
  if (input.kind === 'beats') {
    const base = input.doc;
    for (let k = 0; k < n; k++) {
      const v = SHEET_VARIANTS[k], sheet = sheetVariant(MT, base, n > 1 ? v : SHEET_VARIANTS[0]);
      if (styles.length) sheet.style = [...[].concat(sheet.style || []), ...styles];
      sheet.name = `${opts.name || base.name}${n > 1 ? `_${v.label.toLowerCase()}` : ''}`;
      const r = MT.compose(sheet, ctx);
      made.push({ clip: r.clip, extras: r.extras, how: n > 1 ? `variant ${v.label}, ${v.note}` : 'as written', label: n > 1 ? `${v.label}` : (base.title || base.name) });
    }
  } else {
    const strength = [1, 1.4, 0.6], a0 = opts.amount !== undefined ? +opts.amount : 1;
    for (let k = 0; k < n; k++) {
      const edits = styles.length ? [{ op: 'style', style: styles.join(','), ...(a0 * strength[k] !== 1 ? { amount: Math.round(a0 * strength[k] * 100) / 100 } : {}) }]
        : k ? [{ op: 'vary', seed: k + 1 }, { op: 'micro', seed: k + 1 }] : [];
      const r = MT.applyEdits(input.clip, edits, ctx);
      const name = `${opts.name || input.clip.name}${styles.length && !opts.name ? `_${styles.join('_')}` : ''}${n > 1 ? `_${'abc'[k]}` : ''}`;
      made.push({ clip: { ...r.clip, name }, extras: [], label: n > 1 ? 'ABC'[k] : (r.clip.title || name),
        how: styles.length ? `style ${styles.join(',')} at strength ${Math.round(a0 * strength[k] * 100) / 100}` : k ? `seed ${k + 1} of vary and micro` : 'as it is' });
    }
  }
  const slug = opts.name || (input.kind === 'beats' ? input.doc.name : made[0].clip.name.replace(/_[abc]$/, ''));
  const out = opts.out || path.join(L.ROOT, 'build', 'motion', slug), files = [];
  fs.mkdirSync(out, { recursive: true });
  for (const m of made) for (const c of [m.clip, ...m.extras]) { const f = path.join(out, `${c.name}.json`); fs.writeFileSync(f, MT.clipJSON(c)); files.push(f); }
  // Check and measure each clip with its chain
  const { clipStats } = require('./motion/stats.js');
  for (const m of made) {
    m.check = checkClip(L, m.clip, m.extras);
    m.stats = clipStats(L, m.clip, { clips: L.setWith(m.clip, ...m.extras) });
    m.W = m.stats.findings.filter(f => f.level === 'warning'); m.N = m.stats.findings.filter(f => f.level === 'note');
    const errors = m.check.problems.length + m.check.lint.errors.length;
    const serious = m.W.filter(f => /joint limits|side view/.test(f.check) || (f.check === 'weight' && /slides|into the ground/.test(f.text)));
    m.verdict = errors || serious.length ? 'fix first' : m.W.length || m.check.lint.warnings.length ? 'look closely' : 'ready to show';
  }
  // Pictures: the scene GIF and the contact sheet, side by side when there are variants or a clip to compare against
  if (opts.preview !== false) {
    const { render } = require('./motion/render.js');
    // (a beat sheet's reference and labels are the defaults for --against and --labels)
    const doc = input.kind === 'beats' ? input.doc : {}, against = opts.against || doc.reference;
    const labels = opts.labels ? String(opts.labels).split(',') : doc.labels ? [].concat(doc.labels) : null, items = [];
    if (against) { const { clip } = L.resolve(String(against)), lead = seatedLeadIn(L.setWith(clip), clip.name); items.push({ clips: lead.clips, name: clip.name, label: '原来', play: lead.play }); }
    for (const m of made) { const lead = seatedLeadIn(L.setWith(m.clip, ...m.extras), m.clip.name); items.push({ clips: lead.clips, name: m.clip.name, label: m.label, play: lead.play }); }
    if (labels) items.forEach((it, k) => { if (labels[k]) it.label = labels[k]; });
    const r = await render(items, { out, base: items.length > 1 ? `${slug}-compare` : slug, gif: opts.gif || 'scene', count: opts.count || 12,
      moves: items.map(i => MT.findMoves(i.clips[i.name], 'body')), slope: opts.slope === undefined ? 5 : opts.slope, sheet: true, paths: !!opts.paths, character });
    files.push(...r.written);
  }
  // The report: one plain paragraph per clip, ending in a verdict
  const f2 = x => String(+(+x).toFixed(2));
  for (const m of made) {
    const c = m.clip, S = m.stats, lint = m.check.lint, side = S.findings.filter(f => f.check === 'side view');
    const mask = Object.keys(c.layer.mask || {}), on = mask.length >= 13 ? 'the upper body' : mask.join(', ');
    const from = input.kind === 'beats' ? 'the beat sheet' : input.kind === 'edits' ? 'the edit list' : 'the clip';
    console.log([
      `Made ${c.name}${c.title ? ` (${c.title})` : ''} from ${from}, ${m.how}: ${f2(c.duration)} s, ${c.layer.track} track (${c.layer.mode || 'override'}) on ${on},`,
      `${c.entry.posture || 'any posture'} to ${c.exit.posture || 'any posture'}${c.exit.next ? `, then ${[].concat(c.exit.next).map(x => x.name || x).join(' or ')}` : ''}${m.extras.length ? `, after ${m.extras.map(x => x.name).join(', ')}` : ''};`,
      `${S.info.keys} keys, ${S.moves.length} moves.`,
      `Check: ${m.check.problems.length ? `schema/parser: ${m.check.problems.join('; ')}` : 'schema and parser ok'}, lints ${lint.errors.length} errors and ${lint.warnings.length} warnings${[...lint.errors, ...lint.warnings].length ? ` (${[...lint.errors, ...lint.warnings].join('; ')})` : ''}.`,
      `Stats: ${m.W.length ? `${m.W.length} warnings (${m.W.map(f => `${f.check}: ${f.text}`).join(' / ')})` : 'no warnings'}${m.N.length ? `, ${m.N.length} notes (${[...new Set(m.N.map(f => f.check))].join(', ')})` : ''}.`,
      `Side view: ${side.length ? side.map(f => f.text.split(':')[0]).join('; ') : 'no broken-looking arm or elbow, the face clear, no hand lost in the head'}.`,
      `Verdict: ${m.verdict}${{ 'ready to show': ': read the contact sheet yourself, then show Roger the GIF', 'look closely': ': read the warnings and the contact sheet before showing Roger', 'fix first': ': fix the errors and the side-view, joint or foot warnings, then make it again' }[m.verdict]}.`,
    ].join(' ') + '\n');
  }
  if (character && !L.character) console.log(`Note: --character ${character} was ignored: tools/motion/context.js did not load that figure; the clips were made and drawn on the default figure.\n`);
  console.log(`Files:\n${files.map(f => `  ${path.relative(process.cwd(), f)}`).join('\n')}`);
}
// audit --transitions: every clip played in context (walk in, stop, act, walk on; over the walk; the sit chain) and its boundaries
// measured (tools/motion/transitions.js), ranked by how visible the worst problem is. A variant file is played with the clips beside
// it that chain into it, in place of the canonical clip of the same name
function cmdAuditTransitions(L, argv) {
  const { pos, opts } = parseArgs(argv);
  const { auditTransitions, formatTransitions } = require('./motion/transitions.js');
  const args = pos.length ? pos : Object.keys(L.clips);
  const results = [], sets = [];
  for (const a of args) {
    const { clip, file } = L.resolve(a), clips = L.setWith(...chainBeside(L, clip, file), clip);
    const r = auditTransitions(L, clip, { clips });
    r.file = path.relative(process.cwd(), file);
    results.push(r); sets.push(clips);
    if (!opts.json) console.error(`- ${clip.name}: score ${r.score.toFixed(1)}`);
  }
  // --strips <dir>: a PNG per clip and context, a row of frames over each of the clip's boundaries (the whole chain for a seated
  // context), and around its two most visible findings inside it, to look at what the numbers say
  if (opts.strips) {
    const { renderStrips } = require('./motion/render.js'), items = [], cols = 12, min = opts.min === undefined ? 1 : opts.min;
    const row = (label, a, b) => { const n = Math.max(2, Math.min(cols, Math.round((b - a) * 30) + 1)), times = []; for (let k = 0; k < n; k++) times.push(a + (b - a) * k / (n - 1)); return { label, times }; };
    results.forEach((r, k) => r.scenes.forEach(s => {
      const seated = ['seat', 'seated'].includes(s.kind), rows = [];
      for (const b of s.boundaries) if (['in', 'chain', 'out'].includes(b.kind) && (b.clip === r.name || seated)) rows.push(row(`${b.where} (${b.T0.toFixed(2)}–${b.T1.toFixed(2)} s)`, b.T0 - 0.2, b.T1 + 0.3));
      for (const f of s.findings.filter(x => x.boundary === 'inside' && x.vis >= min).slice(0, 2)) rows.push(row(`${f.where}: ${f.check}`, f.T - 0.4, f.T + 0.4));
      if (rows.length) items.push({ clips: sets[k], name: r.name, scene: { kind: s.kind }, rows, file: path.join(String(opts.strips), `${r.name}-${s.kind}.png`) });
    }));
    renderStrips(items).then(x => x.written.forEach(f => console.error(`wrote ${f}`)));
  }
  if (opts.json) {
    const slim = results.map(r => ({ name: r.name, title: r.title, file: r.file, score: r.score,
      scenes: r.scenes.map(s => ({ kind: s.kind, label: s.label, boundaries: s.boundaries })),
      findings: r.findings.map(f => ({ vis: f.vis, scene: f.scene, where: f.where, boundary: f.boundary, clip: f.clip, check: f.check, point: f.point, T: f.T, value: f.value, text: f.text })) }));
    console.log(JSON.stringify(slim, (k, v) => typeof v === 'number' ? Math.round(v * 1000) / 1000 : v, 1));
  } else console.log(formatTransitions(results, { top: opts.top || 4, min: opts.min === undefined ? 1 : opts.min }));
}
// smooth: the action player's smoothness over the clip library (tools/motion/smoothness.js), every clip in the transition audit's
// contexts with loops wrapped twice, and the walk, the stand and the stop and start alone. Clip arguments narrow the clips (a
// variant file plays in place of the canonical clip, with the clips beside it that chain into it). --out writes the raw scores,
// --compare <file> lists the scores that moved against an earlier --out (exit status 1 if any got worse with --strict), --md
// prints the tables as Markdown, --pacing adds the frame-pacing model, --shimmer <file> the app probe's strip shimmer
function cmdSmooth(L, argv) {
  const { pos, opts } = parseArgs(argv);
  const S = require('./motion/smoothness.js');
  let clips = L.clips, names;
  if (pos.length) {
    const extra = [];
    names = pos.map(a => { const { clip, file } = L.resolve(a); extra.push(...chainBeside(L, clip, file), clip); return clip.name; });
    clips = L.setWith(...extra);
  }
  const r = S.measureLibrary(L, { names, clips, ablation: opts.ablation !== false, log: m => console.error(`- ${m}`) });
  const extra = {};
  if (opts.pacing) extra.pacing = S.pacing(L);
  if (opts.shimmer) extra.shimmer = readJSON(String(opts.shimmer));
  const doc = S.toJSON(r, extra);
  if (opts.md) console.log(S.formatMarkdown(r, doc, { top: opts.top || 15 }));
  else console.log(S.formatText(r, { top: opts.top || 15 }));
  if (opts.out) writeFile(String(opts.out), S.stringify(doc));
  if (opts.compare) {
    const rows = S.compare(readJSON(String(opts.compare)), JSON.parse(JSON.stringify(doc)));
    console.log(`\nAgainst ${opts.compare}:\n${S.formatCompare(rows)}`);
    if (opts.strict && rows.some(x => x.verdict === 'worse')) process.exit(1);
  }
}
// audit: the side-view checks on many clips at once (a seated clip with the clips beside it that chain into it)
function cmdAudit(L, argv) {
  if (argv.includes('--transitions')) return cmdAuditTransitions(L, argv.filter(a => a !== '--transitions'));
  const { pos } = parseArgs(argv);
  const { sideViewOf } = require('./motion/stats.js');
  const EX = path.join(L.REPO, 'docs', 'specs', 'ui-mocks', 'actions');
  const clipFiles = d => fs.existsSync(d) ? fs.readdirSync(d).filter(f => f.endsWith('.json') && !/\.(edits|beats)\.json$/.test(f)).map(f => path.join(d, f)) : [];
  const args = pos.length ? pos : [...Object.keys(L.clips), ...clipFiles(path.join(EX, 'tuning-examples')), ...clipFiles(path.join(EX, 'compose-examples'))];
  let flagged = 0, n = 0;
  for (const a of args) {
    const { clip, file } = L.resolve(a);
    const found = sideViewOf(L, clip, { clips: L.setWith(...chainBeside(L, clip, file), clip) });
    n++; if (found.some(f => f.level === 'warning')) flagged++;
    console.log(`${clip.name.padEnd(30)} ${found.length ? found.map(f => `${f.level}: ${f.text}`).join(`\n${' '.repeat(31)}`) : 'clean'}`);
  }
  console.log(`\n${n} clips, ${flagged} with side-view warnings`);
}

async function main() {
  const [cmd, ...argv] = process.argv.slice(2);
  // --character <id>: the figure the tools load (characters/index.json), passed to lab()
  const ci = argv.indexOf('--character'), character = ci >= 0 ? argv[ci + 1] : null;
  if (ci >= 0) argv.splice(ci, 2);
  const L = lab(character ? { character } : undefined);
  // --player <json> (audit --transitions, smooth): player options for every player the measures make, e.g. '{"gapFades":false}'
  const pi = argv.indexOf('--player');
  if (pi >= 0 && cmd !== 'preview' && cmd !== 'compare') { L.playerOptions = JSON.parse(argv[pi + 1]); argv.splice(pi, 2); }
  switch (cmd) {
    case 'ops': return cmdOps(L);
    case 'poses': return cmdPoses(L);
    case 'tune': return cmdTune(L, argv);
    case 'apply': return cmdApply(L, argv);
    case 'stats': return cmdStats(L, argv);
    case 'check': return cmdCheck(L, argv);
    case 'preview': return cmdPreview(L, argv, false);
    case 'compare': return cmdPreview(L, argv, true);
    case 'compose': return cmdCompose(L, argv);
    case 'style': return cmdStyle(L, argv);
    case 'styles': return cmdStyles(L);
    case 'make': return cmdMake(L, argv, character);
    case 'audit': return cmdAudit(L, argv);
    case 'smooth': return cmdSmooth(L, argv);
    default: die('usage: node tools/motion.js ops | poses | styles | tune | apply | compose | style | make | stats | check | audit | smooth | preview | compare (see the head of tools/motion.js)');
  }
}
if (require.main === module) main().catch(e => die(e.stack || String(e)));
module.exports = { parseArgs, loadEdits, composeCtx, chainHead, seatedLeadIn, chainBeside, checkClip, sheetVariant, SHEET_VARIANTS };
