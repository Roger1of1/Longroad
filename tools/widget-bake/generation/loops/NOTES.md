# Animation loops lane: notes (18 November 2026)

> Since 20 November 2026 the scripts run from the repository: W is `--work DIR`'s `loops/` folder, every command below takes
> `--work DIR`, and the steps several lanes shared (`extract.py`, `preview.py`, `colours.py`, `look.py`, `build_loop.py`) are in
> `../lib/` and take `--lane loops` too. The commands are kept as they ran; today's are in `../RERUN.md`. `../generations.jsonl`
> has every request below with its inputs' checksums.

Work folder: this folder (W). Nothing here is in the repository. Tools in `tools/`, clips in `clips/`, working frames in
`work/<clip>/` (raw decoded frames, mattes, measurements, contact sheets), trials in `scratch/`.

## Inputs

`tools/prep.py` puts each drawing at high resolution on the flat blue key (8, 60, 250), 0.72 px a figure unit, on a 960 x 1280
(3:4) canvas, ground at 86 % of the height (`prep/<name>-key.jpg`, `prep/prep.json`):

- walk: the illustrator's 20 original parts composed at 1 px a unit in her layer order, colour brought to the shipped
  `drawn-walking.png` with `brighten_walk.py`'s transform (checked: the mean colour of the scaled result equals the shipped
  still's to 0.1 level). For Veo (9:16 only) the 3:4 canvas was cropped to its centre 720 x 1280 (`prep/walk-key916.jpg`),
  same scale.
- stand: `bake/matte/standing.png` (the Seedream 2K matte the shipped still was scaled from; colour equal to the shipped one).

## walk (delivered)

**Model:** Google Veo 3.1 (Replicate `google/veo-3.1`), image-to-video, 720p 9:16, 4 s, seed 23, no audio. Prediction
`394g3s2xm1rmw0d1xk3a5fn4b4`, clip `clips/walk-v2.mp4` (720 x 1280, 24 fps, 96 frames). Prompt and negative prompt: below.

**Chosen cycle:** source frames 8 to 35 (27 frames = 1.125 s, one full gait cycle: two steps). The clip is almost exactly
periodic at 27 frames: frame 35 differs from frame 8 by 0.87 levels (mean absolute difference of premultiplied RGBA, 1/4 size),
against a median neighbouring-frame step of 4.9. Played as one second, the cadence is 120 steps a minute (an ordinary child's
walk; the clip's own pace is 107).

**Resampling 27 to 30 frames:** output frame k shows time 8 + 0.9 k. Each frame is ONE source frame (the nearer one) moved to
that time by its own optical flow (OpenCV DIS, medium preset), the flow smoothed with an alpha-weighted Gaussian of 16 video px
so nothing tears where the legs cross; the largest move is half a source frame. Blending two warped neighbours (the usual
in-between) was tried first and left double feet and ghost legs at the passing pose, so it was dropped; so was "27 real
frames plus 3 in-betweens", which gave three visible hitches.

**Placement:** scale 0.48 / 0.72 (Veo kept the input's scale: the coat's area in a contact pose matches the still's within
0.5 %). No per-frame snap to the lowest pixel: Veo draws the far foot planted about 19 video px (12 output px, 25 figure
units) higher than the near foot, the illustrator's own depth convention (her still has the far foot 11 px up), and snapping to
the lowest pixel would have made her limp. Instead the near foot's planted level (source row 1125.5, constant to 1 px over the
clip) sits on the ground line, originPx y. Horizontal: the face's front edge drifts 0.07 px a frame in the clip; that drift is
removed over the cycle and the cycle's mean face front is put where the still's is, so the still's hip lands on originPx x.
Afterwards: no colour may be bluer than max(red, green) (key spill in motion-blurred edges), and detached specks under 40 px
are removed.

**Result:** `walk/frame-00.png` .. `frame-29.png`, RGBA, 348 x 599, originPx [158, 590], pxPerUnit 0.48.

| Check | Result |
| --- | --- |
| Seam | step 29 -> 0: 7.8 levels; median neighbouring step 9.3, largest 13.3 (seam / median 0.84): the seam is an ordinary step |
| Colour vs `drawn-walking.png` | coat hue 44.2 vs 43.2 deg, saturation 0.60 vs 0.59, value 0.99 vs 1.00; scarf 357.7 vs 357.9 deg, 0.69 vs 0.67; trousers 13.6 vs 12.5 deg; skin 31.6 vs 30.7 deg. Frame-to-frame spread of these medians under 0.4 deg and 0.012: no colour flicker. No correction applied |
| Gait | opposite arm and leg on both steps (checked on the overlap of the near limbs: step 1 near leg back / near arm forward, step 2 near leg forward / near arm back), heel strike, rolling foot, passing pose with the swing knee bent, head bob about 13 video px (top of the head highest at passing) |
| Planted foot | near foot on the ground line in frames 24-29 and 0-6; it moves back at 17.0 px a frame (the treadmill) within about 3 px of a straight line. The far foot's stance (frames 9-19) slides up to about +5 / -8 px against that line, and between frames 20-22 no foot touches its plant level (a 2-frame float of 7 px) |
| Size | top of the head 573-582 px above the ground line (lowest in the contact poses, highest at passing: a 9 px bob); the still, a contact pose, is 561 px: Veo's legs are about 2 % longer |

