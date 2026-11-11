// Tests for the scarf and the hair (9 November 2026, Roger: "现在围巾动的很不自然，头发没必要动"; docs/research/2026-11-09-scarf-hair.md),
// measured by tools/scarf_metrics.js over every path that draws the figure: the walk and the run (as FigureRig plays them) and the
// change between them, the action player's stop and start, the ground seat as resting and reading play it, the stool seat, every
// library clip from the stand, and the stills; all four slope tiers, the young and the oldest body. Pure Node, no packages.
//   node examples/character-parts-lab/tools/test_scarf.js
// The reference for "natural": a knitted tail of about 0.3-0.6 m swings like a damped pendulum of 0.9-1.3 s; a swing of 10° then peaks
// near 60°/s. So a tail that swings freely stays under 60°/s, and one resting on the back turns with the back (no more than 20°/s
// faster than it). Resting on the back it moves with the chest (the breath, a lean): its sway and its settling are measured against
// the chest's axis.
// The old tail (a spring on the chest's acceleration and a 4° flutter at 1.4 Hz) reached 257°/s and 2,800°/s² standing up from the
// stool (the chest 197°/s), flapped at 13-57°/s standing, walking and seated, and never settled.
'use strict';
const assert = require('assert'), path = require('path');
const M = require('./scarf_metrics.js');
const R = require(path.join(__dirname, '..', 'lab', 'rig.js'));
let n = 0;
const test = (name, fn) => { fn(); n++; console.log(`ok ${n} ${name}`); };
const say = s => console.log(`   (${s})`);
const m = M.measure(false), S = m.scenarios;
const windows = (pred) => Object.entries(S).flatMap(([name, s]) => Object.entries(s).filter(([w, v]) => typeof v === 'object' && pred(name, w)).map(([w, v]) => ({ name, w, v })));
const AT_REST = ['stand', 'seated', 'reading'];

test('at rest the tail hangs on the back: standing, seated and reading, every slope and both bodies; calm, no flap', () => {
  const ws = windows((name, w) => AT_REST.includes(w));
  assert(ws.length >= 20, `only ${ws.length} windows at rest`);
  let worst = 0;
  for (const { name, w, v } of ws) {
    v.trail.forEach(([lo, hi], i) => {
      assert(lo >= 0 && hi <= 35, `${name}, ${w}: segment ${i} hangs ${lo}..${hi}° from straight down (the back's band is 0..35°)`);
    });
    v.relTrail.forEach(([lo, hi], i) => assert(hi - lo <= 6, `${name}, ${w}: segment ${i} sways over ${(hi - lo).toFixed(1)}° against the back`));
    worst = Math.max(worst, ...v.speed);
    assert(Math.max(...v.speed) <= 6, `${name}, ${w}: ${Math.max(...v.speed)}°/s at rest`);
  }
  say(`at rest: at most ${worst}°/s (the old flutter: 13-57°/s)`);
});

test('walking it rests on the back and trails a little; running it trails back (relative airflow)', () => {
  for (const { name, v } of windows((name, w) => name.startsWith('walk,') && w === 'walk')) {
    assert(v.trail[2][1] <= 35, `${name}: the tip trails ${v.trail[2][1]}° walking`); assert(Math.max(...v.speed) <= 8, `${name}: ${Math.max(...v.speed)}°/s walking`);
  }
  let lo = 90, hi = 0;
  for (const { name, v } of windows((name, w) => name.startsWith('run,'))) {
    assert(v.trail[2][0] >= 20 && v.trail[2][1] <= 55, `${name}: the tip trails ${v.trail[2].join('..')}° running`);
    assert(Math.max(...v.speed) <= 20, `${name}: ${Math.max(...v.speed)}°/s running`);
    lo = Math.min(lo, v.trail[2][0]); hi = Math.max(hi, v.trail[2][1]);
  }
  const young = S['run, 5° body 0'].run.trail[2], walk = S['walk, 5° body 0'].walk.trail[2];
  assert(young[0] > walk[1] + 15, `the run trails ${young} against the walk's ${walk}`);
  say(`the tip from straight down: walking ${walk.join('..')}°, running ${young.join('..')}° (every case ${lo}..${hi}°)`);
});

test('no whip: no segment turns faster than the back it rests on (+20°/s) or accelerates more than twice as hard, nor past 60°/s swinging free', () => {
  let worst = { excess: -1e9 };
  for (const { name, w, v } of windows(() => true)) {
    const sp = Math.max(...v.speed), ac = Math.max(...v.accel);
    assert(sp <= Math.max(60, v.chestSpeed + 20), `${name}, ${w}: ${sp}°/s (the chest ${v.chestSpeed}°/s)`);
    assert(ac <= Math.max(1000, 2 * v.chestAccel), `${name}, ${w}: ${ac}°/s² (the chest ${v.chestAccel}°/s²)`);
    if (sp - v.chestSpeed > worst.excess) worst = { excess: sp - v.chestSpeed, name, w, sp };
  }
  // the app's seat (resting, reading): sitting down and standing up stay under 120°/s
  for (const { name, w, v } of windows((name, w) => /on the ground/.test(name) && /sitDown|standUp/.test(w))) assert(Math.max(...v.speed) <= 120, `${name}, ${w}: ${Math.max(...v.speed)}°/s`);
  // swinging free (no seat, no clip): stops, starts, the walk, the run and the change between them stay under 60°/s
  for (const { name, w, v } of windows((name, w) => /^(stop and start|walk|run)/.test(name))) assert(Math.max(...v.speed) <= 60, `${name}, ${w}: ${Math.max(...v.speed)}°/s`);
  const sd = S['rest on the ground, 5° body 0'], st = S['sit on the stool, 5° body 0'];
  say(`ground seat 5°: down ${Math.max(...sd.sitDown.speed)}°/s, up ${Math.max(...sd.standUp.speed)}°/s (the old: 119, 83); stool: up ${Math.max(...st.standUp.speed)}°/s with the chest's ${st.standUp.chestSpeed}°/s (the old: 257); most above the chest: ${worst.excess.toFixed(1)}°/s (${worst.name}, ${worst.w})`);
});

