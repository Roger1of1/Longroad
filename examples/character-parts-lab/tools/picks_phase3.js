// The picks, keyed afresh from beats (14 November 2026, the picks lane; Roger: "你要当作自己的动画一样去做"). Where phase 2
// (picks_phase2.js) scaled and shifted the old keys, each pick here is a sheet of beats written for the side view: what the eyes do, what the
// head does after them, what the chest does after the head, and what hangs and drags behind. The sheets are the tables below; the clip is
// the table expanded into keys (one key per beat per channel, smooth easing: the player's tangents turn at each beat, so a hold drifts and a
// move starts and ends softly), so it can be rebuilt byte for byte:
//
//   node tools/picks_phase3.js            # writes clips/<name>.json for every pick
//   node tools/picks_phase3.js nod        # only that one
//
// The old clips (phase 2's results) are frozen beside the lab's tuning examples as `<name>.before-2026-11-14b.json`.
//
// Conventions of the sheets: a row is [time, value]. Values are DELTAS from the still stand for additive gestures (the expansion adds the
// stand's value, so the first and last key of every channel is the stand and the clip fades in and out without a pop). The order of
// events is the animator's: eyes first, the head two or three frames after the eyes, the neck with it, the chest a few frames behind the
// head, the shoulders and arms last and a little; on the way back the eyes go first again, the chest last.
'use strict';
const fs = require('fs'), path = require('path');
const LAB = path.resolve(__dirname, '..');
const { lab } = require(path.join(LAB, 'tools/motion/context.js'));
const MT = lab().MT;
const FROZEN = path.join(LAB, '..', '..', 'docs', 'specs', 'ui-mocks', 'actions', 'tuning-examples', 'sources');
const FPS = 30;
const r4 = v => Math.round(v * 1e4) / 1e4;
const snap = t => r4(Math.round(t * FPS) / FPS);
// the still stand's channels the additive gestures start from (a clip's keys with `layer.reference: stand` are absolute)
const STAND = { head: -3, neck: 0, chest: 0, pelvis: 0, uarm0: 4, farm0: 10, hand0: 6, uarm1: -3, farm1: 8, hand1: 6 };

// ---- the sheets' helpers --------------------------------------------------------------------------------------------------------------
// a channel's value at a time between sheet rows (cosine between rows: close to the player's smooth tangents, enough for deriving a
// follower from its leader)
function at(rows, t) {
  if (t <= rows[0][0]) return rows[0][1];
  for (let i = 1; i < rows.length; i++) if (t <= rows[i][0]) {
    const [t0, v0] = rows[i - 1], [t1, v1] = rows[i], u = (t - t0) / (t1 - t0);
    return v0 + (v1 - v0) * (1 - Math.cos(Math.PI * u)) / 2;
  }
  return rows[rows.length - 1][1];
}
// an arm hanging from the chest: it is dragged by the chest's turn `lag` seconds late, so against the chest it trails, `k` times as much
// as the physics would (the arm's own weight is not drawn, so a little more than true reads as weight): rel(t) = k (c(t) - c(t - lag))
function drag(chest, lag, k, extra = 0) {
  const times = new Set();
  for (const [t] of chest) { times.add(t); times.add(t + lag + extra); }
  return [...times].sort((a, b) => a - b).map(t => [t, k * (at(chest, t) - at(chest, t - lag - extra))]);
}
// a follower of a leader: the same rows, `lag` seconds later and `gain` times as large (the first row stays at 0)
const follow = (rows, lag, gain) => rows.map(([t, v], i) => [i === 0 ? t : t + lag, v * gain]);

// the sheet's channels -> keys
function keysOf(rows, base, duration) {
  const out = [];
  for (const [t, v] of rows) {
    const tt = Math.min(snap(t), duration);
    if (out.length && tt <= out[out.length - 1].t) continue;
    out.push({ t: tt, v: r4(base + v) });
  }
  if (out[0].t > 0) out.unshift({ t: 0, v: r4(base + 0) });
  if (out[out.length - 1].t < duration) out.push({ t: duration, v: r4(base + 0) });
  return out;
}

