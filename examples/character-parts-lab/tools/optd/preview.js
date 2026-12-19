// Option D showcase (docs/research/2026-11-14-option-d-prototype.md): the lab's clips rendered with her art (left) and with the
// generated parts laid over it (right, an override built by tools/optd/assemble.py), the same frames side by side: a full figure
// and a close-up of the part that changed. Lab only: the override is never art/; nothing here is shipped.
//
//   node examples/character-parts-lab/tools/optd/preview.js --override $SCRATCH/optd/parts/override --out $SCRATCH/optd/preview [--only yawn,wave]
//
// Writes <out>/<id>.mp4 (30 fps, H.264) and <out>/<id>-sheet.png (eight frames) per item, and <out>/index.json (each file with an
// English caption and the cut's metrics from the override's parts.json `sets`). Clips that need a lab-only change (a part swap at a
// moment, the head turned toward the viewer, a pointing hand) are copied and changed in memory, and written to <out>/clips/ for
// reference; clips/ is never written. Needs Playwright with Chromium and ffmpeg (as tools/motion/render.js).
'use strict';
const fs = require('fs'), os = require('os'), path = require('path');
const { execFileSync } = require('child_process');
const { loadArt, ROOT } = require('../load_art.js');
const { labScript } = require('../rig_page.js');

const FPS = 30, W = 960, H = 490;
const args = process.argv.slice(2), opt = k => { const i = args.indexOf(`--${k}`); return i >= 0 ? args[i + 1] : null; };
const SCRATCH = process.env.SCRATCH ? path.join(process.env.SCRATCH, 'optd') : path.join(ROOT, 'build', 'optd');
const OVERRIDE = path.resolve(opt('override') || path.join(SCRATCH, 'parts', 'override'));
const OUT = path.resolve(opt('out') || path.join(SCRATCH, 'preview'));
const ONLY = opt('only') ? opt('only').split(',') : null;
for (const bad of [path.join(ROOT, 'art'), path.join(ROOT, 'characters'), path.join(ROOT, 'clips')])
  if (OUT === bad || OUT.startsWith(bad + path.sep)) throw new Error(`refusing to write into ${bad}`);

const clipFile = n => JSON.parse(fs.readFileSync(path.join(ROOT, 'clips', `${n}.json`), 'utf8'));
const copy = o => JSON.parse(JSON.stringify(o));
// The value a step track holds at time t (null: the default)
const valueAt = (keys, t) => { let v = null; for (const k of keys || []) if (k.t <= t + 1e-9) v = k.v; return v; };
// A slot shows v from t0 to t1, and what it showed before at t1
function hold(clip, slot, t0, t1, v) {
  clip.swaps = clip.swaps || {};
  const keys = clip.swaps[slot] || [];
  const after = valueAt(keys, t1);
  const kept = keys.filter(k => k.t < t0 - 1e-9 || k.t > t1 + 1e-9);
  clip.swaps[slot] = [...kept, { t: t0, v }, { t: t1, v: after }].sort((a, b) => a.t - b.t);
  return clip;
}
const holdSet = (clip, swaps, t0, t1) => { for (const [s, v] of Object.entries(swaps)) hold(clip, s, t0, t1, v); return clip; };
// Where a slot shows a value in a clip: [t0, t1]
function windowOf(clip, slot, v) {
  const keys = clip.swaps[slot] || [];
  const i = keys.findIndex(k => k.v === v);
  return [keys[i].t, (keys.slice(i + 1).find(k => k.v !== v) || { t: clip.duration }).t];
}

