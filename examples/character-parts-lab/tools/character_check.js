// Characters (characters/<id>/, tools/character.py): what the rig measures of a body, every clip and pose played on it with the
// motion lints, and its contact image. tools/character.py runs it; Node, and Playwright with Chromium for the images.
//   node tools/character_check.js measure <id>          # JSON: the body's measures and its ratios to the reference figure's
//   node tools/character_check.js lint <id> [--quiet]   # every clip in clips/ and every pose in clips/poses.json on the body
//   node tools/character_check.js image <id> <out.png>  # the parts at rest with the pivots and the skeleton, and key poses
//   node tools/character_check.js sheets <out dir> [ids]   # contact sheets of every clip and pose, each body beside the reference
// The lints are tools/clip_check.js's (planted feet that slide, a foot or hand under the ground or a seat, hips in the seat, legs
// short of their targets, a hand target at full reach), played on the body; a finding that the reference figure has too is marked
// "(also on the reference)". Poses: each pose of clips/poses.json held as a clip; a foot the reference has on the ground must be on
// the ground on the body too (within 2 px), and nothing may go under it.
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const { loadArt, characters } = require('./load_art.js');
const { lintClip } = require('./clip_check.js');
const WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
const NOT_CLIPS = new Set(['clip.schema.json', 'states.json', 'poses.json']);
const U = 240;

function rawClips() {
  const out = {};
  for (const f of fs.readdirSync(path.join(ROOT, 'clips')).sort()) {
    if (!f.endsWith('.json') || NOT_CLIPS.has(f)) continue;
    const c = JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', f), 'utf8'));
    if (c.format === R.CLIP_FORMAT) out[c.name] = c;
  }
  return out;
}
function poses() {
  const f = path.join(ROOT, 'clips', 'poses.json');
  if (!fs.existsSync(f)) return [];
  const d = JSON.parse(fs.readFileSync(f, 'utf8'));
  return Array.isArray(d.poses) ? d.poses : Object.entries(d.poses || {}).map(([name, p]) => ({ name, ...p }));
}
const r2 = x => Math.round(x * 100) / 100, r3 = x => Math.round(x * 1000) / 1000;

// ---------- measure ----------
function measure(id) {
  const ART = loadArt({ character: id }), REF = loadArt();
  const rig = R.createRig(ART, WALKS, { posture: 'standing' }), ref = R.createRig(REF, WALKS, { posture: 'standing' });
  const C = rig.consts, Q = ref.consts, A = rig.kin.ARM, B = ref.kin.ARM;
  const torso = c => c.PELVIS + c.CHEST + c.NECK, arm = a => (a[0].UARM + a[0].FARM + a[1].UARM + a[1].FARM) / 2;
  const standHip = r => { r.state.standFront = 0; return r.solve('standing', 0, true).hip.y; };
  return {
    heightPx: Math.round(C.FIG_H * U), headPx: Math.round(C.HEAD_SIZE * U), headsTall: r2(C.FIG_H / C.HEAD_SIZE),
    units: { thigh: r3(C.THIGH), shin: r3(C.SHIN), leg: r3(C.LEG), pelvis: r3(C.PELVIS), chest: r3(C.CHEST), neck: r3(C.NECK),
      arm: [r3(A[0].UARM + A[0].FARM), r3(A[1].UARM + A[1].FARM)], hand: r3(C.HAND), standHip: r3(standHip(rig)) },
    ratios: { height: r3(C.FIG_H / Q.FIG_H), leg: r3(C.LEG / Q.LEG), torso: r3(torso(C) / torso(Q)), arm: r3(arm(A) / arm(B)),
      head: r3(C.HEAD_SIZE / Q.HEAD_SIZE), legShareOfHeight: r3((C.LEG / C.FIG_H) / (Q.LEG / Q.FIG_H)) },
    restLeanDeg: C.REST_LEAN ? C.REST_LEAN.map(x => Math.round(x * 10) / 10) : null,
    standFeet: C.STAND_FEET.map(r3), standHipShare: C.STAND_HIP,
  };
}

