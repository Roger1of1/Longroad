// Character parts lab: clip edits by intent ("slower", "bigger", "hold it longer", "less mechanical") as pure, deterministic
// operations on clips (clips/FORMAT.md), for agents that turn a prompt into a change (docs/handoffs/prompt-to-motion.md) and, later,
// for the action editor. No DOM.
//
//   const MT = require('./motion-tune.js');                          // Node
//   const MT = createMotionTune();                                    // a page that inlines rig.js before this file (build.py)
//   const r = MT.apply(clip, { op: 'retime', factor: 1.3 }, ctx);     // r.clip: a new clip (the input is untouched); r.summary: one line
//   const all = MT.applyEdits(clip, [{ op: 'hold', at: 0.9, duration: 0.2 }, ...], ctx);   // all.clip, all.summaries
//   MT.clipJSON(r.clip);                                              // the file as the editor writes it (one key per line)
//
// A clip here is the file's JSON object (versions 1 and 2), not parseClip's filled-in copy, so a written file keeps only the keys it
// had. Every result is checked with rig.js parseClip; an operation that would make an invalid clip throws. Times that change land on
// the clip's fps grid and values are rounded to four decimals, as the editor writes them; keys an operation does not touch keep their
// exact times and values, so an operation without effect (factor 1, amount 0) returns an identical clip. A clip's version follows the
// keys it uses (version 2 for key slopes, a bone-space hand target, a look-at), unless its author set a higher one.
// ctx (optional): { stand: the still stand's channels (amplitude about 'stand'; a pose or an offset on a bone without keys), poses:
// { name: { title, P } } and poseAt(clip, t) (the pose operation; tools/motion.js gives all three) }.
'use strict';
// rig.js's names as a page that inlines it has them (outside createMotionTune, whose own names would shadow them)
function motionTuneRig() { return { parseClip, sampleKeys, clipMinVersion, mulberry32, RIG_BONES, JOINT_LIMITS: RIG_JOINT_LIMITS, CLIP_EFFECTORS_V2 }; }
function createMotionTune(R) {
  R = R || motionTuneRig();
  const { parseClip, sampleKeys } = R;
  const BONES = R.RIG_BONES, LIMITS = R.JOINT_LIMITS;
  const MOVES = b => b === 'root' || b === 'hip' || b === 'shoulder0' || b === 'shoulder1';
  const chansOf = b => MOVES(b) ? ['x', 'y'] : ['rot'];
  const round4 = x => Math.round(x * 1e4) / 1e4;
  const clone = o => JSON.parse(JSON.stringify(o));
  const fmt = x => String(+(+x).toFixed(3));
  const snapT = (t, fps) => round4(Math.round(t * fps) / fps);
  const MOVE_W = 60;            // translation units count as this many degrees when sizing motion (0.1 unit = 24 PSD px ~ 6 degrees)
  const tiny = ch => ch === 'rot' || ch === 'roll' ? 0.5 : 0.002;   // a change below this is no motion (degrees, units)

  // ---------- Bone groups: what a prompt's body part means ----------
  const GROUPS = {
    head: ['neck', 'head'], spine: ['pelvis', 'chest'], torso: ['hip', 'pelvis', 'chest'],
    arm0: ['shoulder0', 'uarm0', 'farm0', 'hand0'], arm1: ['shoulder1', 'uarm1', 'farm1', 'hand1'],
    leg0: ['thigh0', 'shin0', 'foot0', 'toe0'], leg1: ['thigh1', 'shin1', 'foot1', 'toe1'],
  };
  GROUPS.arms = [...GROUPS.arm0, ...GROUPS.arm1]; GROUPS.legs = [...GROUPS.leg0, ...GROUPS.leg1];
  GROUPS.upper = [...GROUPS.spine, ...GROUPS.head, ...GROUPS.arms];
  GROUPS.body = BONES.filter(b => b !== 'root'); GROUPS.all = BONES.slice();
  const ALIASES = { near_arm: 'arm0', far_arm: 'arm1', near_leg: 'leg0', far_leg: 'leg1', whole: 'body', upper_body: 'upper' };
  // The IK target and the part swaps that go with a limb's bones (a delayed arm takes its hand target and its hand swap along)
  const EFFECTOR_BONES = { hand0: ['uarm0', 'farm0', 'hand0'], hand1: ['uarm1', 'farm1', 'hand1'], foot0: ['thigh0', 'shin0', 'foot0'],
    foot1: ['thigh1', 'shin1', 'foot1'], hip: ['hip'], look: ['neck', 'head'] };
  const SWAP_BONE = { hand_near: 'hand0', farm_near: 'farm0', uarm_near: 'uarm0', shoulder_near: 'shoulder0', hand_far: 'hand1', farm_far: 'farm1',
    uarm_far: 'uarm1', thigh_near: 'thigh0', shin_near: 'shin0', shoe_near: 'foot0', toe_near: 'toe0', thigh_far: 'thigh1', shin_far: 'shin1',
    shoe_far: 'foot1', toe_far: 'toe1', face: 'head', features: 'head', eye_hi: 'head', eye: 'head', mouth: 'head', hair: 'head',
    hair_tuft_back: 'head', hair_tuft_front: 'head', neck: 'neck', torso: 'chest', chest: 'chest', pelvis: 'pelvis', cup: 'hand0', book: 'hand0' };
  // A selection: a group, an alias, a bone or an effector (ik.hand0), or several joined by commas. Returns the bones, the effectors
  // whose limb it covers and the swapped parts on its bones.
  function select(spec) {
    const tokens = (Array.isArray(spec) ? spec : String(spec || 'body').split(/[\s,+]+/)).filter(Boolean);
    const bones = new Set(), effectors = new Set();
    for (const raw of tokens) {
      const tok = ALIASES[raw] || raw;
      if (GROUPS[tok]) GROUPS[tok].forEach(b => bones.add(b));
      else if (BONES.includes(tok)) bones.add(tok);
      else if (/^ik\./.test(tok) && EFFECTOR_BONES[tok.slice(3)]) effectors.add(tok.slice(3));
      else throw new Error(`unknown body part "${raw}" (groups: ${Object.keys(GROUPS).join(', ')}; or a bone: ${BONES.join(', ')}; or ik.hand0 ...)`);
    }
    for (const [e, bs] of Object.entries(EFFECTOR_BONES)) if (bs.some(b => bones.has(b))) effectors.add(e);
    const swaps = new Set(Object.keys(SWAP_BONE).filter(p => bones.has(SWAP_BONE[p])));
    return { bones, effectors, swaps, label: tokens.join(',') };
  }

  // ---------- Tracks ----------
  // Every numeric key track: { path, keys, kind: 'bone' | 'ik' | 'pin' | 'mix', bone or eff, ch }
  function numericTracks(c) {
    const out = [];
    for (const [b, chans] of Object.entries(c.bones || {})) for (const [ch, keys] of Object.entries(chans)) out.push({ path: ['bones', b, ch], keys, kind: 'bone', bone: b, ch });
    for (const [e, s] of Object.entries(c.ik || {})) for (const ch of ['x', 'y', 'roll', 'rot', 'weight']) if (Array.isArray(s[ch])) out.push({ path: ['ik', e, ch], keys: s[ch], kind: 'ik', eff: e, ch });
    for (const [f, keys] of Object.entries(c.pins || {})) out.push({ path: ['pins', f], keys, kind: 'pin', eff: f, ch: 'pin' });
    for (const [s, set] of Object.entries(c.springs || {})) if (set && Array.isArray(set.mix)) out.push({ path: ['springs', s, 'mix'], keys: set.mix, kind: 'mix', ch: 'mix' });
    return out;
  }
  // Step tracks: part swaps and the draw order
  function stepTracks(c) {
    const out = Object.entries(c.swaps || {}).map(([p, keys]) => ({ path: ['swaps', p], keys, part: p }));
    if (c.order && c.order.length) out.push({ path: ['order'], keys: c.order, part: null });
    return out;
  }
  const setPath = (c, path, v) => { let o = c; for (const k of path.slice(0, -1)) o = o[k]; o[path[path.length - 1]] = v; };
  // A bone's track, made when absent (from the still stand's value at 0 and at the end, so the bone starts and ends where it was)
  function boneTrack(c, b, ch, ctx, why) {
    c.bones = c.bones || {};
    if (c.bones[b] && c.bones[b][ch]) return c.bones[b][ch];
    const v = ctx && ctx.stand ? ctx.stand[`${b}.${ch}`] : undefined;
    if (v === undefined) throw new Error(`${why}: ${b}.${ch} has no keys; the stand's value is needed (ctx.stand)`);
    c.bones[b] = c.bones[b] || {};
    c.bones[b][ch] = [{ t: 0, v: round4(v) }, { t: c.duration, v: round4(v) }];
    if (c.layer && c.layer.mask && !(b in c.layer.mask)) c.layer.mask[b] = 1;
    return c.bones[b][ch];
  }
  const isTurning = (keys, j) => j <= 0 || j >= keys.length - 1 || (keys[j].v - keys[j - 1].v) * (keys[j + 1].v - keys[j].v) <= 0;
  // A key's automatic tangent (value per second) for smooth segments: the same rule as rig.js keyTangent (clips/FORMAT.md, "Keys")
  function autoTangent(keys, j) {
    if (j <= 0 || j >= keys.length - 1) return 0;
    const a = keys[j - 1], k = keys[j], b = keys[j + 1];
    const dl = (k.v - a.v) / (k.t - a.t), dr = (b.v - k.v) / (b.t - k.t);
    if (dl * dr <= 0) return 0;
    const m = (b.v - a.v) / (b.t - a.t), lim = 3 * Math.min(Math.abs(dl), Math.abs(dr));
    return Math.abs(m) > lim ? Math.sign(m) * lim : m;
  }
  const tanOut = (keys, j) => keys[j].tout !== undefined ? keys[j].tout : autoTangent(keys, j);
  const tanIn = (keys, j) => keys[j].tin !== undefined ? keys[j].tin : autoTangent(keys, j);
  const isBezier = e => Array.isArray(e) || (typeof e === 'string' && !['smooth', 'linear', 'hold'].includes(e));
  const BEZ = { in: [0.42, 0, 1, 1], out: [0, 0, 0.58, 1], inOut: [0.42, 0, 0.58, 1], backIn: [0.36, 0, 0.66, -0.56], backOut: [0.34, 1.56, 0.64, 1],
    backInOut: [0.68, -0.6, 0.32, 1.6] };
  const bezOf = e => Array.isArray(e) ? e : BEZ[e];
  // The Bézier parameter s where x(s) = u (bisection; x is monotone for x1, x2 in 0..1)
  function bezierS(e, u) {
    const [x1, , x2] = e, X = s => 3 * (1 - s) * (1 - s) * s * x1 + 3 * (1 - s) * s * s * x2 + s * s * s;
    let lo = 0, hi = 1;
    for (let i = 0; i < 60; i++) { const m = (lo + hi) / 2; if (X(m) < u) lo = m; else hi = m; }
    return (lo + hi) / 2;
  }
  const lerpP = (p, q, s) => [p[0] + (q[0] - p[0]) * s, p[1] + (q[1] - p[1]) * s];
  const ease4 = e => [Math.min(1, Math.max(0, round4(e[0]))), round4(e[1]), Math.min(1, Math.max(0, round4(e[2]))), round4(e[3])];
  // Inserts a key at time t into a numeric track, returning the new array and the key. With preserve, the curve stays as it was:
  // a Bézier segment is split in two (de Casteljau), a smooth segment gets the slope there on the new key and its neighbours keep
  // their automatic slopes as tin/tout (so the clip may need version 2). Without, the new key takes the value there and automatic
  // slopes, and the motion changes a little around it (what a hold or a pose wants).
  function insertKey(keys, t, preserve) {
    const n = keys.length;
    if (!n) { const key = { t, v: 0 }; return { keys: [key], key, index: 0, added: true }; } // an emptied track: the caller sets the value
    const at = keys.findIndex(k => Math.abs(k.t - t) < 1e-6);
    if (at >= 0) return { keys, key: keys[at], index: at, added: false };
    if (t < keys[0].t) { const key = { t, v: keys[0].v }; return { keys: [key, ...keys], key, index: 0, added: true }; }
    if (t > keys[n - 1].t) { const key = { t, v: keys[n - 1].v }; return { keys: [...keys, key], key, index: n, added: true }; }
    const i = keys.findIndex((k, j) => k.t < t && keys[j + 1].t > t);
    const out = keys.map(k => ({ ...k })), a = out[i], b = out[i + 1], h = b.t - a.t, u = (t - a.t) / h, v = sampleKeys(keys, t);
    const e = a.ease === undefined ? 'smooth' : a.ease;
    let key = { t, v: round4(v) };
    if (e === 'hold' || e === 'linear') key.ease = e;
    else if (isBezier(e)) {
      const B = bezOf(e), s = bezierS(B, u), P0 = [0, 0], P1 = [B[0], B[1]], P2 = [B[2], B[3]], P3 = [1, 1];
      const P01 = lerpP(P0, P1, s), P12 = lerpP(P1, P2, s), P23 = lerpP(P2, P3, s), P012 = lerpP(P01, P12, s), P123 = lerpP(P12, P23, s), M = lerpP(P012, P123, s);
      const ys = M[1];
      if (preserve && Math.abs(ys) > 1e-6 && Math.abs(1 - ys) > 1e-6) {
        a.ease = ease4([P01[0] / u, P01[1] / ys, P012[0] / u, P012[1] / ys]);
        key = { t, v: round4(a.v + (b.v - a.v) * ys), ease: ease4([(P123[0] - u) / (1 - u), (P123[1] - ys) / (1 - ys), (P23[0] - u) / (1 - u), (P23[1] - ys) / (1 - ys)]) };
      } else key.ease = a.ease;
    } else if (preserve) {
      const ma = tanOut(keys, i), mb = tanIn(keys, i + 1);
      const du = (6 * u * u - 6 * u) * a.v + (3 * u * u - 4 * u + 1) * ma * h + (-6 * u * u + 6 * u) * b.v + (3 * u * u - 2 * u) * mb * h;
      key.tin = key.tout = round4(du / h);
      if (a.tout === undefined) a.tout = round4(autoTangent(keys, i));
      if (a.tin === undefined && i > 0) a.tin = round4(autoTangent(keys, i));
      if (b.tin === undefined) b.tin = round4(autoTangent(keys, i + 1));
      if (b.tout === undefined && i + 1 < n - 1) b.tout = round4(autoTangent(keys, i + 1));
      if (a.ease !== undefined) key.ease = a.ease;
    }
    out.splice(i + 1, 0, key);
    return { keys: out, key, index: i + 1, added: true };
  }
  // Keys that landed on one frame: the track's first or last key wins, then a turning point, then the middle one
  function dedupe(keys, step) {
    const out = []; let merged = 0;
    for (let i = 0; i < keys.length;) {
      let j = i;
      while (j + 1 < keys.length && Math.abs(keys[j + 1].t - keys[i].t) < 1e-9) j++;
      if (j > i) {
        let pick = step || j === keys.length - 1 ? j : i === 0 ? i : null;
        for (let k = i; pick === null && k <= j; k++) if (isTurning(keys, k)) pick = k;
        out.push(keys[pick === null ? (i + j) >> 1 : pick]); merged += j - i;
      } else out.push(keys[i]);
      i = j + 1;
    }
    return { keys: out, merged };
  }
  // Moves every timed thing through the time map f (monotone, f(0) = 0); df(t, side) is its slope just before (side -1) or after
  // (+1) t, which scales the keys' own slopes. Times that change land on the grid. o.only: a predicate on tracks ({ kind, bone, eff,
  // part }); o.events, o.loop, o.duration (default true). Returns the number of keys merged on shared frames.
  function remap(c, f, df, o) {
    o = Object.assign({ only: null, events: true, loop: true, duration: true }, o || {});
    const fps = c.fps || 30;
    const mapT = t => { const u = f(t); return Math.abs(u - t) < 1e-9 ? t : snapT(u, fps); };
    const scale = (v, d) => d === 1 ? v : round4(v / d);
    let merged = 0;
    for (const tr of numericTracks(c)) {
      if (o.only && !o.only(tr)) continue;
      const keys = tr.keys.map(k => {
        const n = { ...k, t: mapT(k.t) };
        if (k.tin !== undefined) n.tin = scale(k.tin, df(k.t, -1));
        if (k.tout !== undefined) n.tout = scale(k.tout, df(k.t, 1));
        return n;
      });
      const r = dedupe(keys, false); merged += r.merged; setPath(c, tr.path, r.keys);
    }
    for (const tr of stepTracks(c)) {
      if (o.only && !o.only({ kind: 'step', part: tr.part })) continue;
      setPath(c, tr.path, dedupe(tr.keys.map(k => ({ ...k, t: mapT(k.t) })), true).keys);
    }
    if (o.events && c.events) c.events = c.events.map(e => ({ ...e, t: mapT(e.t) }));
    if (o.loop && c.loop) c.loop = { start: mapT(c.loop.start), end: mapT(c.loop.end) };
    if (o.duration) c.duration = mapT(c.duration);
    return merged;
  }
  const inRange = (t, a) => t >= (a.from === undefined ? -Infinity : a.from) - 1e-9 && t <= (a.to === undefined ? Infinity : a.to) + 1e-9;
  const rangeText = a => a.from !== undefined || a.to !== undefined ? ` over ${fmt(a.from || 0)}–${a.to === undefined ? 'end' : fmt(a.to)} s` : '';
  // A joint's range for clamping (degrees). A raised upper arm also stops at 195 (straight up and a little back) when scaled up, since
  // 180 is overhead and a bigger raise there swings the arm behind the head rather than higher.
  const OVERHEAD = 195;
  const limitOf = (b, ch) => ch !== 'rot' || !LIMITS[`${b}.rot`] ? null : /^uarm/.test(b) ? [LIMITS[`${b}.rot`][0], Math.min(LIMITS[`${b}.rot`][1], OVERHEAD)] : LIMITS[`${b}.rot`];
  const clampTo = (v, lim, was) => !lim || was < lim[0] || was > lim[1] ? v : Math.min(lim[1], Math.max(lim[0], v));
  // Seeded numbers per name (FNV-1a hash into mulberry32): the same seed and track give the same draw in any order of operations
  const hash = s => { let x = 2166136261; for (let i = 0; i < s.length; i++) { x ^= s.charCodeAt(i); x = Math.imul(x, 16777619); } return x >>> 0; };
  const rngFor = (seed, name) => R.mulberry32((seed >>> 0) ^ hash(name));

  // ---------- Motion of a group over time: the moves (stats and the anticipation and overshoot operations) ----------
  // Samples the group's keyed bone channels at the fps grid; pose speed = the root of the summed squared channel speeds (degrees per
  // second, translations x MOVE_W). A move is a run above 15 % of the peak (and 8 degrees per second), split where the speed dips
  // below 60 % of the peaks on both sides (one action often has several moves without a stop), its outer ends widened to the speed's
  // local minima. Returns [{ start, end, peak, speed, size }] in time order.
  function findMoves(c, spec) {
    const sel = select(spec || 'body'), fps = c.fps || 30, D = c.duration, n = Math.round(D * fps), mask = c.layer && c.layer.mask;
    const tracks = numericTracks(c).filter(tr => tr.kind === 'bone' && sel.bones.has(tr.bone) && tr.bone !== 'root' && (!mask || mask[tr.bone] > 0));
    const h = 0.5 / fps, sp = [];
    for (let i = 0; i <= n; i++) {
      const t = i / fps; let s2 = 0;
      for (const tr of tracks) { const d = (sampleKeys(tr.keys, Math.min(D, t + h)) - sampleKeys(tr.keys, Math.max(0, t - h))) / (Math.min(D, t + h) - Math.max(0, t - h)) * (tr.ch === 'rot' ? 1 : MOVE_W); s2 += d * d; }
      sp.push(Math.sqrt(s2));
    }
    const peak = Math.max(0, ...sp), thr = Math.max(0.15 * peak, 8), runs = [];
    const maxOf = (a, b) => { let m = 0; for (let i = a; i <= b; i++) m = Math.max(m, sp[i]); return m; };
    for (let i = 0; i <= n; i++) {
      if (sp[i] <= thr) continue;
      let i0 = i, i1 = i;
      while (i1 + 1 <= n && sp[i1 + 1] > thr) i1++;
      i = i1;
      while (i0 > 0 && sp[i0 - 1] < sp[i0]) i0--;
      while (i1 < n && sp[i1 + 1] < sp[i1]) i1++;
      const last = runs[runs.length - 1];
      if (last && i0 < last.i1) i0 = last.i1;
      // Valleys inside the run: local minima well below the peaks on both sides
      const mins = [];
      for (let m = i0 + 1; m < i1; m++) if (sp[m] <= sp[m - 1] && sp[m] < sp[m + 1]) mins.push(m);
      let s0 = i0;
      mins.forEach((m, k) => {
        const pL = maxOf(s0, m), pR = maxOf(m, k + 1 < mins.length ? mins[k + 1] : i1);
        if (sp[m] < 0.6 * Math.min(pL, pR)) { runs.push({ i0: s0, i1: m }); s0 = m; }
      });
      runs.push({ i0: s0, i1 });
    }
    return runs.map(r => {
      let pk = r.i0, size = 0;
      for (let i = r.i0; i <= r.i1; i++) { if (sp[i] > sp[pk]) pk = i; size += sp[i] / fps; }
      return { start: round4(r.i0 / fps), end: round4(r.i1 / fps), peak: round4(pk / fps), speed: Math.round(sp[pk]), size: Math.round(size) };
    });
  }
  // The move an operation works on: a.move (1-based, in time order), else the one starting (anticipation) or ending (overshoot) nearest
  // a.at, else the largest of those lasting six frames or more
  function pickMove(c, a, which) {
    const moves = findMoves(c, a.bones || 'body');
    if (!moves.length) throw new Error(`no move found in ${a.bones || 'body'}`);
    if (a.move !== undefined) { const m = moves[a.move - 1]; if (!m) throw new Error(`move ${a.move}: the clip has ${moves.length} moves for ${a.bones || 'body'}`); return m; }
    if (a.at !== undefined) return moves.reduce((best, m) => Math.abs(m[which] - a.at) < Math.abs(best[which] - a.at) ? m : best);
    const fps = c.fps || 30, long = moves.filter(m => m.end - m.start >= 6 / fps - 1e-9);
    return (long.length ? long : moves).reduce((best, m) => m.size > best.size ? m : best);
  }

  // ---------- Operations ----------
  // Each: { help, args, run(c, a, ctx) } where run edits its own copy c and returns the summary ('' or a summary starting with
  // "no change" when nothing changed: apply then returns the input as it was).
  const OPS = {};
  OPS.retime = {
    help: 'Slower or faster: the whole clip or from..to, by factor (1.3 = 30 % slower, 0.8 = faster) or to a length in seconds. Keys move; a range edge inside a segment stretches that segment.',
    args: { factor: 'time multiplier (default 1)', length: 'new length of the range, seconds (instead of factor)', from: 'seconds (default 0)', to: 'seconds (default the end)' },
    run(c, a) {
      const D = c.duration, t0 = a.from === undefined ? 0 : a.from, t1 = a.to === undefined ? D : a.to;
      if (!(t1 > t0) || t0 < 0 || t1 > D + 1e-9) throw new Error('retime: needs 0 <= from < to <= duration');
      const k = a.length !== undefined ? a.length / (t1 - t0) : a.factor === undefined ? 1 : a.factor;
      if (!(k > 0)) throw new Error('retime: factor and length must be positive');
      if (k === 1) return 'no change: retime by 1';
      const f = t => t <= t0 ? t : t <= t1 ? t0 + (t - t0) * k : t + (t1 - t0) * (k - 1);
      const df = (t, side) => (side < 0 ? t > t0 && t <= t1 : t >= t0 && t < t1) ? k : 1;
      const merged = remap(c, f, df);
      return `retime${rangeText(a)} x${fmt(k)} (${fmt(t1 - t0)} -> ${fmt((t1 - t0) * k)} s); the clip is now ${fmt(c.duration)} s${merged ? `; ${merged} keys merged on shared frames` : ''}`;
    },
  };
  OPS.amplitude = {
    help: 'Bigger or smaller motion of a body part: every key of its bone channels scaled about a reference pose (and the feet\'s roll about flat). Joint limits hold, and a raised arm stops at 195° (straight up).',
    args: { bones: 'body part (default body)', scale: '1.2 = 20 % bigger, 0.8 = smaller', about: 'stand (default) | start | end | mean', from: 'seconds', to: 'seconds',
      ik: 'true: also scale the limb targets\' x, y about their first key', clamp: 'true (default): keep inside the joint limits' },
    run(c, a, ctx) {
      const s = a.scale === undefined ? 1 : a.scale;
      if (!(s >= 0)) throw new Error('amplitude: scale must be >= 0');
      if (s === 1) return 'no change: amplitude x1';
      const sel = select(a.bones || 'body'), about = a.about || 'stand', fps = c.fps || 30;
      let nk = 0, nc = 0, clamped = 0;
      const ref = (tr, b) => {
        if (about === 'stand') { const v = ctx && ctx.stand && ctx.stand[`${b}.${tr.ch}`]; if (v === undefined) throw new Error("amplitude about 'stand' needs ctx.stand"); return v; }
        if (about === 'start') return sampleKeys(tr.keys, a.from || 0);
        if (about === 'end') return sampleKeys(tr.keys, a.to === undefined ? c.duration : a.to);
        if (about === 'mean') { const t0 = a.from || 0, t1 = a.to === undefined ? c.duration : a.to, n = Math.max(1, Math.round((t1 - t0) * fps)); let m = 0; for (let i = 0; i <= n; i++) m += sampleKeys(tr.keys, t0 + (t1 - t0) * i / n); return m / (n + 1); }
        throw new Error(`amplitude: about must be stand, start, end or mean (not ${about})`);
      };
      for (const tr of numericTracks(c)) {
        let r, lim = null;
        if (tr.kind === 'bone' && sel.bones.has(tr.bone) && tr.bone !== 'root') { r = ref(tr, tr.bone); lim = limitOf(tr.bone, tr.ch); }
        else if (tr.kind === 'ik' && sel.effectors.has(tr.eff) && tr.ch === 'roll') r = 0;
        else if (tr.kind === 'ik' && a.ik && sel.effectors.has(tr.eff) && (tr.ch === 'x' || tr.ch === 'y')) r = tr.keys[0].v;
        else continue;
        let touched = false;
        const keys = tr.keys.map(k => {
          if (!inRange(k.t, a)) return k;
          const n = { ...k, v: round4(r + (k.v - r) * s) };
          if (a.clamp !== false) { const v = round4(clampTo(n.v, lim, k.v)); if (v !== n.v) clamped++; n.v = v; }
          if (k.tin !== undefined) n.tin = round4(k.tin * s);
          if (k.tout !== undefined) n.tout = round4(k.tout * s);
          if (n.v !== k.v) touched = true;
          nk++; return n;
        });
        if (touched) { setPath(c, tr.path, keys); nc++; }
      }
      return `amplitude ${sel.label} x${fmt(s)} about ${about}${rangeText(a)} (${nk} keys on ${nc} channels${clamped ? `; ${clamped} held at joint limits` : ''})`;
    },
  };
  OPS.offset = {
    help: 'Shift a body part\'s pose ("head lower", "hand higher"): add `by` to its channels, ramped in and out. On a group, rot channels share the turn (a chain adds up). Without from/to the first and last keys stay, so the clip still starts and ends where it did.',
    args: { bones: 'body part', channels: 'or explicit channels, e.g. ["head.rot", "ik.hand0.y"]', channel: 'rot (default for bones) | x | y', by: 'degrees (rot) or units (x, y; 1 unit = 240 PSD px)',
      from: 'seconds', to: 'seconds', ramp: 'seconds to blend in and out (default 0.2)', keepEnds: 'true (default without from/to)' },
    run(c, a, ctx) {
      const by = a.by || 0;
      if (!by) return 'no change: offset by 0';
      let targets;
      if (a.channels) targets = [].concat(a.channels).map(s => { const p = s.split('.'); return p[0] === 'ik' ? { path: ['ik', p[1], p[2]], share: 1 } : { path: ['bones', p[0], p[1]], bone: p[0], ch: p[1], share: 1 }; });
      else {
        const sel = select(a.bones || 'head'), ch = a.channel || 'rot';
        const bones = [...sel.bones].filter(b => b !== 'root' && chansOf(b).includes(ch));
        if (!bones.length) throw new Error(`offset: no ${ch} channel in ${sel.label}`);
        targets = bones.map(b => ({ path: ['bones', b, ch], bone: b, ch, share: ch === 'rot' ? 1 / bones.length : 1 }));
      }
      const D = c.duration, ramp = a.ramp === undefined ? 0.2 : a.ramp, whole = a.from === undefined && a.to === undefined, keepEnds = a.keepEnds !== undefined ? a.keepEnds : whole;
      const from = whole ? (keepEnds ? Math.min(ramp, D / 2) : 0) : a.from || 0, to = whole ? (keepEnds ? Math.max(D - ramp, D / 2) : D) : a.to === undefined ? D : a.to;
      const r0 = whole && !keepEnds ? from : Math.max(0, from - ramp), r1 = whole && !keepEnds ? to : Math.min(D, to + ramp);
      const fps = c.fps || 30, edges = [...new Set([r0, from, to, r1].map(t => snapT(t, fps)))];
      const w = t => t < from - 1e-9 ? (from - r0 > 1e-9 ? Math.max(0, (t - r0) / (from - r0)) : 1) : t > to + 1e-9 ? (r1 - to > 1e-9 ? Math.max(0, (r1 - t) / (r1 - to)) : 1) : 1;
      let nk = 0;
      for (const T of targets) {
        let keys;
        if (T.path[0] === 'bones') keys = boneTrack(c, T.bone, T.ch, ctx, 'offset');
        else { const s = c.ik && c.ik[T.path[1]]; keys = s && s[T.path[2]]; if (!keys) throw new Error(`offset: ${T.path.join('.')} has no keys`); }
        for (const t of edges) if (t > keys[0].t - 1e-9 && t < keys[keys.length - 1].t + 1e-9) keys = insertKey(keys, t, true).keys;
        if (keys[0].t > r0 + 1e-9) keys = insertKey(keys, snapT(r0, fps), true).keys;
        if (keys[keys.length - 1].t < r1 - 1e-9) keys = insertKey(keys, snapT(r1, fps), true).keys;
        const lim = T.bone ? limitOf(T.bone, T.ch) : null;
        keys = keys.map(k => { if (k.t < r0 - 1e-9 || k.t > r1 + 1e-9) return k; const d = by * T.share * w(k.t); if (!d) return k; nk++; return { ...k, v: round4(clampTo(k.v + d, lim, k.v)) }; });
        setPath(c, T.path, keys);
      }
      return `offset ${a.channels ? [].concat(a.channels).join(',') : `${a.bones || 'head'} ${a.channel || 'rot'}`} by ${fmt(by)}${whole ? (keepEnds ? ' between the first and last keys' : ' over the whole clip') : rangeText(a)} (${nk} keys)`;
    },
  };
  OPS.hold = {
    help: 'Hold longer: insert time at `at`; everything after moves later and every channel holds what it had, creeping `drift` of the way to its next key (a moving hold, never dead still).',
    args: { at: 'seconds (snapped to the frame)', duration: 'seconds to add', drift: 'share of the way to the next key (default 0.06; 0 = dead still)' },
    run(c, a) {
      const fps = c.fps || 30, d = snapT(a.duration || 0, fps);
      if (!(d > 0)) return 'no change: hold of 0 s';
      if (a.at === undefined) throw new Error('hold: needs at');
      const at = snapT(a.at, fps), drift = a.drift === undefined ? 0.06 : a.drift;
      if (at < 0 || at > c.duration + 1e-9) throw new Error('hold: at is outside the clip');
      // Keys at `at` where the track moves through it, so that the time inserted after them holds the value
      for (const tr of numericTracks(c)) if (at > tr.keys[0].t && at < tr.keys[tr.keys.length - 1].t) setPath(c, tr.path, insertKey(tr.keys, at, false).keys);
      remap(c, t => t <= at + 1e-9 ? t : t + d, () => 1);
      if (at >= c.duration - 1e-9) c.duration = snapT(c.duration + d, fps);   // a hold at the end: the last pose stays longer
      let n = 0;
      for (const tr of numericTracks(c)) {
        const i = tr.keys.findIndex(k => Math.abs(k.t - at) < 1e-6);
        if (i < 0 || i === tr.keys.length - 1) continue;
        const k = tr.keys[i], next = tr.keys[i + 1], dr = tr.kind === 'bone' || tr.ch === 'x' || tr.ch === 'y' || tr.ch === 'roll' ? drift : 0;
        const keys = tr.keys.slice(), start = { ...k }; delete start.tout;
        keys[i] = start;
        keys.splice(i + 1, 0, { t: snapT(at + d, fps), v: round4(k.v + (next.v - k.v) * dr) });
        setPath(c, tr.path, keys); n++;
      }
      return `hold at ${fmt(at)} s for ${fmt(d)} s (${n} channels${drift ? `, moving hold, drift ${fmt(drift)}` : ', dead still'}); the clip is now ${fmt(c.duration)} s`;
    },
  };
  const SMOOTH_EASE = [1 / 3, 0, 2 / 3, 1], SNAPPY_EASE = [0.3, 0.2, 0.15, 1], SOFT_EASE = [0.5, 0, 0.5, 1];
  OPS.ease = {
    help: 'Snappier (amount > 0: quick out of a pose, a long settle into the next) or softer (amount < 0: gentler starts and stops, even spacing). Pose-to-pose segments get a Bézier ease; a single breakdown key between two poses moves in time (earlier = snappier, evenly spaced = softer).',
    args: { bones: 'body part (default body)', amount: '-1..1', from: 'seconds', to: 'seconds', ik: 'true: also the limb targets\' x, y' },
    run(c, a) {
      const amt = Math.max(-1, Math.min(1, a.amount || 0));
      if (!amt) return 'no change: ease by 0';
      const sel = select(a.bones || 'body'), target = amt > 0 ? SNAPPY_EASE : SOFT_EASE, w = Math.abs(amt), fps = c.fps || 30;
      let segs = 0, moved = 0;
      for (const tr of numericTracks(c)) {
        if (!((tr.kind === 'bone' && sel.bones.has(tr.bone) && tr.bone !== 'root') || (a.ik && tr.kind === 'ik' && sel.effectors.has(tr.eff) && (tr.ch === 'x' || tr.ch === 'y')))) continue;
        const keys = tr.keys.map(k => ({ ...k }));
        // Breakdowns: one key between two turning points (or ends), not itself a turning point
        const turns = keys.map((k, j) => isTurning(tr.keys, j));
        for (let j = 1; j < keys.length - 1; j++) {
          if (turns[j] || !turns[j - 1] || !turns[j + 1] || !inRange(keys[j].t, a)) continue;
          const A = keys[j - 1], K = keys[j], B = keys[j + 1];
          if (A.ease !== undefined || K.ease !== undefined || K.tin !== undefined || K.tout !== undefined) continue;
          const even = A.t + (K.v - A.v) / (B.v - A.v) * (B.t - A.t), want = amt > 0 ? K.t - w * 0.35 * (K.t - A.t) : K.t + w * (even - K.t);
          const t = Math.min(B.t - 1 / fps, Math.max(A.t + 1 / fps, snapT(want, fps)));
          if (Math.abs(t - K.t) > 1e-9 && t > A.t && t < B.t) { K.t = snapT(t, fps); moved++; }
        }
        // Pose to pose: both ends at rest
        for (let j = 0; j < keys.length - 1; j++) {
          const A = keys[j], B = keys[j + 1], dv = B.v - A.v, h = B.t - A.t;
          if (!inRange(A.t, a) || Math.abs(dv) < tiny(tr.ch) || A.ease === 'hold' || A.ease === 'linear' || (typeof A.ease === 'string' && A.ease.startsWith('back'))) continue;
          let from;
          if (A.ease === undefined || A.ease === 'smooth') {
            if (Math.abs(tanOut(keys, j)) * h / Math.abs(dv) > 0.05 || Math.abs(tanIn(keys, j + 1)) * h / Math.abs(dv) > 0.05) continue;
            from = SMOOTH_EASE;
          } else from = bezOf(A.ease);
          A.ease = ease4(from.map((x, i) => x + (target[i] - x) * w)); segs++;
        }
        setPath(c, tr.path, keys);
      }
      return `ease ${sel.label} ${amt > 0 ? 'snappier' : 'softer'} by ${fmt(w)}${rangeText(a)} (${segs} pose-to-pose segments, ${moved} breakdown keys moved)`;
    },
  };
  // Keys strictly between t0 and t1 removed from a track
  const without = (keys, t0, t1) => keys.filter(k => k.t <= t0 + 1e-9 || k.t >= t1 - 1e-9);
  OPS.anticipate = {
    help: 'Anticipation: a small counter-move before a big move of a body part (the wind-up). Inside the move\'s time by default (the move gets quicker); extend: true adds the time instead.',
    args: { bones: 'body part (default body)', move: 'which move (1-based, as `motion.js stats` lists them)', at: 'or the move starting nearest this time', amount: 'share of the move, opposite way (default 0.12)',
      lead: 'share of the move the wind-up takes (default 0.3)', extend: 'true: add the wind-up\'s time before the move' },
    run(c, a, ctx) {
      const amt = a.amount === undefined ? 0.12 : a.amount;
      if (!amt) return 'no change: anticipation of 0';
      const fps = c.fps || 30, m = pickMove(c, a, 'start'), sel = select(a.bones || 'body'), lead = a.lead === undefined ? 0.3 : a.lead;
      let ta = snapT(m.start, fps), tb = snapT(m.end, fps), tc = snapT(ta + lead * (tb - ta), fps);
      if (a.extend) {
        const d = snapT(lead * (tb - ta), fps);
        OPS.hold.run(c, { at: ta, duration: d }, ctx);
        tc = snapT(ta + d, fps); tb = snapT(tb + d, fps); ta = snapT(ta, fps);
        // the wind-up runs from ta to tc; the move starts at tc as before
      }
      if (tc - ta < 1 / fps - 1e-9 || tb - tc < 2 / fps - 1e-9) throw new Error(`anticipate: the move ${fmt(ta)}–${fmt(tb)} s is too short for a wind-up`);
      let n = 0, removed = 0;
      for (const tr of numericTracks(c)) {
        if (tr.kind !== 'bone' || !sel.bones.has(tr.bone) || tr.bone === 'root') continue;
        const start = a.extend ? tc : ta, va = sampleKeys(tr.keys, start), vb = sampleKeys(tr.keys, tb), dv = vb - va;
        if (Math.abs(dv) < 2 * tiny(tr.ch)) continue;
        let keys = insertKey(tr.keys, ta, true).keys;
        if (a.extend) keys = insertKey(keys, tc, true).keys;
        const before = keys.length;
        keys = a.extend ? keys : without(keys, ta, tc);
        removed += before - keys.length;
        const r = insertKey(keys, tc, false), lim = limitOf(tr.bone, tr.ch), k = r.key;
        k.v = round4(clampTo(va - amt * dv, lim, va)); delete k.tin; delete k.tout;
        setPath(c, tr.path, r.keys); n++;
      }
      return `anticipate ${sel.label}: a ${fmt(amt)} counter-move ${a.extend ? 'added before' : 'inside'} the move ${fmt(m.start)}–${fmt(m.end)} s, peaking at ${fmt(tc)} s (${n} channels${removed ? `, ${removed} keys replaced` : ''})${a.extend ? `; the clip is now ${fmt(c.duration)} s` : ''}`;
    },
  };
  OPS.overshoot = {
    help: 'Overshoot and settle: a body part goes a little past the end of a big move and settles back.',
    args: { bones: 'body part (default body)', move: 'which move (1-based)', at: 'or the move ending nearest this time', amount: 'share of the move past its end (default 0.08)', settle: 'seconds to settle (default 0.25)' },
    run(c, a) {
      const amt = a.amount === undefined ? 0.08 : a.amount;
      if (!amt) return 'no change: overshoot of 0';
      const fps = c.fps || 30, m = pickMove(c, a, 'end'), sel = select(a.bones || 'body'), ta = snapT(m.start, fps), tb = snapT(m.end, fps), settle = a.settle === undefined ? 0.25 : a.settle;
      let n = 0;
      for (const tr of numericTracks(c)) {
        if (tr.kind !== 'bone' || !sel.bones.has(tr.bone) || tr.bone === 'root') continue;
        const va = sampleKeys(tr.keys, ta), vb = sampleKeys(tr.keys, tb), dv = vb - va;
        if (Math.abs(dv) < 2 * tiny(tr.ch)) continue;
        const next = tr.keys.find(k => k.t > tb + 1e-9);
        let ts = snapT(Math.min(tb + settle, c.duration), fps);
        if (next && next.t < ts + 1 / fps) ts = snapT(tb + (next.t - tb) * 0.6, fps);
        if (ts - tb < 2 / fps - 1e-9) continue;
        const vs = sampleKeys(tr.keys, ts), lim = limitOf(tr.bone, tr.ch);
        let keys = insertKey(tr.keys, ts, true).keys;
        keys = without(insertKey(keys, tb, false).keys, tb, ts);
        const kb = keys.find(k => Math.abs(k.t - tb) < 1e-6), ks = keys.find(k => Math.abs(k.t - ts) < 1e-6);
        kb.v = round4(clampTo(vb + amt * dv, lim, vb)); delete kb.tin; delete kb.tout;
        ks.v = round4(vs);
        setPath(c, tr.path, keys); n++;
      }
      return `overshoot ${sel.label}: ${fmt(amt)} past the end of the move ${fmt(m.start)}–${fmt(m.end)} s, settling over ${fmt(settle)} s (${n} channels)`;
    },
  };
  OPS.delay = {
    help: 'Overlap and follow-through: a body part (with its limb target and part swaps) runs `frames` later (negative: earlier), e.g. the head 2 frames after the chest, the forearm after the upper arm. Its keys at the clip\'s start and end stay, so it catches up by the end; extend: true lets it settle after the end instead (the clip grows). A loop over the whole clip wraps.',
    args: { bones: 'body part', frames: 'frames later (default 2; negative = earlier)', extend: 'true: the clip grows so the part settles late', ik: 'true (default): the limb target too', swaps: 'true (default): the part swaps too' },
    run(c, a) {
      const fps = c.fps || 30, nf = a.frames === undefined ? 2 : Math.round(a.frames), d = nf / fps, D = c.duration;
      if (!nf) return 'no change: delay of 0 frames';
      const sel = select(a.bones || 'head');
      const wholeLoop = c.loop && c.loop.start === 0 && Math.abs(c.loop.end - D) < 1e-9;
      if (c.loop && !wholeLoop) throw new Error('delay: a clip with an inner loop is not supported; edit the keys by hand');
      const pick = tr => (tr.kind === 'bone' && sel.bones.has(tr.bone)) || (tr.kind === 'ik' && a.ik !== false && sel.effectors.has(tr.eff)) || (tr.kind === 'pin' && a.ik !== false && sel.effectors.has(tr.eff));
      let n = 0, end = D;
      for (const tr of numericTracks(c)) {
        if (!pick(tr)) continue;
        const keys = tr.keys;
        let out;
        if (wholeLoop) {
          const L = D, body = keys.filter(k => k.t < L - 1e-9).map(k => ({ ...k, t: snapT(((k.t + d) % L + L) % L, fps) }));
          const per = t => sampleKeys(keys, ((t % L) + L) % L), s0 = ((L - d) % L + L) % L, h = 1 / fps;
          const seamV = per(s0), slope = (per(s0 + h) - per(s0 - h)) / (2 * h);
          const seam = s => ({ t: s, v: round4(seamV), tin: round4(slope), tout: round4(slope) });
          out = dedupe([seam(0), ...body.filter(k => k.t > 1e-9 && k.t < L - 1e-9).sort((x, y) => x.t - y.t), seam(L)], false).keys;
        } else {
          // The keys at the clip's start and end keep their times (unless extend), so the part starts with the clip and catches up
          const pin0 = keys[0].t < 1e-9, pinD = keys[keys.length - 1].t > D - 1e-9 && !a.extend;
          out = keys.map((k, j) => ({ ...k, t: (j === 0 && pin0) || (j === keys.length - 1 && pinD) ? k.t : snapT(k.t + d, fps) }));
          out = out.filter((k, j) => (j === 0 || k.t > 1e-9) && (j === out.length - 1 || !pinD || k.t < D - 1e-9));
          if (out[0].t < 0) { const v = sampleKeys(keys, -d); out = [{ t: 0, v: round4(v) }, ...out.filter(k => k.t > 1e-9)]; }
          out = dedupe(out, false).keys;
          end = Math.max(end, out[out.length - 1].t);
        }
        setPath(c, tr.path, out); n++;
      }
      if (a.swaps !== false) for (const tr of stepTracks(c)) {
        if (!tr.part || !sel.swaps.has(tr.part)) continue;
        const keys = tr.keys.map(k => ({ ...k, t: wholeLoop ? snapT(((k.t + d) % D + D) % D, fps) : Math.max(0, snapT(k.t + d, fps)) })).sort((x, y) => x.t - y.t);
        setPath(c, tr.path, dedupe(keys, true).keys); end = wholeLoop ? end : Math.max(end, keys[keys.length - 1].t); n++;
      }
      if (end > D + 1e-9) c.duration = snapT(end, fps);
      return `delay ${sel.label} by ${nf} frames (${n} tracks${wholeLoop ? ', wrapped around the loop' : ''})${c.duration !== D ? `; the clip is now ${fmt(c.duration)} s` : ''}`;
    },
  };
  // A pose's channels: an object, a name in ctx.poses, or "clip@t" (the solved pose of a clip at t, ctx.poseAt)
  function resolvePose(p, ctx) {
    if (p && typeof p === 'object') return { P: p.P || p, title: p.title || 'pose' };
    if (typeof p === 'string' && p.includes('@')) {
      const [clip, t] = p.split('@');
      if (!ctx || !ctx.poseAt) throw new Error('pose: "clip@t" needs ctx.poseAt');
      return { P: ctx.poseAt(clip, +t), title: p };
    }
    const q = ctx && ctx.poses && ctx.poses[p];
    if (!q) throw new Error(`pose: unknown pose "${p}"${ctx && ctx.poses ? ` (known: ${Object.keys(ctx.poses).join(', ')})` : ''}`);
    return q;
  }
  const wrapNear = (v, ref) => ref + ((((v - ref) % 360) + 540) % 360 - 180);
  OPS.pose = {
    help: 'Put a named pose on a body part at a time (a key on each of its channels), blended with what is there; hold keeps it for a while. Poses: clips/poses.json, the editor\'s starters, or "clip@t".',
    args: { pose: 'name | "clip@t" | { channel: value }', at: 'seconds', bones: 'body part (default body)', blend: '0..1 (default 1)', hold: 'seconds to keep it (a moving hold)' },
    run(c, a, ctx) {
      const blend = a.blend === undefined ? 1 : a.blend;
      if (!blend) return 'no change: pose blended at 0';
      if (a.at === undefined) throw new Error('pose: needs at');
      const fps = c.fps || 30, at = snapT(a.at, fps), q = resolvePose(a.pose, ctx), sel = select(a.bones || 'body');
      const hold = a.hold ? snapT(at + a.hold, fps) : null;
      if (at > c.duration + 1e-9 || (hold !== null && hold > c.duration + 1e-9)) throw new Error('pose: at (and at + hold) must be inside the clip');
      let n = 0;
      for (const b of sel.bones) {
        if (b === 'root') continue;
        for (const ch of chansOf(b)) {
          const want = q.P[`${b}.${ch}`];
          if (want === undefined) continue;
          let keys = boneTrack(c, b, ch, ctx, 'pose');
          const cur = sampleKeys(keys, at), target = ch === 'rot' ? wrapNear(want, cur) : want, v = round4(cur + (target - cur) * blend);
          const r = insertKey(keys, at, false); keys = r.keys;
          const k = r.key; k.v = v; delete k.tin; delete k.tout;
          if (hold !== null && hold > at) {
            const next = keys.find(x => x.t > hold + 1e-9), h = insertKey(keys, hold, false);
            keys = without(h.keys, at, hold); const kh = keys.find(x => Math.abs(x.t - hold) < 1e-6);
            kh.v = round4(v + (next ? (next.v - v) * 0.04 : 0)); delete kh.tin; delete kh.tout;
          }
          setPath(c, ['bones', b, ch], keys); n++;
        }
      }
      if (!n) throw new Error(`pose: "${q.title || a.pose}" has no channels for ${sel.label}`);
      return `pose "${q.title || a.pose}" on ${sel.label} at ${fmt(at)} s${blend !== 1 ? `, blended ${fmt(blend)}` : ''}${hold !== null ? `, held to ${fmt(hold)} s` : ''} (${n} channels)`;
    },
  };
  // Near <-> far names
  const mirrorBone = b => /[01]$/.test(b) ? b.slice(0, -1) + (b.endsWith('0') ? '1' : '0') : b;
  const mirrorPart = p => p.endsWith('_near') ? p.slice(0, -5) + '_far' : p.endsWith('_far') ? p.slice(0, -4) + '_near' : p;
  const FAR_ARM_FRONT = { move: ['uarm_far', 'farm_far', 'hand_far'], after: 'hair' };
  const SPRING_PAIRS = { farm0: 'farm1', farm1: 'farm0', hand0: 'hand1', hand1: 'hand0', bow0: 'bow1', bow1: 'bow0' };
  function mirrorArrangement(v) {
    if (v === null) return null;
    if (v === 'nearHandFront') return 'farHandFront';
    if (v === 'farHandFront') return 'nearHandFront';
    if (v === 'nearArmFront') return clone(FAR_ARM_FRONT);
    if (JSON.stringify(v) === JSON.stringify(FAR_ARM_FRONT)) return 'nearArmFront';
    if (typeof v === 'string') return v;
    if (Array.isArray(v)) return v.map(mirrorArrangement);
    const out = { move: v.move.map(mirrorPart) };
    if (v.after !== undefined) out.after = mirrorPart(v.after); else out.before = mirrorPart(v.before);
    return out;
  }
  OPS.mirror = {
    help: 'Swap near and far: bones, limb targets (and the bone spaces they use), part swaps, draw order, foot locks, springs. Twice gives the clip back.',
    args: { bones: 'body part (default every sided bone); its counterparts swap too' },
    run(c, a) {
      const sel = a.bones ? select(a.bones) : null;
      const sided = new Set(BONES.filter(b => /[01]$/.test(b) && (!sel || sel.bones.has(b) || sel.bones.has(mirrorBone(b)))));
      const mb = b => sided.has(b) ? mirrorBone(b) : b, me = e => /^(hand|foot)[01]$/.test(e) && [...sided].some(b => EFFECTOR_BONES[e].includes(b)) ? mirrorBone(e) : e;
      const mp = p => { const b = SWAP_BONE[p]; return b && sided.has(b) && SWAP_BONE[mirrorPart(p)] ? mirrorPart(p) : p; };
      const remapKeys = (o, f) => { if (!o) return o; const out = {}; for (const [k, v] of Object.entries(o)) out[f(k)] = v; return out; };
      c.bones = remapKeys(c.bones, mb);
      if (c.layer && c.layer.mask) c.layer.mask = remapKeys(c.layer.mask, mb);
      if (c.ik) {
        const ik = {};
        for (const [e, s] of Object.entries(c.ik)) { const n = { ...s }; if (sided.has(n.space)) n.space = mirrorBone(n.space); ik[me(e)] = n; }
        c.ik = ik;
      }
      if (c.swaps) c.swaps = remapKeys(c.swaps, mp);
      const allSides = !sel || GROUPS.arms.every(b => sided.has(b));
      if (c.order && allSides) c.order = c.order.map(k => ({ ...k, v: mirrorArrangement(k.v) }));
      if (c.pins) c.pins = remapKeys(c.pins, f => me(f));
      if (c.springs) c.springs = remapKeys(c.springs, s => SPRING_PAIRS[s] && sided.has(s.replace(/^bow/, 'uarm')) ? SPRING_PAIRS[s] : s);
      if (c.events) c.events = c.events.map(e => {
        if (e.name === 'footPlant' && e.data && (e.data.foot === 0 || e.data.foot === 1) && sided.has(`foot${e.data.foot}`)) return { ...e, data: { ...e.data, foot: 1 - e.data.foot } };
        if (e.data && typeof e.data.part === 'string' && mp(e.data.part) !== e.data.part) return { ...e, data: { ...e.data, part: mp(e.data.part) } };
        return e;
      });
      const odd = Object.entries(c.swaps || {}).filter(([p, keys]) => p.endsWith('_far') && keys.some(k => ['scratch', 'hold', 'palm_up'].includes(k.v))).map(([p]) => p);
      return `mirror ${sel ? sel.label : 'near <-> far'}${odd.length ? `; note: ${odd.join(', ')} has no art for some attachments (scratch, hold, palm_up are near-hand only)` : ''}`;
    },
  };
  // Typical sizes of a living hold, per bone (degrees, units): the spine and head sway, the arms drift, the planted legs stay
  const MICRO_AMP = { pelvis: 0.4, chest: 0.8, neck: 0.7, head: 1.2, uarm0: 1.5, uarm1: 1.5, farm0: 2, farm1: 2, hand0: 3, hand1: 3,
    'hip.x': 0.002, 'hip.y': 0.002, 'shoulder0.x': 0.003, 'shoulder0.y': 0.004, 'shoulder1.x': 0.003, 'shoulder1.y': 0.004 };
  OPS.micro = {
    help: 'A living hold: where a channel holds still for at least minHold, add slow, small, seeded drifts (each bone its own rhythm), so a held pose never freezes. Breathing and blinks are the player\'s own and need nothing here.',
    args: { bones: 'body part (default upper)', amount: 'scale of the drift (default 1: about a degree on the chest and head)', minHold: 'seconds (default 0.4)', seed: 'whole number (default 1)', from: 'seconds', to: 'seconds' },
    run(c, a) {
      const amt = a.amount === undefined ? 1 : a.amount;
      if (!amt) return 'no change: micro-motion of 0';
      const sel = select(a.bones || 'upper'), fps = c.fps || 30, minHold = a.minHold === undefined ? 0.4 : a.minHold, seed = a.seed === undefined ? 1 : a.seed;
      let n = 0, spans = 0;
      for (const tr of numericTracks(c)) {
        if (tr.kind !== 'bone' || !sel.bones.has(tr.bone)) continue;
        const amp = (MICRO_AMP[`${tr.bone}.${tr.ch}`] !== undefined ? MICRO_AMP[`${tr.bone}.${tr.ch}`] : tr.ch === 'rot' ? MICRO_AMP[tr.bone] || 0 : 0) * amt;
        if (!amp) continue;
        const rng = rngFor(seed, tr.path.join('.')), out = [];
        tr.keys.forEach((k, j) => {
          out.push(k);
          const nx = tr.keys[j + 1];
          if (!nx || nx.t - k.t < minHold - 1e-9 || Math.abs(nx.v - k.v) > tiny(tr.ch) || !inRange(k.t, a) || !inRange(nx.t, a) || k.ease === 'hold') return;
          spans++;
          let t = snapT(k.t + 0.25 + 0.2 * rng(), fps), sign = rng() < 0.5 ? -1 : 1;
          for (; t <= nx.t - 0.2; t = snapT(t + 0.4 + 0.25 * rng(), fps)) {
            const base = k.v + (nx.v - k.v) * (t - k.t) / (nx.t - k.t);
            out.push({ t, v: round4(base + sign * amp * (0.6 + 0.4 * rng())) }); sign = -sign; n++;
          }
        });
        if (out.length !== tr.keys.length) setPath(c, tr.path, out);
      }
      return `micro-motion on ${sel.label} x${fmt(amt)}: ${n} drift keys in ${spans} holds of ${fmt(minHold)} s or more (seed ${seed})`;
    },
  };
  OPS.vary = {
    help: 'Less mechanical: seeded, small differences between repeats. Inner keys of a body part (and its limb target\'s x, y) move by up to `frames` frames and change by up to `amount` of their local swing; keys at events and the first and last keys stay.',
    args: { bones: 'body part (default body)', amount: 'share of the local swing (default 0.15)', frames: 'largest shift in frames (default 1)', seed: 'whole number (default 1)', from: 'seconds', to: 'seconds', ik: 'true (default): the limb targets too' },
    run(c, a) {
      const amt = a.amount === undefined ? 0.15 : a.amount, nf = a.frames === undefined ? 1 : Math.round(a.frames), seed = a.seed === undefined ? 1 : a.seed;
      if (!amt && !nf) return 'no change: vary by 0';
      const sel = select(a.bones || 'body'), fps = c.fps || 30, eventT = (c.events || []).map(e => e.t);
      // One time shift per unit (a bone or an effector) and frame, so x and y of a target, or a bone's x and y, stay together
      const shiftOf = (unit, t) => { if (!nf) return 0; const r = rngFor(seed, `${unit}@${Math.round(t * fps)}`)(); return Math.round((r * 2 - 1) * nf); };
      let nv = 0, nt = 0;
      for (const tr of numericTracks(c)) {
        const unit = tr.kind === 'bone' ? tr.bone : tr.eff;
        if (!((tr.kind === 'bone' && sel.bones.has(tr.bone) && tr.bone !== 'root') || (tr.kind === 'ik' && a.ik !== false && sel.effectors.has(tr.eff) && ['x', 'y', 'rot', 'roll'].includes(tr.ch)))) continue;
        const ks = tr.keys, out = ks.map(k => ({ ...k }));
        for (let j = 1; j < ks.length - 1; j++) {
          const k = ks[j];
          if (!inRange(k.t, a) || eventT.some(t => Math.abs(t - k.t) < 1e-6)) continue;
          const swing = Math.abs(k.v - (ks[j - 1].v + ks[j + 1].v) / 2);
          if (amt && swing > tiny(tr.ch) / 2) { const r = rngFor(seed, `${tr.path.join('.')}@${Math.round(k.t * fps)}`)(); out[j].v = round4(k.v + (r * 2 - 1) * amt * swing); nv++; }
          const s = shiftOf(unit, k.t), t = snapT(k.t + s / fps, fps);
          if (s && t > out[j - 1].t + 1e-9 && t < ks[j + 1].t - 1e-9 && t > 0) { out[j].t = t; nt++; }
        }
        setPath(c, tr.path, out);
      }
      return `vary ${sel.label}: ${nv} key values by up to ${fmt(amt)} of their swing, ${nt} key times by up to ${nf} frames (seed ${seed})`;
    },
  };
  // Where a hand lands for touch: the space, the point in it (units) and the elbow side. Bone spaces (FORMAT.md, "IK targets"):
  // y along the bone, x towards its front (up on a seated thigh), so a hand rests on top of the knee at x ~ the thigh's half width.
  // The elbow side is fixed (fold), since the IK's nearest solution can flip in one step while the arm reaches past the body.
  const TOUCH = {
    knee0: { space: 'thigh0', x: 0.14, y: 0.92, fold: 'forward' }, knee1: { space: 'thigh1', x: 0.12, y: 0.92, fold: 'forward' },
    thigh0: { space: 'thigh0', x: 0.16, y: 0.55, fold: 'forward' }, thigh1: { space: 'thigh1', x: 0.14, y: 0.55, fold: 'forward' },
    head: { space: 'head', x: -0.27, y: 0.88, fold: 'back' }, chest: { space: 'chest', x: 0.3, y: 0.55 }, hip: { space: 'pelvis', x: 0.05, y: 0.15 },
  };
  OPS.touch = {
    help: 'A hand touches a place on the body (the knee, the thigh, the head, the chest, the hip) at a time, for a while: a hand target in that bone\'s space, landing the hand (not the wrist), fading in and out. A target the hand had in another space is replaced.',
    args: { hand: '0 (near, default) or 1 (far)', on: Object.keys(TOUCH).join(' | '), at: 'seconds (the hand arrives)', hold: 'seconds, or "end" (default 0.4)', blend: 'seconds to reach and to leave (default 0.25)',
      x: 'override the point (units)', y: 'override the point', fold: 'forward | back (the elbow side)' },
    run(c, a) {
      if (a.at === undefined || !a.on) throw new Error('touch: needs on and at');
      const L = TOUCH[a.on]; if (!L) throw new Error(`touch: unknown place "${a.on}" (${Object.keys(TOUCH).join(', ')})`);
      const fps = c.fps || 30, D = c.duration, i = a.hand === undefined ? 0 : +String(a.hand).replace('hand', ''), e = `hand${i}`;
      const at = snapT(a.at, fps), blend = a.blend === undefined ? 0.25 : a.blend, end = a.hold === 'end' ? D : Math.min(D, snapT(at + (a.hold === undefined ? 0.4 : a.hold), fps));
      const t0 = Math.max(0, snapT(at - blend, fps)), t1 = Math.min(D, snapT(end + blend, fps));
      c.ik = c.ik || {};
      const old = c.ik[e], replaced = old && old.space !== L.space;
      const x = a.x === undefined ? L.x : a.x, y = a.y === undefined ? L.y : a.y;
      const spec = old && !replaced ? { ...old } : { space: L.space };
      spec.reach = 'hand';
      if (a.fold || L.fold) spec.fold = a.fold || L.fold;
      const putConst = (keys, v) => { let ks = keys ? keys.slice() : [{ t: at, v }]; for (const t of [at, end]) { const r = insertKey(ks, t, false); r.key.v = v; delete r.key.tin; delete r.key.tout; ks = r.keys; } return without(ks, at, end); };
      spec.x = putConst(spec.x, x); spec.y = putConst(spec.y, y);
      let w = spec.weight ? spec.weight.slice() : [{ t: 0, v: 0 }];
      w = without(w, t0, t1);
      const setW = (t, v) => { const r = insertKey(w, t, false); r.key.v = v; delete r.key.ease; w = r.keys; };
      if (at > t0) setW(t0, 0);
      setW(at, 1); setW(end, 1);
      if (t1 > end) setW(t1, 0);
      spec.weight = w;
      const ordered = {}; for (const k of ['space', 'reach', 'fold', 'x', 'y', 'rot', 'weight']) if (spec[k] !== undefined) ordered[k] = spec[k];
      c.ik[e] = ordered;
      const part = i ? 'hand_far' : 'hand_near';
      c.events = (c.events || []).filter(ev => !(ev.name === 'contact' && ev.data && ev.data.part === part && ev.t > t0 - 1e-9 && ev.t < t1 + 1e-9));
      c.events.push({ t: at, name: 'contact', data: { part } }); c.events.sort((p, q) => p.t - q.t);
      return `touch: hand ${i} on the ${a.on} at ${fmt(at)} s${a.hold === 'end' ? ' to the end' : ` until ${fmt(end)} s`}, reaching over ${fmt(blend)} s (${L.space} space${replaced ? `; replaced its ${old.space}-space target` : ''})`;
    },
  };
  // Where the gaze goes for look (root space: x ahead of the feet, y up, units)
  const LOOK_AT = { sky: { x: 2.5, y: 7 }, up: { x: 3, y: 5.5 }, ahead: { x: 5, y: 4.4 }, down: { x: 2, y: 0.5 }, feet: { x: 0.8, y: 0 } };
  OPS.look = {
    help: 'The head looks somewhere for a while (a look-at target: pitch only, the neck taking part of the turn; past the head\'s range the eyes look up).',
    args: { at: 'seconds (the gaze arrives)', where: Object.keys(LOOK_AT).join(' | ') + ' (or x, y in root space)', hold: 'seconds, or "end" (default 0.6)', blend: 'seconds (default 0.3)', x: 'units ahead', y: 'units up' },
    run(c, a) {
      if (a.at === undefined) throw new Error('look: needs at');
      const P = a.x !== undefined ? { x: a.x, y: a.y || 0 } : LOOK_AT[a.where || 'ahead'];
      if (!P) throw new Error(`look: unknown where "${a.where}" (${Object.keys(LOOK_AT).join(', ')})`);
      const fps = c.fps || 30, D = c.duration, at = snapT(a.at, fps), blend = a.blend === undefined ? 0.3 : a.blend;
      const end = a.hold === 'end' ? D : Math.min(D, snapT(at + (a.hold === undefined ? 0.6 : a.hold), fps)), t0 = Math.max(0, snapT(at - blend, fps)), t1 = Math.min(D, snapT(end + blend, fps));
      c.ik = c.ik || {};
      const old = c.ik.look && c.ik.look.space === 'root' ? c.ik.look : null;
      const spec = old ? { ...old } : { space: 'root' };
      const putConst = (keys, v) => { let ks = keys ? keys.slice() : [{ t: at, v }]; for (const t of [at, end]) { const r = insertKey(ks, t, false); r.key.v = v; delete r.key.tin; delete r.key.tout; ks = r.keys; } return without(ks, at, end); };
      spec.x = putConst(spec.x, P.x); spec.y = putConst(spec.y, P.y);
      let w = without(spec.weight ? spec.weight.slice() : [{ t: 0, v: 0 }], t0, t1);
      const setW = (t, v) => { const r = insertKey(w, t, false); r.key.v = v; delete r.key.ease; w = r.keys; };
      if (at > t0) setW(t0, 0);
      setW(at, 1); setW(end, 1);
      if (t1 > end) setW(t1, 0);
      spec.weight = w;
      c.ik.look = { space: spec.space, x: spec.x, y: spec.y, weight: spec.weight, ...(spec.eyes !== undefined ? { eyes: spec.eyes } : {}) };
      return `look ${a.where || `at ${fmt(P.x)}, ${fmt(P.y)}`} at ${fmt(at)} s${a.hold === 'end' ? ' to the end' : ` until ${fmt(end)} s`} (root space)`;
    },
  };
  OPS.rename = {
    help: 'Name, title or note of the result (an edit list\'s variant).',
    args: { name: 'lower_snake_case', title: 'Chinese title', note: 'a note for the next animator' },
    run(c, a) {
      const said = [];
      for (const k of ['name', 'title', 'note']) if (a[k] !== undefined && a[k] !== c[k]) { c[k] = a[k]; said.push(`${k} "${a[k]}"`); }
      return said.length ? `rename: ${said.join(', ')}` : 'no change: rename';
    },
  };

  // ---------- Running operations ----------
  function apply(clip, edit, ctx) {
    const op = OPS[edit && edit.op];
    if (!op) throw new Error(`unknown operation "${edit && edit.op}" (${Object.keys(OPS).join(', ')})`);
    const c = clone(clip);
    const summary = op.run(c, edit, ctx || {});
    if (/^no change/.test(summary)) return { clip: clone(clip), summary, changed: false };
    // The version follows the keys the result uses (FORMAT.md), so mirroring twice gives version 1 back; a file whose author set
    // a higher version than its keys need keeps it
    const need = R.clipMinVersion(c).version, had = clip.version || 1;
    c.version = had > R.clipMinVersion(clip).version ? Math.max(had, need) : need;
    try { parseClip(c); } catch (e) { throw new Error(`${edit.op}: the result would not be a valid clip (${e.message})`); }
    return { clip: c, summary, changed: true };
  }
  function applyEdits(clip, edits, ctx) {
    let c = clip; const summaries = [];
    for (const e of edits) { const r = apply(c, e, ctx); c = r.clip; summaries.push(r.summary); }
    return { clip: c, summaries };
  }
  // The clip as the editor's 导出 writes it (lab/editor.html clipJSON and prettyJSON): its keys in the format's order, one key per
  // line, numbers to four decimals; version 2's pins and springs after the events
  const KEY_ORDER = ['$schema', 'format', 'version', 'name', 'title', 'note', 'duration', 'fps', 'loop', 'layer', 'fade', 'entry', 'exit', 'stage', 'bones', 'ik', 'swaps', 'order', 'events', 'pins', 'springs'];
  function prettyJSON(o) {
    const num = v => typeof v === 'number' ? Math.round(v * 10000) / 10000 : v;
    const inline = v => JSON.stringify(v, (k, x) => num(x)).replace(/,"/g, ', "').replace(/":/g, '": ').replace(/^\{"/, '{ "').replace(/\}$/, ' }');
    const isKey = v => v && typeof v === 'object' && !Array.isArray(v) && 't' in v;
    const out = (v, ind) => {
      if (Array.isArray(v)) { if (!v.length) return '[]'; if (v.every(isKey) || v.every(x => x && typeof x === 'object' && !Array.isArray(x) && Object.values(x).every(y => typeof y !== 'object' || y === null || Array.isArray(y)))) return '[\n' + v.map(x => ind + '  ' + inline(x)).join(',\n') + '\n' + ind + ']'; return inline(v); }
      if (v && typeof v === 'object') {
        const ks = Object.keys(v); if (!ks.length) return '{}';
        if (ks.every(k => typeof v[k] !== 'object' || v[k] === null || (Array.isArray(v[k]) && v[k].every(x => typeof x !== 'object')))) return inline(v);
        return '{\n' + ks.map(k => `${ind}  ${JSON.stringify(k)}: ${out(v[k], ind + '  ')}`).join(',\n') + '\n' + ind + '}';
      }
      return JSON.stringify(num(v));
    };
    return out(o, '') + '\n';
  }
  function clipJSON(c) {
    const o = { $schema: './clip.schema.json' };
    for (const k of KEY_ORDER) if (c[k] !== undefined && k !== '$schema') o[k] = c[k];
    for (const k of Object.keys(c)) if (!(k in o)) o[k] = c[k];
    return prettyJSON(o);
  }
  return { OPS, GROUPS, ALIASES, TOUCH, LOOK_AT, apply, applyEdits, select, findMoves, numericTracks, insertKey, clipJSON, prettyJSON, snapT, EDITS_FORMAT: 'longroad-motion-edits' };
}
if (typeof module !== 'undefined') module.exports = createMotionTune(require('./rig.js'));