// the frozen predecessor's header (layer, fade, entry, exit, stage), replaced where the sheet says
function frame(name, over) {
  const c = JSON.parse(fs.readFileSync(path.join(FROZEN, `${name}.before-2026-11-14b.json`), 'utf8'));
  const out = { ...c, bones: {}, ik: {}, swaps: {}, events: [] };
  delete out.pins;
  return Object.assign(out, over);
}
function build(name, sheet) {
  if (sheet.special) return sheet.build();
  const c = frame(name, sheet.header);
  const D = c.duration = snap(sheet.duration);
  for (const [chan, rows] of Object.entries(sheet.bones)) {
    const [bone, ch] = chan.split('.');
    const base = ch === 'rot' ? (STAND[bone] || 0) : (sheet.base && sheet.base[chan]) || 0;
    (c.bones[bone] = c.bones[bone] || {})[ch] = keysOf(rows, base, D);
  }
  if (sheet.ik) c.ik = sheet.ik;
  if (sheet.pins) c.pins = sheet.pins;
  if (sheet.swaps) c.swaps = Object.fromEntries(Object.entries(sheet.swaps).map(([slot, rows]) => [slot, rows.map(([t, v]) => ({ t: snap(t), v }))]));
  c.events = (sheet.events || []).map(([t, name]) => ({ t: snap(t), name }));
  c.note = sheet.note;
  return c;
}

// IK key tracks from rows
const ik = rows => rows.map(([t, v]) => ({ t: snap(t), v }));
const SHEETS = {};

// ---------------------------------------------------------------------------------------------------------------------------------
// 1. look_around: a look up and away, at the sky or the far slope, and back. 3.2 s.
//   0.00 s  the eyes lift (a frame in, no dead lead-in); 0.10 the head dips a hair (the catch of attention), then rises;
//   0.17    the neck joins; 0.33 the chest starts, 0.1 s behind the neck; hips, legs and feet are not keyed at all
//   0.78    the chin is up: the head 9 degrees, the neck 3.5, the chest 3.3 (about 16 in all, the shoulders settling back 0.008)
//   0.8-1.9 a moving hold: the head and neck creep 1 to 1.5 degrees up and back, a blink at 1.5 s
//   1.9     the eyes come back first, then the head (2.0 to 2.7, with a hair of overshoot), the neck, and the chest last (to 2.95)
//   the arms hang from the chest and trail it by 4 frames (`drag`): a couple of degrees at most, no swing
{
  const chest = [[0, 0], [0.33, 0], [1.05, -3.3], [1.6, -3.7], [2.2, -3.2], [2.95, 0.25], [3.2, 0]];
  const arm = drag(chest, 0.13, 2.2);
  SHEETS.look_around = {
    duration: 3.2,
    header: { title: '抬头远望', fade: { in: 0.15, out: 0.3 }, layer: { track: 'body', mode: 'override', mask: { hip: 1, pelvis: 1, chest: 1, neck: 1, head: 1, shoulder0: 1, shoulder1: 1, uarm0: 1, farm0: 1, hand0: 1, uarm1: 1, farm1: 1, hand1: 1 } }, entry: { locomotion: 'stand', posture: 'stand' } },
    bones: {
      'head.rot': [[0, 0], [0.1, 0.8], [0.78, -9], [1.3, -10.2], [1.9, -8.6], [2.7, 0.7], [3.05, 0]],
      'neck.rot': [[0, 0], [0.17, 0.2], [0.9, -3.5], [1.45, -4], [2.0, -3.4], [2.8, 0.3], [3.1, 0]],
      'chest.rot': chest,
      'shoulder0.x': [[0, 0], [0.4, 0], [1.1, -0.008], [2.2, -0.008], [3.0, 0], [3.2, 0]],
      'shoulder1.x': [[0, 0], [0.47, 0], [1.17, -0.008], [2.27, -0.008], [3.07, 0], [3.2, 0]],
      'hip.x': [[0, 0]], 'hip.y': [[0, 0]], 'pelvis.rot': [[0, 0]],
      'uarm0.rot': arm,
      'uarm1.rot': arm,
      'farm0.rot': follow(arm, 0.07, -0.5),
      'farm1.rot': follow(arm, 0.07, -0.5),
    },
    base: { 'shoulder0.x': 0.0048, 'shoulder1.x': -0.0036, 'hip.y': 2.0806 },
    ik: { foot0: { space: 'ground', roll: ik([[0, 0]]), weight: ik([[0, 1]]) }, foot1: { space: 'ground', roll: ik([[0, 0]]), weight: ik([[0, 1]]) } },
    events: [[2.0, 'canInterrupt']],
    swaps: { eye: [[0.03, 'up'], [1.5, 'half'], [1.57, 'closed'], [1.63, 'half'], [1.7, 'up'], [1.9, 'half'], [1.97, null]] },
    note: "A look up and away (14 November 2026, keyed afresh from beats, tools/picks_phase3.js): the eyes lift at once, the head follows two frames later and the neck with it, the chest opens 0.3 s in, a few degrees, after the head; the hips and the feet stay (the clip keys neither); the arms hang from the chest and trail it by four frames. A moving hold of about a second (the head and the neck creeping, a blink), then back eyes first, the head, the neck, the chest last. Additive over the stand.",
  };
}