**Look at:** frame 16 (and a little 17): the swinging foot passing the standing one is motion-blurred in Veo's own frames (source
22-23); at widget size it reads as a blur, but it is the softest frame. The far foot stands 12 px above the ground line during
its own step (depth, as in the still); on a hillside it should read as the foot behind, but say if it looks like floating.
Veo's scarf is a broad, flowing streamer with a rippling tip, less finely detailed than Seedance's.

### Rejected walk clips

| Clip | Model, seed | Why rejected |
| --- | --- | --- |
| walk-a | Seedance 2.0, seed 11, 3:4 720p 5 s | Gait good (arms alternate correctly, the best likeness and scarf), but the motion is drawn "on twos and threes": only 66 distinct pictures in 121 frames, held 1-3 frames irregularly (about 15 poses a second), and the hold lengths do not follow the motion. Making 30 poses from it meant flow in-betweens over large jumps: double feet and ghost hands (`work/walk-a/ib-test.jpg`) |
| walk-b | Seedance 2.0, seed 23, same prompt plus "no held frames" | Worse: on threes (69 of 120 steps are holds, 15 distinct pictures a cycle); face drifted |
| walk-k1 | Kling 2.5 Turbo Pro, 5 s | Also on twos (every other frame repeated), and off-model: longer body, generic face, a high back-kick at the passing |
| walk-v1 | Veo 3.1, seed 11 | Smooth, but the near arm swings forward at BOTH steps (arm swing at step frequency, so one step has the same arm and leg forward) |
| walk-v3 | Veo 3.1, seed 37 | Smooth, cycle 26 frames, but a crouched, bouncy walk; not examined further once v2 passed |

The earlier bake-off clips measured the same way: Seedance 2.0 and 2.5 hold about half their frames, Veo 3.1 none, Kling
13 % (`tools/holds.py`). For this painted style only Veo gave true 24 fps motion.

### Prompt (walk-v2)

> A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, walking in place on a plain flat blue background, as if on a treadmill: she keeps walking steadily but stays in the same spot in the centre of the frame and never moves forward. A natural, relaxed everyday walk at an easy pace with an even rhythm, like a real child strolling: the heel touches down first and the foot rolls to the toe, the legs pass each other under the body with the knees softly bent, the body rises a little over the standing leg and dips a little at each heel strike. Her arms swing in opposition to her legs, once per stride: when her near leg steps forward, her near arm swings back behind her hip and her far arm swings forward; on the next step her far leg steps forward, her near arm swings forward in front of her body and her far arm swings back. Loose, relaxed arms and open hands. Not marching, not stiff, not running. Smooth, continuous motion. The long tail of the red scarf trails behind her and ripples and flutters softly with every step. Keep exactly the same character as the first frame in every frame: the same face in profile, the open black eye, the calm expression, the short brown hair, the red scarf, the yellow coat, the brown trousers, the grey shoes, the thin brown outline and the soft watercolour washes, in the same colours. She stays in strict profile facing right the whole time and never turns towards the camera. Locked-off camera: no zoom, no pan, no cut, the framing never changes. No ground, no shadow, no other objects, no text.

Negative prompt: walking forward across the frame, leaving the frame, camera movement, zoom, pan, turning towards the camera,
running, jogging, marching, stiff legs, same arm and leg forward, extra limbs, deformed hands, ground, floor, shadow,
background objects, text, choppy motion, held frames, low frame rate.

### Rebuild

```sh
V=.venv/bin/python   # numpy, pillow, opencv-python-headless, scipy (scratch venv in this folder)
$V -I tools/extract.py walk-v2                  # frames + matte (matte.py --background blue)
$V -I tools/measure.py walk-v2 --nmin 20 --nmax 44
$V -I tools/build_walk.py walk walk-v2 --start 8 --length 27 --no-snap --ground-src 1125.5 --warp-nearest --flow-sigma 16
$V -I tools/preview.py walk && $V -I tools/write_loops.py walk
```

## stand (delivered, 1 second)

**Model:** Veo 3.1, image-to-video with the standing drawing as both first and last frame, 720p 9:16, 4 s, seed 23, no audio.
Prediction `z1fs9nnkwsrmr0d1xkbvs5aj8c`, clip `clips/stand-v2.mp4` (720 x 1280, 24 fps, all frames distinct).

