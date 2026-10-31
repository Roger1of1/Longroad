// Reference video -> draft clip: maps body joints tracked in a side-view video (Apple Vision's 2-D body pose, from
// tools/extract_pose.swift) onto the rig's bones and writes a draft clip (clips/FORMAT.md) at 30 fps, smoothed, with keys reduced.
// Pure JavaScript with no DOM: Node requires it (tools/test_pose_map.js), and the Swift tool runs it in JavaScriptCore after
// lab/rig.js, so the mapping exists once.
//
//   const clip = PoseMap.posesToClip(video, { name: 'sit_draft' }, { ART, WALKS });
//   video = { width, height, frames: [{ t, joints: { nose: [x, y, confidence], leftShoulder: [...], ... } }] }
//
// Joint names (the Swift tool's, one per Vision joint): nose, leftEye, rightEye, leftEar, rightEar, neck, leftShoulder,
// rightShoulder, leftElbow, rightElbow, leftWrist, rightWrist, root, leftHip, rightHip, leftKnee, rightKnee, leftAnkle,
// rightAnkle. Coordinates are Vision's: normalized to the upright image, origin bottom left, y up.
//
// Method (each step is a function below, exported for the tests):
// 1. Facing: the nose ahead of the ears; a figure facing left is mirrored so it faces right like the rig. The near side (towards
//    the camera) is the actor's right when facing right, left when facing left (or as given).
// 2. Resampling to 30 fps from the samples with confidence >= minConfidence, bridging gaps up to maxGap seconds; a 5-sample
//    median removes single-frame spikes and a zero-phase Gaussian (sigma 1.5 frames) the jitter.
// 3. Angles in the rig's conventions (FORMAT.md, "Skeleton"), calibrated: the first `calib` seconds are taken as the rig's stand,
//    so each channel is the stand's value plus the actor's change (proportions differ: the figure's head is large).
// 4. Contacts: a foot is planted while its ankle is within 3 % of the body's height of the lowest ankle height and slower than
//    0.5 heights per second; planted spans become foot pins (ik.foot0/1, space ground, weight 1).
// 5. Keys: per channel, keys are added where the clip's own interpolation (smooth) strays most from the measured curve, until it
//    stays within 1.5 degrees (0.012 units for translations), at least 2 frames apart.
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory(require('../lab/rig.js'));
  else root.PoseMap = factory({ createRig: root.createRig, sampleKeys: root.sampleKeys, parseClip: root.parseClip });
})(this, function (R) {
  'use strict';
  const FPS = 30, D2R = Math.PI / 180;
  const NAMES = ['nose', 'leftEye', 'rightEye', 'leftEar', 'rightEar', 'neck', 'leftShoulder', 'rightShoulder', 'leftElbow', 'rightElbow',
    'leftWrist', 'rightWrist', 'root', 'leftHip', 'rightHip', 'leftKnee', 'rightKnee', 'leftAnkle', 'rightAnkle'];
  const DEFAULTS = { name: 'draft', title: null, fps: FPS, minConfidence: 0.3, maxGap: 0.5, sigma: 1.5, calib: 0.4, facing: 'auto', near: 'auto',
    tolAngle: 1.5, tolMove: 0.012, minGap: 2, maxKeys: 40, contactHeight: 0.03, contactSpeed: 0.5, travel: 0.15, source: null };
  const angUp = (a, b) => Math.atan2(b.x - a.x, b.y - a.y) / D2R;
  const angDown = (a, b) => Math.atan2(b.x - a.x, a.y - b.y) / D2R;
  const wrapD = d => ((d % 360) + 540) % 360 - 180;
  const median = a => { const s = a.slice().sort((x, y) => x - y); return s[s.length >> 1]; };
  const mean = a => a.reduce((s, x) => s + x, 0) / a.length;

  // 1. Which way the actor faces: +1 right, -1 left (the nose ahead of the ears, over the frames that see both)
  function facingOf(video, minC) {
    let vote = 0;
    for (const f of video.frames) {
      const n = f.joints.nose, ears = ['leftEar', 'rightEar'].map(k => f.joints[k]).filter(e => e && e[2] >= minC);
      if (!n || n[2] < minC || !ears.length) continue;
      vote += Math.sign(n[0] - mean(ears.map(e => e[0])));
    }
    return vote < 0 ? -1 : 1;
  }
  // 2. One joint's track at 30 fps in image-height units (x mirrored when facing left): {x, y, ok} per frame
  function track(video, name, times, o, dir) {
    const aspect = video.width / video.height;
    const s = video.frames.map(f => ({ t: f.t, p: f.joints[name] })).filter(q => q.p && q.p[2] >= o.minConfidence)
      .map(q => ({ t: q.t, x: dir * q.p[0] * aspect, y: q.p[1] }));
    const out = times.map(t => {
      if (!s.length) return { x: 0, y: 0, ok: false };
      let j = 0; while (j < s.length && s[j].t < t) j++;
      const a = s[Math.max(0, j - 1)], b = s[Math.min(s.length - 1, j)];
      if (j > 0 && j < s.length && b.t - a.t <= o.maxGap) { const u = (t - a.t) / ((b.t - a.t) || 1); return { x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u, ok: true }; }
      const q = j === 0 ? b : a, ok = Math.abs(q.t - t) <= o.maxGap / 2;
      return { x: q.x, y: q.y, ok };
    });
    return { x: smooth(out.map(p => p.x), o.sigma), y: smooth(out.map(p => p.y), o.sigma), ok: out.map(p => p.ok) };
  }
  // A 5-sample median, then a zero-phase Gaussian (the ends held)
  function smooth(v, sigma) {
    const n = v.length, m = v.map((_, i) => median(v.slice(Math.max(0, i - 2), Math.min(n, i + 3))));
    if (!(sigma > 0)) return m;
    const r = Math.ceil(3 * sigma), w = []; for (let k = -r; k <= r; k++) w.push(Math.exp(-k * k / (2 * sigma * sigma)));
    return m.map((_, i) => { let s = 0, ws = 0; for (let k = -r; k <= r; k++) { const j = Math.min(n - 1, Math.max(0, i + k)); s += m[j] * w[k + r]; ws += w[k + r]; } return s / ws; });
  }
  // The rig's stand as channels (the calibration's zero) and its constants
  function standOf(ctx) {
    const rig = R.createRig(ctx.ART, ctx.WALKS, { posture: 'standing', body: 0, breath: false });
    rig.setSlope(0);
    const J = rig.solve('standing', 0, true);
    return { P: rig.kin.decompose(J, 0), rig };
  }
  // 3. Per-frame measurements in the rig's conventions, from the joints (null where a joint is missing)
  function measure(T, i, near) {
    const s = near === 'right' ? ['right', 'left'] : ['left', 'right'];   // index 0 = the near side
    const P = k => T[k] && { x: T[k].x[i], y: T[k].y[i], ok: T[k].ok[i] };
    const pick = (...ks) => { const ps = ks.map(P).filter(p => p && p.ok); return ps.length ? { x: mean(ps.map(p => p.x)), y: mean(ps.map(p => p.y)) } : null; };
    const hip = pick('root') || pick('leftHip', 'rightHip'), neck = pick('neck') || pick('leftShoulder', 'rightShoulder');
    const ear = pick(`${s[0]}Ear`) || pick(`${s[1]}Ear`), nose = pick('nose');
    const m = {};
    if (hip && neck) m.torso = angUp(hip, neck);
    if (neck && ear) m.neck = angUp(neck, ear);
    if (ear && nose) m.headPitch = Math.atan2(nose.y - ear.y, nose.x - ear.x) / D2R;   // + nose up
    if (hip) m.hip = hip;
    s.forEach((side, k) => {
      const sh = pick(`${side}Shoulder`), el = pick(`${side}Elbow`), wr = pick(`${side}Wrist`), hp = pick(`${side}Hip`) || hip, kn = pick(`${side}Knee`), an = pick(`${side}Ankle`);
      if (sh && el) m[`a0_${k}`] = angDown(sh, el);
      if (el && wr && sh) m[`farm_${k}`] = wrapD(angDown(el, wr) - angDown(sh, el));
      if (hp && kn) { m[`thigh_${k}`] = angDown(hp, kn); m[`thighLen_${k}`] = Math.hypot(kn.x - hp.x, kn.y - hp.y); }
      if (kn && an && hp) m[`shin_${k}`] = wrapD(angDown(hp, kn) - angDown(kn, an));
      if (an) m[`ankle_${k}`] = an;
      if (sh && hip && neck) { const ax = { x: neck.x - hip.x, y: neck.y - hip.y }, L = Math.hypot(ax.x, ax.y) || 1; m[`shrug_${k}`] = ((sh.x - hip.x) * ax.x + (sh.y - hip.y) * ax.y) / L; }
    });
    return m;
  }
  // 5. Keys for one channel: insert the worst-fitting frame until the clip's interpolation stays within tol
  function reduceKeys(v, tol, o) {
    const n = v.length, keyAt = new Set([0, n - 1]);
    const build = () => [...keyAt].sort((a, b) => a - b).map(f => ({ t: Math.round(f / o.fps * 10000) / 10000, v: Math.round(v[f] * 10000) / 10000 }));
    for (let it = 0; it < o.maxKeys; it++) {
      const keys = build();
      let worst = -1, we = tol;
      for (let f = 0; f < n; f++) {
        if ([...keyAt].some(k => Math.abs(k - f) < o.minGap)) continue;
        const e = Math.abs(R.sampleKeys(keys, f / o.fps) - v[f]);
        if (e > we) { we = e; worst = f; }
      }
      if (worst < 0) break;
      keyAt.add(worst);
    }
    const keys = build();
    // A constant channel needs one key
    return keys.every(k => Math.abs(k.v - keys[0].v) < tol / 4) ? [keys[0]] : keys;
  }
  function contacts(ankle, bodyH, o) {
    const ys = ankle.map(a => a ? a.y : Infinity).filter(Number.isFinite);
    if (!ys.length) return ankle.map(() => false);
    const floor = ys.slice().sort((a, b) => a - b)[Math.floor(ys.length * 0.05)];
    return ankle.map((a, i) => {
      if (!a) return false;
      const b = ankle[Math.min(ankle.length - 1, i + 1)] || a, c = ankle[Math.max(0, i - 1)] || a;
      const speed = Math.hypot(b.x - c.x, b.y - c.y) / (2 / o.fps) / bodyH;
      return a.y - floor < o.contactHeight * bodyH && speed < o.contactSpeed;
    });
  }

  function posesToClip(video, opts, ctx) {
    const o = Object.assign({}, DEFAULTS, opts || {});
    const t0 = video.frames.length ? video.frames[0].t : 0, t1 = video.frames.length ? video.frames[video.frames.length - 1].t : 0;
    const n = Math.max(2, Math.floor((t1 - t0) * o.fps + 1e-6) + 1), times = Array.from({ length: n }, (_, i) => t0 + i / o.fps);
    const dir = o.facing === 'left' ? -1 : o.facing === 'right' ? 1 : facingOf(video, o.minConfidence);
    const near = o.near !== 'auto' ? o.near : dir > 0 ? 'right' : 'left';
    const T = {}; for (const k of NAMES) T[k] = track(video, k, times, o, dir);
    const M = times.map((_, i) => measure(T, i, near));
    const { P: stand, rig } = standOf(ctx), C = rig.consts;
    // Scale: rig units per image-height unit, from the thighs (the rig's thigh is 1 unit)
    const thighs = M.flatMap(m => [m.thighLen_0, m.thighLen_1]).filter(x => x > 0);
    const scale = thighs.length ? 1 / median(thighs) : C.FIG_H / 0.8;
    const bodyH = C.FIG_H / scale;
    const nc = Math.max(1, Math.round(o.calib * o.fps));
    const base = key => { const vs = M.slice(0, nc).map(m => m[key]).filter(x => x !== undefined); return vs.length ? mean(vs) : null; };
    // A measured series, filled where missing (held from the nearest frame that has it)
    const series = (fn) => {
      const raw = M.map(fn), out = raw.slice();
      let last = null; for (let i = 0; i < n; i++) { if (raw[i] !== null && raw[i] !== undefined && Number.isFinite(raw[i])) last = raw[i]; else out[i] = last; }
      let next = null; for (let i = n - 1; i >= 0; i--) { if (out[i] !== null && out[i] !== undefined) next = out[i]; else out[i] = next; }
      return out.every(x => x === null) ? null : out;
    };
    const ch = {};
    // A channel relative to the calibration, unwrapped so it runs on continuously past +-180 (an arm going over the top)
    const rel = (key, standValue, sign) => {
      const b = base(key); if (b === null) return null;
      const s = series(m => m[key]); if (!s) return null;
      const d = s.map(v => wrapD(v - b));
      for (let i = 1; i < d.length; i++) d[i] = d[i - 1] + wrapD(d[i] - d[i - 1]);
      return d.map(v => standValue + (sign || 1) * v);
    };
    // The spine: the hip -> neck lean is split as the rig splits its lean (pelvis 35 %, chest to 80 %, neck to 100 %); the measured
    // line runs from the hip to the neck base, so the total lean T satisfies torso = (PELVIS * 0.35 + CHEST * 0.8) / (PELVIS + CHEST) * T
    const kT = (C.PELVIS * 0.35 + C.CHEST * 0.8) / (C.PELVIS + C.CHEST);
    const torso = rel('torso', 0);
    if (torso) {
      const total = torso.map(v => v / kT);
      ch['pelvis.rot'] = total.map(v => stand['pelvis.rot'] + 0.35 * v);
      ch['chest.rot'] = total.map(v => stand['chest.rot'] + 0.45 * v);
      const neckW = rel('neck', 0);
      ch['neck.rot'] = neckW ? neckW.map((v, i) => stand['neck.rot'] + v - 0.8 * total[i]) : total.map(v => stand['neck.rot'] + 0.2 * v);
      const pitch = rel('headPitch', 0);
      // The head's world angle changes by minus the nose's rise (nose up = chin up = the head turns back)
      if (pitch) ch['head.rot'] = pitch.map((v, i) => stand['head.rot'] - v - (neckW ? neckW[i] : total[i]));
    }
    const lean2 = i => (ch['pelvis.rot'] ? ch['pelvis.rot'][i] + ch['chest.rot'][i] : 0);
    for (const k of [0, 1]) {
      const a0 = rel(`a0_${k}`, 0);
      if (a0) ch[`uarm${k}.rot`] = a0.map((v, i) => stand[`uarm${k}.rot`] + v + (lean2(i) - lean2(0)));
      const farm = rel(`farm_${k}`, stand[`farm${k}.rot`]); if (farm) ch[`farm${k}.rot`] = farm;
      const thigh = rel(`thigh_${k}`, stand[`thigh${k}.rot`]); if (thigh) ch[`thigh${k}.rot`] = thigh;
      const shin = rel(`shin_${k}`, stand[`shin${k}.rot`]); if (shin) ch[`shin${k}.rot`] = shin;
      const shrug = base(`shrug_${k}`), sh = series(m => m[`shrug_${k}`]);
      if (shrug !== null && sh) ch[`shoulder${k}.y`] = sh.map(v => stand[`shoulder${k}.y`] + (v - shrug) * scale);
    }
    // The hip: its rise and its travel against the feet (the root moves only if the feet travel)
    const hipS = series(m => m.hip && m.hip.y), hipX = series(m => m.hip && m.hip.x);
    const ank = i => { const a = [M[i].ankle_0, M[i].ankle_1].filter(Boolean); return a.length ? { x: mean(a.map(p => p.x)), y: mean(a.map(p => p.y)) } : null; };
    const feetX = series((m, i) => { const a = ank(i); return a ? a.x : null; });
    if (hipS) {
      const by = mean(hipS.slice(0, nc)), bx = mean(hipX.slice(0, nc)), fx = feetX ? mean(feetX.slice(0, nc)) : 0;
      const rootX = feetX ? feetX.map(v => (v - fx) * scale) : hipS.map(() => 0);
      const travels = Math.max(...rootX.map(Math.abs)) > o.travel;
      if (travels) ch['root.x'] = rootX;
      ch['hip.x'] = hipX.map((v, i) => stand['hip.x'] + (v - bx) * scale - (travels ? rootX[i] : 0));
      ch['hip.y'] = hipS.map(v => stand['hip.y'] + (v - by) * scale);
    }
    // Keys
    const bones = {}, mask = {};
    for (const [c, v] of Object.entries(ch)) {
      const [b, k] = c.split('.');
      bones[b] = bones[b] || {};
      bones[b][k] = reduceKeys(v, k === 'rot' ? o.tolAngle : o.tolMove, o);
      mask[b] = 1;
    }
    // 4. Foot pins where a foot is planted
    const ik = {};
    for (const k of [0, 1]) {
      const planted = contacts(M.map(m => m[`ankle_${k}`] || null), bodyH, o);
      if (!planted.some(Boolean)) continue;
      const w = [];
      planted.forEach((p, i) => { const v = p ? 1 : 0; if (!w.length || w[w.length - 1].v !== v) w.push({ t: Math.round(i / o.fps * 10000) / 10000, v, ease: 'hold' }); });
      // Ease into and out of each pin over three frames (a hold key then a linear ramp)
      const keys = [];
      w.forEach((q, j) => {
        if (j === 0) { keys.push({ t: q.t, v: q.v, ease: 'hold' }); return; }
        const tA = Math.max(keys[keys.length - 1].t + 1 / o.fps, q.t - 3 / o.fps);
        keys.push({ t: Math.round(tA * 10000) / 10000, v: 1 - q.v, ease: 'linear' }, { t: q.t, v: q.v, ease: 'hold' });
      });
      ik[`foot${k}`] = { space: 'ground', weight: keys.filter((q, j) => j === 0 || q.t > keys[j - 1].t) };
      // A heel rising about the ball lifts the ankle: while planted, the ankle's rise above its flat height gives the roll
      const ys = M.map((m, i) => planted[i] && m[`ankle_${k}`] ? m[`ankle_${k}`].y : null).filter(y => y !== null);
      const flat = ys.slice().sort((a, b) => a - b)[Math.floor(ys.length * 0.1)];
      const roll = M.map((m, i) => { const a = m[`ankle_${k}`]; if (!a || !planted[i]) return 0; const rise = (a.y - flat) * scale; return rise < 0.015 ? 0 : -Math.asin(Math.min(1, rise / C.BALL)) / D2R; });
      if (roll.some(r => r < -3)) ik[`foot${k}`].roll = reduceKeys(roll, o.tolAngle * 2, o);
    }
    const duration = Math.round((n - 1) / o.fps * 10000) / 10000;
    const clip = {
      format: 'longroad-clip', version: 1, name: o.name, title: o.title || `草稿 ${o.name}`,
      note: `Draft from ${o.source || 'a reference video'} by tools/extract_pose.swift (facing ${dir > 0 ? 'right' : 'left'}, near side ${near}, ${n} frames). Hands, feet and toes are not tracked; refine in the editor.`,
      duration, fps: o.fps, loop: null,
      layer: { track: 'body', mode: 'override', mask }, fade: { in: 0.3, out: 0.3 }, entry: { locomotion: 'stand' }, exit: { next: null },
      stage: { slope: 0, seat: null }, bones, ik, swaps: {}, order: [], events: [],
    };
    if (R.parseClip) R.parseClip(clip);   // throws if the draft breaks the format
    return clip;
  }
  return { posesToClip, facingOf, track, smooth, measure, reduceKeys, contacts, standOf, NAMES, DEFAULTS };
});
// Node: re-map joints saved by `extract_pose.swift --raw FILE` (to tune the mapping on any machine)
//   node examples/character-parts-lab/tools/pose_map.js joints.json [--name NAME] [--facing auto|left|right] [--near auto|left|right] > draft.json
if (typeof module === 'object' && typeof require === 'function' && require.main === module) {
  const fs = require('fs'), path = require('path'), lab = path.resolve(__dirname, '..');
  const args = process.argv.slice(2), opt = k => { const i = args.indexOf(k); return i < 0 ? undefined : args[i + 1]; };
  const read = (...p) => JSON.parse(fs.readFileSync(path.join(lab, ...p), 'utf8'));
  const ctx = { ART: { parts: read('art', 'parts.json').parts, landmarks: read('art', 'landmarks.json') }, WALKS: read('walk-variants.json') };
  const o = { name: opt('--name') || 'draft', facing: opt('--facing') || 'auto', near: opt('--near') || 'auto', source: path.basename(args[0]) };
  process.stdout.write(JSON.stringify(module.exports.posesToClip(JSON.parse(fs.readFileSync(args[0], 'utf8')), o, ctx), null, 1) + '\n');
}
