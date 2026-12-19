// The phase 2 picks (14 November 2026, the motion lane; Roger: "像木偶一样"): read_glance_up, seat_deep_breath, look_around and
// shift_weight with weight, lead and follow. Each clip is rebuilt from its frozen predecessor
// (docs/specs/ui-mocks/actions/tuning-examples/sources/<name>.before-2026-11-14.json) by the edits below, so the change is
// reproducible and the old clip stays the reference:
//
//   node tools/picks_phase2.js            # writes clips/<name>.json for the four
//
// The edits are written as timing and amount changes of channels the clips already key (no new art, no new parts):
//   lead and follow  a part's keys move later by its lag behind the part it hangs from (the chest after the head, the pelvis after the
//                    chest, a hand a frame or two after its arm), or earlier (the eyes before the head);
//   amount           a channel's swing about its first key scales (a breath's chest rise, a weight shift's hip), so it reads at 1x;
//   counter          a channel moves against another (the pelvis against the chest, the chest against the hip in a weight shift).
'use strict';
const fs = require('fs'), path = require('path');
const LAB = path.resolve(__dirname, '..');
const { lab } = require(path.join(LAB, 'tools/motion/context.js'));
const MT = lab().MT;
const FROZEN = path.join(LAB, '..', '..', 'docs', 'specs', 'ui-mocks', 'actions', 'tuning-examples', 'sources');
const load = name => JSON.parse(fs.readFileSync(path.join(FROZEN, `${name}.before-2026-11-14.json`), 'utf8'));
const r4 = v => Math.round(v * 1e4) / 1e4;
const FPS = 30, snap = t => Math.round(Math.round(t * FPS) / FPS * 1e4) / 1e4;

// the channel's keys ({t, v}) of bone.channel, or null
const keysOf = (c, bone, ch) => (c.bones[bone] && c.bones[bone][ch]) || null;
// the swing: values scaled about the first key's value
function amount(c, bone, ch, k) { const ks = keysOf(c, bone, ch); if (!ks) return; const v0 = ks[0].v; for (const key of ks) key.v = r4(v0 + (key.v - v0) * k); }
// later (or earlier, negative) by `dt` seconds, the first key staying: keys stay in order
function lag(c, bone, ch, dt, from = 0) {
  const ks = keysOf(c, bone, ch); if (!ks) return;
  for (let i = 1; i < ks.length; i++) if (ks[i].t >= from) ks[i].t = snap(ks[i].t + dt);
  for (let i = 1; i < ks.length; i++) if (ks[i].t <= ks[i - 1].t) ks[i].t = snap(ks[i - 1].t + 1 / FPS);
  const dur = c.duration; for (const key of ks) if (key.t > dur) key.t = dur;
}
const clip = (c, name) => { c.name = name; return c; };

// ---------------------------------------------------------------------------------------------------------------------------------
// seat_deep_breath: the chest's rise must be visible at 1x. The chest's lift (-7.5 degrees at the top) is doubled, the shoulders rise
// with it (a shrug of 0.03 units at the top of the breath in and drop on the breath out, the near one a few frames before the far),
// the head and neck follow the chest by 0.1 s (they were with it), the eyes close as before.
function seatDeepBreath() {
  const c = load('seat_deep_breath');
  amount(c, 'chest', 'rot', 2.0);
  amount(c, 'neck', 'rot', 1.5);
  lag(c, 'neck', 'rot', 0.07, 0.4); lag(c, 'head', 'rot', 0.13, 0.4);
  // the shoulders: up with the breath in (2.5 to 3.3), down with the breath out (5.3 on), the far one 3 frames behind the near
  const sh = list => ({ y: list.map(([t, v]) => ({ t: snap(t), v })) });
  c.bones.shoulder0 = sh([[0, 0], [0.43, 0], [2.57, 0.032], [3.3, 0.03], [5.3, -0.006], [5.97, 0]]);
  c.bones.shoulder1 = sh([[0, 0], [0.5, 0], [2.67, 0.032], [3.4, 0.03], [5.4, -0.006], [6.0667, 0]]);
  c.layer = { ...c.layer, mask: { ...c.layer.mask, shoulder0: 0.5, shoulder1: 0.5 } };
  return clip(c, 'seat_deep_breath');
}

// ---------------------------------------------------------------------------------------------------------------------------------
// read_glance_up: the eyes go first (up, after a blink), then the head, the chest lifts with the breath a beat behind the neck, and
// on the way back the head returns first and the chest last.
function readGlanceUp() {
  const c = load('read_glance_up');
  // the chest lifts further (-2.5 to -4.5) and later; the neck is as it was; the head's lift starts at the same time
  amount(c, 'chest', 'rot', 1.8);
  lag(c, 'chest', 'rot', 0.15, 0.3);
  // the return: the head first (0.12 s earlier), the chest 0.2 s later
  lag(c, 'head', 'rot', -0.1, 2.0);
  lag(c, 'chest', 'rot', 0.12, 2.5);
  // a blink, then the eyes: closed 0.1 to 0.22 s, up from 0.3 (the head starts at 0.4), back to the page with the head's return
  c.swaps = { ...c.swaps, eye: [[0.1, 'half'], [0.17, 'closed'], [0.27, 'half'], [0.33, 'up'], [2.83, 'half'], [2.93, null]].map(([t, v]) => ({ t: snap(t), v })) };
  return clip(c, 'read_glance_up');
}

