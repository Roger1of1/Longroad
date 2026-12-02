> Copied verbatim into the repository on 18 November 2026 (night) as the record of the frames beside it (`standYawn/`, `seated/`,
> `seatedYawn/`, `knees/` and their entries in `loops.json`), the input of `tools/widget-bake/bake.sh --drawn
> tools/widget-bake/drawn-frames`. The folders and tools it names (W, `tools/`, `clips/`, `work/`, `prep/`, `preview/`) are the
> second animation-loops lane's work folder outside the repository; only the delivered frames came in. Its last "Look at" item
> (the bake and WidgetCore knew only `walk` and `stand`) is done: both know all six names since the same night.

# Animation loops lane 2: notes (18 November 2026)

Work folder: this folder (W). Nothing here is in the repository. Four more one-second loops (30 frames, 30 fps, transparent
PNG) for the drawn-figure prototype widget, one per remaining still in `Widget/DrawnFigure/`: `standYawn`, `seated`,
`seatedYawn`, `knees`. Same method as the first lane's `stand` (`../loops/NOTES.md`, committed as
`tools/widget-bake/drawn-frames/NOTES.md`), with three additions: blended in-betweens, the feet and seat pinned, and every
frame anchored on the still so frame 0 is the shipped still exactly. All four are Veo 3.1; no procedural fallback was needed.

## Result

| Loop | Canvas | originPx | Still at (px) | Seam 29 -> 0 | Median step | Max step | Seam / median |
| --- | --- | --- | --- | --- | --- | --- | --- |
| standYawn | 262 x 620 | [137.22, 610.67] | [17, 6] | 0.117 | 0.707 | 1.051 | 0.165 |
| seated | 494 x 414 | [302.87, 404.85] | [27, 6] | 0.045 | 0.269 | 0.4 | 0.167 |
| seatedYawn | 486 x 420 | [289.28, 410.99] | [17, 6] | 0.105 | 0.597 | 0.833 | 0.176 |
| knees | 344 x 361 | [137.78, 351.6] | [15, 6] | 0.109 | 0.64 | 0.966 | 0.17 |

