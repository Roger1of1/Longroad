// Checks every clip in clips/ against the format: the player's own parser (lab/rig.js parseClip) and the JSON Schema
// (clips/clip.schema.json, with the small validator below), plays each one through the player to catch runtime errors, and lints
// its motion (lintClip, below: planted feet, the ground and the seat, reach, joint limits, kinks, loop and chain seams, attachments);
// and the pose library clips/poses.json (format, names, postures, channels).
//   node examples/character-parts-lab/tools/clip_check.js [--quiet] [clip.json ...]
// Exit status 1 on any problem (a lint error counts; warnings are printed). Pure Node, no packages.
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
let timers = [];

// The JSON Schema keywords clip.schema.json uses: type, enum, const, properties, required, additionalProperties, items,
// minItems, maxItems, minProperties, maxProperties, minimum, maximum, exclusiveMinimum, pattern, patternProperties, oneOf, allOf, $ref (#/$defs/...)
function validate(schema, value, root, at, errs) {
  root = root || schema; at = at || '$'; errs = errs || [];
  if (schema.$ref) return validate(schema.$ref.split('/').slice(1).reduce((o, k) => o[k], root), value, root, at, errs);
  if (schema.allOf) for (const s of schema.allOf) validate(s, value, root, at, errs);
  if (schema.oneOf) {
    const ok = schema.oneOf.filter(s => !validate(s, value, root, at, []).length);
    if (ok.length !== 1) errs.push(`${at}: matches ${ok.length} of the oneOf alternatives (needs exactly one)`);
    return errs;
  }
  const type = Array.isArray(value) ? 'array' : value === null ? 'null' : Number.isInteger(value) ? 'integer' : typeof value;
  if (schema.type) {
    const types = [].concat(schema.type);
    if (!types.some(t => t === type || (t === 'number' && type === 'integer'))) { errs.push(`${at}: is ${type}, expected ${types.join(' or ')}`); return errs; }
  }
  if ('const' in schema && value !== schema.const) errs.push(`${at}: must be ${JSON.stringify(schema.const)}`);
  if (schema.enum && !schema.enum.includes(value)) errs.push(`${at}: ${JSON.stringify(value)} is not one of ${schema.enum.join(', ')}`);
  if (typeof value === 'number') {
    if (schema.minimum !== undefined && value < schema.minimum) errs.push(`${at}: below ${schema.minimum}`);
    if (schema.maximum !== undefined && value > schema.maximum) errs.push(`${at}: above ${schema.maximum}`);
    if (schema.exclusiveMinimum !== undefined && value <= schema.exclusiveMinimum) errs.push(`${at}: must be above ${schema.exclusiveMinimum}`);
  }
  if (typeof value === 'string' && schema.pattern && !new RegExp(schema.pattern).test(value)) errs.push(`${at}: does not match ${schema.pattern}`);
  if (type === 'array') {
    if (schema.minItems !== undefined && value.length < schema.minItems) errs.push(`${at}: fewer than ${schema.minItems} items`);
    if (schema.maxItems !== undefined && value.length > schema.maxItems) errs.push(`${at}: more than ${schema.maxItems} items`);
    if (schema.items) value.forEach((v, i) => validate(schema.items, v, root, `${at}[${i}]`, errs));
  }
  if (type === 'object') {
    for (const k of schema.required || []) if (!(k in value)) errs.push(`${at}: missing "${k}"`);
    if (schema.minProperties !== undefined && Object.keys(value).length < schema.minProperties) errs.push(`${at}: needs at least ${schema.minProperties} keys`);
    if (schema.maxProperties !== undefined && Object.keys(value).length > schema.maxProperties) errs.push(`${at}: has more than ${schema.maxProperties} keys`);
    for (const [k, v] of Object.entries(value)) {
      if (schema.properties && schema.properties[k]) validate(schema.properties[k], v, root, `${at}.${k}`, errs);
      else if (schema.patternProperties && Object.keys(schema.patternProperties).some(p => new RegExp(p).test(k))) {
        const p = Object.keys(schema.patternProperties).find(q => new RegExp(q).test(k));
        validate(schema.patternProperties[p], v, root, `${at}.${k}`, errs);
      } else if (schema.additionalProperties === false) errs.push(`${at}: unknown key "${k}"`);
      else if (schema.additionalProperties && typeof schema.additionalProperties === 'object') validate(schema.additionalProperties, v, root, `${at}.${k}`, errs);
    }
  }
  return errs;
}