function items(sets) {
  const S = n => (sets[n] || {}).swaps || {};
  const list = [];
  // (a) a blink with the generated half-closed eye (the closed eye stays her stand-in, as Roger decided)
  const blink = Object.assign(copy(clipFile('nod')), { name: 'optd_blink', title: '眨眼', duration: 2.6 });
  blink.swaps = { eye: [{ t: 0.4, v: 'half' }, { t: 1.2, v: 'closed' }, { t: 1.33, v: 'half' }, { t: 1.47, v: null },
    { t: 1.9, v: 'half' }, { t: 1.97, v: 'closed' }, { t: 2.07, v: 'half' }, { t: 2.13, v: null }] };
  list.push({ id: 'a-blink-half', set: 'half', caption: 'A slow blink and a nod: her stand-in half-closed eye (left) against the generated one (right); the closed eye is her stand-in on both.',
    before: blink, after: blink, focus: 'head', blinks: false });
  // (b) the yawn with the generated yawning head while the mouth is open
  const yawn = clipFile('yawn'), [y0, y1] = windowOf(yawn, 'mouth', 'yawn');
  list.push({ id: 'b-yawn', set: 'yawn', caption: 'Yawn: her stand-in eyes and mouth (left); the generated yawning head while the mouth is open (right).',
    before: yawn, after: holdSet(copy(yawn), S('yawn'), y0 - 0.07, y1), focus: 'head' });
  // (c) the slow, tired walk with the sad head; the cheer with the happy head
  list.push({ id: 'c1-walk-sad', set: 'sad', caption: 'The slow Recover walk: her face (left); the generated sad head throughout (right).',
    walk: { spirit: 3, seconds: 2.6 }, afterSwaps: S('sad'), focus: 'head' });
  const cheer = clipFile('cheer'), [c0, c1] = windowOf(cheer, 'eye', 'smile');
  list.push({ id: 'c2-cheer-happy', set: 'happy', caption: 'Cheer: her smiling-eye stand-in (left); the generated happy head while he cheers, and the generated fists (right).',
    before: cheer, after: holdSet(copy(cheer), S('happy'), c0, c1), focus: 'head' });
  // (d) look_around: the glance back over the near shoulder turns the face toward the viewer
  const look = clipFile('look_around');
  list.push({ id: 'd-look-around-three-quarter', set: 'three_quarter', caption: 'Look around: at the glance back over the near shoulder (2.1-2.9 s) the generated three-quarter head turns toward the viewer (right).',
    before: look, after: holdSet(copy(look), S('three_quarter'), 2.1, 2.9), focus: 'head' });
  // (e) wave: the generated open hand and the three-quarter head greeting the viewer
  const wave = clipFile('wave'), [w0, w1] = windowOf(wave, 'hand_near', 'open');
  list.push({ id: 'e-wave-hello', set: 'three_quarter', caption: 'Wave: her open-hand stand-in (left); the generated open hand and the three-quarter head greeting the viewer (right).',
    before: wave, after: holdSet(copy(wave), S('three_quarter'), w0 - 0.2, w1 + 0.1), focus: 'hand0' });
  // (f) scratch_head: the far hand scratches; her derived scratch hand against the generated one
  const scratch = clipFile('scratch_head'), [s0, s1] = windowOf(scratch, 'hand_far', 'open');
  const scratchBoth = hold(copy(scratch), 'hand_far', s0, s1, 'scratch');
  list.push({ id: 'f-scratch-head', set: 'hand_far.scratch', caption: 'Scratch head with the far hand: her derived scratching hand (left) against the generated one (right).',
    before: scratchBoth, after: scratchBoth, focus: 'hand1' });
  // (g) point at the sky: composed from the pose library's point_up (tools/motion.js compose), the generated pointing hand
  const pointFile = path.join(OUT, 'clips', 'optd_point_sky.json');
  if (!fs.existsSync(pointFile))
    execFileSync('node', [path.join(ROOT, 'tools', 'motion.js'), 'compose', path.join(__dirname, 'point_sky.beats.json'), '--out', pointFile], { stdio: 'ignore' });
  const point = JSON.parse(fs.readFileSync(pointFile, 'utf8'));
  hold(point, 'hand_near', 0.45, 2.25, 'point'); hold(point, 'eye', 0.8, 2.0, 'up');
  list.push({ id: 'g-point-sky', set: 'hand_near.point', caption: 'Point at the sky (point_up from the pose library): no pointing hand in her art (left, the relaxed hand); the generated pointing hand (right).',
    before: point, after: point, focus: 'hand0' });
  // (h) the normal walk: the near arm's swing shows the chest and pelvis it covers at rest
  list.push({ id: 'h-walk-torso', set: 'no_arms', caption: 'The normal walk: the chest and pelvis stand-ins under the swinging near arm (left) against the ones filled from the no-arms edit (right).',
    walk: { spirit: 1, seconds: 2.2 }, afterSwaps: {}, focus: 'chest' });
  return ONLY ? list.filter(it => ONLY.some(o => it.id.includes(o))) : list;
}