pxPerUnit 0.48 for all (the stills' scale). originPx is figure space's origin, as in drawn-figure.json; it has the same
fractional part as the still's originPx, so the still lies on the loop canvas at the whole-pixel offset "Still at"
(`stillOffsetPx` in loops.json): canvas pixel = still pixel + offset. Steps: mean absolute difference of premultiplied RGBA,
0-255 levels, over the canvas (`tools/preview.py`, as the first lane). Frame 0 equals the still to 0 levels (max) in all four.

| Loop | Still | Clip | Source frames used | What moves |
| --- | --- | --- | --- | --- |
| standYawn | drawn-standing-yawn.png | clips/standYawn-v1.mp4 | 0-4 (one picture per frame) | the scarf's hanging end drifts out and its tip turns; the yawn's in-breath lifts the chest, head and raised arm very slightly. Legs and feet still |
| seated | drawn-seated.png | clips/seated-v1.mp4 | 0, 2, 4, 6 (Veo drew it on twos: each picture held two frames, so keys every other frame) | the streaming scarf ripples; the head barely. Body, hands, hips, feet still |
| seatedYawn | drawn-seated-yawn.png | clips/seatedYawn-v1.mp4 | 0-5 | the scarf ripples and sinks a little; the upper body, head and hand rise slightly with the yawn's breath; the mouth stays open. Hips, legs, ground hand, feet still |
| knees | drawn-knees.png | clips/knees-v2.mp4 | 0-6 | the streaming scarf ripples and its tip curls; a very slight breath in the back. Head bowed and still, mouth closed, hands on knees, feet still |

How much moves at the peak (frame 15 against frame 0, pixels changing by more than a quarter, share of the figure's paint):
seated 4.0 %, stand (first lane) 8.8 %, seatedYawn 9.1 %, knees 9.2 %, standYawn 13.0 % (it was 17.8 % with source frames 0-6;
cut to 0-4 to stay nearer the stand loop's calm).

## Method

1. **Inputs** (`tools/verify_stills.py`, `tools/prep2.py`): each still's 2K matte in `../bake/matte/` (0.9375 px a unit, origin x
   1020.8; reproducing the shipped still from it with make_asset.py's maths gives it exactly for seated, seatedYawn and knees, and
   to 0.29 levels for standYawn) at 0.72 px a unit on the flat blue key (8, 60, 250), on a canvas exactly Veo's output size so
   Veo neither crops nor letterboxes: 720 x 1280 (9:16) for standYawn, ground at 86 %; 1280 x 720 (16:9) for the three low
   poses, ink box centred. `prep/<loop>-key.jpg`, `prep/prep.json`.
2. **Clips** (`tools/gen2.py`): Google Veo 3.1 on Replicate (`google/veo-3.1`), image-to-video with the key still as both first
   and last frame, 720p, 4 s, seed 23, no audio. Prompts and negative prompts are in `clips/<clip>.request.json`; in short:
   the same pose held, a light breeze in the scarf, a slow calm breath, nothing else moves; for the yawns "she holds the yawn",
   with "opening the eyes, lowering the hand, ending the yawn" in the negative prompt.
3. **Matte** (`tools/extract.py`, the first lane's): every frame through `wt-frames/tools/figure-frames/ingest/matte.py
   --background blue`.
4. **Loop** (`tools/build2.py`): the clip's first fifth of a second or so, played out and back on cosine timing: output frame k
   shows source time L x (1 - cos(2 pi k / 30)) / 2 (L = 4, 6, 5, 6 source frames). It slows to rest at both turns, so the loop
   is seamless by construction and starts and ends on the drawing; the motion peaks at frame 15. Veo's frame 0 is registered
   to the key still (ECC on alpha: shifts under 0.07 video px) and that shift applied to every frame. In-betweens: both
   neighbouring source frames warped to the time by bidirectional DIS optical flow (alpha-weighted Gaussian smoothing, 6 video
   px) and blended. The first lane's one-warped-picture rule (made against double feet in the walk) gave an uneven, jerky
   step profile here (steps 0.46, 1.02, 0.75, 0.87, 1.21 ...); with motion this small the blend shows no double edges (checked at
   3x on the scarf tip) and the steps rise and fall smoothly. Scaled 0.48 / 0.72 onto one canvas (every frame's paint plus 6
   px). Key spill (blue above max(red, green)) and specks under 40 px removed.
5. **Pin** (`--pin`): the lowest part of the figure (standYawn 28 % of its height: shins and feet; seated and seatedYawn 35 %:
   hips, legs, ground hand, feet; knees 20 %: shins and feet) is frame 0 in every frame, feathered over 10 px. The feet and seat
   cannot move or shimmer: the ground row (lowest alpha >= 0.5) is the same in all 30 frames of every loop, and the bottom band
   of frame 15 matches frame 0 to 0.004 or less.
6. **Anchor** (`tools/anchor.py`): Veo's frame 0 is its own re-encoding of the still: a little softer, its outline a little
   heavier with a faint dark matte fringe (mean 4.8-8.1 levels on the paint at 0.48 px a unit, 2.5-3.7 at the widget tile's
   scale). The correction C = still - Veo frame 0 is carried into every frame along the motion: warped by the optical flow
   from frame k to frame 0 and added, weighted by a confidence that falls to 0 where the flow does not track (mean confidence
   on the paint 0.85-0.96). So frame 0 is the shipped still exactly, and the still's line and colour travel with the motion;
   only the moving scarf tip keeps some of Veo's own look. The un-anchored frames are in `work/built/<loop>/`.

## Checks

| Loop | Coat hue, sat (still / frames) | Scarf hue, sat, value (still / frames) | Spread of the medians across frames | Lowest paint above origin |
| --- | --- | --- | --- | --- |
| standYawn | 43.8, 0.571 / 43.7, 0.570 | 4.1, 0.627, 0.729 / 4.1, 0.618, 0.747 | under 0.2 deg, 0.012 | 0.67 px (0.07 pt) |
| seated | 43.4, 0.450 / 43.3, 0.450 | 2.6, 0.756, 0.710 / 2.7, 0.758, 0.711 | under 0.1 deg, 0.002 | 0.85 px (0.09 pt) |
| seatedYawn | 42.1, 0.462 / 42.0, 0.459 | 4.4, 0.692, 0.675 / 3.9, 0.687, 0.677 | under 0.3 deg, 0.002 | 0.99 px (0.11 pt) |
| knees | 45.6, 0.429 / 45.5, 0.429 | 3.8, 0.782, 0.753 / 4.7, 0.779, 0.754 | under 0.5 deg, 0.004 | 1.6 px (0.17 pt) |

Trousers and skin within 0.4 deg of the still in all four. No colour correction applied; no flicker. No paint on any canvas
edge; one canvas size per loop. "Lowest paint above origin" is the same in every frame (pinned) and the same as the still's
(the bake's ground check allows -1.3 to +0.8 pt).

## Look at

- **standYawn** moves the most: with the scarf, the chest, head and raised fist rise a little each second (the yawn's
  in-breath). If it reads as busy, `--length 3` calms it.
- **seated** is the calmest (only the scarf ripples); Veo drew it on twos, so it rests on 4 source pictures (0, 2, 4, 6) and the
  flow in-betweens; look at the scarf tip, which changes shape (it forks slightly at the peak).
- **seatedYawn**: the open mouth narrows a little at the peak and widens again; the hand rises with the head.
- **knees**: Veo's first try (knees-v1, rejected) had her lift her head and pant; the delivered one (knees-v2) keeps the head
  bowed and the mouth shut; the scarf does nearly all the moving.
- All four are one second, as the stand loop; the same commands with `--frames 60` give two-second versions.
- The bake (`tools/widget-bake/drawn_bake.py`, `LOOPS`) and WidgetCore's `DrawnFigureLoopName`
  (`Sources/WidgetCore/DrawnFigureLoops.swift`) know only `walk` and `stand`; these four names need adding there (the bake
  otherwise leaves them out with a note).

## Rejected

| Clip | Why |
| --- | --- |
| knees-v1 (Veo 3.1, seed 23, prompt "catching her breath after running: her back and shoulders rise and fall") | From the second frame she lifts her head and opens her mouth (panting), about 7 levels of change in 2 frames: a new gesture. A trial loop from its frames 0-2 is in `scratch/` |

## Rebuild

```sh
V=../loops/.venv/bin/python   # numpy, pillow, opencv-python-headless, scipy
$V -I tools/verify_stills.py && $V -I tools/prep2.py
$V -I tools/gen2.py seated-v1      # and seatedYawn-v1, standYawn-v1, knees-v2 (one at a time; ledger.md)
$V -I tools/extract.py seated-v1   # each clip; tools/look.py CLIP for its sheet and motion
$V -I tools/build2.py standYawn standYawn-v1 --length 4 --pin 0.28 --flow-sigma 6 --blend
$V -I tools/build2.py seated seated-v1 --length 6 --step 2 --pin 0.35 --flow-sigma 6 --blend
$V -I tools/build2.py seatedYawn seatedYawn-v1 --length 5 --pin 0.35 --flow-sigma 6 --blend
$V -I tools/build2.py knees knees-v2 --length 6 --pin 0.2 --flow-sigma 6 --blend
rm -rf work/built   # anchor.py keeps the un-anchored build there and reads it from there
for l in standYawn seated seatedYawn knees; do $V -I tools/anchor.py $l && $V -I tools/preview.py $l; done
$V -I tools/write_loops2.py standYawn seated seatedYawn knees
```

## Spend

$4.00 of $12 (`ledger.md`): five Veo 3.1 clips of 4 s at $0.20/s, run one at a time, all succeeded.

## Files

- `standYawn/`, `seated/`, `seatedYawn/`, `knees/`: frame-00.png .. frame-29.png (RGBA) and build.json (sampling, keys, pin,
  registration, frame 0 against the still before and after anchoring, anchor confidences).
- `loops.json`: per loop frames, fps, seconds, canvas, pxPerUnit, originPx, still, stillOffsetPx, source, sourceClip,
  sourceCycle, seam, frame0VsStill.
- `preview/<loop>.mp4` (6 loops, widget sky | white, 30 fps), `preview/<loop>-sheet.png` (all frames on the sky, ground line and
  origin vertical), `preview/<loop>-checks.json`, `preview/<loop>-move15.png` (frame 0 | frame 15 | where it moves),
  `preview/<loop>-zoom.png` (un-anchored above, anchored below, 3x; knees, standYawn, seatedYawn).
- `clips/`: the clips with request and result JSON; `work/<clip>/`: decoded frames, mattes, sheets, motion; `prep/`: the key
  inputs; `scratch/`: the rejected knees-v1 trial.

## The scarf held still (2 December 2026, Seattle)

Roger, 1 December 2026, about 23:30: "你累了坐着或者是静态的时候，你的围巾是不会动的呀" (sitting tired or standing still, the
scarf would not move). In `stand` (the first lane's, `NOTES.md`), `standYawn`, `seated`, `seatedYawn` and `knees` the scarf's tail
swung as in a breeze; their frames are replaced in place (the widget's table and the code name these loops), nothing generated:

- the master is frame 0 (the shipped still itself in `standYawn`, `seated`, `seatedYawn` and `knees`; in `stand` the first
  lane's redrawing of it), and a zone round the scarf takes the master's pixels in every frame, carried by the torso's tracked
  motion: the identity in `stand`, `seated` and `knees`, whose neck never moves; a turn of up to 0.43° (`seatedYawn`) and 0.95°
  (`standYawn`), fading into the collar's own shift near the tail's root;
- every pixel outside the zone is byte-identical to the frames before (`git show 36e3e639:<path>`), frame 0 is unchanged, no
  new see-through holes, the breathing outside the zone untouched, the seam from frame 29 to 0 smooth; `seated` and `knees`
  keep the tail blown sideways as their stills draw it;
- tools, record and doubts: `../generation/ages/tools/scarf/` (`rebuild.sh` reproduces the frames byte for byte from the frames
  at `487c8450`), `../generation/ages/review/scarf-2026-12-02.md`, `../generation/ages/NOTES.md` ("The scarf held still in the
  still poses"); the grown-up's seat and stand had the same (`../drawn-ages/NOTES.md`).