// The frame grid (20 November 2026, the outside review's F-3): every key of a clip file, its bones', IK targets', pins', springs'
// mixes', swaps', draw order's, deformations' and events' times, on the clip's 1/fps grid (within a hundredth of a frame: the
// writer rounds times to four decimals, so 8/30 s is written 0.2667). The editor and tools/motion.js key whole frames, and
// test_motion_tune.js holds every edit to it; a script that adds keys of its own (bounce_toes.feet.js put the heels' rolls at
// 0.31 s and 0.57 s until that day) must too.
function offGrid(raw) {
  const fps = raw.fps || 30, off = [];
  const keys = (where, list) => {
    if (!Array.isArray(list)) return;
    for (const k of list) if (k && typeof k.t === 'number' && Math.abs(k.t * fps - Math.round(k.t * fps)) >= 0.01) off.push(`${where} at ${k.t} s`);
  };
  for (const [b, chans] of Object.entries(raw.bones || {})) for (const [ch, list] of Object.entries(chans || {})) keys(`bones.${b}.${ch}`, list);
  for (const [e, s] of Object.entries(raw.ik || {})) for (const [ch, list] of Object.entries(s || {})) keys(`ik.${e}.${ch}`, list);
  for (const [f, list] of Object.entries(raw.pins || {})) keys(`pins.${f}`, list);
  for (const [s, set] of Object.entries(raw.springs || {})) keys(`springs.${s}.mix`, set && set.mix);
  for (const [p, list] of Object.entries(raw.swaps || {})) keys(`swaps.${p}`, list);
  for (const [p, d] of Object.entries(raw.deform || {})) for (const [n, list] of Object.entries((d && d.weight) || {})) keys(`deform.${p}.weight.${n}`, list);
  keys('order', raw.order);
  keys('events', raw.events);
  return off;
}

function load() {
  const walks = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
  return { ART: require('./load_art.js').loadArt(), WALKS: walks };
}

// ---------- Motion lints: what a clip does when it plays, beyond the format ----------
// lintClip(name, clips, ART, WALKS, opts) plays the clip at 240 Hz from a stand (a clip that starts seated, after the clips that
// lead to it; a loop is released after one pass) and returns
// { errors, warnings, stats }, each a list of strings. Errors: unknown swap attachments, a planted foot that slides over 0.5 px, any
// other foot that slides over 0.5 px while it touches the ground (within 0.25 px: a step, a kick or a stretch must lift the foot
// to move it, or set it down where it ends),
// a foot or hand below the ground or a seat (or the hips sunk into the seat) by over 2 px, a leg target out of reach for more than
// three 30 fps frames, a chain whose postures do not meet, a deformation (version 5) that names a part the art lacks or turns one of
// its triangles over or squeezes it below LINT.deformArea at rest. Warnings: keyed joint angles outside rig JOINT_LIMITS (a thigh's as
// the hip's, against the pelvis), velocity kinks (a
// joint's speed jumping over LINT.kink in one 1/240 s step), a loop seam (value or slope at loop.end against loop.start), a chain
// seam (the last pose against the next clip's first), a hand target at full reach, the drawn fingers more than LINT.fingersPx in the
// ground or the seat (the hand point the errors check is the palm, 0.2 units past the wrist; the drawn hand reaches rig.consts.HAND_TIP),
// a fade longer than half the clip, a long clip without canInterrupt, keys off the clip's fps grid, a deformation moving a vertex
// more than LINT.deformPx PSD px.
const LINT = { slidePx: 0.5, groundPx: 0.25, belowPx: 2, missPx: 1, missFrames: 24, reach: 0.99, kink: 2.5, loopValue: 0.5, loopSlope: 20, chainDeg: 5, chainUnits: 0.02,
  longClip: 2.5, hipInSeat: 0.2, fingersPx: 12, deformArea: 0.3, deformPx: 28,
  // a loop's seam: a channel moves inside the loop when its range there passes seamMove (° or px); it is at rest at the seam when its
  // speed there is at most seamRest of its fastest inside the loop
  seamMove: 0.2, seamRest: 0.02 };