// ---------- the page (browser side) ----------
function installOptd(ARTS, WALKS) {
  const PAPER = '#F8F4EA', INK = '#262C38', R = { createActionPlayer, parseClip };
  const side = {};
  for (const k of ['before', 'after']) {
    const gc = document.createElement('canvas'); gc.width = 480; gc.height = 440;
    side[k] = { gc, ART: ARTS[k] };
  }
  const out = document.createElement('canvas'); out.width = 960; out.height = 490;
  const g = out.getContext('2d');
  let cur = null;
  function walkFrames(ART, spirit, seconds, forced) {
    const player = createActionPlayer(ART, WALKS, { clips: {}, parts: 'v2', seed: 1, spirit, blinks: false, slope: 0 });
    player.startWalking(0);
    const frames = [];
    for (let i = 0; i < 240 * (seconds + 1); i++) {
      const F = player.update(1 / 240);
      if (i >= 240 && i % 8 === 0) frames.push({ J: F.J, swaps: Object.assign({}, F.swaps, forced || {}), order: F.order, deform: F.deform });
    }
    return { frames, player };
  }
  function clipFrames(ART, clip, blinks) {
    const clips = { [clip.name]: clip };
    const rec = recordClip(R, ART, WALKS, clips, clip.name, { step: 8, parts: 'v2', pre: 0.2, post: 0.3, player: { blinks: blinks !== false } });
    return { frames: rec.frames, player: rec.player };
  }
  function prepare(it) {
    cur = { it, rec: {} };
    for (const k of ['before', 'after']) {
      const s = side[k];
      const r = it.walk ? walkFrames(s.ART, it.walk.spirit, it.walk.seconds, k === 'after' ? it.afterSwaps : null)
        : clipFrames(s.ART, k === 'after' ? it.after : it.before, it.blinks);
      r.fig = createFigureGL(s.gc, s.ART, r.player.rig.meshes, { preserve: true });
      cur.rec[k] = r;
    }
    return Math.min(cur.rec.before.frames.length, cur.rec.after.frames.length);
  }
  const ready = () => cur && Object.values(cur.rec).every(r => r.fig.ready());
  function focusOf(J, f) {
    if (f === 'hand0') return J.arm[0].hand;
    if (f === 'hand1') return J.arm[1].hand;
    if (f === 'chest') return { x: (J.hip.x + J.neck.x) / 2, y: (J.hip.y + J.neck.y) / 2 };
    return { x: (J.headBase.x + J.head.x) / 2 + 0.38, y: (J.headBase.y + J.head.y) / 2 - 0.05 };
  }
  const CLOSE = { head: 190, hand0: 170, hand1: 170, chest: 95 };
  function frame(i) {
    g.fillStyle = PAPER; g.fillRect(0, 0, 960, 490);
    ['before', 'after'].forEach((k, n) => {
      const r = cur.rec[k], F = r.frames[Math.min(i, r.frames.length - 1)], B = r.player.rig.pose(F.J, F.deform);
      const px = n * 480, gc = side[k].gc, opts = { swaps: F.swaps, order: F.order ? r.fig.orderFor(F.order) : null, bones: B };
      // the full figure, centred on the hip
      const s1 = 68, ox1 = 95 - F.J.hip.x * s1, oy1 = 400;
      r.fig.draw(s1, ox1, oy1, 0, null, opts);
      g.strokeStyle = 'rgba(58,44,38,0.6)'; g.beginPath(); g.moveTo(px + 8, 40 + oy1 - 20); g.lineTo(px + 182, 40 + oy1 - 20); g.stroke();
      g.drawImage(gc, 0, 20, 190, 400, px, 40, 190, 400);
      // the close-up
      const s2 = CLOSE[cur.it.focus], c = focusOf(F.J, cur.it.focus);
      r.fig.draw(s2, 145 - c.x * s2, 145 + c.y * s2, 0, null, opts);
      g.fillStyle = '#FFFDF7'; g.fillRect(px + 185, 40, 290, 290);
      g.drawImage(gc, 0, 0, 290, 290, px + 185, 40, 290, 290);
      g.strokeStyle = '#DED5BF'; g.strokeRect(px + 185.5, 40.5, 289, 289);
      g.fillStyle = INK; g.font = '600 17px sans-serif'; g.textAlign = 'left';
      g.fillText(n === 0 ? 'her art (the lab today)' : 'option D prototype (generated parts)', px + 12, 26);
      if (n === 1) { g.fillStyle = '#B5562E'; g.fillRect(479, 0, 2, 440); }
    });
    g.fillStyle = '#EDE5D2'; g.fillRect(0, 444, 960, 46);
    g.fillStyle = '#3B4150'; g.font = '13px sans-serif';
    wrap(cur.it.caption, 12, 462, 860, 17);
    g.fillText(`${(i / 30).toFixed(2)} s`, 900, 462);
    return out.toDataURL('image/png');
  }
  function wrap(text, x, y, w, lh) {
    const words = text.split(' '); let line = '';
    for (const word of words) { const t = line ? line + ' ' + word : word; if (g.measureText(t).width > w) { g.fillText(line, x, y); y += lh; line = word; } else line = t; }
    if (line) g.fillText(line, x, y);
  }
  window.__optd = { prepare, ready, frame };
}