// ---------------------------------------------------------------------------------------------------------------------------------
// 2. shift_weight: the weight goes over the back leg and the front leg relaxes. 5.0 s.
//   in profile a shift of weight is seen in the legs. The hip moves back 0.13 units (over the back foot) and drops 0.05, so the IK, with both
//   feet planted, unlocks the front knee and eases it forward; the front heel lifts with the toe planted (footFront roll, relative). The
//   pelvis tips forward and the chest counters (the spine straight over the feet), the head keeps the gaze level, a frame or two late;
//   the arms hang behind the hips by two frames. Then a small overshoot and a settle, a moving hold of about 2 s, and the weight comes back.
{
  SHEETS.shift_weight = {
    duration: 5.0,
    header: { fade: { in: 0.2, out: 0.35 }, layer: { track: 'body', mode: 'additive', reference: 'start', mask: { hip: 1, pelvis: 1, chest: 1, neck: 1, head: 1, shoulder0: 1, shoulder1: 1, uarm0: 1, farm0: 1, uarm1: 1, farm1: 1 } } },
    bones: {
      'hip.x': [[0, 0], [0.15, 0.01], [0.9, -0.142], [1.25, -0.128], [2.9, -0.132], [3.9, 0.012], [4.4, 0]],
      'hip.y': [[0, 0], [0.5, -0.02], [1.0, -0.062], [1.35, -0.052], [3.0, -0.054], [3.9, -0.012], [4.5, 0.004], [5.0, 0]],
      'pelvis.rot': [[0, 0], [0.8, 2.6], [1.3, 2.9], [3.0, 2.7], [3.9, 0.3], [4.5, 0]],
      'chest.rot': [[0, 0], [0.5, 0], [1.15, -3.4], [1.55, -3.7], [3.1, -3.4], [4.0, 0.2], [4.6, 0]],
      'neck.rot': [[0, 0], [1.2, -0.5], [3.3, -0.5], [4.6, 0]],
      'head.rot': [[0, 0], [0.55, 0], [1.3, 1.4], [1.75, 1.7], [3.3, 1.6], [4.3, 0], [4.9, 0]],
      'uarm0.rot': [[0, 0], [0.65, 0], [1.05, 2.2], [1.6, 0.6], [3.0, 0.4], [3.95, -1.2], [4.6, 0]],
      'uarm1.rot': [[0, 0], [0.65, 0], [1.1, 2.0], [1.65, 0.5], [3.0, 0.3], [4.0, -1.0], [4.65, 0]],
      'farm0.rot': [[0, 0], [0.8, 0], [1.2, -1.2], [1.8, 0.2], [4.0, 0.6], [4.8, 0]],
      'farm1.rot': [[0, 0], [0.8, 0], [1.2, -1.0], [1.8, 0.2], [4.0, 0.5], [4.8, 0]],
    },
    base: { 'hip.y': 2.0806 },
    events: [[3.0, 'canInterrupt']],
    ik: { footFront: { space: 'ground', relative: true, roll: [[0, 0], [0.55, 0], [1.1, -12], [1.5, -10], [3.0, -10.5], [3.9, 0]].map(([t, v]) => ({ t: snap(t), v })), weight: [{ t: 0, v: 1 }] } },
    note: "A shift of weight seen from the side (14 November 2026, keyed afresh from beats, tools/picks_phase3.js): the hip goes back 0.13 units over the back foot and drops 0.05, so with both feet planted the front knee unlocks and eases forward, and the front heel lifts with the toe planted; the pelvis tips and the chest counters, the head keeps the gaze level a frame or two late, the arms hang behind the hips; a small overshoot, a moving hold of about two seconds, and the weight comes back. Additive over the stand, so the stand's own sway and breath go on underneath.",
  };
}