// The sit chains (the sit down, the seated rest loop, the stand up): on the stone (sit_down, sit_idle, stand_up) and, since 9 November
// 2026, on the ground (sit_ground_down, sit_ground_idle, sit_ground_up: the hips on the slope, no seat). A clip that sits or starts
// seated belongs to the stone's chain when its stage has a seat, to the ground's when it has none (FigureActionStage.seatChain, Swift).
const SEAT_CHAINS = { seat: ['sit_down', 'sit_idle', 'stand_up'], ground: ['sit_ground_down', 'sit_ground_idle', 'sit_ground_up'] };
const seatChainOf = c => (c.stage && c.stage.seat ? SEAT_CHAINS.seat : SEAT_CHAINS.ground);
function lintClip(name, clips, ART, WALKS, opts) {
  const o = Object.assign({ slope: null, parts: 'v2' }, opts || {}), c = clips[name], errors = [], warnings = [];
  const slope = o.slope === null ? c.stage.slope : o.slope;
  const player = R.createActionPlayer(ART, WALKS, { slope, clips, seed: 1, parts: o.parts });
  const rig = player.rig, K = rig.kin, C = rig.consts, U = 240, tan = Math.tan(slope * Math.PI / 180), gY = x => x * tan;
  const fmt = x => +x.toFixed(2);
  // Static: attachments, joint limits, loop seam, chain, fades, interrupts, the grid
  const known = (part, v) => {
    if (v === 'none') return true;
    const slot = rig.slots && rig.slots.find(s => s.slot === part), def = R.RIG_SLOTS.find(s => s.slot === part);
    if (slot && slot.attachments.includes(v)) return true;
    if (def && (def.attachments || []).includes(v)) return true;
    if (ART.attachments && ART.attachments[`${part}:${v}`]) return true;
    return (part === 'features' && ['eyesHalf', 'eyesClosed'].includes(v)) || (part === 'eye_hi' && v === 'eyesHalf');   // the editor's in-page stand-ins
  };
  for (const [part, keys] of Object.entries(c.swaps)) for (const k of keys) if (k.v !== null && !known(part, k.v)) errors.push(`unknown attachment ${part}: "${k.v}" at ${k.t} s`);
  // Version 5: each shape of a deformed part at full weight on every mesh of the part (each attachment): no triangle turns over or keeps
  // less than LINT.deformArea of its area at rest; a vertex moving more than LINT.deformPx PSD px is a warning (FORMAT.md, "Deform")
  for (const [part, d] of Object.entries(c.deform || {})) {
    const names = Object.keys(R.deformFor({ [part]: [] }, rig.partSet)), ms = rig.meshes.filter(m => names.includes(m.name));
    if (!ms.length) { errors.push(`deform: the art draws no part "${part}"`); continue; }
    for (const [shape, off] of Object.entries(d.shapes)) {
      let most = 0, worst = Infinity;
      for (const m0 of ms) for (const m of [m0, ...Object.values(m0.attachments || {}).filter(x => x !== m0)]) {
        const P = m.rest.map(v => { const px = v.x * U, py = -v.y * U, q = R.latticeOffset(d, off, px, py); most = Math.max(most, Math.hypot(q[0], q[1])); return [px, py, px + q[0], py + q[1]]; });
        for (let t = 0; t < m.idx.length; t += 3) {
          const [a, b, e] = [P[m.idx[t]], P[m.idx[t + 1]], P[m.idx[t + 2]]];
          const A0 = (b[0] - a[0]) * (e[1] - a[1]) - (b[1] - a[1]) * (e[0] - a[0]), A1 = (b[2] - a[2]) * (e[3] - a[3]) - (b[3] - a[3]) * (e[2] - a[2]);
          if (A0 !== 0) worst = Math.min(worst, A1 / A0);
        }
      }
      if (worst < 0) errors.push(`deform.${part}.${shape}: turns a triangle of the part over (area ratio ${fmt(worst)})`);
      else if (worst < LINT.deformArea) errors.push(`deform.${part}.${shape}: squeezes a triangle of the part to ${fmt(worst)} of its area`);
      if (most > LINT.deformPx) warnings.push(`deform.${part}.${shape}: moves a vertex ${fmt(most)} PSD px (over ${LINT.deformPx})`);
    }
  }
  const chans = [];
  for (const [b, ch] of Object.entries(c.bones)) for (const [k, keys] of Object.entries(ch)) chans.push([`${b}.${k}`, keys]);
  for (const [ch, keys] of chans) {
    const lim = R.JOINT_LIMITS[ch];
    // A thigh's limit is the hip's (rig.js rigJointAngle: the thigh against the pelvis), so its keys are read with the pelvis the
    // clip poses at that time (its own keys, or the stand's under the clip's layer)
    const hip = /^thigh[01]\.rot$/.test(ch), angle = t => hip ? R.jointAngle({ [ch]: R.sampleKeys(keys, t), 'pelvis.rot': player.evalStatic(c, t).P['pelvis.rot'] }, ch) : R.sampleKeys(keys, t);
    if (lim) { let lo = Infinity, hi = -Infinity; for (let t = 0; t <= c.duration + 1e-9; t += 1 / 120) { const v = angle(t); lo = Math.min(lo, v); hi = Math.max(hi, v); }
      if (lo < lim[0] || hi > lim[1]) warnings.push(`${ch}${hip ? ' (the hip: the thigh against the pelvis)' : ''} reaches ${fmt(lo < lim[0] ? lo : hi)}°, outside the joint's ${lim[0]}..${lim[1]}°`); }
    for (const k of keys) if (Math.abs(k.t * c.fps - Math.round(k.t * c.fps)) > 0.01) { warnings.push(`${ch}: key at ${k.t} s is off the ${c.fps} fps grid`); break; }
  }
  if (c.loop) {
    // (version 4: a cyclic loop's seam keys are sampled with their slope across the wrap, as the player plays them)
    const a = c.loop.start, b = c.loop.end, seam = R.clipSeam(c), at = (keys, t) => R.sampleKeys(keys, t, seam);
    for (const [ch, keys] of chans) {
      const h = 1e-3, rotCh = ch.endsWith('.rot');
      const dv = at(keys, b) - at(keys, a), ds = (at(keys, b) - at(keys, b - h)) / h - (at(keys, a + h) - at(keys, a)) / h;
      if (Math.abs(dv) > (rotCh ? LINT.loopValue : LINT.loopValue / U)) warnings.push(`loop seam: ${ch} is ${fmt(dv)} ${rotCh ? '°' : 'units'} apart at the loop's ends`);
      else if (Math.abs(ds) > (rotCh ? LINT.loopSlope : LINT.loopSlope / U)) warnings.push(`loop seam: ${ch}'s speed jumps by ${fmt(ds)} ${rotCh ? '°' : 'units'}/s at the wrap`);
    }
    // A loop that stops at its seam: every channel that moves inside the loop comes to rest as it reaches loop.end (or leaves
    // loop.start from rest), so the whole figure freezes for a moment at every wrap. The value-and-slope check above passes it
    // (zero against zero); a cyclic loop (version 4) carries the speed across the seam.
    const h = 1e-4, speed = (keys, t0, t1) => Math.abs((at(keys, t1) - at(keys, t0)) / (t1 - t0));
    const moving = chans.map(([ch, keys]) => {
      let lo = Infinity, hi = -Infinity, peak = 0;
      for (let t = a; t <= b + 1e-9; t += 1 / 120) { const v = at(keys, t); lo = Math.min(lo, v); hi = Math.max(hi, v); peak = Math.max(peak, speed(keys, Math.max(a, t - h), Math.min(b, t + h))); }
      return { ch, keys, peak, moves: hi - lo > (ch.endsWith('.rot') ? LINT.seamMove : LINT.seamMove / U) };
    }).filter(m => m.moves);
    const still = side => moving.every(m => speed(m.keys, side === 'end' ? b - h : a, side === 'end' ? b : a + h) <= LINT.seamRest * m.peak);
    if (moving.length && (still('end') || still('start')))
      warnings.push(`loop seam stops: all ${moving.length} channels that move inside the loop ${still('end') ? 'come to rest at its end' : 'leave its start from rest'}, so the figure freezes at every wrap (FORMAT.md, "Cyclic loops": loop.cyclic, version 4)`);
  }
  const nexts = Array.isArray(c.exit.next) ? c.exit.next.map(n => n.name) : c.exit.next ? [c.exit.next] : [];
  for (const nn of nexts) {
    const n = clips[nn];
    if (!n) { errors.push(`exit.next "${nn}" is not a clip`); continue; }
    if (c.exit.posture && n.entry.posture && c.exit.posture !== n.entry.posture) errors.push(`chain: ends ${c.exit.posture} but ${nn} starts ${n.entry.posture}`);
    for (const [ch, keys] of chans) {
      const [b, k] = ch.split('.'), nk = n.bones[b] && n.bones[b][k];
      if (!nk || !(n.layer.mask[b] > 0) || ch === 'root.x') continue;
      const d = R.sampleKeys(nk, 0) - R.sampleKeys(keys, c.duration);
      if (Math.abs(d) > (k === 'rot' ? LINT.chainDeg : LINT.chainUnits)) warnings.push(`chain seam: ${ch} ends ${fmt(d)} ${k === 'rot' ? '°' : 'units'} away from ${nn}'s first key`);
    }
  }
  if (Math.max(c.fade.in, c.fade.out) > c.duration / 2) warnings.push(`a fade (${c.fade.in} / ${c.fade.out} s) is longer than half the clip`);
  if (c.duration > LINT.longClip && !c.loop && !c.events.some(e => e.name === 'canInterrupt')) warnings.push(`${c.duration} s without a canInterrupt event`);
  // Played: from a stand, or a clip that starts seated from the head of its chain (the clip whose exit.next leads to it), until
  // the next clip starts or this one has faded out; held loops are released after one pass
  const nextsOf = x => Array.isArray(x.exit.next) ? x.exit.next.map(n => n.name) : x.exit.next ? [x.exit.next] : [];
  const headOf = n0 => {
    let h = n0;
    for (let k = 0; k < 8 && clips[h].entry.posture === 'seated'; k++) {
      const pred = Object.keys(clips).find(n => nextsOf(clips[n]).includes(h));
      if (!pred) break;
      h = pred;
    }
    return h;
  };
  let head = headOf(name), over = null;
  // A seated clip no chain leads to (the library's seated gestures, the reading on the ground) plays over its sit chain's seated loop
  // (sit_idle on the stone, sit_ground_idle on the ground: SEAT_CHAINS), reached by its own chain; else over any seated loop
  if (clips[head].entry.posture === 'seated') {
    const rest = seatChainOf(clips[name])[1];
    over = rest !== name && clips[rest] ? rest
      : Object.keys(clips).find(n => n !== name && clips[n].loop && clips[n].entry.posture === 'seated' && clips[n].exit.posture === 'seated');
    if (over) head = headOf(over);
  }
  player.startStanding(0); player.play(head);
  const legOwned = i => (c.layer.mask[`thigh${i}`] > 0 || c.layer.mask[`shin${i}`] > 0);
  // Version 3: a clip that names its feet by stance is linted with them named by side, as the player resolved them when it started
  let cs = c;
  const footKeyed = i => { const s = cs.ik[`foot${i}`]; return s && (s.x || s.y); };
  const runs = [null, null], miss = [0, 0], reach = [0, 0], glides = [null, null], fingers = [{ px: 0 }, { px: 0 }];
  let worstSlide = 0;
  let prevV = null, prevP = null, worstKink = 0, kinkAt = null, started = false, seen = 0;
  for (let step = 0; step < 240 * 40; step++) {
    const F = player.update(1 / 240), tr = player.tracks()[c.layer.track], inst = tr.find(x => x.name === name);
    for (const e of F.events) if (e.name === 'loopStart') {
      if (over && e.source === over) { player.play(name); over = null; } else player.release(clips[e.source].layer.track);
    }
    if (F.events.some(e => e.name === 'clipStart' && e.source === name)) started = true;
    if (!started) continue;
    if (!inst || F.events.some(e => e.name === 'clipStart' && e.source !== name)) break;
    if (!seen && inst.front !== null && inst.front !== undefined) cs = R.stanceClip(c, inst.front);
    seen++;
    const t = inst.t, J = F.J;
    // Planted feet: standing, the leg not the clip's, no keyed foot target, no lock below 1
    for (const i of [0, 1]) {
      const lock = cs.pins && cs.pins[`foot${i}`] ? R.sampleKeys(cs.pins[`foot${i}`], t) : 1;
      const planted = F.loco === 'stand' && !legOwned(i) && !footKeyed(i) && lock >= 0.999;
      const q = K.contactOf(J.leg[i], slope);
      // Any other foot (keyed, freed or on a leg the clip owns) must not glide while it touches the ground (its flat-heel point
      // on the ground line: the heel or the ball down)
      const touching = F.loco === 'stand' && Math.abs(q.y - gY(q.x)) * U < LINT.groundPx;
      if (planted || !touching) glides[i] = null;
      else {
        if (!glides[i]) glides[i] = { x: q.x, told: false };
        const d = Math.abs(q.x - glides[i].x) * U;
        worstSlide = Math.max(worstSlide, d);
        if (d > LINT.slidePx && !glides[i].told) { errors.push(`foot ${i} slides ${fmt(d)} px along the ground at ${fmt(t)} s`); glides[i].told = true; }
      }
      if (!planted) { runs[i] = null; continue; }
      if (!runs[i]) runs[i] = { x: q.x, y: q.y, worst: 0 };
      const d = Math.hypot(q.x - runs[i].x, q.y - runs[i].y) * U;
      worstSlide = Math.max(worstSlide, d);
      if (d > runs[i].worst) { runs[i].worst = d; if (d > LINT.slidePx && !runs[i].told) { errors.push(`planted foot ${i} slides ${fmt(d)} px at ${fmt(t)} s`); runs[i].told = true; } }
    }
    // Below the ground or the seat
    const seat = player.seat, seatTop = seat ? gY(seat.x) + seat.height : null, overSeat = x => seat && x >= seat.x - seat.depth && x <= seat.x;
    for (const i of [0, 1]) {
      // The heel and the toe tip (the rig's foot: heel, ankle, ball, toe; FORMAT.md "Skeleton")
      const L = J.leg[i], r = (v, a) => { a *= Math.PI / 180; return { x: v.x * Math.cos(a) - v.y * Math.sin(a), y: v.x * Math.sin(a) + v.y * Math.cos(a) }; };
      const hv = r({ x: C.HEEL, y: C.ANK }, L.pitch), heel = { x: L.ankle.x - hv.x, y: L.ankle.y - hv.y };
      const bv = r({ x: C.BALL, y: -C.ANK }, L.pitch), ball = { x: L.ankle.x + bv.x, y: L.ankle.y + bv.y }, tv = r({ x: C.TOE, y: 0 }, L.pitch + (L.toe || 0));
      const tip = { x: ball.x + tv.x, y: ball.y + tv.y };
      for (const [what, q] of [['heel', heel], ['toe', tip]]) {
        const below = (gY(q.x) - q.y) * U;
        if (below > LINT.belowPx) errors.push(`foot ${i}'s ${what} goes ${fmt(below)} px below the ground (first at ${fmt(t)} s)`);
      }
    }
    for (const i of [0, 1]) {
      const h = J.arm[i].hand, floor = overSeat(h.x) ? seatTop : gY(h.x);
      if ((floor - h.y) * U > LINT.belowPx) errors.push(`hand ${i} goes below the ${overSeat(h.x) ? 'seat' : 'ground'} (first at ${fmt(t)} s)`);
      // The hand point above is the palm (0.2 units past the wrist); the drawn fingers reach further (rig.consts.HAND_TIP)
      const tip = K.handTip(J, i), deep = ((overSeat(tip.x) ? seatTop : gY(tip.x)) - tip.y) * U;
      if (deep > fingers[i].px) fingers[i] = { px: deep, t, on: overSeat(tip.x) ? 'seat' : 'ground' };
    }
    if (seat && overSeat(J.hip.x) && J.hip.y < seatTop + LINT.hipInSeat * (C.KB || 1)) errors.push(`the hips sink into the seat (first at ${fmt(t)} s)`);
    // Reach: a leg short of its target, a hand target at full reach
    for (const i of [0, 1]) {
      miss[i] = J.leg[i].miss * U > LINT.missPx ? miss[i] + 1 : 0;
      if (miss[i] === LINT.missFrames + 1) errors.push(`foot ${i} stays ${fmt(J.leg[i].miss * U)} px short of its target from ${fmt(t - LINT.missFrames / 240)} s`);
      const s = c.ik[`hand${i}`], A = J.arm[i], L = K.ARM[i].UARM + K.ARM[i].FARM;
      const active = s && R.sampleKeys(s.weight, t) > 0, ext = Math.hypot(A.wrist.x - A.shoulder.x, A.wrist.y - A.shoulder.y) / L;
      reach[i] = active && ext >= LINT.reach ? reach[i] + 1 : 0;
      if (reach[i] === LINT.missFrames + 1) warnings.push(`hand ${i}'s target is at full reach from ${fmt(t - LINT.missFrames / 240)} s`);
    }
    // Kinks: a joint's speed jumping in one step
    const P = [J.hip, J.neck, J.head, J.arm[0].wrist, J.arm[1].wrist, J.leg[0].ankle, J.leg[1].ankle];
    if (prevP) {
      const V = P.map((p, k) => ({ x: (p.x - prevP[k].x) * 240, y: (p.y - prevP[k].y) * 240 }));
      if (prevV) V.forEach((v, k) => { const d = Math.hypot(v.x - prevV[k].x, v.y - prevV[k].y); if (d > worstKink) { worstKink = d; kinkAt = [k, t]; } });
      prevV = V;
    }
    prevP = P;
  }
  for (const i of [0, 1]) if (fingers[i].px > LINT.fingersPx) {
    warnings.push(`hand ${i}'s drawn fingers go ${fmt(fingers[i].px)} px into the ${fingers[i].on} (deepest at ${fmt(fingers[i].t)} s): a hand target ` +
      `lands the palm (reach "hand", 0.2 units past the wrist) or the wrist, and the drawn hand reaches ${fmt(C.HAND_TIP[i])} units past the wrist; ` +
      `raise the target about ${fmt(fingers[i].px / U)} units to rest the fingertips on it`);
  }
  const JN = ['hip', 'neck', 'head', 'near wrist', 'far wrist', 'near ankle', 'far ankle'];
  if (worstKink > LINT.kink) warnings.push(`velocity kink: the ${JN[kinkAt[0]]}'s speed jumps by ${fmt(worstKink * U)} px/s in one 1/240 s step at ${fmt(kinkAt[1])} s`);
  if (!seen) errors.push('never played');
  // Repeated findings are reported once (the first time)
  const once = list => { const seen2 = new Set(); return list.filter(m => { const k = m.replace(/[-0-9.]+/g, '#'); if (seen2.has(k)) return false; seen2.add(k); return true; }); };
  return { errors: once(errors), warnings: once(warnings), stats: { slidePx: fmt(worstSlide), kinkPxPerS: fmt(worstKink * U) } };
}


