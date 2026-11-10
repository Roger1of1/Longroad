# The scarf hangs, the hair stays with the head

9 November 2026, branch `claude/scarf-hair` (from `claude/run-cycle` at `2e6a9919`). Roger watched the one-take video of every
posture (`docs/specs/ui-mocks/actions/tour/tour-closeup.mp4` on `claude/run-cycle`) and said: "现在围巾动的很不自然，头发没必要动"
(the scarf moves very unnaturally; the hair does not need to move). This lane replaces the scarf's motion with a model of a knitted
tail hanging from the knot, and keeps the hair rigid with the head, in the lab rig and the Swift port together, on every path that
draws the figure: the walk and the run (`FigureRig`), the action player and the stage (standing, resting, reading, sitting down and
standing up, every library clip), the focus-end stretch, and the stills (widgets, Reduce Motion). Her painted parts only; no new art.
**Nothing here has run on a Mac or a phone yet.**

## What was wrong

The tail kept the PSD's painted direction (streaming straight back, about 60° from straight down, as if in a strong wind), turned with
the chest, plus a spring on the chest's acceleration (clamped at ±10°, half-life 0.18 s) and a constant "wind" of 4° at 1.4 Hz (or
the walk's loop rate). So it streamed back and flapped at a fixed rhythm while the figure stood, sat or read, and whipped whenever the
chest accelerated. The hair turned about the crown with the head's acceleration (a spring of 2.2 Hz, damping 0.3) in every clip the
action player played. Measured on the lab's rig over every path below (`tools/scarf_metrics.js` on the old `lab/rig.js`):

| | Old tail | Old hair |
| --- | --- | --- |
| Standing, seated, reading | up to 39°/s, flapping without end; 42–72° from straight down | turning in every clip |
| Walking, running | 64–83°/s, 1,170–1,390°/s² | (rigid in the walk) |
| Sitting down / standing up on the ground | up to 132 / 157°/s, 48°/s past the chest's own turn | up to 50° in the clips |
| Standing up from the stool | 257°/s, 2,793°/s² (the chest: 197°/s) | |
| After a stop | never settles (the flutter) | |

## The model (lab `scarf` in `lab/rig.js`; Swift `ScarfModel` in `Sources/FigureRig/WalkSolver.swift`)

The tail is three segments from the knot at the back of the neck (the painted chord, as before). Each segment's direction is a
**trail angle** φ (degrees from straight down, + towards the back), and each follows a **critically damped spring** (the rig's
`spring`: no overshoot, no bounce) towards where a knitted tail would hang now:

1. **Gravity, airflow and inertia.** The tail hangs along the force `F = g (0, −1) − gain · a + drag · g · |w| w`, where `v` and `a`
   are the knot's velocity and acceleration smoothed over 0.2 s and 0.15 s, `w = −v` the relative airflow and `g` 22.24 rig units/s²
   (9.81 m/s² with the reference's 0.85 m leg). With `drag` 0.02, `tan(trail) = 0.02 · v²`: the young walk (3.25 units/s, 1.4 m/s)
   trails 12°, the run (6.5 units/s, 2.9 m/s) 40°, standing or seated 0°. The acceleration's share (`gain` 0.5, its tilt held within
   ±20°) makes the tail trail further as the figure speeds up and swing forward a little as it stops.
2. **The tie.** The knot's segment keeps `tie` = 0.35 of the painted direction (turning with the chest), the middle one 0.1, the tip
   none: the tail leaves the knot backwards, as she painted it, and bends down progressively; neighbouring segments stay within
   about 10° of each other.
3. **The back.** No segment hangs in front of the back's line: the chest's axis pointing down, turned 4.6° back (the drawn back edge)
   plus 4° of clearance, through a smooth maximum 6° wide (C1). The same maximum holds the springs' output, so a chest that leans
   faster than the tail follows pushes the tail along instead of passing through it. Standing, seated and reading, the tail therefore
   **rests on the back** (gravity alone would hang it inside the body), and it can never come round to the face or the book.
4. **A drift**, not a flutter: `wind · (0.6 sin(2π f t + 0.9) + 0.4 sin(2π · 1.618 f t + 2.4))` with `wind` 1.5° at the tip
   (a third of it per segment towards the knot) and `f` 0.13 Hz: two slow sines of unrelated periods (7.7 s and 4.8 s), so it never
   repeats in a rhythm; off in a widget loop, so a loop stays seamless. Resting on the back, the back absorbs most of it.
5. **Lag.** The springs' half-lives grow down the tail, 0.24 s at the knot, `0.24 (1 + 0.3 i)`: the tip lags the knot, so a turn
   bends the tail progressively, and a stop settles within about a second.
