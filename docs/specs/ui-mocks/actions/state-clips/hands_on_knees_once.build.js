// hands_on_knees_once from the library's hands_on_knees (15 November 2026, lane E3 of the action pruning; clips/LIBRARY.md,
// clips/TUNING-LOG.md): the inner loop played once (two heavy breaths, no hold), so the recovering stand's pick ends by itself;
// each palm a target in its thigh's space (reach: hand) that slides down the thigh's front to just above the knee as the body bends,
// holds there through the breaths and slides back up as the hands push off, its weight faded in and out over the slides (the loop's
// near-hand target came in over four frames from where its arm keys had swung the hand, about 100 PSD px away: a 31 PSD px change of
// step in one frame); the arms keyed where the targets hold them on the reference, solved at full weight, so another body, a slope or
// a crossfade mixes the same arms under the targets. Also: the small rise before the bend halved and the fade in 0.3 s (on 18° the
// head's turn at 0.17 s), the rise's overshoot lowered (a back ankle lifted 2 px on 18°), the forearms kept at 8 degrees or more
// (they passed straight at the end of the push). Deterministic; run from anywhere:
//   node hands_on_knees_once.build.js [out.json]   (default: the lab's clips/hands_on_knees_once.json)
'use strict';
const fs = require('fs'), path = require('path');
const LAB = path.resolve(__dirname, '..', '..', '..', '..', '..', 'examples', 'character-parts-lab');
const { lab } = require(path.join(LAB, 'tools', 'motion', 'context.js'));
const out = process.argv[2] || path.join(LAB, 'clips', 'hands_on_knees_once.json');
const c = JSON.parse(fs.readFileSync(path.join(LAB, 'clips', 'hands_on_knees.json'), 'utf8'));

// Each palm's path in its thigh's space ([t, x, y]; y along the thigh from the hip, 1 at the knee) and its weight ([t, w]); the far
// hand two frames behind. The weights rise once the elbows have begun to bend (a hanging arm is at full reach).
const PATH = [
  [[0.2, 0.15, 0.33], [0.8, 0.12, 0.85], [3.2, 0.12, 0.85], [3.9, 0.14, 0.38]],
  [[0.2667, 0.15, 0.36], [0.8667, 0.12, 0.85], [3.2667, 0.12, 0.85], [3.9667, 0.14, 0.38]],
];
const WEIGHT = [[[0.2, 0], [0.5333, 1], [3.5667, 1], [3.9667, 0]], [[0.2667, 0], [0.6, 1], [3.6, 1], [4.0, 0]]];
// The arms' keys baked from the targets at full weight at these times; the stand's at 0 s and from REST on
const BAKE = [0.2667, 0.3667, 0.4667, 0.5667, 0.6667, 0.8, 3.2, 3.3667, 3.5, 3.6333, 3.7667, 3.9];
const REST = 4.3, FARM_FLOOR = 8;
const STAND = { uarm0: 4, farm0: 10, hand0: 6, uarm1: -3, farm1: 8, hand1: 6 };

c.name = 'hands_on_knees_once';
c.title = '弯腰扶膝喘两口气';
delete c.loop;
c.version = 2;
c.fade = { ...c.fade, in: 0.3 };
for (const [b, k, v0] of [['hip', 'x', 0], ['hip', 'y', 2.0806], ['pelvis', 'rot', 0], ['chest', 'rot', 0], ['neck', 'rot', 0], ['head', 'rot', -3],
  ['shoulder0', 'y', 0], ['shoulder1', 'y', 0]]) {
  for (const key of c.bones[b][k]) if (key.t > 0 && key.t <= 0.2 + 1e-6) key.v = +(v0 + (key.v - v0) * 0.5).toFixed(4);
}
for (const key of c.bones.hip.y) if (Math.abs(key.t - 3.9333) < 1e-3) key.v = 2.082;
const target = (space, keys, weight) => ({
  space, fold: 'forward', reach: 'hand',
  x: keys.map(([t, x]) => ({ t, v: x })), y: keys.map(([t, , y]) => ({ t, v: y })), weight: weight.map(([t, v]) => ({ t, v })),
});
c.ik = { hand0: target('thigh0', PATH[0], WEIGHT[0]), hand1: target('thigh1', PATH[1], WEIGHT[1]) };

const L = lab();
const parsed = {};
for (const [k, v] of Object.entries(L.clips)) parsed[k] = L.R.parseClip(JSON.stringify(v));
const player = L.R.createActionPlayer(L.ART, L.WALKS, { seed: 1, clips: parsed, parts: 'v2', slope: 0, breathing: false, blinks: false });
const K = player.rig.kin;
const full = JSON.parse(JSON.stringify(c));
for (const side of [0, 1]) full.ik[`hand${side}`].weight = [{ t: PATH[side][0][0], v: 1 }, { t: PATH[side][PATH[side].length - 1][0], v: 1 }];
const r2 = v => Math.round(v * 100) / 100;
for (const side of [0, 1]) {
  const rows = { uarm: [], farm: [], hand: [] };
  for (const k of Object.keys(rows)) rows[k].push({ t: 0, v: STAND[`${k}${side}`] });
  for (const t of BAKE) {
    const keys = PATH[side];
    if (t < keys[0][0] || t > keys[keys.length - 1][0]) continue;
    const ch = K.decompose(player.evalStatic(full, t).J, 0);
    rows.uarm.push({ t, v: r2(ch[`uarm${side}.rot`]) });
    rows.farm.push({ t, v: r2(Math.max(ch[`farm${side}.rot`], FARM_FLOOR)) });
    rows.hand.push({ t, v: r2(ch[`hand${side}.rot`]) });
  }
  for (const k of Object.keys(rows)) {
    rows[k].push({ t: REST, v: STAND[`${k}${side}`] });
    c.bones[`${k}${side}`].rot = rows[k];
  }
}
c.note = "hands_on_knees played once, for Home's recovering cells (15 November 2026): no loop, so it ends by itself. A small rise, then "
  + 'bend over: the hips go back and down, the pelvis tips, the chest a few frames behind, the head comes up to look ahead, while each '
  + "palm slides down the front of its thigh to just above the knee (a target in the thigh's space, reach hand, at (0.12, 0.85) by 0.8 s, "
  + 'its weight rising over the slide; the far hand two frames behind; on the reference the far arm, drawn foreshortened, stops short of '
  + 'its knee, straight); two heavy breaths (0.9-3.1 s, 1.1 s each: a quick lift of the chest and shoulders, a long sag), the eyes half '
  + 'closed; then push off: the hips lead up as the palms slide back up the thighs and let go (to 4.0 s), the chest straightening late, '
  + "a little past upright, and settle. The arms' channels are keyed where the targets hold them on the reference (solved at full "
  + 'weight), so another body, a slope or a crossfade mixes the same arms under the targets; the forearms keep 8 degrees of bend over '
  + 'the push off. The looped hands_on_knees stays for the goldens and the lab: its near-hand target ramped in over four frames from '
  + 'where its arm keys had swung the hand, about 100 PSD px away (a 31 PSD px change of step in one frame).';
c.events = [{ t: PATH[0][1][0], name: 'contact', data: { part: 'hand_near' } }, { t: 3.1, name: 'canInterrupt' }];
fs.writeFileSync(out, L.MT.clipJSON(c));
console.error(`wrote ${out}`);