if (require.main === module) {
  const quiet = process.argv.includes('--quiet');
  if (quiet) process.argv.splice(process.argv.indexOf('--quiet'), 1);
  const schemaPath = path.join(ROOT, 'clips', 'clip.schema.json');
  const schema = fs.existsSync(schemaPath) ? JSON.parse(fs.readFileSync(schemaPath, 'utf8')) : null;
  const files = process.argv.slice(2).length ? process.argv.slice(2)
    : fs.readdirSync(path.join(ROOT, 'clips')).filter(f => f.endsWith('.json') && f !== 'clip.schema.json' && f !== 'states.json' && f !== 'poses.json').map(f => path.join(ROOT, 'clips', f));
  const { ART, WALKS } = load();
  let bad = 0;
  const clips = {};
  for (const f of files) {
    const raw = JSON.parse(fs.readFileSync(f, 'utf8'));
    const errs = schema ? validate(schema, raw) : [];
    try { clips[raw.name] = R.parseClip(raw); } catch (e) { errs.push(e.message); }
    if (path.basename(f, '.json') !== raw.name) errs.push(`file name ${path.basename(f)} does not match name "${raw.name}"`);
    for (const o of offGrid(raw)) errs.push(`key off the 1/${raw.fps || 30} s grid: ${o}`);
    console.log(`${errs.length ? 'FAIL' : 'ok  '} ${path.basename(f)}${errs.length ? '\n  ' + errs.join('\n  ') : ''}`);
    bad += errs.length ? 1 : 0;
  }
  // The pose library (clips/poses.json, clips/LIBRARY.md): its format, unique names and postures, every channel but root's
  const posesPath = path.join(ROOT, 'clips', 'poses.json');
  if (!process.argv.slice(2).length && fs.existsSync(posesPath)) {
    const d = JSON.parse(fs.readFileSync(posesPath, 'utf8')), errs = [], chans = R.RIG_CHANNELS.filter(c => !c.startsWith('root.'));
    if (d.format !== 'longroad-poses' || d.version !== 1) errs.push('format must be longroad-poses, version 1');
    const names = new Set();
    for (const p of d.poses || []) {
      if (!/^[a-z][a-z0-9_]*$/.test(p.name || '') || names.has(p.name)) errs.push(`pose name "${p.name}" is not a new lower_snake_case name`);
      names.add(p.name);
      if (!['stand', 'seated', 'crouch', 'ground'].includes(p.posture)) errs.push(`${p.name}: posture "${p.posture}"`);
      const keys = Object.keys(p.P || {});
      if (keys.length !== chans.length || chans.some(c => !Number.isFinite(p.P[c]))) errs.push(`${p.name}: P needs every channel but root's, as numbers`);
    }
    console.log(`${errs.length ? 'FAIL' : 'ok  '} poses.json (${names.size} poses)${errs.length ? '\n  ' + errs.join('\n  ') : ''}`);
    bad += errs.length ? 1 : 0;
  }
  // Every clip through the player: from a stand, with its chain (exit.next) and loop releases, until the actions finish
  for (const [name, c] of Object.entries(clips)) {
    for (const n of (Array.isArray(c.exit.next) ? c.exit.next.map(x => x.name) : [c.exit.next]).filter(Boolean)) if (!clips[n]) { console.log(`FAIL ${name}: exit.next "${n}" is not a clip`); bad++; }
    try {
      const p = R.createActionPlayer(ART, WALKS, { slope: c.stage.slope, clips });
      p.startStanding(0); p.play(name);
      let t = 0, released = false, worstMiss = 0;
      while (t < 30) {
        const F = p.update(1 / 30); t += 1 / 30;
        for (const e of F.events) if (e.name === 'clipStart' && clips[e.source].loop) { released = false; setTimeoutLike(() => { p.release(); released = true; }); }
        tickTimers();
        worstMiss = Math.max(worstMiss, ...F.J.leg.map(l => l.miss));
        if (!p.busy() && t > 0.5) break;
      }
      if (p.busy()) { console.log(`FAIL ${name}: still playing after 30 s`); bad++; }
      else console.log(`ok   ${name} plays to the end in ${t.toFixed(2)} s (worst foot miss ${(worstMiss * 240).toFixed(1)} px)`);
    } catch (e) { console.log(`FAIL ${name}: ${e.stack}`); bad++; }
  }
  // Motion lints, with the step 2 slots (stand-ins until the art arrives)
  for (const name of Object.keys(clips)) {
    if (clips[name].exit.next && [].concat(clips[name].exit.next).some(n => !clips[typeof n === 'string' ? n : n.name])) continue;
    const L = lintClip(name, clips, ART, WALKS);
    console.log(`${L.errors.length ? 'FAIL' : 'ok  '} ${name} lints: ${L.errors.length} errors, ${L.warnings.length} warnings (planted feet slide ${L.stats.slidePx} px; largest speed jump ${L.stats.kinkPxPerS} px/s per step)`);
    for (const e of L.errors) console.log(`  error: ${e}`);
    if (!quiet) for (const w of L.warnings) console.log(`  warning: ${w}`);
    bad += L.errors.length ? 1 : 0;
  }
  process.exit(bad ? 1 : 0);
}
// A held loop is released 2 s after it starts (frame-counted, so the check is deterministic)
function setTimeoutLike(fn) { timers.push({ n: 60, fn }); }
function tickTimers() { timers = timers.filter(x => { if (--x.n <= 0) { x.fn(); return false; } return true; }); }
module.exports = { validate, lintClip, offGrid, LINT, SEAT_CHAINS, seatChainOf };