// ---------- lint ----------
// A pose of clips/poses.json held as a one-second clip that owns every bone but the root
function poseClip(p) {
  const bones = {};
  for (const [ch, v] of Object.entries(p.P)) { const [b, k] = ch.split('.'); if (b === 'root') continue; (bones[b] = bones[b] || {})[k] = [{ t: 0, v }]; }
  return { format: R.CLIP_FORMAT, version: 1, name: 'pose_' + p.name, duration: 1, bones };
}
// The lowest point of each foot over the ground (heel or toe tip; px) and the hip's height, for a pose on a player. A pose made on a
// slope (`slope`, the walk's uphill and downhill keys) is measured on that slope, against the ground under each point.
function footHeights(player, clip, slope) {
  player.setSlope(slope || 0);
  const o = player.evalStatic(clip, 0.5), C = player.rig.consts, J = o.J, g = x => player.rig.groundY(x);
  const rot = (v, a) => { a *= Math.PI / 180; return { x: v.x * Math.cos(a) - v.y * Math.sin(a), y: v.x * Math.sin(a) + v.y * Math.cos(a) }; };
  const feet = J.leg.map(L => {
    const hv = rot({ x: C.HEEL, y: C.ANK }, L.pitch), heel = { x: L.ankle.x - hv.x, y: L.ankle.y - hv.y };
    const bv = rot({ x: C.BALL, y: -C.ANK }, L.pitch), tv = rot({ x: C.TOE, y: 0 }, L.pitch + (L.toe || 0));
    const tip = { x: L.ankle.x + bv.x + tv.x, y: L.ankle.y + bv.y + tv.y };
    return Math.min(heel.y - g(heel.x), tip.y - g(tip.x)) * U;
  });
  return { feet, hands: J.arm.map(a => (a.hand.y - g(a.hand.x)) * U), hip: (J.hip.y - g(J.hip.x)) * U };
}
function lint(id, quiet) {
  const ART = loadArt({ character: id }), REF = loadArt(), clips = rawClips(), parsed = {};
  for (const [k, v] of Object.entries(clips)) parsed[k] = R.parseClip(v);
  const lines = [];
  let fails = 0, warns = 0;
  const reference = id === characters().default;
  for (const name of Object.keys(parsed)) {
    const L = lintClip(name, parsed, ART, WALKS), base = reference ? L : lintClip(name, parsed, REF, WALKS);
    const key = m => m.replace(/[-0-9.]+/g, '#'), onRef = new Set([...base.errors, ...base.warnings].map(key));
    const tag = m => onRef.has(key(m)) && !reference ? ' (also on the reference)' : '';
    const own = L.errors.filter(e => !onRef.has(key(e)));
    if (own.length) fails++;
    warns += L.warnings.length;
    if (own.length || !quiet) lines.push(`${own.length ? 'FAIL' : 'ok  '} ${name}: ${L.errors.length} errors, ${L.warnings.length} warnings (planted feet slide ${L.stats.slidePx} px)`);
    for (const e of L.errors) lines.push(`    error: ${e}${tag(e)}`);
    if (!quiet) for (const w of L.warnings) lines.push(`    warning: ${w}${tag(w)}`);
  }
  // Poses
  const ps = poses(), player = R.createActionPlayer(ART, WALKS, { clips: {}, parts: 'v2' }), refPlayer = R.createActionPlayer(REF, WALKS, { clips: {}, parts: 'v2' });
  const k = player.retargetMap ? player.retargetMap.k : 1;
  let poseFails = 0;
  for (const p of ps) {
    if (!p.P) continue;
    const c = poseClip(p), a = footHeights(player, c, p.slope), b = footHeights(refPlayer, c, p.slope), errs = [];
    a.feet.forEach((h, i) => {
      // (a pose's own depth on the reference, such as the walk's push-off toe, is the pose checks' business: tools/pose.js check)
      if (h < -2 && h < Math.min(0, b.feet[i]) * k - 2) errs.push(`foot ${i} ${(-h).toFixed(1)} px under the ground`);
      else if (Math.abs(b.feet[i]) <= 2 && h > 2 + Math.max(0, b.feet[i]) * k) errs.push(`foot ${i} ${h.toFixed(1)} px over the ground (on it on the reference)`);
    });
    a.hands.forEach((h, i) => { if (h < -2) errs.push(`hand ${i} under the ground`); });
    if (errs.length) poseFails++;
    if (errs.length || !quiet) lines.push(`${errs.length ? 'FAIL' : 'ok  '} pose ${p.name} (${p.posture}): feet ${a.feet.map(h => h.toFixed(1)).join(' / ')} px over the ground` +
      (reference ? '' : ` (reference ${b.feet.map(h => h.toFixed(1)).join(' / ')})`) + (errs.length ? `: ${errs.join('; ')}` : ''));
  }
  lines.unshift(`Lints on ${id}: ${Object.keys(parsed).length} clips, ${fails} with errors of their own, ${warns} warnings; ${ps.length} poses, ${poseFails} with contact errors.`);
  return { text: lines.join('\n'), bad: fails + poseFails };
}