test('a stop settles: within 1.5 s of the hip stopping every segment rests within 1° of where it ends against the back', () => {
  const s = Object.entries(S).filter(([name]) => name.startsWith('stop and start')).map(([name, v]) => [name, v.settleS]);
  for (const [name, t] of s) assert(t <= 1.5, `${name}: settles ${t} s after the stop`);
  say(`settles in ${Math.min(...s.map(x => x[1]))}-${Math.max(...s.map(x => x[1]))} s (the old flutter never did)`);
});

test('the tail never comes round to the face or the book: it keeps behind the chest\'s axis, ribbon edges included; no kink', () => {
  let clear = Infinity, kink = 0;
  for (const { name, w, v } of windows(() => true)) {
    assert(v.clearPx >= 40, `${name}, ${w}: the ribbon ${v.clearPx} px behind the chest's axis`);
    assert(v.kinkDeg <= 15, `${name}, ${w}: a ${v.kinkDeg}° kink between segments`);
    clear = Math.min(clear, v.clearPx); kink = Math.max(kink, v.kinkDeg);
  }
  for (const [name, s] of Object.entries(m.stills)) assert(s.clearPx >= 40, `still ${name}: ${s.clearPx} px`);
  say(`at least ${clear} px behind the chest's axis; segments at most ${kink}° apart`);
});

test('the hair moves rigidly with the head: no turn against it on any path, the player\'s hair mesh exactly the head\'s', () => {
  for (const [name, s] of Object.entries(S)) assert.strictEqual(s.hairDeg, 0, `${name}: the hair turned ${s.hairDeg}°`);
  // the player's rig bends the hair mesh with J.hairRot (hairMesh): through a bow, a scratch and a sit-down it is the head's map
  const r = M.playerRun({ slope: 5, body: 0 }, [[0.5, null], [3, p => p.play('nod')], [4, p => p.play('scratch_head')], [5, p => p.play('sit_ground_down')]]);
  const rig = r.p.rig, hair = rig.meshes.find(x => x.name === 'hair');
  let worst = 0;
  for (let k = 0; k < r.rows.length; k += 48) {
    const B = rig.pose(r.rows[k].J);
    for (let i = 0; i < hair.n; i++) { const q = B.head(hair.rest[i].x, hair.rest[i].y); worst = Math.max(worst, Math.hypot(q[0] - hair.pos[2 * i], q[1] - hair.pos[2 * i + 1])); }
  }
  // (the meshes' positions are 32-bit floats)
  assert(worst * 240 < 1e-3, `the hair mesh strays ${worst * 240} px from the head`);
  // a clip may still ask for the follow-through (mix above 0)
  const p = R.createActionPlayer(M.ART, M.WALKS, { clips: M.CLIPS, slope: 5, springs: { hair: { mix: 1 } } });
  p.startStanding(0); p.play('nod');
  let most = 0; for (let i = 0; i < 240 * 3; i++) most = Math.max(most, Math.abs(p.update(1 / 240).J.hairRot));
  assert(most > 0.5, 'a mix of 1 brings the hair\'s follow-through back');
});

test('stills hang as the moving figure settles: the stand, the ground seat and the reading seat', () => {
  for (const [name, s] of Object.entries(m.stills)) s.trail.forEach((d, i) => assert(d >= 0 && d <= 35, `still ${name}: segment ${i} at ${d}°`));
  const live = S['stop and start, 5° body 0'].stand.trail, still = m.stills['idle_breathe at 0 s'].trail;
  live.forEach(([lo, hi], i) => assert(still[i] >= lo - 3 && still[i] <= hi + 3, `the stand's still ${still[i]}° against the moving stand's ${lo}..${hi}°`));
});

test('a widget loop repeats: the walk with a 1 s loop has the same tail a loop later (the drift is off in a loop)', () => {
  const rig = R.createRig(M.ART, M.WALKS, { walk: 'C', posture: 'walking', body: 0, loopT: 1 });
  rig.setSlope(5); rig.reset();
  rig.step(240 * 8, 1 / 240); const a = rig.step(1, 1 / 240).tail.map(p => ({ ...p }));
  const x0 = rig.getGait().hipX; rig.step(239, 1 / 240); const b = rig.step(1, 1 / 240).tail, dx = rig.getGait().hipX - x0;
  const D = rig.consts.U * Math.max(...a.map((p, i) => Math.hypot(b[i].x - dx - p.x, b[i].y - p.y - Math.tan(5 * Math.PI / 180) * dx)));
  assert(D < 0.01, `the tail ${D.toFixed(4)} px off a loop later`);
});

console.log(`${n} tests passed`);