**Why not a plain cycle:** every stand clip blew the scarf far harder than a light breeze, whatever the prompt said: the tail
swings from hanging to horizontal and back, and Veo also shut her eye for about 0.3 s. Nor does any clip hold a seamless
1-second cycle: in stand-v2 the best 24-frame pair differs by 1.56 levels, five times a neighbouring step of about 0.3, and
the 48-frame (2 s) pair by 1.75. **What was done instead:** the clip's first quarter second only, source frames 0-6, where the
scarf's lower end drifts gently out from the back and its tip curls, is played out and back on an eased (cosine) timing:
output frame k shows source time 6 x (1 - cos(2 pi k / 30)) / 2. The sway peaks at frame 15. It slows to rest at both turns,
so the loop is seamless by construction, and frame 0 is the drawing itself. Each frame is the nearer source frame warped by
its smoothed flow (sigma 6 px), as for the walk. No breath is visible: a breath every second would read as panting, and
the breath Veo drew is not visible at this size. **This is a 1-second loop, not 2 seconds**, because the eased sway is natural at that rate.
The same command with `--frames 60` gives a slower 2-second sway, if Roger finds this one quick.

**Result:** `stand/frame-00.png` .. `frame-29.png`, RGBA, 220 x 616, originPx [149, 607], pxPerUnit 0.48. Seam step 29 -> 0:
0.06 levels (the rest pose); median step 0.49, largest 0.77. The feet do not move: the ground row is 607 in every frame. Colour
vs `drawn-standing.png`: coat 43.5 vs 42.8 deg, saturation 0.60 vs 0.60; scarf -0.5 vs -1.0 deg, 0.62 vs 0.62, value 0.79 vs
0.77; trousers and skin within 0.6 deg. No correction applied. Head 598 px above the ground line (still: 599).

**Look at:** whether the sway reads as a breeze or as too regular, a pendulum. Only the scarf moves: no breath, no hair.

### Rejected stand clips

| Clip | Model, seed | Why rejected |
| --- | --- | --- |
| stand-v1 | Veo 3.1, seed 11, first = last frame | The scarf swings from hanging to horizontal twice in 4 s (a gusty wind, not a breeze); a blink; drawn on twos (every other frame repeated); no 1 s cycle (best 24-frame seam 2.15 against steps of about 0.45 to 1.2) |
| stand-s1 | Seedance 2.0, seed 11, first = last frame | Exactly periodic at 1 s, but the scarf whirls out and wraps round the FRONT of the body every second, and it is drawn on threes (8 pictures a second) |
| stand-v2 as a plain cycle | Veo 3.1, seed 23 | Same over-strong swing and a slow blink (frames 17-23); no seamless 1 s or 2 s cycle. Its frames 0-6 are what the delivered loop uses |

### Prompt (stand-v2)

> A small child painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, standing still, calm and relaxed on a plain flat blue background. A very light breeze: the long tail of the red scarf keeps hanging down behind her back, and only its loose lower end sways gently back and forth a little, slowly and evenly, with a soft ripple; it never lifts up or blows out sideways. She breathes slowly and calmly: her shoulders and chest rise and fall very slightly, once every two seconds. Everything else stays still: no gesture, no step, the feet planted, the arms hanging relaxed at her sides, the head still and level, the eye open; she does not blink, does not talk. Gentle, quiet, continuous motion. Keep exactly the same character as the first frame in every frame: the same face in profile, the open black eye, the calm expression, the short brown hair, the red scarf, the yellow coat, the brown trousers, the grey shoes, the thin brown outline and the soft watercolour washes, in the same colours. She stays in strict profile facing right the whole time and never turns towards the camera. Locked-off camera: no zoom, no pan, no cut, the framing never changes. No ground, no shadow, no other objects, no text.

Negative prompt: walking, stepping, turning, turning towards the camera, waving, gesture, talking, blinking, camera movement,
zoom, pan, extra limbs, deformed hands, ground, floor, shadow, background objects, text, closing eyes, strong wind, scarf
blowing up, scarf flying horizontally.

```sh
$V -I tools/extract.py stand-v2
$V -I tools/build_walk.py stand stand-v2 --still stand --start 0 --length 6 --no-snap --warp-nearest --flow-sigma 6 --pingpong
$V -I tools/preview.py stand && $V -I tools/write_loops.py walk stand
```

## seated

Not made (dropped by the owner's update: walk first, stand second, no seated).

## Spend

$6.87 of $20 (`ledger.md`): Seedance 2.0 $2.52 (14 s), Kling 2.5 $0.35 (5 s), Veo 3.1 $4.00 (20 s). Nine clips, all
succeeded, run one at a time.

## Files

- `walk/`, `stand/`: the frames (`build.json` beside them: the exact sampling, offsets and measurements).
- `loops.json`: frame count, fps, canvas, pxPerUnit, originPx, still, source clip and cycle, seam numbers.
- `preview/<loop>.mp4`: 6 loops, widget sky gradient | white, 30 fps; `preview/<loop>-sheet.png`: all frames on the sky with
  the ground line and the origin's vertical; `preview/<loop>-checks.json`: steps, seam, ground rows.
- `clips/`: every generated clip with its request and result JSON; `work/<clip>/`: decoded frames, mattes, measurements,
  contact sheets; `scratch/`: trial builds (the ghosting and tearing comparisons).
