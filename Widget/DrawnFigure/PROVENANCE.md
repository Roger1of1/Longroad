# The drawn-figure prototype's drawings: where they come from

Not bundled: project.yml's widget target excludes this file in every configuration.

## What is installed now: the film of January 2027

The table `drawn-film.json` and its 33 fonts, 32.8 MB, which every build carries twice, in the widget and in the app: him (`LRFilm*-Regular.ttf`, the four shutters
among them) and the ground that goes back under him (`LRGround*-Regular.ttf`, one for each age and light). `tools/widget-bake/bake.sh --film` bakes them from the film of
`tools/widget-film`, holds what a phone reads out of them against it, and puts them here ([docs/handoffs/widget-film-fonts.md](../../docs/handoffs/widget-film-fonts.md)).

**His pictures**, 1,273 drawings out of 71 packs of `tools/widget-bake/`, each with a `build.json` that names its source:

- the loops and rests the app and the widget had before, and cuts of them, whose sources are told below: `drawn-frames/`, `drawn-ages/`, `drawn-sequences/`, and of
  `drawn-actions/` `child-stretch`, `middle-stop` and `middle-start`;
- the actions of 26 December 2026 and the looks at a finger, in `drawn-actions/`: those same pictures with a head, a hand or a big movement from 29 short clips of an image
  model. The models, the prompts, the ledger and the scripts are in `docs/specs/ui-mocks/living-actions-2026-12-26/`, the way it was done in
  [living-actions.md](../../docs/handoffs/living-actions.md). For the looks nothing was generated: they are put together from the same clips and pictures;
- what was made from all these since 1 January 2027, by tools and without a model: small acts, mended pictures and the child's run in the colours of his walk
  (`tools/widget-film`: `small_acts.py`, `old_answers.py`, `mends.py`, `run_colours.py`, `run_arms.py` and what these import; "Small acts made from the drawings" in living-actions.md).

The alpha is binary with the blue noise of 23 November 2026; the colours are a palette of 127 an age.

**The ground** is the path and the grass of the coast behind him (`Widget/Coast/`, by `tools/coast/bake.py`), closed into a strip that goes round (`tools/widget-film/strip.py`).

## What was installed before it, from 26 December 2026

The table `drawn-clips.json` and its fonts (`LRDrawnLife*-Regular.ttf`, in the end 244 of them, 29.85 MB; every build carried them twice, in the
widget and in the app; until 28 December 2026 Internal and Beta alone, D-UI-34): 102 clips of 1,830 pictures, baked by `tools/widget-bake/bake.sh --life --lids` under the pinned tools from
`tools/widget-bake/drawn-minutes/life.json` ([docs/handoffs/living-widget.md](../../docs/handoffs/living-widget.md)). Its pictures were

- frames the app and the widget had before, whose sources are told below: the loops and rests of `tools/widget-bake/drawn-frames/` and
  `drawn-ages/`, and three cuts of them in `drawn-actions/` (`child-stretch`, `middle-stop`, `middle-start`);
- the new actions and the looks at a finger, the other packs of `drawn-actions/`: those same frames with a head, a hand or a big movement
  from 29 short clips of an image model. Each pack's `build.json` names its clip; the models, the prompts, the ledger and the scripts are in
  `docs/specs/ui-mocks/living-actions-2026-12-26/`, the way it was done in [living-actions.md](../../docs/handoffs/living-actions.md). For the
  looks nothing was generated: they are put together from the same clips and frames.

The alpha was binary with the same blue noise; the colours were a palette of 255 an age.

**This and everything below is history**: the clips left the widget when the film came, the stills (`drawn-*.png`, `drawn-figure.json`), the table `drawn-loops.json` and the fonts it names
left the widget on 26 December 2026. The drawings themselves are the sources of what is installed now, so how each was made still
holds.

## The stills (17 November 2026)

The first paragraph below was the `provenance` field of `drawn-figure.json` until 17 November 2026.

| Drawing (`drawn-figure.json` key) | File | Made by |
| --- | --- | --- |
| standing | `drawn-standing.png` | AI (Seedream 5 Pro) |
| standingYawn | `drawn-standing-yawn.png` | AI (Seedream 5 Pro, from the standing drawing) |
| walking | `drawn-walking.png` | the illustrator, by hand: her original painting, not generated (colour brought to the others') |
| knees | `drawn-knees.png` | AI (Veo 3.1, face by Seedream 5 Pro) |
| seated | `drawn-seated.png` | AI (Seedance 2.0 frame, re-posed by Seedream 5 Pro) |
| seatedYawn | `drawn-seated-yawn.png` | AI (Seedream 5 Pro, from the re-posed seated drawing) |

Prototype drawings of the child (D-UI-21), 17 November 2026, generated on Replicate from the illustrator's originals (she agreed
to their use as the reference) and the rig's key poses: standing, Seedream 5 Pro (pose from the stand key, likeness from her
character sheet); knees, a Veo 3.1 first/last-frame in-between of the hips-back and land keys, its face repainted by Seedream 5
Pro; seated, a frame (2.6 s) of a Seedance 2.0 first/last-frame clip from the knees drawing to the land key. Matted from a blue
key with tools/figure-frames/ingest/matte.py; originPx is figure space's origin (the ground point under the standing hip;
FigureRig units, one PSD pixel) in each PNG's pixels, the ground taken at the lowest opaque row. seatedYawn: the seated drawing
with a yawn (the near hand over the mouth, the eye shut, the head tilted up) repainted by Seedream 5 Pro, the illustrator's
character sheet as the style reference.

walking (`drawn-walking.png`, 17 November 2026): **the illustrator's own hand-painted original, not generated.** Her child as
she painted it, mid-stride, side view, facing right: her 20 original parts (`examples/character-parts-lab/art/original/*.png`,
untouched, already with alpha) each at its box in `examples/character-parts-lab/art/parts.json` on her 2571 x 1668 PSD canvas,
in her layer order (`layerIndex`, bottom to top), as the character sheet of `tools/figure-frames/kit/make_kit.py` (branch
`claude/v3-figure-frames`) composes them, but on a transparent background instead of white (no matte). The composite's ink
covers PSD x 556–1198, y 288–1456. Scaled with Pillow 12.3.0's Lanczos (premultiplied alpha) on a grid where an image pixel is
exactly 0.48 PSD pixels' worth (`pxPerUnit` 0.48; a figure unit is one PSD pixel), then cropped so that every pixel with any
alpha is 6 px inside the edge: 326 x 577 px, its top-left corner at PSD (537.5, 270.833). `originPx` [133.68, 568.88]: x from
her `hip` landmark (`examples/character-parts-lab/art/landmarks.json`, PSD pixels: 816, as FigureRig's `FigureOrigin.drawnHip`),
y from her ground line, the bottom edge of the composite's lowest opaque row (row 1455, the near sole, so y 1456; her landmark
`heelN` is at the same y), each as (PSD − corner) × 0.48. The far foot is drawn toe-down behind, about 22 PSD px (11 image px)
above that line, as she painted it.

Revised the same day after the idle-action research (`reports/Idle animation for a glanceable pet.md` outside the repository;
its recommendations: hands on knees only after exercise, tired keeps the head up and yawns, every still must read as a one-colour
silhouette at about 60 pt) and Roger's notes:
- **standingYawn** (`drawn-standing-yawn.png`, new): the standing drawing repainted by Seedream 5 Pro (2K) with the illustrator's
  character sheet as the style reference: the near hand loosely in front of the open mouth, fingers curled, the elbow forward at
  chest height (a gap between arm and body), the head tipped back, the eye shut; at mouth height, so it never reads as a wave (a
  first try with the hand raised high did, and was dropped). Same framing as standing: 0.9375 px a unit at 2000 px, origin x
  1020.8, ground at the lowest opaque row.
- **seated** (`drawn-seated.png`, replaced): the seated frame re-posed by Seedream 5 Pro: leaning back on the far hand, knees up
  with a clear gap before the chest, the near hand on the knee (the tight hug of the first version shrank to a blob in
  silhouette). Framing as before (0.9375 px a unit at 2000 px from the 960 px clip frame, origin x 1020.8).