// ---------- images (Chromium) ----------
async function withPage(fn) {
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  try {
    const page = await browser.newPage({ viewport: { width: 1200, height: 900 }, deviceScaleFactor: 1 });
    await page.setContent('<!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0;background:#F2EBDA"></body></html>');
    const lab = n => { const t = fs.readFileSync(path.join(ROOT, 'lab', n), 'utf8'), cut = t.indexOf("if (typeof module !== 'undefined')"); return cut < 0 ? t : t.slice(0, cut); };
    await page.addScriptTag({ content: [lab('rig.js'), lab('figure-gl.js'), fs.readFileSync(path.join(__dirname, 'character_page.js'), 'utf8')].join('\n') });
    return await fn(page);
  } finally { await browser.close(); }
}
const writePNG = (file, url) => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, Buffer.from(url.split(',')[1], 'base64')); };
async function install(page, ids) {
  const ARTS = {};
  for (const id of ids) ARTS[id] = loadArt({ character: id, src: 'data' });
  const reg = characters(), titles = Object.fromEntries(reg.characters.map(c => [c.id, c.title]));
  await page.evaluate(([A, W, C, T]) => installCharacterPage(A, W, C, T), [ARTS, WALKS, rawClips(), titles]);
  await page.waitForFunction(() => window.__chars.ready());
}
async function image(id, out) {
  const ref = characters().default, ids = id === ref ? [ref] : [ref, id];
  await withPage(async page => {
    await install(page, ids);
    writePNG(out, await page.evaluate(([i, r]) => window.__chars.check(i, r), [id, ref]));
  });
  return `Contact image: ${path.relative(process.cwd(), out)}`;
}
async function sheets(dir, ids) {
  const reg = characters(), ref = reg.default, bodies = ids.length ? ids : reg.characters.filter(c => c.id !== ref).map(c => c.id);
  const written = [];
  await withPage(async page => {
    await install(page, [ref, ...bodies]);
    const clipNames = Object.keys(rawClips());
    for (const id of bodies) {
      const f1 = path.join(dir, `${id}-clips.jpg`), f2 = path.join(dir, `${id}-poses.jpg`);
      writePNG(f1, await page.evaluate(([i, r, n]) => window.__chars.clipSheet([r, i], n), [id, ref, clipNames]));
      writePNG(f2, await page.evaluate(([i, r, p]) => window.__chars.poseSheet([r, i], p), [id, ref, poses()]));
      written.push(f1, f2);
    }
    const f3 = path.join(dir, 'walks.jpg');
    writePNG(f3, await page.evaluate(ids2 => window.__chars.walkSheet(ids2), [ref, ...bodies]));
    written.push(f3);
    // Side by side at 30 fps: the walks, and sitting down
    for (const what of ['walk', 'sit_down']) {
      const tmp = fs.mkdtempSync(path.join(require('os').tmpdir(), 'chars-gif-')), file = path.join(dir, `${what === 'walk' ? 'walks' : what}.gif`);
      const n = await page.evaluate(([ids2, w]) => window.__chars.animSetup(ids2, w), [[ref, ...bodies], what]);
      for (let k = 0; k < n; k++) writePNG(path.join(tmp, `f${String(k).padStart(4, '0')}.png`), await page.evaluate(i => window.__chars.animFrame(i), k));
      require('child_process').execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', '30', '-i', path.join(tmp, 'f%04d.png'), '-filter_complex',
        '[0:v]split[a][b];[a]palettegen=max_colors=128:stats_mode=full[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle', '-loop', '0', file]);
      fs.rmSync(tmp, { recursive: true, force: true });
      written.push(file);
    }
  });
  return written;
}

if (require.main === module) {
  const [cmd, ...args] = process.argv.slice(2);
  (async () => {
    if (cmd === 'measure') console.log(JSON.stringify(measure(args[0]), null, 1));
    else if (cmd === 'lint') { const L = lint(args[0], args.includes('--quiet')); console.log(L.text); process.exitCode = L.bad ? 1 : 0; }
    else if (cmd === 'image') console.log(await image(args[0], path.resolve(args[1])));
    else if (cmd === 'sheets') for (const f of await sheets(path.resolve(args[0]), args.slice(1))) console.log(f);
    else { console.error('usage: character_check.js measure|lint|image|sheets ...'); process.exitCode = 2; }
  })().catch(e => { console.error(e.stack); process.exitCode = 2; });
}
module.exports = { measure, lint, poseClip };