6. **Starting.** The walk and the run seed the filter with their own speed, so a fresh rig (app launch, a still's warm-up) starts with
   its trail instead of swinging into it; the action player starts at rest and eases in. A still (`live` false) hangs as at rest.

The settings are the scarf's row of the springs table (`clips/FORMAT.md`, "Springs"): `halfLife` 0.24, `lag` 0.3, `gain` 0.5, `limit`
20, `drag` 0.02, `gravity` 1 (the hang's share over the painted direction: 0 gives her painted tail), `tie` 0.35, `wind` 1.5,
`windFreq` 0.13, `mix` 1. The old fields `gainX` and `windLag` are gone; no clip set any of them. A clip may still change them.

**The art.** Her tail is painted streaming back: horizontal from the knot, then curling down at the end. Bent to hang, the three
segments turn by 35–50° (the knot's least), so the ribbon reads as her painting hanging down the back, the curl at its end turning
in towards the body. It is now **drawn behind the near arm** (just after the torso; the collar stays on top): it hangs where the
near arm swings, and the arm belongs in front of it; standing, the arm also covers the curl's end. The step 2 slots (rig v2) keep
the parts spec's layer table; the illustrator's own `scarf_tail.hang` (on the P2 list) would read better still.

## The hair

The `hair` and `tuft0`/`tuft1` springs keep their numbers with `mix` 0: the hair turns with the head and nothing else. A clip can
ask for the follow-through again with `springs.hair.mix` above 0 (the test clip `t_look` in `export_clip_poses.js` does, so the path
stays checked). In Swift, a posture player draws a hair that does not turn as **one strip** on the head (it was cut into 4–13 tiles
for the follow-through; `StripLayout.stillHair`), as the walk always did: fewer strips, no seams in the hair.

## Measured (lab rig, every path; `node tools/scarf_metrics.js`)

All four slope tiers (0°, 5°, 11°, 18°), the young body and the oldest one; the library's 21 standing clips at 5°.

| Path | Tail (worst segment) | The chest's own turn | Trail at the tip | Old tail |
| --- | --- | --- | --- | --- |
| Standing, seated, reading | ≤ 4.3°/s | | 9–31° (resting on the back) | up to 39°/s |
| Walking | ≤ 4.7°/s, 49°/s² | 8.4°/s | 13–33° (13–14° young, 5°) | 64°/s |
| Running | ≤ 9.9°/s | 18°/s | 26–47° (38° young, 5°) | 83°/s |
| Walk → run → walk | ≤ 39.7°/s | 31°/s | 13 → 47 → 13° | 97°/s |
| Stop / start | ≤ 21 / 16°/s | 11 / 8°/s | | 49 / 64°/s |
| Sitting down / standing up, ground seat | ≤ 67 / 107°/s | 114 / 109°/s | up to 55° (bent over, on the back) | 132 / 157°/s |
| Standing up from the stool | 197°/s | 197°/s | | 257°/s |
| Library clips | ≤ chest's turn | | 2–89° | 209°/s |

- **Settling**: after a stop every segment rests within 1° of where it ends (against the chest's axis: a tail on the back moves with
  the breath) within 0–1.14 s.
- **Clearance**: the ribbon (its centre line and its edges, 26 px either side) stays at least 68.6 px behind the chest's axis on every
  path and still: never at the face or the book.
- **Hair**: 0° against the head on every path (old: up to 50°).
- **The rest is unchanged**: over 27,840 lab poses (walk, run and stand on four slopes and three bodies; the player through a stop, the
  ground seat, a scratch and a start) every joint but the tail's and every mesh but the tail's and the hair's are bit for bit as
  before; in the app probe, 1,043 frames of the walk, the stand, the ground seat on 18° and the walk-run-walk script draw every part
  but the tail and the hair exactly as before.

## Cost

Strips per pose in Release's postures (`app-probe measure-alive`, young body, Steady, 5°, 30 fps; before → after): walking 187 →
196 (the hanging tail bends at its joints where the streaming one hardly did), running 461 → 464, standing 133 → 134, resting
397 → 394 and reading 449 → 446 (the hair one strip). Frame times stayed within the noise of a loaded Linux machine (0.2–0.7 ms a
frame); the phone round should measure them.

## Checks

- **Lab** `tools/test_scarf.js` (8 tests): at rest the tail hangs 0–35° from straight down (the back's band), sways at most 6°
  against the back and turns at most 6°/s; walking the tip trails at most 35°, running 20–55° and at least 15° more than walking;
  **no whip**: no segment faster than the chest it rests on plus 20°/s (and over 60°/s only while the chest turns that fast), nor
  accelerating more than twice as hard (at least 1,000°/s²); 60°/s at most swinging free (stops, starts, the walk, the run, the
  change of gait), 120°/s at most sitting down and standing up on the ground; a stop settles within 1.5 s; the ribbon at least 40
  px behind the chest's axis, segments at most 15° apart; the hair 0° against the head, its mesh the head's map, a mix of 1 bringing
  the follow-through back; stills within the at-rest band; a widget loop repeats within 0.01 px. The reference: a knitted tail of
  0.3–0.6 m swings like a damped pendulum of 0.9–1.3 s, so a 10° swing peaks near 60°/s.
- **Swift** `ScarfHairTests` (6 tests, every slope tier): the same on the paths the app draws (`FigureRig`'s walk, run and change of
  gait, the player's stop, the stage's standing, resting and reading postures through sitting down and standing up, the stills), and
  the hair rigid (never turned, its bone the head's, one strip). The goldens hold lab and Swift together: `LabGoldenTests`,
  `RunGoldenTests` and `ClipGoldenTests` compare the tail within 0.01 px.
- Rewritten for the new defaults: test_player.js's springs test and draw order, `ActionPlayerTests`' pose and springs tests.

## Versions, fingerprints and fixtures

- **SceneRendering 3.11.0** (note in `SceneRendering.swift`): the tail hangs and is drawn behind the near arm, the hair stays with the
  head, in every posture, still and moving; everything else draws as in 3.10.0. `tools/figure-rig/fixtures/release-poses.txt`
  regenerated: every case changed (the tail is in every frame).
- **Lab fingerprints** (`tools/test_player.js`): walk, meshes, player, run and runMeshes moved (the tail in every pose; the player's
  hair); metrics unchanged.
- **Swift fixtures** regenerated the repo's way: `lab-walk-poses.json` (`export_lab_poses.js`), `lab-run-poses.json`
  (`export_lab_run.js`), `lab-clip-poses.json` and `lab-director.json` (`export_clip_poses.js`), `mesh-poses.json`
  (`mesh-probe/run.sh golden`).
- **Key pose tool**: its figure keeps her painted tail (`springs.scarf.gravity` 0): a sketch is fitted for its pose, and the hanging
  tail would hide a far arm raised behind the neck from the fit (the scratch sketch's hand angle came out 17.4° for the drawn 14°).
  The committed `scratch_peak.keypose.json` was refitted and `scratch_head_keyed.json` re-keyed (control offsets moved by at most
  1.26 px, the adopted hand angle the same 14.22°): the old flutter was part of the figure they were fitted with. The GIFs beside
  them are as they were.
- **Smoothness** (`motion.js smooth --compare docs/research/smoothness-baseline.json`): 4 worse, 78 better (before this lane: 4
  worse, 77 better). The four worse are the known calm-clip trades (`cheer`, `stretch`, `wave` and the wave's fade); the stand's
  baseline improved from 3.6 to 0.6 px for its largest 30 fps step (the flutter). One change stays under the comparison's 3 px
  floor: the fade out of `crouch_tie_shoe` to the stand, whose largest 30 fps step went from 4.4 to about 7 px, the scarf's tip
  lying along a back bent nearly level and following it up as the figure rises.

## Media (for Roger)

In `docs/specs/ui-mocks/actions/scarf-hair/`, the app's own pose source (`app-probe export-alive --script tour`, Release's trigger
table on, young body, Steady, 5°) drawn by `render_figure_alive.py --zoom --scale 3`, the old code on the left, this branch on the
right:

- `tour-before-after.mp4`: 左边是原来，右边是现在。同一段一镜到底：走路 → 停下站着呼吸 → 坐到山坡上歇着 → 坐着读书 → 站起来跑 →
  再走。看围巾：现在垂在背上，走路时贴着背轻轻跟着身体，跑起来才往后飘；坐下、站起来时不再甩。头发跟着头一起动，不再自己晃。
- `stop-sit-slow.mp4`: 慢放 4 倍的两个瞬间：走路停下，和坐到地上。左边原来，右边现在。

Made with (the "before" side from `2e6a9919`, the same commands; then `ffmpeg … hstack` with a label on each side):

```sh
tools/figure-rig/app-probe/run.sh export-alive /tmp/tour.json 30 0-12 33.5-47 55.5-66 79.5-95 --script tour
tools/figure-rig/app-probe/run.sh export-alive /tmp/slow.json 120 3.4-6.4 33.8-38.3 --script tour   # played at 30 fps: 4x slower
python3 -I tools/watercolor-art/render_figure_alive.py --poses /tmp/tour.json --zoom --scale 3 --out /tmp/tour.gif --mp4 /tmp/tour.mp4
```

1,620 frames (54 s) and 932 frames (31 s) a side, 796 × 496; 1.4 MB and 0.8 MB.

## Open

- The bent tail is her blown tail turned to hang; the curl at its end turns in towards the body. Her own hanging tail
  (`scarf_tail.hang`, in the step 2 spec's P2 list) would read better; the model would drive it unchanged.
- Nothing has run on a Mac or a phone. For the Mac round: `ScarfHairTests`, the rewritten `ActionPlayerTests`, `MeshGoldenTests`,
  and the SceneRendering version test.