- **seatedYawn** (`drawn-seated-yawn.png`, replaced): the new seated drawing yawning, the near hand loosely in front of the mouth
  with the elbow out (the first version's flat hand over the mouth merged with the head in profile).
- **walking** (`drawn-walking.png`, colour only): Roger preferred the generated drawings' brighter, more vivid colour, so her
  painting's colour was brought to theirs, its pixels and alpha otherwise unchanged: per pixel in HSV, value x1.05; yellows (hue
  25–60 degrees) turned 4 degrees towards yellow with saturation x1.12; every other hue saturation x1.25. Measured on the coat:
  hue 39.3 -> 43.3 degrees, saturation 0.53 -> 0.60, value 0.92 -> 0.96 (the standing drawing's: 42.9, 0.60, 0.97).

## What was installed on 23 November 2026

The table `drawn-loops.json` (version 2) and its 313 fonts (14.45 MB; Internal and Beta carry them twice, in the widget and the
app), baked from the committed frames (`tools/widget-bake/drawn-frames/`, `tools/widget-bake/drawn-sequences/`) by
`tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences --install`
under the pinned tools (pillow 13.0.0, numpy 2.4.6, fontTools 4.67.0; Python 3.13), twice byte-identical, and checked to be the
installed fonts byte for byte (`drawn_bake.py installed`). Every clip plays on relay lanes. Since 23 November 2026
(`docs/reviews/2026-11-24-widget-black-and-flutter.md`; Roger, TestFlight 2062.2: "会有轻微闪烁和卡顿感"):
- **every picture's alpha is binary, dithered** by the blue-noise thresholds of `tools/widget-bake/blue_noise.py` (its committed
  `blue-noise-64.txt`) at the tile's own pixels, every pixel kept in the drawn colour, so the one, two or three lanes that draw a
  frame at any moment give the same pixels (until then the alpha was baked for two copies, and a late timer's lone copy flashed
  lighter at the 14-18 % of the ink's pixels that were partly transparent);
- **sequences A and B play frames retimed to 10 fps by optical flow**: each played frame the nearer drawn 12 fps frame moved to
  its time (at most 0.4 of a frame) along its own optical flow, by `tools/widget-bake/generation/sequences/tools/retime.py`
  (OpenCV DIS, the method the walk loop was made with), committed in `drawn-sequences/walkStopStretch-played/` (80 frames) and
  `tiredYawn-played/` (48), the others the drawn frames themselves (`sequences.json`, "played"). Until then each played frame was
  the nearest drawn one, a drawn frame skipped twice a second. Derived from the drawn frames only: no new generation, no new
  source;
- **a probe**: the seated loop at 15 fps (30 lanes, fonts `LRDrawnProbeSeated<lane>-Regular`), which only the motion test's
  medium size plays, beside the 10 fps one.

Decoded: every distinct frame once at its ink's box; on screen: that plus the systemMedium backdrop at 3x (2.23 MB), against spec
11.6's 15 MB.

| Clip | Plays | Tile | Fonts | Decoded | On screen |
| --- | --- | --- | --- | --- | --- |
| walk | 2 s at 10 fps (20 lanes, 60 timers) | 116 x 198 px | 853 KB | 0.69 MB | 2.92 MB |
| stand | 2 s at 10 fps (20 lanes, 60 timers) | 74 x 204 px | 837 KB | 0.30 MB | 2.53 MB |
| standYawn | 2 s at 10 fps (20 lanes, 60 timers) | 88 x 205 px | 970 KB | 0.37 MB | 2.60 MB |
| seated | 2 s at 10 fps (20 lanes, 60 timers) | 164 x 164 px (made as high as wide: the pulse's square is one em, the tile's height) | 1,133 KB | 0.48 MB | 2.70 MB |
| seatedYawn | 2 s at 10 fps (20 lanes, 60 timers) | 162 x 162 px (likewise) | 1,222 KB | 0.48 MB | 2.71 MB |
| knees | 2 s at 10 fps (20 lanes, 60 timers) | 116 x 120 px | 860 KB | 0.28 MB | 2.51 MB |
| walkStopStretch (A) | 10 s at 10 fps (100 lanes, 300 timers), retimed | 130 x 244 px | 4,323 KB | 6.64 MB | 8.87 MB |
| tiredYawn (B) | 6 s at 10 fps (60 lanes, 180 timers), retimed | 112 x 206 px | 2,600 KB | 3.35 MB | 5.58 MB |
| seated15 (probe) | 2 s at 15 fps (30 lanes, 90 timers) | 164 x 164 px | 1,645 KB | 0.63 MB | 2.86 MB |

The pulse shutters: `LRDrawnPulse2-Regular` (every loop's and the probe's), `LRDrawnPulse10-Regular` (A), `LRDrawnPulse6-Regular`
(B). All the fonts together were capped at 16 MB (`drawn_bake.py`, `TOTAL_FONT_BYTES_CAP`); since 27 November 2026 at 25 MB,
for the drawn ages below (since 28 November 2026 the table holds 453 fonts, 22.72 MB: these 313, unchanged byte for byte, and
the ages' 140). What follows is the history: the
numbers in it are the ones of their day (20 November 2026: 283 fonts, 14.87 MB, the alpha baked for two copies).

## The loops (18 November 2026): `drawn-loops.json` and its fonts (`LRDrawn*.ttf`)

The prototype moves (Roger, 18 November 2026, after TestFlight 1826.2: "手机桌面上的widget完全不在动"): the walking drawing plays a
one-second loop of 30 frames with the timer-font technique (`DrawnFigureLoopView.swift`), and the standing drawing a `stand`
loop the same way (added later the same day). `tools/widget-bake/bake.sh --drawn tools/widget-bake/drawn-frames --install`
turns the frames (`tools/widget-bake/drawn-frames/`: transparent PNGs, their `loops.json` with each loop's pixels per figure
unit and origin pixel, and the frame lane's full record `NOTES.md`; not bundled, outside the widget's sources) into 30 fonts of
one picture each, `LRDrawnWalk0-Regular.ttf` ... `LRDrawnWalk29-Regular.ttf` (a square tile round the box the loop sweeps,
scaled to 3x of the 170 pt reference by area averaging on premultiplied alpha; 2x until the night of 18 November 2026, below), the shutter `LRDrawnBlink-Regular.ttf`, the
table `drawn-loops.json` (each loop's fonts, its tile's side, pixels per unit and origin pixel) and `Info-Prototype.plist` (the
Internal and Beta widget's Info.plist: `Widget/Info.plist` with the fonts in UIAppFonts). Since the night of 18 November 2026
the Internal and Beta app bundles the same fonts and registers them too (`App/Info-Prototype.plist`, written by the same
install), as the October MVP did, so the system finds them whichever process draws the timers.

| Loop | Frames | Made by |
| --- | --- | --- |
| walk | `tools/widget-bake/drawn-frames/walk/frame-00.png` ... `frame-29.png` (348 x 599 px, 0.48 px a unit, origin pixel [158, 590]) | AI (Veo 3.1, image-to-video from the illustrator's walking drawing), 18 November 2026: below |
| stand | `tools/widget-bake/drawn-frames/stand/frame-00.png` ... `frame-29.png` (220 x 616 px, 0.48 px a unit, origin pixel [149, 607]) | AI (Veo 3.1, image-to-video from the standing drawing), 18 November 2026: below; the scarf held still on 2 December 2026 (composited, nothing generated; `tools/widget-bake/drawn-frames/NOTES-loops2.md`) |
| standYawn | `tools/widget-bake/drawn-frames/standYawn/frame-00.png` ... `frame-29.png` (262 x 620 px, 0.48 px a unit, origin pixel [137.22, 610.67]) | AI (Veo 3.1, image-to-video from the standing yawn), 18 November 2026 (night): below; the scarf held still on 2 December 2026 (composited, nothing generated; `tools/widget-bake/drawn-frames/NOTES-loops2.md`) |
| seated | `tools/widget-bake/drawn-frames/seated/frame-00.png` ... `frame-29.png` (494 x 414 px, origin pixel [302.87, 404.85]) | AI (Veo 3.1, image-to-video from the seated drawing), the same night: below; the scarf held still on 2 December 2026 (composited, nothing generated; `tools/widget-bake/drawn-frames/NOTES-loops2.md`) |
| seatedYawn | `tools/widget-bake/drawn-frames/seatedYawn/frame-00.png` ... `frame-29.png` (486 x 420 px, origin pixel [289.28, 410.99]) | AI (Veo 3.1, image-to-video from the seated yawn), the same night: below; the scarf held still on 2 December 2026 (composited, nothing generated; `tools/widget-bake/drawn-frames/NOTES-loops2.md`) |
| knees | `tools/widget-bake/drawn-frames/knees/frame-00.png` ... `frame-29.png` (344 x 361 px, origin pixel [137.78, 351.6]) | AI (Veo 3.1, image-to-video from the knees drawing), the same night: below; the scarf held still on 2 December 2026 (composited, nothing generated; `tools/widget-bake/drawn-frames/NOTES-loops2.md`) |

**walk** (the animation-loops lane, 18 November 2026; its record is `tools/widget-bake/drawn-frames/NOTES.md`): Google Veo 3.1 on
Replicate (`google/veo-3.1`), image-to-video, 720p 9:16, 4 s, seed 23, no audio, from her walking child (her 20 original parts
composed in her layer order, the colour brought to `drawn-walking.png`'s) on a flat blue key at 0.72 px a unit, prompted to walk
in place in strict side view (prompt and negative prompt in NOTES.md). One gait cycle of the clip (its frames 8 to 35, 27 frames
at 24 fps, two steps) resampled to 30 frames, each one source frame moved to its time by its own smoothed optical flow (no
blending, which left double feet), matted from the key, scaled 0.48 / 0.72, the near foot's planted level on the ground line
(origin y) and the cycle's mean face front where the still's is (origin x), key spill and specks under 40 px removed. Played as
one second: 120 steps a minute. Colour checked against `drawn-walking.png` (coat hue 44.2 against 43.2 degrees, no flicker). Seam
29 -> 0: 4.1 levels against a median step of 4.8 at the tile's size. Look at: the far foot is drawn standing about 12 px (1.2-1.5 pt
in the widget) above the line during its own step (frames 9-19), as her own still draws the far foot higher for depth, and no
foot touches the line in frames 20-22 (up to 2.2 pt); frame 16's passing foot is motion-blurred in Veo's own frames. Rejected
clips (Seedance 2.0, Kling 2.5 Turbo Pro, two other Veo seeds) and why: NOTES.md.

**stand** (the same lane, 18 November 2026; NOTES.md): Veo 3.1, image-to-video from `drawn-standing.png` on the blue key with the
same picture as first and last frame, seed 23. Every stand clip (Veo seeds 11 and 23, Seedance 2.0) blew the scarf from hanging to
level, a gust rather than a breeze, with no seamless one- or two-second cycle; so only the clip's first quarter second (its
frames 0-6, the scarf's end drifting gently out) is used, played out and back with cosine easing: a one-second sway that comes to
rest on the drawing itself (seam 29 -> 0: 0.06 levels against a median step of 0.49), the feet still, no breath (a breath a second
would read as panting). Baked at 2x (measured): a 138 px tile, 414 KB of fonts, 2.18 MiB decoded, 3.28 MB on screen. Roger, on the MVP:
"mvp不用这么讲究没事" (it need not be this refined), so it ships as made.

**standYawn, seated, seatedYawn, knees** (the second animation-loops lane, the night of 18 November 2026, after Roger saw
TestFlight 1953.2 standing still on his phone; its record is `tools/widget-bake/drawn-frames/NOTES-loops2.md`; $4.00 of Veo 3.1):
the stand's method for the other four drawings, one loop each, so every drawing the prototype shows can move. Each still's 2K
matte on the blue key at 0.72 px a unit, sent to Veo 3.1 (`google/veo-3.1`, image-to-video, the still as first and last frame,
720p, 4 s, seed 23; prompted to hold the pose with a light breeze in the scarf and a calm breath, the yawns told to hold the
yawn); the clip's first 4-6 source frames played out and back with cosine easing over one second (standYawn 0-4, seated 0, 2, 4,
6 as Veo drew it on twos, seatedYawn 0-5, knees 0-6 from the second clip: the first had her lift her head and pant), in-betweens
from bidirectional optical flow blended (the motion is small: no double edges), matted, scaled 0.48 / 0.72; the lowest part of
the figure (the shins and feet, the seat) pinned to frame 0 in every frame, so nothing on the ground moves; every frame anchored
on the still (Veo's own re-encoding corrected by the still's difference carried along the flow), so **frame 0 is the shipped
still exactly** (0 levels), lying on the loop's canvas at its `stillOffsetPx`. What moves: mostly the scarf; the yawns' chest,
head and raised hand rise a little with the breath; knees keeps the head bowed and the mouth shut. Seams 29 -> 0: 0.12, 0.05,
0.11 and 0.11 levels against median steps of 0.71, 0.27, 0.60 and 0.64. Baked at 2x (measured): tiles of 139, 111, 110 and 82 px;
fonts 481, 510, 565 and 394 KB; decoded 2.21, 1.41, 1.38 and 0.77 MiB; on screen with the systemMedium backdrop 3.31, 2.47, 2.44
and 1.80 MB (spec 11.6's target 15 MB). All six loops together: 181 fonts (180 frames and the shutter), 2.81 MB on disk,
registered at launch but decoded only for the loop that plays: one drawing is shown at a time, so the most the widget decodes
is the standing yawn's 2.21 MiB.

**At 3x** (the night of 18 November 2026; Roger, on TestFlight 1962.2: the motion test moved on his iPhone 17 Pro but "清晰度感觉差
（模糊）"). At 2x the tile drawn at the still's scale put 1.5 device pixels on each tile pixel of his 3x screen, and the motion test
stretched it to 2.7; the same frames are now baked at 3x (0.1572 px a figure unit; the frames hold 0.48, three times as much),
so the tile drawn at the still's scale is pixel for pixel, and the widget never draws one larger (WidgetCore's
`DrawnFigureTile`). Nothing else changed: the same frames, the same area averaging on premultiplied alpha, the same checks, the
same 181 font names and table format. Measured, every check passing, two bakes byte-identical:

| Loop | Tile | Fonts | Decoded (30 tiles) | On screen (with the systemMedium backdrop at 3x, 2.23 MB) | Seam / median step (levels) |
| --- | --- | --- | --- | --- | --- |
| walk | 198 px (66 pt) | 810 KB | 4.49 MiB | 6.93 MB | 4.30 / 5.05 |
| stand | 204 px | 779 KB | 4.76 MiB | 7.22 MB | 0.02 / 0.15 |
| standYawn | 205 px | 917 KB | 4.81 MiB | 7.27 MB | 0.03 / 0.19 |
| seated | 164 px | 985 KB | 3.08 MiB | 5.46 MB | 0.03 / 0.16 |
| seatedYawn | 162 px | 1,090 KB | 3.00 MiB | 5.38 MB | 0.06 / 0.29 |
| knees | 120 px | 743 KB | 1.65 MiB | 3.96 MB | 0.07 / 0.45 |

All six: 5.33 MB of fonts (2.81 MB at 2x), in the widget and once more in the Internal and Beta app. One drawing is shown at a
time, so the most decoded is the standing yawn's 4.81 MiB (2.21 MiB at 2x). The seated yawn's fonts are over the rig bake's
1.0 MB walk-tile cap (set over its flat-coloured 3x walks, 0.74-0.76 MB; the drawn frames' watercolour grain compresses less), so
the drawn loops have their own cap, 1.5 MB a loop: about the October MVP's 510 px watercolour loop (1.43 MB). It is a size cap;
memory is the on-screen check's.

A loop can also be a **stand-in** (`drawn_bake.py standin`: the walking still slid a few pixels per frame, to try the pipeline
before drawn frames exist); `drawn-loops.json` then marks it (`standIn`) and the release harness fails an Internal or Beta build
that carries it. None is installed.

## The sequences (19 November 2026): `drawn-loops.json`'s `sequences` and their fonts

The figure changes what it does, not only how it steps (Roger, after TestFlight 1970.2: "没有动作变化"): two multi-second
sequences, drawn at 12 frames a second and played at 10 (each played frame the drawn one nearest its time: five of every six
drawn frames), each on one relay lane a frame, `LRDrawnWalkStopStretch0-Regular.ttf` ... `LRDrawnWalkStopStretch99-Regular.ttf`
and `LRDrawnTiredYawn0-Regular.ttf` ... `LRDrawnTiredYawn59-Regular.ttf` (lane i's font holds frame i - 1 and frame i, each
picture its frame's ink on the sequence's W x H tile at 3x, its alpha baked so that two copies laid on each other give the
drawn frame), shuttered by `LRDrawnPulse10-Regular.ttf` and `LRDrawnPulse6-Regular.ttf` (the em square once every 10 or 6
seconds); `tools/widget-bake/drawn_bake.py`, `lanes.py` ("relay sequence"), baked by `tools/widget-bake/bake.sh --drawn
tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences --install`. Until TestFlight 1975.2 flickered on
Roger's phone (19 November 2026) they played at 12 fps on 24 lanes, each font holding the frames two seconds apart.

| Sequence | Frames | Made by |
| --- | --- | --- |
| walkStopStretch (A: the fine walk and stand, the motion test), 10 s | `tools/widget-bake/drawn-sequences/walkStopStretch/frame-000.png` ... `frame-119.png` (399 x 741 px, 0.48 px a unit, origin pixel [162, 729]); its record `sequences.json` and `walkStopStretch/build.json` beside them | AI (Veo 3.1 image-to-video clips from the illustrator's walking drawing and the delivered walk, joined by the sequence lane), 19 November 2026: frames 0-19 the delivered walk's clip; 20-52 a slowing last step to standing (stop-v2); 53-89 both arms up overhead, a hold (shortened) and down (stretch-v1); 90-119 starting to walk again (start-v1, one gait cycle skipped), its last frame the walk clip's frame 13, so frame 0 follows |
| tiredYawn (B: the tired yawns, standing and seated), 6 s | `tools/widget-bake/drawn-sequences/tiredYawn/frame-000.png` ... `frame-071.png` (341 x 625 px, 0.48 px a unit, origin pixel [164, 615]); its record in the same `sequences.json` | AI (Veo 3.1), 19 November 2026: frames 0-50 a standing yawn (yawn-v2: hand up to the mouth, head back, eyes shut, mouth wide, held, hand down); 51-71 the stand loop's clip (stand-v2) swaying out and back, cross-faded into the yawn's first frame (the seam). A standing yawn: the seated yawn drawing plays it too in this MVP |

Before the drawn frames, the bake could cut a sequence together from the loops (`drawn_bake.py assemble`, `bake.sh --sequences
assembled`: real drawn frames, hard cuts), marked `assembledFromLoops` in the table and "(from loops)" on the widget's line; the
release harness lets it pass (drawn frames), unlike a `standIn`. None is installed.

## The drawn ages (27-28 November 2026): `drawn-loops.json`'s `ages` and their fonts

Packs of one action drawn for one age (Roger: "我主要是想把整一套动画都推到主线上，然后合一下看看效果怎么样"; and on 28 November
2026, that actions and ages are packs to combine freely, none of them final): `ages[<age>][<action>]` in the table, the age a
`FigureAgeLevel` raw value. Frames in `tools/widget-bake/drawn-ages/<loop>/` (30 fps, 0.48 px a unit, copied unchanged from
the generation branch: `claude/drawn-frames-gen`, and since the older man's walk `claude/drawn-frames-r9`, which holds it),
listed in `tools/widget-bake/drawn-ages/ages.json`, baked by `tools/widget-bake/bake.sh --drawn
tools/widget-bake/drawn-frames --sequences tools/widget-bake/drawn-sequences --sequences assembled --ages
tools/widget-bake/drawn-ages --install` under the pinned tools (pillow 13.0.0, numpy 2.4.6, fontTools 4.67.0; Python 3.11),
twice byte-identical. Each on 20 relay lanes at 10 fps (a one-second loop its second twice), shuttered by
`LRDrawnPulse2-Regular`; the three-second pack (the older man's walk) on 30 lanes and `LRDrawnPulse3-Regular`.

| Pack | Frames | Fonts | Made by |
| --- | --- | --- | --- |
| child.run | `drawn-ages/child-run4-2s/frame-00.png` ... `frame-59.png` (375 x 618 px) | `LRDrawnChildRun0-Regular.ttf` ... `LRDrawnChildRun19-Regular.ttf`, 1,023 KB | AI: a key painting by Seedream 5 Pro with the November child as the likeness, animated by Veo 3.1 (`child-run-v3`), three gait cycles in 2 s; the trousers' tone steadied and the scarf tail reddened by the lane's tools (`tools/widget-bake/generation/ages/NOTES.md`, round 5) |
| middle.run | `drawn-ages/middle-run2-2s/` 60 frames (486 x 770 px) | `LRDrawnMiddleRun0` ... `19`, 1,468 KB | AI: the rig's run pose from her parts, repainted by Seedream 5 Pro (the seat still as the texture reference), animated by Veo 3.1 (`middle-run-v3`) |
| middle.seat | `drawn-ages/middle-seat-b/` 30 frames (428 x 442 px) | `LRDrawnMiddleSeat0` ... `19`, 1,185 KB | AI: the rig's ground seat from her parts, repainted by Seedream 5 Pro, animated by Veo 3.1 (`middle-seat-v1`, still as first and last frame); the scarf held still on 2 December 2026 (composited, nothing generated) |
| middle.stand | `drawn-ages/middle-stand2b/` 30 frames (229 x 712 px) | `LRDrawnMiddleStand0` ... `19`, 1,161 KB | AI: a Seedream 5 Pro standing still (his walk repaint as the texture reference), Veo 3.1 (`middle-stand-v2`); the scarf held still on 2 December 2026 (composited, nothing generated) |
| middle.walk | `drawn-ages/middle-walk2/` 30 frames (390 x 720 px) | `LRDrawnMiddleWalk0` ... `19`, 1,306 KB | AI: the rig's walk pose repainted by Seedream 5 Pro, Veo 3.1 (`middle-walk-v2`), the scarf's seam spread over the second by the lane's `scarf_seam.py` |
| old.seat | `drawn-ages/old-seat3b/` 60 frames (470 x 394 px) | `LRDrawnOldSeat0` ... `19`, 1,067 KB | AI: a new painting of the older man (Seedream 5 Pro from the rig's pose with its contours cleaned, her painting's upper half as the likeness), Veo 3.1 (`old-seat-v3`); the matte's hole beside the ear (a keyed-out earring) filled with the skin round it (`ear_dot.py`, 28 November 2026) |
| old.stand | `drawn-ages/old-stand3b/` 60 frames (246 x 591 px) | `LRDrawnOldStand0` ... `19`, 1,056 KB | AI: as old.seat, Veo 3.1 (`old-stand-v4`); the ear's hole filled as old.seat's |
| old.walk | `drawn-ages/old-walk11-3s/` 90 frames (318 x 602 px) | `LRDrawnOldWalk0` ... `29`, 1,710 KB; `LRDrawnPulse3-Regular.ttf` | AI: old.seat's painting bent to a head-up walk and repainted by Seedream 5 Pro (`old-headupkey-A`), his painted head put back, Veo 3.1 (`old-walk-v7`, the key as first and last frame). Then composited, nothing generated: the illustrator's own head of the older man as she drew it, turned up and laid on the clip's head track to rest on the scarf (the hair's back, hidden in her drawing, completed; the jaw her face layer's, `examples/character-parts-lab/characters/old/face.png`); the band under the waistcoat mended once on a master carried by the torso's track, the sleeve and fist a layer of their own (`tools/widget-bake/generation/ages/tools/round9_neck.py`, `round10.py`, `round10d.py`) |

The bodies come from the illustrator's parts (the parts lab's rig) and her paintings as references; the services are
Replicate's Seedream 5 Pro and Veo 3.1 (version `2a3e73bb…`, `tools/widget-bake/generation/lib/models.json`), whose terms are
below. What each call was and cost: `tools/widget-bake/generation/ages/NOTES.md` and `ledger.md`,
`tools/widget-bake/generation/generations.jsonl`. `old.seat`'s origin is set in `ages.json` so he sits where the child sits
(`tools/widget-bake/drawn-ages/NOTES.md`); that moved no pixel.

**Replaced on 16 December 2026 by Three Ages v4** (below): the rows above for middle.run, middle.seat, middle.stand,
middle.walk, old.seat, old.stand and old.walk record what shipped until then; their frame folders left
`tools/widget-bake/drawn-ages/` with the replacement (they stay in git history and on `claude/drawn-frames-r9`). child.run is
unchanged.

### Three Ages v4: the grown-up and the older man (16 December 2026)

Roger set Three Ages v4 as the character baseline on 14 December 2026 ("v4是对的，final那个已经过时了"; the sheet
`docs/ui-artist/three-ages/Three-Ages-v4.png` on `codex/recommended-coastal-walk`, `a07aa0f2`: the grown-up 100 %, the older
man 96 %, the child 86 %), and on 15 December 2026, about 16:00 Seattle time, approved the round-2 videos for the app ("可以，
放进去吧"). The frames come from `claude/v4-motion`, `docs/specs/ui-mocks/v4-motion-2026-12-15/` (its README holds the method,
the checks and both ledgers), copied into `tools/widget-bake/drawn-ages/` by `claude/v4-integration`; `ages.json` gives each
folder's branch and commit. Nothing was generated for the integration.

| Clip | Frames | Where it plays | Made by |
| --- | --- | --- | --- |
| middle.walk | `drawn-ages/middle-walk-v4/` 30 frames (350 x 719 px), from `27c42e6` | widget: `LRDrawnMiddleWalk0` ... `19`, 1,093 KB; app: `middle.walk` | AI: the v4 grown-up crop matted off white (no generation for the key), animated by Veo 3.1 (`middle-walk-v4-c1`, prediction `a0demkfyp9rmt0d2f1xazwhx40`, seed 23, 15 December 2026 06:54 UTC), one cycle of source 58–89 |
| middle.run | `drawn-ages/middle-run-v4/` 60 frames (444 x 776 px), from `ffd1420` | widget: `LRDrawnMiddleRun0` ... `19`, 1,383 KB; app: `middle.run` | AI: the key by google/nano-banana from the v4 crop (`mrun-2`, prediction `r773vgaff9rmw0d2f1wrgnvsa8`), Veo 3.1 (`middle-run-v4-c1`, `qag6cf8e71rmr0d2f1xvxa7ez8`, seed 11), one cycle of source 10–32 played twice |
| old.walk | `drawn-ages/old-walk-v4b/` 90 frames (327 x 693 px), from `3722692` | widget: `LRDrawnOldWalk0` ... `29`, 1,747 KB; app: `old.walk` | AI: the v4 older man's crop matted (no generation for the key), Veo 3.1 (`old-walk-v4-c1`, `fdrc8wryzsrmr0d2f1xth74x8w`, seed 7), one cycle of source 38–77 played twice; composited, nothing generated: a blink mended with the head of the neighbouring frames, then the head of frames 6–13 laid on a smooth path (round 2's `head_path.py`) |
| middle.stand, middle.standBlink | `drawn-ages/rest-middle-stand/rest.png` and `blink/` 9 frames (181 x 716 px), from `3722692` | widget: the cycle `middle.stand` (`LRDrawnCycleMiddleStand0`, 69 KB); app: `middle.stand`, `middle.standBlink` | AI: the v4 crop as the key, Veo 3.1 (`middle-stand-v4-c2`, `dh7yk3tahxrmy0d2f26ahzjsd8`, seed 7): the rest is source frame 16; the blink is the same clip's own (source 9–14) patched over the eye only (round 2's `blink.py`). Mended on 16 December 2026, nothing generated: every pixel but the eye's opaque ones put back to the rest's (`drawn-ages/blink_mend.py`; the outline's semi-transparent pixels had carried another colour) |
| middle.seat, middle.seatBlink | `drawn-ages/rest-middle-seat/rest.png` and `blink/` 8 frames (445 x 505 px), from `31d082b` (`round2/ground/middle/`, 17 December 2026; `3722692` before) | widget: the cycle `middle.seat` (`LRDrawnCycleMiddleSeat0`); app: `middle.seat`, `middle.seatBlink` | AI: the key by google/nano-banana from the v4 crop (`mseat-1`, `fzedye23x5rmy0d2f1wtfmd384`), Veo 3.1 (`middle-seat-v4-c1`, `3qvjjv06jxrmr0d2f1xsxfm7vc`, seed 23): the rest is source frame 0; the blink the clip's own (source 65–69) on the eye only. Then the belly flattened (Roger's 平, 16 December 2026, about 12:30 Seattle, after "肚子太夸张"): a google/nano-banana edit (`c-flat-1`, `b1p7hksge1rmy0d2fyvrrmb9h0`; ten edit calls in all, $0.39, `round2/belly/edits/log.jsonl` on `claude/v4-motion`) composited on the belly only; the feet warped down onto the ground the coat rests on (`round2/ground/tools/ground_feet.py`, no generation; Roger: "现在坐着都出现了悬空问题"); the blink with the rest's own warp, so it differs from the rest at the eye only (as delivered: `blink_mend.py check` passes, no mend) |
| old.stand, old.standBlink | `drawn-ages/rest-old-stand/rest.png` and `blink/` 7 frames (243 x 688 px), from `3722692` | widget: the cycle `old.stand` (`LRDrawnCycleOldStand0`, 54 KB); app: `old.stand`, `old.standBlink` | AI: the v4 crop as the key, Veo 3.1 (`old-stand-v4-c3`, `w2mk0z7zzhrmr0d2f28ap19svg`, seed 5): the rest is source frame 76; the blink painted on the eye only in the eye's own colours (round 2's `lid_blink.py`), nothing generated |
| old.seat, old.seatBlink | `drawn-ages/rest-old-seat/rest.png` and `blink/` 7 frames (392 x 496 px), from `085b8c5` (`round2/old-seat2/`, 17 December 2026; `3722692` before) | widget: the cycle `old.seat` (`LRDrawnCycleOldSeat0`); app: `old.seat`, `old.seatBlink` | AI: seat A, the cane on the ground; the key by google/nano-banana from the v4 crop (`oseatA-1`, `n0jmtvjkjnrmt0d2f1wrkrer1w`), Veo 3.1 (`old-seat-v4a-c1`, `332h32h5q5rmy0d2f1xsbvyk5g`, seed 11): the rest is source frame 80; the blink painted as old.standBlink's. Redone on 16 December 2026 (Roger: "老人重做"), nothing generated: his body moved down 49 px onto the ground line and his own cane laid flat on the same line in front of his feet, its crook cut at the shaft's lower edge (`round2/old-seat2/tools/seat2_cane.py`); the head and eye moved by a whole 49 px, so the painted blink still differs from the rest only at the eye. Two nano-banana tries at a lying cane (`cane-1` `xvtj3gxjghrmr0d2g6a9m08sv8`, `cane-2` `dx7cbk68z1rmw0d2g6aaq0j3rg`, $0.078) were not used |

**The transitions** (scene Home only, never the widget; `drawn-ages/trans-<age>-<action>/`, the frames the app plays at 15
fps): each a Veo 3.1 clip (720p, 9:16, no audio) given both its first and its last frame (round 2's keys, laid out on the
packs' origins), matted, scaled to 0.48 px a unit, resampled to 30 fps by optical flow (one picture a frame, never two mixed),
and joined to the rest or the walk by a 2-to-4-frame morph, its first and last frame the picture it joins exactly
(`docs/specs/ui-mocks/v4-motion-2026-12-15/README.md`, "How a transition is made"). Predictions (15 December 2026 UTC): middle.stop
`qc7sryy0nhrmy0d2fdkvj98ewm` (mstop-c1, source 0–64), middle.start `7ddyfw9nmdrmy0d2fdmbrtz7fr` (mstart-c1, 3–88),
middle.sit `5ag3pcxd31rmr0d2fdmbbw7ye8` (msit-c1, 4–80), middle.rise `n1f0jy8zknrmy0d2fdmt9vx568` (mstand-c1, 0–88) (both
since 17 December 2026 from `31d082b`, `round2/ground/middle/`: the belly flattened (Roger's 平, 16 December 2026, about 12:30 Seattle, after "肚子太夸张"): a google/nano-banana edit (`c-flat-1`, `b1p7hksge1rmy0d2fyvrrmb9h0`; ten edit calls in all, $0.39, `round2/belly/edits/log.jsonl` on `claude/v4-motion`) composited on the belly only; the feet warped down onto the ground the coat rests on (`round2/ground/tools/ground_feet.py`, no generation; Roger: "现在坐着都出现了悬空问题"); their seated ends are the new seat exactly), old.stop
`1q9v3xwmh9rmr0d2fdmtrndtzm` (ostop-c1, 0–95, 18–27 cut), old.start `zffnk4r9ynrmr0d2fdnbbh5hr4` (ostart-c1, 10–136, 78–118 cut,
an eye patched). The older man's sit and rise since 17 December 2026 (`085b8c5`, `round2/old-seat2/`; Roger, 16 December:
"老人重做", then "节奏可以快一点"): Veo 3.1 Fast first-and-last-frame takes from the redone seat and his stand (old.sit
`nd5zmjnb3srmt0d2g6b858z9eg`, osit-fast-1; old.rise `xmjhjtfpjhrmt0d2g6b8hfwqtm`, ostand-fast-1; $0.80 each), retimed by a rate
map to 5.4 s and 5.3 s (the effort at real time, the still parts shortened; no generation), their ends the rests exactly. A full
Veo 3.1 take of the sit (`y7x9qxxj0xrmy0d2g6cbp6zqxg`, $1.60) was not used; the redo cost $3.278 in all
(`round2/old-seat2/clips/log.jsonl`). Before that (16 December): old.sit `bkaw1npdm5rmw0d2fdvvs8fxe4` (osit-c2) and old.rise
`xazjnthnpsrmw0d2fdkrcqas70` (ostand-c1); the rejected take osit-c1 (`6mwabm3zghrmr0d2fdnaem0hjg`) was never used.

The services are Replicate's google/veo-3.1 (version `2a3e73bb…`) and google/nano-banana, both called on 15 December 2026
(UTC); round 1 cost $9.151 and round 2 $10.40 (`docs/specs/ui-mocks/v4-motion-2026-12-15/README.md` on `claude/v4-motion`,
its ledgers; round 2's records with prompts and the sha256 of each first and last frame in its `round2/clips/log.jsonl`).
google/nano-banana's terms are in the rights section below: the model page and Google's API terms were read on 28 December 2026.
The widget's cycles are baked from these frames by `bake.sh` (its header's command, with
`--cycles`), each the rest on hold lanes and the blink on relay lanes; the app's drawn Home packs the rests and blinks lossless
(`tools/drawn-home/pack.py`).

## Rights (recorded 20 November 2026)

What the repository and the generation records show about the rights in these drawings, and what is still open (the
illustrator's consent was settled on 5 December 2026: "The illustrator's agreement, as recorded", below). Written for Roger, who
decides; nothing here is legal advice, and a legal review should read it before anything AI-made ships in a
Release build. (28 December 2026: the Release configuration carries these drawings now, D-UI-34, so that review is owed before the first
submission; `docs/release/app-store-submission.md` lists it.) Every generation is one line of `tools/widget-bake/generation/generations.jsonl` (model, time, inputs by
SHA-256, kept or discarded); the paid source files are listed with their checksums in `tools/widget-bake/generation/sources.sha256`.

**Where these drawings have gone so far.** Only into Internal and Beta builds: TestFlight 1826.2, 1953.2, 1962.2, 1970.2,
1975.2 and 1980.2 (17-19 November 2026), each uploaded as "TestFlight Internal Only" (`docs/release/builds.md`). The Release
configuration carried none of them until 28 December 2026 and carries them all since (D-UI-34). Nothing has been on the App Store.

### What of hers was uploaded, where and when

| When | Where | What of hers | Also uploaded | Record |
| --- | --- | --- | --- | --- |
| 14 November 2026 | Dreamina (web), by Roger in his own browser | the boy composed from her 20 original parts, on white | prompts | `docs/research/2026-11-14-option-d-prototype.md` |
| 16 November 2026, 07:43-08:41 UTC | Dreamina (`dreamina.capcut.com`, US; TikTok USDS Joint Venture LLC), driven by an operator session on Roger's account | `ops/kit/character-sheet.png` (her 20 parts composed, 2048 x 2048) in 13 presses | the rig's key poses (ours); for the refused video, a Dreamina output | `ops/out/log.md` on `claude/v3-frames-ops` |
| 17 November 2026 | Replicate (`api.replicate.com`), passed on to BytePlus ModelArk for Seedream 5 Pro and Seedance (the outputs' C2PA manifests name it) and to Google for Veo 3.1 | her character sheet (`sheet-sq.jpg`) as the style reference in 6 of the 7 Seedream calls | Dreamina's key poses K01, K03, K05; frames of the clips | `generations.jsonl`, lane `stills` |
| 18 November 2026 | Replicate, to Google (Veo 3.1), and to BytePlus (Seedance 2.0) and Kuaishou (Kling 2.5) for three rejected walks | her walking painting (her 20 parts composed, its colour changed) on the blue key, as the first frame of every walk | the AI-made stills | lane `loops` |
| 18-19 November 2026 | Replicate, to Google (Veo 3.1) | the walk clip's frames (Veo's, from her painting) as first or last frames | the AI-made stills | lanes `loops2`, `sequences` |

On 16 November the operator accepted, in Roger's name, Dreamina's one-time "Acknowledgment" dialog before the video upload:
"You confirm that you have all necessary rights and permissions to use your uploaded content" (quoted in `ops/out/log.md`).

### The services' terms

| Service or model | Used for | Terms | Read? |
| --- | --- | --- | --- |
| Dreamina web, Seedream 5.0 Pro | the ten key poses (16 November); three of them are in the shipped chain, below | Terms of Service "Last updated: January 22, 2026" and the US Privacy Policy of 30 April 2026, quoted on 16 November 2026 in `ops/out/dreamina-live.md` (`claude/v3-frames-ops`): the user owns inputs and outputs "if you comply with these Terms", but may not use the Services or their content "for any commercial or unauthorized purposes" or incorporate content into another product "except as expressly permitted"; no automated scripts; uploads licensed to the company, its affiliates and other users, perpetual and irrevocable; the privacy policy allows training on content with no stated opt-out | yes, 16 November 2026 ([terms](https://dreamina.capcut.com/clause/dreamina-terms-of-service)); not re-read since |
| Replicate | every 17-19 November call | [Terms of Service](https://replicate.com/terms), "Last Update: April 1, 2026"; [Privacy Policy](https://replicate.com/privacy), "Last Updated: April 1, 2026"; [Data retention](https://replicate.com/docs/topics/predictions/data-retention) (no date shown). Findings below | yes, 26 November 2026 (Seattle) |
| Google Veo 3.1 (`google/veo-3.1`) | 19 clips; every loop and sequence, the knees still | The model page on Replicate links no licence or terms of its own (only Google's Gemini API documentation); Replicate's "Additional Terms" name no Google terms. Google's [Generative AI Prohibited Use Policy](https://policies.google.com/terms/generative-ai/use-policy), "Last Modified: December 17, 2024", read. Google's own API terms (the Gemini API Additional Terms) read too, 28 December 2026 (findings below); Replicate does not say whether they pass through | policy yes, 26 November 2026; Google's API terms yes, 28 December 2026 |
| Google's image model `google/nano-banana` | several keys of the grown-up and the older man (Three Ages v4, 15 to 17 December 2026) and the edit of the grown-up's belly | It runs on Replicate, so Replicate's terms above apply as to every model there: the output is the customer's, commercial use included, subject to the model maker's own terms. [The model page](https://replicate.com/google/nano-banana) says it at its head: "Commercial use: Outputs from this model can be sold or used in paid products", "Inputs and outputs are not retained", "Inputs and outputs are not used for training"; it links no licence of its own, and says that every output carries SynthID, an invisible mark. [Google's Gemini API Additional Terms](https://ai.google.dev/gemini-api/terms), "Effective March 23, 2026" (the address now leads to `aistudio.google.com/docs/terms`), and Google's Generative AI Prohibited Use Policy (the row above). **Conclusion: nothing in them speaks against the pictures in the app, a paid one included.** Findings below | yes, all of it, 28 December 2026 (Seattle), in full |
| ByteDance Seedream 5 Pro and Seedance 2.0 / 2.5 (`bytedance/...`), run by BytePlus ModelArk | the five AI-made stills; the seated frame | The model pages on Replicate link no licence or terms; Replicate's "Additional Terms" name no BytePlus terms. BytePlus's own terms for its direct customers, read: [General Terms for AI Services](https://docs.byteplus.com/en/docs/legal/AI-Services-terms), [Service Specific Terms](https://docs.byteplus.com/en/docs/legal/docs-service-specific-terms) (ModelArk; Model Services, which since absorbed the "Specific Terms for the BytePlus Video Generation Model Services"); no "Last updated" date in their text (the pages' data says 19 November 2026, possibly the site's own). Replicate, not Longroad, is BytePlus's customer here, so how far these bind Longroad is for the legal review | yes, 26 November 2026 |
| Kuaishou Kling 2.5 Turbo Pro (`kwaivgi/kling-v2.5-turbo-pro`) | two rejected walks (no shipped frame) | The model page on Replicate links no licence or terms; Replicate's "Additional Terms" name none. Kling's own terms not read (no shipped frame) | Replicate's page only, 26 November 2026 |

What the terms say, read on 26 November 2026 (Seattle) by the generation operator session; quotations are verbatim. Not legal
advice: the legal review decides what they mean for Longroad.

- **Replicate: who owns outputs, commercial use.** Terms 5.1: "As between Customer and Replicate, Customer owns and will
  continue to own all rights, title, and interest, including all Intellectual Property Rights, in and to its applicable
  Customer Data [...] Replicate hereby grants to you all right, title and interest, if any, in and to Output, including your
  use of Output for commercial purposes such as sale or publication, subject to any Third Party Terms (as determined by the
  Models you use to generate the Output) which may apply to such Output." ("Customer Data" means "Customer Inputs and
  Outputs".)
- **Replicate: the model makers' terms.** Terms 2.5: Third-Party Offerings "may be subject to additional terms and
  conditions, including license restrictions and Additional Terms ('Third-Party Terms') [...] You are solely responsible for
  complying with all Third Party Terms". The "Additional Terms" section lists Black Forest Labs, Ideogram and Stability AI
  only; nothing for Google, ByteDance or Kuaishou, and their model pages link no licence. Prohibited uses (2.7) include
  "impersonating another individual without consent" and violating "any of the Third-Party Terms (including license terms)".
- **Replicate: licence over uploads, training.** Terms 5.2: the customer grants Replicate "a worldwide, non-exclusive,
  non-sublicensable (except for the purposes of making the Marketplace Models available to Customer and for purposes of the
  provision of the Services), royalty-free, license to use, publish, reproduce, copy, store, host, transmit, modify, process,
  make available, create derivative works of, and display its Customer Data to the extent necessary to provide the Output,
  train and generate Customer Derivative Models, provide the Services under these Terms, and create and compile Resultant
  Data." "Customer Derivative Model" is a model the customer fine-tunes; "Resultant Data" is "aggregated and anonymized"
  usage data (5.5). The terms give Replicate no right to train its own or others' models on the uploads; the model maker
  receives them "for purposes of making the Marketplace Models available".
- **Replicate: how long outputs are kept.** Data retention: "For predictions created through the API, all input parameters,
  output values, output files, and logs are automatically removed after an hour, by default. If you'd like to continue using
  the prediction input and output data, you must save your own copies before it is removed." Web predictions are "kept
  indefinitely". The scripts' download step must therefore run within the hour (README.md, `lib/replicate.py`).
- **Replicate: watermark or labelling.** None required by Replicate's terms.
- **Google (Veo 3.1): prohibited uses.** The policy forbids content that "Violates the rights of others, including privacy
  and intellectual property rights", and "Misrepresenting the provenance of generated content by claiming it was created
  solely by a human, in order to deceive." It states no ownership, licence, training or retention terms. The model page on
  Replicate: "All videos generated with Veo 3.1 are marked with SynthID, Google's watermarking technology for identifying
  AI-generated content."
- **Google (the Gemini API terms, for Veo 3.1 and nano-banana; read on 28 December 2026): ownership and use.** "Some of our
  Services allow you to generate original content. Google won't claim ownership over that content. You acknowledge that Google
  may generate the same or similar content for others and that we reserve all rights to do so." And: "You're responsible for
  your use of generated content, and for the use of that content by anyone you share it with." No clause limits generated
  content to private use; the Services are "for professional or business purposes, not for consumer use". So the pictures may be
  used in the app; they are not exclusive to it.
- **Google: training, retention.** For paid use Google "doesn't use your prompts (including associated system instructions,
  cached content, and files such as images, videos, or documents) or responses to improve our products", and logs them "for a
  limited period of time" against abuse; for unpaid use it may do both. Replicate, not Longroad, is Google's customer here.
- **Google: who may use it, and for what.** The account holder must be 18 or older, and an application that calls the API must
  not be one "directed towards or is likely to be accessed by individuals under the age of 18". Longroad's app calls no such
  service: it carries finished pictures. The Services may not be used "in clinical practice, to provide medical advice", or
  where a medical device agency has a say: a drawn person is none of these. Both would matter again if the app itself ever
  called the model.
- **Google (nano-banana): the mark.** "All images created or edited with this model include SynthID watermarking technology,
  which embeds an invisible digital watermark to help identify AI-generated or AI-edited content." No label is asked for; what
  the policy forbids is claiming that a picture was "created solely by a human, in order to deceive".
- **Google: what is left.** Whether these terms reach a customer of Replicate at all: Replicate's own terms (2.5) leave the
  model makers' terms to the customer and name none of Google's. As they stand they allow the use either way; a question for the
  legal review before the public App Store build, not for a test build.
- **Replicate's own line at the head of a model's page** (read on 28 December 2026, Seattle; not there, or not noticed, on 26
  November). For Veo 3.1, nano-banana and Seedream 5 Pro: "Commercial use: Outputs from this model can be sold or used in paid
  products." Seedance 2.0's page has no such line, and nothing against it; one old seated still came through it and was painted
  again by Seedream 5 Pro, and BytePlus's terms, below, leave the output to whoever made it.
- **BytePlus (Seedream, Seedance): ownership.** General Terms for AI Services 2.1: "As between you and BytePlus, you retain
  your rights in Input. To the extent permitted by applicable law, as between you and BytePlus, you own the Output generated
  in response to your Input, and BytePlus does not claim ownership of such Output. [...] Any intellectual property rights or
  other lawful rights or interests in underlying data or content embodied in the Output remain with BytePlus, its
  Affiliates, or the relevant third-party rights holder." No clause forbids commercial use.
- **BytePlus: training, retention.** 3.3: "Except for feedback that you voluntarily provide for service improvement, or where
  you otherwise separately consent or agree in writing, BytePlus will not use your Customer Data to train the foundation
  models underlying the AI Services." Service Specific Terms, ModelArk 4: "Unless you separately opt in, BytePlus will not
  use your data to train models." 3.2: BytePlus "may retain and process data relating to your use of the AI Services as
  necessary to provide and maintain the AI Services and protect them from fraud, abuse, and security threats"; no period is
  stated.
- **BytePlus: labelling.** 1.4: "You must comply with applicable law when using, publishing, or distributing any Generated
  Content, including any applicable labeling or disclosure requirements for AI-generated content."
- **BytePlus: video models.** Service Specific Terms, Model Services 4.2 binds "Platform Customers" that resell the video
  APIs (Replicate's position, not Longroad's) to verify "rights in user-uploaded content, including real-person imagery and
  other copyrighted materials".

### Which shipped drawings come through which service

Checked by checksum on 20 November 2026: the key poses sent to Replicate on 17 November (`bake/in/K01-stand.jpeg`,
`K03-hips-back.jpeg`, `K05-land.jpeg`) are byte for byte the Dreamina downloads of 16 November (`ops/out/keys/` on
`claude/v3-frames-ops`).

| Shipped | Her own painting in it | Generators in its chain |
| --- | --- | --- |
| `drawn-walking.png` | it is her painting (colour changed by us) | none |
| the walk loop | her painting, Veo's first frame | Veo 3.1 |
| `drawn-standing.png`, `drawn-standing-yawn.png` | her character sheet as the style reference | **Dreamina** (the K01 pose), Seedream 5 Pro |
| `drawn-knees.png` | (her open eye, by Seedream from the K03 key) | **Dreamina** (K03, K05), Veo 3.1, Seedream 5 Pro |
| `drawn-seated.png`, `drawn-seated-yawn.png` | her character sheet as the style reference | **Dreamina** (K05), Seedance 2.0, Seedream 5 Pro |
| the stand, standYawn, seated, seatedYawn and knees loops; sequence B | through the stills above | the stills' chain, then Veo 3.1 |
| sequence A | her painting (the walk) and the standing still | Veo 3.1; the standing still's chain |
| the drawn ages (27-28 November 2026: child.run, the grown-up's and the older man's packs) | her parts (the rig's poses) and her paintings as likeness and texture references | Seedream 5 Pro, Veo 3.1 (`tools/widget-bake/generation/ages/NOTES.md`) |

So every shipped drawing except her walking still and the walk loop has a Dreamina web output among its sources. On 16
November the project recorded that what the web product makes "is for looking at" and that frames that ship need a route
whose terms allow it, still undecided (`docs/progress.md`, "The figure as drawn frames"). That is the first thing for Roger
to settle, below.

### The illustrator's agreement, as recorded

- Roger, 16 November 2026 (D-UI-21 in `docs/specs/ui-design-decisions.md`): "她已经同意", she agreed to her originals being
  used as the reference. That one sentence is the whole record: no date of her agreement, no scope, no written note. The
  research of that day recommended a short written note; whether to write one was left to Roger.
- 14 November 2026: "The illustrator should be told before her art is uploaded to a third-party service"
  (`docs/research/2026-11-14-option-d-prototype.md`). Whether she was told of each service above (Dreamina, Replicate, Google,
  BytePlus, Kuaishou) is not recorded.
- D-UI-21's open point (do generated frames ship as they come, or after she has corrected and approved them) is no longer
  asked: the next item settles it with the rest.
- **Settled, 5 December 2026.** Roger, about 00:20 on 5 December 2026 (Seattle), to the outside session: "她已经全部授权了不要折腾了" (she has granted everything;
  stop pursuing it). That answers the points above and the list under "To obtain"
  below. Nobody raises it with him again: not a written document, not its scope, not her look at the frames before they ship
  (`docs/progress.md`, "Owner to-dos", item 3).

### AI marks on each output

Read from the files on 20 November 2026 (`tools/widget-bake/generation/README.md`, "Checked"):

| Output | Visible mark | Embedded record | Invisible watermark |
| --- | --- | --- | --- |
| Veo 3.1 clips (19) | none in the corners of the first, middle and last frames of every kept clip | a C2PA manifest signed by Google (`Google C2PA Core Generator Library`), source type `trainedAlgorithmicMedia`, with the action "Applied imperceptible SynthID watermark." | SynthID is in Veo's pixels (the manifest says so). Whether it survives the matte, the scaling to 0.48 px a unit and the 3x bake: **not known**, not checked (no detector was available) |
| Seedance 2.0 and 2.5 clips, Seedream 5 Pro images (Replicate) | none in the corners (Seedance 2.0 on Replicate has no watermark input; 2.5's defaults to off) | a C2PA manifest (`c2pa-rs`), software agent `BytePlus_ModelArk`, models `dreamina-seedance-2-0`, `dola-seedream-5-0-pro`, source type `trainedAlgorithmicMedia` | not known |
| Kling 2.5 clips (2, rejected) | none seen | a C2PA manifest signed by Kling AI, and an `AIGC` metadata tag (`"Label":"1","ContentProducer":"kling"`: China's implicit label) | not known |
| Dreamina downloads (JPEG) | none at full size (the operator) | none: JFIF only, no C2PA, XMP or EXIF | not known |
| The shipped PNGs, frames and fonts | none | none: the tools write plain PNGs, so the manifests were not carried over (a side effect of matting and rescaling, not a removal step) | as above |

`tools/figure-frames/ingest/matte.py` drops small pieces away from the figure ("a watermark in a corner, specks and stray
marks go"); with no visible mark in any kept clip's corners, it removed none here. China's labelling measures forbid
removing or concealing a generator's labels (Art. 10, as the research of 16 November read it); whether the app's files
should keep a provenance record is a question for the legal review.

### What Roger was asked to obtain, and what is still to decide

**To obtain: nothing more, since 5 December 2026** (the illustrator's consent, settled: above). What this list asked from 20
November to 4 December 2026, kept as the record:
1. The illustrator's consent, naming the works (her 20 original parts, the PSD, the character sheet composed from them).
2. Its scope: uploading them to the named services, knowing each takes a licence over uploads; new AI-made drawings of her
   character in her style (derivatives); commercial use in the app, its widgets, App Store screenshots and previews and
   marketing, worldwide, mainland China included; whether it is exclusive, how long it lasts, whether it passes to a buyer.
3. Credit: whether and how she is named.
4. Review: whether she approves frames before they ship (D-UI-21's open point).
5. Training: whether the services may train on her uploads (Dreamina's privacy policy allows it, with no opt-out stated),
   and no LoRA or fine-tune on her work without a separate agreement.
6. Payment, even nominal, and whether she may show the work in her portfolio.

To decide:
1. The Dreamina-made key poses in the standing, knees and seated chains: **decided the evening of 19 November 2026
   (Seattle): Roger says he has permission to use the Dreamina outputs directly ("dreamina直接用有许可").** Nothing more to
   record (settled with the illustrator's consent on 5 December 2026).
2. The terms of Replicate, Google (Veo) and BytePlus (Seedream, Seedance): **read on 26 November 2026** ("The services'
   terms", above). Replicate grants the outputs for commercial use, subject to the model makers' terms; it names none for
   these models. BytePlus does not claim the outputs and does not train on customer data without opt-in; Google's
   prohibited-use policy forbids passing generated content off as solely human-made "in order to deceive". Google's
   API terms, read on 28 December 2026: Google does not claim the outputs, and nothing in them speaks against their use in a paid
   app. Still open for the legal review: whether Google's API terms reach a Replicate customer, and whether BytePlus's terms
   bind Longroad at all.
3. AI labelling: whether to keep the manifests with the source files only, or carry a provenance note into the app's
   files, after the legal review.
4. Where the paid source files are kept for good: **decided: on Roger's T7**, "Longroad 生成素材 (generation sources)/2026-11"
   (156 files, 90 MB, every SHA-256 in `tools/widget-bake/generation/sources.sha256`), carried there by the transfer branch
   `claude/source-clips-transfer`.

## Third-party notice: WidgetAnimation (MIT)

The timer-font technique the drawn widgets play their clips with (a `Text(date, style: .timer)` in a custom font whose
seconds-pair ligatures are pictures, laid out trailing in nine slots and clipped to the last one, masked by shutter fonts) came
to this repository through the October MVP (`examples/widget-animation-mvp/`, whose README credits it to Bryce Bostwick's
WidgetAnimation, https://github.com/brycebostwick/WidgetAnimation, revision a3b1a424d22387bfcbe54f7ff3acb7335d4e418c, and
carries its licence in `examples/widget-animation-mvp/Licenses/WidgetAnimation-MIT.txt`). `Widget/DrawnFigure/DrawnFilmView.swift`
ports the MVP's `RunnerGlyph` and `RunnerLane` (`examples/widget-animation-mvp/Shared/`): `DrawnFilmGlyph` is `RunnerGlyph`
with a slot of any width, and `DrawnFilmLanes` its lane with two masks, twenty times. Whether the MVP's lines are WidgetAnimation's own cannot
be told from this repository (its source is not here); the MVP treated them as derived and kept the notice, so this does too
(the outside review's W-29, 20 November 2026). Since 28 December 2026 every build carries the
notice in the widget's bundle, `WidgetAnimation-MIT.txt` beside this file (which is in no bundle), as the letters' OFL texts are carried;
`tools/check-release-harness.sh` asks for it. The app has no acknowledgements page; one that shows both may follow:

```text
MIT License

Copyright (c) 2025 Bryce Bostwick

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