// ---------------------------------------------------------------------------------------------------------------------------------
// the reading hold's look-at target (below)
// the reading hold's look-at target in the far hand's space (x along the hand's up axis, y along the hand): over the page's upper half
const READ = { x: 0.5, y: 0.7 };

// ---------------------------------------------------------------------------------------------------------------------------------
// 6. read_ground_idle: the reader's gaze is on HER book. The hold's look-at was a fixed point in the chest's space, so a body whose
// chest is bowed more or whose head sits higher (the older man) looked past the book. The target is now in the far hand's space (the
// hand that holds the book): 0.5 units up the hand's frame and 0.7 along it, a point over the page's upper half, which the player
// retargets with the hand's own length; a slow drift of a few hundredths in the target as before. Head from the vertical at rest on the
// three bodies (the picks lane's scan.js): child 35 degrees (36 before), grown-up 25 (14), older man 15 (it was minus 29: he looked at the
// sky past his book). The book hangs 0.12 units lower in the chest's space than in round 2 (both hands), so the older man's chin, which
// his bowed back brings down to the book, clears its top edge on all four slopes; the child's and the grown-up's book stays under their
// eyes and clear of their knees.
{
  const frozen = JSON.parse(fs.readFileSync(path.join(FROZEN, 'read_ground_idle.before-2026-11-14b.json'), 'utf8'));
  const drift = frozen.ik.look.y.map(k => ({ t: k.t, v: r4(READ.y + (k.v - 1.21)) }));
  SHEETS.read_ground_idle = { special: true, build() {
    const c = JSON.parse(JSON.stringify(frozen));
    // the book hangs 0.12 units lower in the chest's space (14 November 2026, the older man's chin touched the book's top edge): both hands
    const dy = 0.12;
    for (const h of ['hand0', 'hand1']) c.ik[h].y = c.ik[h].y.map(k => ({ ...k, v: r4(k.v - dy) }));
    c.ik.look = { space: 'hand1', x: [{ t: 0, v: READ.x }], y: drift, weight: frozen.ik.look.weight };
    c.note = frozen.note + " The reader's gaze (14 November 2026): the look-at's target is in the far hand's space (over the upper half of the page the hand holds), so every body's eyes are on its own book on every slope; before it was a fixed point in the chest's space.";
    return c;
  } };
}

