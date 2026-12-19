# Sequences lane: notes (19 November 2026)

> Since 20 November 2026 the scripts run from the repository: W is `--work DIR`'s `seq/` folder, every command below takes
> `--work DIR`, and the steps several lanes shared (`extract.py`, `preview.py`, `colours.py`, `look.py`, `build_loop.py`) are in
> `../lib/` and take `--lane seq` too. The commands are kept as they ran; today's are in `../RERUN.md`. `../generations.jsonl`
> has every request below with its inputs' checksums.

Work folder: this folder (W). Nothing here is in the repository. Goal (Roger: "至少有两个动作变化，不卡能动"): short drawn
sequences of the child at 12 frames a second, each a seamless loop, in which the figure visibly changes action within a glance
on the Home Screen widget. Same method as the two animation-loops lanes (`../loops/NOTES.md`, `../loops2/NOTES.md`, committed as
`tools/widget-bake/drawn-frames/NOTES.md` and `NOTES-loops2.md`): Google Veo 3.1 image-to-video on Replicate with a first AND a
last frame on the flat blue key, matte with `wt-frames/tools/figure-frames/ingest/matte.py --background blue`, place on one canvas
at 0.48 px a figure unit.

## Result

| Sequence | Frames | Seconds | Canvas | originPx | Median step | Max step | Seam (step, its 6 neighbours' median) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| walkStopStretch (A) | 120 | 10.0 | 399 x 741 | [162, 729] | 10.15 | 16.27 | 119 -> 0: 9.19 (11.81) |
| tiredYawn (B) | 72 | 6.0 | 341 x 625 | [164, 615] | 0.74 | 10.76 | 71 -> 0: 0.64 (0.60) |
| seatedStretch (C) | 68 | 5.67 | 554 x 523 | [362, 514] | 4.80 | 15.22 | 67 -> 0: 1.22 (1.63) |

pxPerUnit 0.48 and fps 12 for all. originPx is figure space's origin (the ground point under the standing hip; one figure unit =
one PSD pixel), as in `drawn-figure.json` and `loops.json`. Steps: mean absolute difference of premultiplied RGBA, 0-255 levels,
over the canvas, between neighbouring frames (the earlier lanes' measure). `sequences.json` has every segment, join and cut.

### A, walkStopStretch: what it shows

| Frames | Seconds | Segment | Source |
| --- | --- | --- | --- |
| 0-19 | 0.0-1.6 | walk | walk-v2 (the clip the delivered walk loop came from) source frames 15, 17 .. 33, 8, 10 .. 26: real frames, no in-betweens |
| 20-52 | 1.7-4.4 | walk, slow down, stop, stand | stop-v2 frames 0..64 every 2nd. Veo walks on from walk-v2 frame 28 (its first frame) for 1.8 s, then a last, slower step: the back foot lifts, swings forward with the knee bent and sets down beside the front foot (frames 43-49, 3.6-4.1 s); the arms settle and the scarf drops to hang (to frame 50); standing hold 50-52 |
| 53-89 | 4.4-7.5 | stretch | stretch-v1 frames 0..36 and 50..84 every 2nd: both arms go up in front and over the head (frames 55-64), eyes shut, smiling, chin up; held (64-74, 0.9 s; the clip's hold of 1.2 s shortened by cutting 36 -> 50 inside the still hold); arms come down (75-87); stands (88-89) |
| 90-119 | 7.5-10.0 | start walking, walk | start-v1 frames 0..44 and 75..87 every 2nd: from the standing pose she leans, lifts her foot and takes her first step (frames 91-97, 7.6-8.1 s), walks; one gait cycle of the clip skipped (44 -> 75); start-v1 frames 87 and 88 match walk-v2 frames 13 and 14 (2.4 and 0.6 levels at quarter size, the frames round them too), so frame 0 (walk-v2 15) follows |

So: walking 0-3.5 s, stopping 3.5-4.1 s, standing 4.1-4.6 s, stretching 4.6-7.4 s, starting 7.5-8.1 s, walking to 10 s.

Joins and cuts (step, then the median of the 6 steps round it):

| Where | Step | Neighbours' median | Neighbours' max |
| --- | --- | --- | --- |
| 19 -> 20 walk-v2 26 -> stop-v2 0 (= walk-v2 28 as Veo's first frame) | 9.61 | 14.25 | 15.94 |
| 52 -> 53 stop-v2 64 (standing) -> stretch-v1 0 (standing) | 0.89 | 3.07 | 8.10 |
| 71 -> 72 stretch-v1 36 -> 50 (inside the overhead hold) | 0.20 | 0.08 | 2.21 |
| 89 -> 90 stretch-v1 84 (standing) -> start-v1 0 (standing) | 0.95 | 2.66 | 5.22 |
| 112 -> 113 start-v1 44 -> 75 (one gait cycle skipped) | 8.86 | 15.03 | |
| 119 -> 0 (loop seam) start-v1 87 -> walk-v2 15 | 9.19 | 11.81 | 12.96 |

Every join is at or below the steps round it. The two standing joins (0.9 levels) are bigger than the standing hold's own steps
(0.1-0.3) but far below a normal step: they are two Veo renderings of the same drawing, placed by the same origin.

### B, tiredYawn: what it shows

| Frames | Seconds | Segment | Source |
| --- | --- | --- | --- |
| 0-50 | 0.0-4.25 | yawn | yawn-v2 frames 0..100 every 2nd: stands (0-1); the near hand rises, the elbow bent, to the mouth while the head tips far back, the eyes shut and the mouth opens wide (2-16, 0.2-1.4 s); holds the yawn (17-30, 1.2 s); the hand goes down and the head comes level (31-40); stands (41-50) |
| 51-71 | 4.25-6.0 | breath-sway | lane 1's stand-v2 clip (`../loops/clips/stand-v2.mp4`, Veo 3.1, the delivered stand loop's source), source frames 0..9 and back, one source frame per output frame (held twice at the turn): the scarf's hanging end drifts out and back. Cross-fades (50 %) at both ends: from yawn-v2 frame 102 in, into yawn-v2 frame 0 out |

stand-v2 lies in its own 720 x 1280 frame 82 px to the right and 25 px higher than the yawn clip (lane 1's key placement); its
frame 0 was registered on yawn-v2's frame 0 by ECC (residual 0.60 levels at video size) and placed by that.

| Where | Step | Neighbours |
| --- | --- | --- |
| 50 -> 51 yawn-v2 100 -> (yawn-v2 102 + stand-v2 0) / 2 | 0.94 | 0.44-1.05 |
| 71 -> 0 (loop seam) (stand-v2 0 + yawn-v2 0) / 2 -> yawn-v2 0 | 0.64 | 0.55-0.63 |

### C, seatedStretch: what it shows (asked for after A and B, if time allowed)

| Frames | Seconds | Source |
| --- | --- | --- |
| 0-67 | 0.0-5.67 | seated-v2 frames 0..134 every 2nd (Veo 3.1, 16:9, first = last = the seated still): sits as drawn (0-2); sits up, lifts the far hand off the ground, arms open wide forwards and backwards (her chest turning a little to us, 3-11, to 0.9 s), on up through a V to straight over her head, eyes shut, smiling (12-21, to 1.8 s); holds (22-29, 0.7 s); back down through the V and the wide arms (30-44, to 3.7 s); leans back onto her far hand, near hand to the knee (45-47); settles while the scarf ripples (48-67) |

The seated still was placed at 0.62 px a unit (not 0.72) with its origin at (660, 700) in a 1280 x 720 frame
(`prep/seated-low-key.jpg`, `tools/prep_c.py`) so arms raised over her head stay inside Veo's frame; the plan scales by 0.48 /
0.62. Hips, legs and feet stay where they are: the lower legs, registered by ECC on frames 0 to 143, move under 1.3 px
(video) throughout, so the first frame's origin is used for every frame. Veo's last frame drifts away again (7.4 levels from
its input; the scarf and the hand), but its frame 136 is the nearest to frame 0 in the settled tail (0.45 levels, half
size), so the sequence stops at 134 and closes 134 -> 0 as if 134 -> 136. Hence 68 frames (5.67 s), not 72.

Seam 67 -> 0: 1.22 levels against neighbours 0.32-3.55 (median 1.63). Ground: lowest paint on rows 512-514, origin 514. No paint
on the canvas edge. Colour against drawn-seated.png: coat 43.7, 0.456 against 43.4, 0.450; scarf 2.6, 0.764 against 2.6, 0.756;
trousers 17.4 against 17.8; skin 32.1 against 34.5 (skin spread 2.0 deg: the hands and face change size and light as the arms
move).

Look at: while the arms are out wide (frames 9-12 and 39-42) the chest turns a little towards us and the far arm points back
past the scarf, which is mostly hidden behind it for those frames.

## Method

1. **One coordinate system** (`tools/seqlib.py`, `tools/prep.py`). Every Veo input is 720 x 1280 (9:16) at 0.72 px a figure
   unit, walk-v2's frame and scale, so a clip's frames map to the canvas exactly as the walk loop's do. The delivered walk loop
   maps a raw walk-v2 frame t by canvas = (raw + (dx(t), -24.54)) x 2/3 + offset with dx(t) = -1.889 - 0.0741 (t - 8)
   (`build.json` of the walk loop, recomputed: the still's face front 492.0, the cycle's mean 493.89, drift 2 px over 27 frames).
   So figure space's origin lies in raw walk-v2 frame t at (318.089 + 0.0741 (t - 8), 1125.5): the hip at the walk's mean hip,
   the ground at the near foot's planted row. The standing still (its 2K matte `../bake/matte/standing.png`, 0.9375 px a unit,
   origin x 1020.8, ground below its lowest row) is placed with its origin on that point, so walking and standing share hip and
   ground. Inputs (`prep/`): `walk28`, `walk14` (walk-v2 frames 28 and 14, matte on the key), `stand-at28`, `stand-at14`, `stand`
   (the still at those origins), `stand-low` (the still with the ground at row 1230, for head room above raised arms).
2. **Clips** (`tools/gen.py`): Veo 3.1 (`google/veo-3.1`), image-to-video, `image` and `last_frame`, 720p 9:16, 4 s (yawns and
   the seated clip 6 s; the seated clip 16:9),
   no audio, seeds 23 and 7. Prompts and negative prompts in `clips/<clip>.request.json` and `tools/gen.py`. One prediction at
   a time until the coordinator allowed three.
3. **Matte** (`tools/extract.py`, the first lane's): every frame through matte.py `--background blue`.
4. **Register** (`tools/reg.py`): the clip's first and last frames on their inputs by ECC (translation, alpha). All first frames
   landed within 0.08 px; the last frames within 0.06 px (stop), 0.9 px (stretch-v1, which moves a little at its very end) and
   0.7 px (yawn-v2). start-v1 did not land on its last input at all (it reaches walk-v2 frame 14's pose at its frame 88 and walks
   on), so its origin is the first frame's throughout; so are stretch-v1's and yawn-v2's (feet planted).
5. **Join walks** (`tools/match.py`): a clip's own walk against the walk-v2 cycle, pose and the frames 2 before and after,
   both at the origin, quarter size. start-v1 frame 88 = walk-v2 14 (0.64 levels; frame 87 = walk-v2 13, 2.38): that is where the
   clip hands over to walk-v2. stop-v2's walk drifts from walk-v2 after its first frames (it walks slightly faster), so it is used
   from its first frame (walk-v2 28 itself). start-v1's walk repeats every 29 frames: 44 and 73 differ by 3.5 levels (half
   size) against a 2-frame step of about 11; cutting 44 -> 75 removes one cycle so more of the walk is walk-v2's.
6. **12 fps**: every other Veo frame (24 fps), and walk-v2's real frames 2 apart: the native pace everywhere (walk-v2's cycle is
   27 frames = 13.5 output frames, so the walk runs over two cycles' phases without in-betweens). No optical-flow in-betweens in
   A or B; B's two cross-fades blend two near-equal standing pictures.
7. **Assemble** (`tools/assemble.py`, plans in `plans/`, written by `tools/plan_a.py`, `tools/plan_b.py`): each frame moved so its
   origin lands on the canvas origin, scaled 2/3 (Gaussian pre-blur 0.25 px, cubic), key spill removed (no colour bluer than
   max(red, green)), detached specks under 40 px removed (the first lane's cleanup). Canvas = union of all frames' paint plus
   8 px, origin on whole pixels.
8. **Previews and checks** (`tools/preview.py`, `tools/colours.py`): `preview/<seq>.mp4` (12 fps, looped; phone size = a 170 pt
   tile at 3x, the figure at 0.157 px a unit as the widget bake draws it, on the widget's sky and on white; then enlarged at the
   frames' 0.48 px a unit on the sky and on white), `preview/<seq>-sheet.png`, `-checks.json`, `-colours.json`.

## Checks

- **Ground**: A's standing frames have their lowest paint 1 px above originPx y (row 728 of 729); walk frames from 2 px below to
  20 px above (the delivered walk loop's own range: the far foot is drawn higher for depth, and walk-v2 has a short float at its
  frames 20-22). B: row 614 in every frame (origin 615).
- **Canvas edge**: no paint on any edge (alpha max 0) in either sequence; A's raised hands reach 8 px from the top.
- **Colour** (median hue deg, saturation of the opaque pixels by region; `preview/<seq>-colours.json`):

| Region | drawn-standing | drawn-walking | A (all frames) | B (all frames) |
| --- | --- | --- | --- | --- |
| coat | 42.8, 0.598 | 43.2, 0.592 | 44.2, 0.609 | 43.7, 0.600 |
| scarf | -3.4, 0.621 | -2.1, 0.674 | -0.8, 0.663 | -2.4, 0.622 |
| trousers | 10.4, 0.475 | 12.5, 0.468 | 12.4, 0.508 | 10.7, 0.484 |
| skin | 31.3, 0.274 | 30.7, 0.176 | 32.7, 0.238 | 32.2, 0.274 |

  No colour correction applied. Frame-to-frame spread of the coat hue under 0.8 deg; the scarf hue's spread (4 deg in A) comes
  with the scarf's pose changes at the stop and the start.
- **Mattes**: looked at on a dark backdrop at full size: no blue fringe, no holes (the open mouth in the yawn is red-brown).
- **Anatomy**: looked at on every frame's sheet: two arms, two legs, no extra or merged hands, knees bend in every step,
  the face hers (Veo keeps the illustrator's profile; the eye closes in the stretch, the yawn and a blink as she stops).

## Look at

- **A's stretch** raises both arms in front with straight elbows to over the head (a front raise), and while they are up the
  near arm covers part of her face. It reads at widget size as "arms up". If Roger wants a bent-elbow stretch, stretch-v2 was
  made for that (see below).
- **A's walk is partly Veo's own walking** (the stop and start clips walk 1.8 s and 1.2 s before and after the walk-v2 part):
  the gait is the same kind (opposite arm and leg, heel strike) but not the same drawings; the step size is a little larger
  (steps 12-16 against walk-v2's 9-15).
- **The stop** happens over about 0.6 s with one real step; the scarf drops from streaming to hanging in about 0.4 s, quicker
  than cloth would.
- **B's yawn**: the hand comes up with the forearm forward before the elbow folds to the mouth, then the same way down.
- **B's hold** of the yawn is still for 1.2 s; the sway at the end is small (as asked).

## Rejected

| Clip | Why |
| --- | --- |
| stop-v1 (Veo 3.1, seed 23) | walks 1.9 s at full pace, then morphs into the standing pose in about 4 frames: the back foot glides along the ground instead of stepping, the scarf snaps down. No slowing |
| yawn-v1 (seed 23) | the hand reaches straight forward, palm up, before going to the mouth; after the yawn a gust blows the scarf out sideways for 2 s (Veo's habit with standing clips, as lane 1 found) |
| stretch-v2 (seed 7, "elbows bend as the hands pass the face") | Veo made the same straight-arm front raise as stretch-v1; no gain, so A keeps stretch-v1 |
| seated-v1 (seed 23) | the prediction failed at Replicate (E6802, internal error; not billed). seated-v2 is the same request with seed 7 |

## Rebuild

```sh
V=../loops/.venv/bin/python   # numpy, pillow, opencv-python-headless, scipy
$V -I tools/prep.py 28 14
$V -I tools/gen.py stop-v2   # and stretch-v1, start-v1, yawn-v2 (ledger.md); each then:
$V -I tools/extract.py CLIP && $V -I tools/look.py CLIP --every 2
$V -I tools/reg.py stop-v2 walk28 stand-at28; $V -I tools/reg.py stretch-v1 stand-low stand-low
$V -I tools/reg.py start-v1 stand-at14 walk14; $V -I tools/reg.py yawn-v2 stand stand
$V -I tools/match.py start-v1 318.533 1125.5 14 93          # the hand-over to walk-v2
$V -I tools/plan_a.py && $V -I tools/assemble.py plans/walkStopStretch.json && $V -I tools/preview.py walkStopStretch
$V -I tools/plan_b.py && $V -I tools/assemble.py plans/tiredYawn.json && $V -I tools/preview.py tiredYawn --repeat 4
$V -I tools/colours.py walkStopStretch; $V -I tools/colours.py tiredYawn drawn-standing.png drawn-standing-yawn.png
$V -I tools/prep_c.py && $V -I tools/gen.py seated-v2 '{"seed": 7}' && $V -I tools/extract.py seated-v2
$V -I tools/reg.py seated-v2 seated-low seated-low
$V -I tools/plan_c.py && $V -I tools/assemble.py plans/seatedStretch.json && $V -I tools/preview.py seatedStretch --repeat 4
$V -I tools/colours.py seatedStretch drawn-seated.png
$V -I tools/write_sequences.py walkStopStretch tiredYawn seatedStretch
```

## Spend

$7.60 of the budget ($20, raised to $40 by the coordinator during the run; `ledger.md`): eight Veo 3.1 clips at $0.20 a second
(five of 4 s, three of 6 s; 38 s in all), plus one failed request (seated-v1), not billed. Delivered from stop-v2, stretch-v1, start-v1 (A), yawn-v2 (B, with
lane 1's stand-v2), seated-v2 (C). Two requests were refused with 402 "insufficient credit" after Roger's top-up, before it
reached the API; nothing ran or was billed for them.

## Files

- `walkStopStretch/`, `tiredYawn/`, `seatedStretch/`: frame-000.png .. (RGBA, one canvas each) and build.json (every frame's source,
  segments, cuts, clip origins).
- `sequences.json`: per sequence frames, fps, seconds, canvas, pxPerUnit, originPx, segments (frame ranges and sources), cuts,
  checks (median and max step, seam and joins with their neighbours), clip origins.
- `preview/<seq>.mp4`, `preview/<seq>-sheet.png`, `preview/<seq>-checks.json`, `preview/<seq>-colours.json`.
- `clips/` (clips with request and result JSON), `work/<clip>/` (decoded frames, mattes, sheets, strips, motion, registration,
  walk matches), `prep/` (Veo inputs), `plans/` (the assembly plans), `tools/`.