async function main() {
  fs.mkdirSync(path.join(OUT, 'clips'), { recursive: true });
  const meta = JSON.parse(fs.readFileSync(path.join(OVERRIDE, 'parts.json'), 'utf8'));
  const ARTS = { before: loadArt({ src: 'data', override: false }), after: loadArt({ src: 'data', override: OVERRIDE }) };
  const WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
  const list = items(meta.sets || {});
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const index = { format: 'longroad-optd-preview', version: 1, override: OVERRIDE, fps: FPS, items: [] };
  const old = fs.existsSync(path.join(OUT, 'index.json')) ? JSON.parse(fs.readFileSync(path.join(OUT, 'index.json'), 'utf8')) : null;
  try {
    const page = await browser.newPage({ viewport: { width: W, height: H }, deviceScaleFactor: 1 });
    await page.setContent('<!doctype html><html><body style="margin:0"></body></html>');
    const own = f => { const t = fs.readFileSync(f, 'utf8'), cut = t.indexOf("if (typeof module !== 'undefined')"); return cut < 0 ? t : t.slice(0, cut); };
    await page.addScriptTag({ content: [labScript('rig.js'), labScript('figure-gl.js'), own(path.join(__dirname, '..', 'motion', 'record.js')), installOptd.toString()].join('\n') });
    await page.evaluate(([A, Wk]) => installOptd(A, Wk), [ARTS, WALKS]);
    for (const it of list) {
      for (const k of ['before', 'after']) if (it[k]) fs.writeFileSync(path.join(OUT, 'clips', `${it.id}.${k}.json`), JSON.stringify(it[k], null, 1));
      const n = await page.evaluate(x => window.__optd.prepare(x), it);
      await page.waitForFunction(() => window.__optd.ready());
      const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'optd-'));
      for (let i = 0; i < n; i++) {
        const url = await page.evaluate(k => window.__optd.frame(k), i);
        fs.writeFileSync(path.join(dir, `f${String(i).padStart(4, '0')}.png`), Buffer.from(url.split(',')[1], 'base64'));
      }
      const mp4 = path.join(OUT, `${it.id}.mp4`), sheet = path.join(OUT, `${it.id}-sheet.png`);
      execFileSync('ffmpeg', ['-v', 'error', '-y', '-framerate', String(FPS), '-i', path.join(dir, 'f%04d.png'), '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
        '-crf', '24', '-preset', 'slow', '-movflags', '+faststart', mp4]);
      const every = Math.max(1, Math.floor(n / 8));
      execFileSync('ffmpeg', ['-v', 'error', '-y', '-i', path.join(dir, 'f%04d.png'), '-vf', `select='not(mod(n\\,${every}))',scale=480:-2,tile=2x4`, '-frames:v', '1', sheet]);
      fs.rmSync(dir, { recursive: true, force: true });
      const set = (meta.sets || {})[it.set] || {};
      index.items.push({ id: it.id, mp4: path.basename(mp4), sheet: path.basename(sheet), caption: it.caption, seconds: +(n / FPS).toFixed(2),
        bytes: fs.statSync(mp4).size, set: it.set, metrics: set });
      console.log(`${it.id}: ${n} frames, ${(fs.statSync(mp4).size / 1024).toFixed(0)} KB`);
    }
  } finally { await browser.close(); }
  if (old && ONLY) for (const o of old.items) if (!index.items.some(x => x.id === o.id)) index.items.push(o);
  index.items.sort((a, b) => a.id.localeCompare(b.id));
  fs.writeFileSync(path.join(OUT, 'index.json'), JSON.stringify(index, null, 1));
  console.log(`wrote ${OUT}`);
}
main().catch(e => { console.error(e); process.exit(1); });