// ---------------------------------------------------------------------------------------------------------------------------------
// 3. read_glance_up: a reader lifts her eyes from the page, looks out over the book, and goes back to it. 3.4 s.
//   the reading hold's head is aimed by a look-at (a point on the page), so a gesture of the head's bones is cancelled by it: the glance
//   is a second look-at in the gesture (chest space: a point far ahead and above the page, 2.5 along and 3 up, so the same on every slope), weighed in and out. It takes
//   the head up by the weight's share of the way from the page to that point.
//   0.03  the eyes lift (swap `up`), 0.15 the head starts (the look's weight), 0.75 it is there; the chest opens 2 degrees from 0.3 to 0.95
//   0.85  the eyes level (the head has come up to them); a moving hold of about 1.2 s (the target and the weight drift, a blink at 1.45)
//   2.05  the head starts down, the eyes stay up and ahead until it is nearly on the page (2.62), then lower; the chest last (to 3.0)
//   the book stays: the hands are in the chest's space and the chest turns 2 degrees, so they move about 8 PSD px and no more
{
  const W = 0.28, GS = 'chest', GX = 2.5, GY = 3.0;
  SHEETS.read_glance_up = {
    duration: 3.4,
    header: { fade: { in: 0.12, out: 0.2 }, layer: { track: 'gesture', mode: 'additive', reference: 'start', mask: { chest: 1 } }, entry: { locomotion: 'any' } },
    bones: { 'chest.rot': [[0, 0], [0.3, 0], [0.95, -1.5], [1.7, -1.7], [2.3, -1.4], [3.0, 0.15], [3.4, 0]] },
    ik: { look: { space: GS, x: ik([[0, GX]]), y: ik([[0, GY], [1.3, GY + 0.1], [1.8, GY - 0.04], [2.5, GY]]),
      weight: ik([[0, 0], [0.15, 0], [0.75, W], [1.35, W * 1.1], [1.95, W * 0.95], [2.05, W * 0.95], [2.7, 0], [3.4, 0]]) } },
    swaps: { eye: [[0.03, 'up'], [0.85, null], [1.45, 'half'], [1.52, 'closed'], [1.58, 'half'], [1.65, null], [2.1, 'up'], [2.62, 'half'], [2.72, null]] },
    events: [[2.0, 'canInterrupt']],
    note: "A reader's glance up from the page (14 November 2026, keyed afresh from beats, tools/picks_phase3.js): the eyes lift first, the head follows 0.12 s later and comes up to look out over the book, the chest opens 2 degrees a few frames after the head; a moving hold of about a second with a blink; back head first, the eyes stay up and on the view until the head is nearly on the page, the chest last. The head is a second look-at (chest space, a point far ahead of the page, so the same on every slope) weighed in and out over the reading hold's look-at on the page, because the hold's look-at would cancel any keyed head rotation; the book stays where the hands hold it (they are in the chest's space, which turns 2 degrees).",
  };
}

// ---------------------------------------------------------------------------------------------------------------------------------
// 5. nod: over the reading hold, a nod is the look-at's target moving (the hold's look-at cancels a keyed head), so it is a gesture look-at
// in the same space as the hold's (the far hand's), starting from the hold's own target (0.25, 0.75). The target goes down 0.2 along the
// hand's up axis for the nod's dip, twice, the second smaller; a small lift before the first (the chin goes up a hair before it goes
// down: the anticipation) and between the two (the overshoot); the chest follows the head a few frames later.
{
  const NOD_END = 1.3;
  SHEETS.nod = {
    duration: NOD_END,
    header: { fade: { in: 0.12, out: 0.2 }, layer: { track: 'gesture', mode: 'additive', reference: 'start', mask: { chest: 1 } }, entry: { locomotion: 'any' } },
    bones: { 'chest.rot': [[0, 0], [0.36, 0], [0.54, 0.9], [0.82, 0.2], [0.98, 0.5], [NOD_END - 0.1, 0], [NOD_END, 0]] },
    ik: { look: { space: 'hand1', x: ik([[0, READ.x], [0.12, READ.x + 0.025], [0.4, READ.x - 0.18], [0.62, READ.x + 0.04], [0.86, READ.x - 0.13], [1.1, READ.x + 0.01], [NOD_END, READ.x]]), y: ik([[0, READ.y]]),
      weight: ik([[0, 1]]) } },
    swaps: {},
    note: "A nod over the reading hold (14 November 2026, keyed afresh, tools/picks_phase3.js): the reading hold aims the head with a look-at, which cancels a keyed head rotation, so the nod is a look-at of its own in the same space (the far hand's) whose target dips twice (the second smaller), with a small lift before the first dip (anticipation) and between the two (overshoot); the chest follows a few frames later.",
  };
}

