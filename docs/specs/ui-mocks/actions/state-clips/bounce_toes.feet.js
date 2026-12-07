// The feet of bounce_toes: the compiler of beat sheets keys no foot roll, so after `node tools/motion.js compose bounce_toes.beats.json`
// this adds both feet as targets in ground space whose x and y are captured where the stand put them (unkeyed) and whose roll alone
// is keyed (- heel up, turning about the ball with the toes flat), held at weight 1: the heels peel and land with the hips' rises
// (the far foot a frame behind), as look_around's and shade_eyes' rises do. Deterministic.
//   node bounce_toes.feet.js <compiled bounce_toes.json> [out.json]
'use strict';
const fs = require('fs');
const [src, out] = process.argv.slice(2);
const c = JSON.parse(fs.readFileSync(src, 'utf8'));
const F = 1 / 30, r4 = x => Math.round(x * 1e4) / 1e4;
// The roll (degrees) at the frames (1/30 s) of the sheet's beats: the dip, the first rise and its top, down, the second rise and its
// top, down, rest. Whole frames, as every key of a clip is (clip_check.js's grid lint, test_motion_tune.js): until 20 November 2026
// these were seconds (0.31, 0.57, 0.67, 1.23, 1.47), each up to 0.3 of a frame off the grid; each is now its nearest frame.
const ROLL = [[0, 0], [9, 0], [17, -18], [20, -18], [27, 0], [37, -13], [39, -13], [44, 0], [Math.round(c.duration / F), 0]];
const end = Math.round(c.duration / F);
const track = lag => ROLL.map(([f, v]) => ({ t: r4(Math.min(end, f === 0 || f >= end ? f : f + lag) * F), v }))
  .filter((k, i, a) => i === 0 || k.t > a[i - 1].t + 1e-9);
c.ik = c.ik || {};
c.ik.foot0 = { space: 'ground', roll: track(0), weight: [{ t: 0, v: 1 }] };
c.ik.foot1 = { space: 'ground', roll: track(1), weight: [{ t: 0, v: 1 }] };
// Written as the editor writes a clip (lab/motion-tune.js clipJSON), so test_motion_tune.js's byte-for-byte check holds (until 20
// November 2026 this wrote JSON.stringify's layout, the layer's mask one key a line).
const MT = require(require('path').resolve(__dirname, '..', '..', '..', '..', '..', 'examples', 'character-parts-lab', 'lab', 'motion-tune.js'));
const text = MT.clipJSON(c);
if (out) fs.writeFileSync(out, text); else process.stdout.write(text);