// ---------------------------------------------------------------------------------------------------------------------------------
// look_around: the head goes first, the chest follows less and 0.12 s later, the pelvis counter-moves (a turn about the hips shows as
// the shoulders going one way while the pelvis settles the other), the hands follow their arms; and the first 1.4 s, in which nothing
// visible moved, are drawn in to 0.9 s.
function lookAround() {
  const c = load('look_around');
  const early = t => t < 1.4 ? t * (0.9 / 1.4) : 0.9 + (t - 1.4);
  for (const bone of Object.keys(c.bones)) for (const ch of Object.keys(c.bones[bone])) {
    const ks = c.bones[bone][ch];
    for (let i = 1; i < ks.length; i++) ks[i].t = snap(early(ks[i].t));
    for (let i = 1; i < ks.length; i++) if (ks[i].t <= ks[i - 1].t) ks[i].t = snap(ks[i - 1].t + 1 / FPS);
  }
  for (const effector of Object.keys(c.ik || {})) for (const ch of Object.keys(c.ik[effector])) {
    const ks = c.ik[effector][ch];
    if (!Array.isArray(ks)) continue;
    for (let i = 1; i < ks.length; i++) ks[i].t = snap(early(ks[i].t));
  }
  for (const s of Object.values(c.swaps || {})) for (let i = 0; i < s.length; i++) s[i].t = snap(early(s[i].t));
  c.duration = snap(early(c.duration));
  for (const e of c.events || []) e.t = snap(early(e.t));
  // the chest follows the head: later by 0.12 s and by two thirds; the pelvis against the chest
  amount(c, 'chest', 'rot', 0.7); lag(c, 'chest', 'rot', 0.12, 0.3);
  amount(c, 'pelvis', 'rot', -1.2); lag(c, 'pelvis', 'rot', 0.2, 0.3);
  // the hands a frame or two behind their arms
  for (const b of ['hand0', 'hand1']) lag(c, b, 'rot', 0.07, 0.3);
  for (const b of ['farm0', 'farm1']) lag(c, b, 'rot', 0.04, 0.3);
  c.events = (c.events || []).map(e => ({ ...e, t: Math.min(e.t, c.duration) }));
  const last = c.duration;
  for (const bone of Object.keys(c.bones)) for (const ch of Object.keys(c.bones[bone])) for (const k of c.bones[bone][ch]) if (k.t > last) k.t = last;
  return clip(c, 'look_around');
}

// ---------------------------------------------------------------------------------------------------------------------------------
// shift_weight: invisible at 1x. In a side view a weight shift shows as the hip going over one leg and dropping on that side (the
// knee easing forward), the chest countering, the hands following a frame or two late: the hip's swing x1.8, its drop x3, the pelvis x1.6,
// the chest against it x2.6 (opposite to the pelvis, as before but larger), the arms 0.07 s behind the body.
function shiftWeight() {
  const c = load('shift_weight');
  amount(c, 'hip', 'x', 1.8);
  amount(c, 'hip', 'y', 3.0);
  amount(c, 'pelvis', 'rot', 1.6);
  amount(c, 'chest', 'rot', 2.6);
  amount(c, 'neck', 'rot', 2.0); amount(c, 'head', 'rot', 2.0);
  lag(c, 'head', 'rot', 0.1, 0.2); lag(c, 'neck', 'rot', 0.05, 0.2);
  for (const b of ['uarm0', 'uarm1']) { amount(c, b, 'rot', 1.6); lag(c, b, 'rot', 0.07, 0.2); }
  for (const b of ['farm0', 'farm1']) lag(c, b, 'rot', 0.1, 0.2);
  return clip(c, 'shift_weight');
}

// ---------------------------------------------------------------------------------------------------------------------------------
// nod: over the reading hold, whose head is now a look-at on the book, the nod's face moved 20.6 PSD px in one frame on level ground
// (GroundSitTests.seatedPicks allows 20): its swing is 0.88 of what it was (the head's 15 degrees to 13, the neck's 8.5 to 7.5).
function nod() {
  const c = load('nod');
  for (const b of ['neck', 'head', 'chest']) amount(c, b, 'rot', 0.88);
  return clip(c, 'nod');
}

const EDITS = { nod, seat_deep_breath: seatDeepBreath, read_glance_up: readGlanceUp, look_around: lookAround, shift_weight: shiftWeight };
if (require.main === module) {
  const only = process.argv.slice(2);
  for (const [name, make] of Object.entries(EDITS)) {
    if (only.length && !only.includes(name)) continue;
    fs.writeFileSync(path.join(LAB, 'clips', `${name}.json`), MT.clipJSON(make()));
    console.log(`wrote clips/${name}.json`);
  }
}
module.exports = { EDITS };
