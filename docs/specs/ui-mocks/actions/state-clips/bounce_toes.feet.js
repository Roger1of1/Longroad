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
// The roll (degrees) at the times of the sheet's beats: the dip, the first rise and its top, down, the second rise and its top, down, rest
const ROLL = [[0, 0], [0.31, 0], [0.57, -18], [0.67, -18], [0.9, 0], [1.23, -13], [1.3, -13], [1.47, 0], [c.duration, 0]];
const track = lag => ROLL.map(([t, v]) => ({ t: r4(Math.min(c.duration, t === 0 || t >= c.duration ? t : t + lag)), v }))
  .filter((k, i, a) => i === 0 || k.t > a[i - 1].t + 1e-9);
c.ik = c.ik || {};
c.ik.foot0 = { space: 'ground', roll: track(0), weight: [{ t: 0, v: 1 }] };
c.ik.foot1 = { space: 'ground', roll: track(F), weight: [{ t: 0, v: 1 }] };
const text = JSON.stringify(c, null, 2) + '\n';
if (out) fs.writeFileSync(out, text); else process.stdout.write(text);