// ---------------------------------------------------------------------------------------------------------------------------------
// 4. seat_deep_breath: a deep breath is seen but small. 6.0 s.
//   the chest opens 4.5 degrees and the shoulders rise 0.04 units (about 3 to 4 px at the phone's scale), the head rides up and back
//   (the neck and the head follow the chest at 0.3 and 0.25 of its size; over the reading hold the look-at moves the head with the chest),
//   the eyes half close on the breath out. A short breath out first, a long breath in (0.9 to 2.7), a hold that drifts, a long breath out
//   past rest, a settle. Over the book the far hand (the book's) has a second target of its own, pinned in the world at a share of the weight, so it
//   takes at most a third of the chest's travel (the near hand may not be asked for: the older man holds his cane in it); the resting hands are on the knees, which the thigh-space targets keep.
{
  const chest = [[0, 0], [0.45, 1.0], [0.9, 0.8], [2.7, -4.5], [3.25, -4.9], [5.3, 1.4], [5.75, 0.3], [6.0, 0]];
  const sh0 = [[0, 0], [0.9, 0], [2.6, 0.04], [3.3, 0.038], [5.3, -0.008], [6.0, 0]];
  const pin = ik([[0, 0], [0.6, 0.65], [5.3, 0.65], [5.9, 0], [6.0, 0]]);
  SHEETS.seat_deep_breath = {
    duration: 6.0,
    header: { fade: { in: 0.12, out: 0.2 }, layer: { track: 'gesture', mode: 'additive', reference: 'start', mask: { chest: 1, neck: 1, head: 1, shoulder0: 1, shoulder1: 1 } }, entry: { locomotion: 'any' } },
    bones: {
      'chest.rot': chest,
      'neck.rot': follow(chest, 0.07, 0.3),
      'head.rot': follow(chest, 0.13, 0.25),
      'shoulder0.y': sh0,
      'shoulder1.y': follow(sh0, 0.1, 1),
    },
    ik: {
      hand1: { space: 'root', reach: 'wrist', fold: 'forward', weight: pin },
    },
    swaps: { eye: [[3.6, 'half'], [5.5, null]] },
    events: [[5.3, 'canInterrupt']],
    note: "A seated figure's deep breath (14 November 2026, keyed afresh, tools/picks_phase3.js), small and seen: the chest opens 4.5 degrees and the shoulders rise 0.04 units (3 to 4 px at the phone's scale), the head rides up and back, the eyes half close on the breath out; a little breath out first, a long breath in, a hold that drifts, a long breath out past rest, a settle. Over the reading hold the far hand (the book's) has a second target of its own, pinned where it is in the world, at 0.65 of the weight, so the book takes at most a third of the chest's travel and never reaches the face (the near hand is never asked for: the older man holds his cane in it, and it moves with the chest, a few px under the book); over the resting seat the thigh-space target keeps the hand on the knee and the pin changes nothing.",
  };
}

// ---------------------------------------------------------------------------------------------------------------------------------
module.exports = { SHEETS, build, STAND };
if (require.main === module) {
  const only = process.argv.slice(2);
  for (const [name, sheet] of Object.entries(SHEETS)) {
    if (only.length && !only.includes(name)) continue;
    fs.writeFileSync(path.join(LAB, 'clips', `${name}.json`), MT.clipJSON(build(name, sheet)));
    console.log(`wrote clips/${name}.json`);
  }
}
