# Ages lane: the grown-up's and the older man's drawn loops, and the run (27 November 2026, Seattle)

Roger's go, in the operator session on the evening of 26 November 2026 (Seattle): "我现在账户里还有40多块钱，你可以花", quality
first, save where possible; and the same evening: the older bodies' walks and the run need the details of real movement.
Spent: **$8.18 of the $40 cap** in round 1, $11.65 with round 2 (below) (`out/ledger.md`, estimates from the model pages; 13 generations, all succeeded).

Method: the November child's (`../loops/NOTES.md`, `../loops2/NOTES.md`), with new first frames, since the illustrator painted
these two bodies as parts only:

1. **First frames** (`tools/keyposes.js`): the parts lab's rig and renderer draw the body from her parts in a key pose (the
   walk at phase 0, the still stand, the older man's `cane_rest` at 2 s, the ground seat `sit_ground_idle` at 0.5 s) at 1.5 px
   a figure unit. `tools/prep.py` puts each on the blue key, 0.62 px a unit (grown-up) or 0.70 (older man), 720 x 1280 with
   the ground at 86 % (16:9 1280 x 720 for the seats), and records figure space's origin from the rig's hip.
2. **Seats only:** the rig's seated poses had a flat-cut coat hem (grown-up) and the stick through the body (older man), so
   Seedream 5 Pro repainted each (`*-seatstill-v1`: the rig render first, her body's painting second); the result was matted
   (`matte.py`, `keep_near=0.2` for the older man so the stick lying apart from him stays) and placed as above.
3. **Clips** (`tools/gen.py`): Veo 3.1 (new version `2a3e73bb…`, accepted, `lib/models.json`), image-to-video, 720p, 4 s, no
   audio. Walks and runs from the first frame only; stands and seats with the still as first and last frame. The prompts
   spell out each age's mechanics (heel strike and roll, arms in opposition once per stride, the coat's swing; the older
   man's short careful steps with the stick lifted, set forward and leaned on while the back arm stays still; an upright
   jog with bent arms and a flight phase).
4. **Loops**: `../lib/extract.py --lane ages`, `../loops/tools/build_walk.py --lane ages` (one gait cycle resampled to 30
   frames, each frame the nearest source frame warped by its smoothed flow; stands and seats: the clip's first quarter
   second out and back on cosine timing, blended in-betweens), `../lib/preview.py --lane ages`. Cut points chosen by the seam
   step against the median step.

## Result (`out/loops/<loop>/frame-NN.png`, 30 frames, 0.48 px a unit; previews `out/preview/<loop>.mp4`)

| Loop | Clip, source frames | Seam / median step | Natural cycle | Look at |
| --- | --- | --- | --- | --- |
| middle-walk | middle-walk-v1, 56-87 (31) | 1.00 | 1.29 s (played in 1 s) | Veo gave the coat a back slit that opens over the stepping leg (not in her painting); the near hand is behind the hip for half the cycle and ahead for the other (arms in opposition, measured) |
| old-walk | old-walk-v1, 53-87 (34) | 0.87 | 1.42 s (played in 1 s: he looks quicker than he walks) | the stick: lifted, set forward, planted, leaned on, trailing back before the next lift; frames 26-1 his torso seems to turn a little as he pushes on the stick |
| middle-stand | middle-stand-v1, 0-6 out and back | 0.12 | — | only the scarf sways; whole clip rejected for a gusty scarf, as in November |
| old-stand | old-stand-v2, 26-60 out and back | 0.59 | — | almost still: head lowered, eye open, both hands on the stick. v1 rejected: he dozed off twice; v2's first second: his face is redrawn |
| middle-seat | middle-seat-v1, 0-7 out and back | — | — | the scarf drifts out; later in the clip it flies up and he shuts his eyes |
| old-seat | none: the matted Seedream still (`out/stills/old-seat-matte.png`) | — | — | old-seat-v1 rejected: head drops, wind streaks off the hair, and the matte dropped the stick |
| child-run | child-run-v1 (from the November walk input, sha256 c304aef0…), 5-26 (21) | 0.68 | 0.875 s | upright, flight phase, arms bent and pumping, heel kick; frames 2-3 the passing leg is Veo's motion blur |
| middle-run | middle-run-v1, 53-73 (20) | 0.66 | 0.83 s | the near arm reaches out almost straight in frames 10-16, and he blinks in frames 22-24 (every second when looped). v2 (seed 7, "elbows bent") came out a walk and blinking too: rejected |

Placement: build_walk aligns each loop's face front with its still's; `build.json` beside each loop has the numbers. The seats'
and the child-run's origins are approximate (the seats: the paint box's centre; the child-run: `drawn-walking.png` matched
onto the key, correlation 0.999).

## Round 2 (Roger's look, 26 November 2026, night, Seattle): $3.47 more, $11.65 in all

Roger: "中年走路的围巾有点卡顿，老人走路手可以一只一直放在背面不动，衣服有点穿模。大人坐的姿势很喜欢衣服和腰带围巾很有质感我希望跑步时
也有这些细节，去打磨".

- **The texture he liked** is Seedream's repaint (the seat). So the walk and run first frames were repainted the same way
  (`*-walkstill-v1`, `middle-runstill-v1`: the rig pose, the seat still as the texture reference, her painting of the body),
  matted, placed, and animated. The run's pose is the rig's own run (`keyposes.js` `run:0.4`).
- **The scarf's stutter** had a root cause: in middle-walk-v1 the body repeats every 31 frames but the scarf does not (no
  cut of the clip repeats both; the scarf's step at the seam was 23 against 4-9 elsewhere), so it jumped once a second. v2's
  scarf does not repeat either, so `tools/scarf_seam.py` spreads the scarf's jump over the second (optical flow from frame 0
  to the frame after 29, applied k/30 at frame k inside a feathered mask of the scarf's red; the body is untouched): the
  scarf's step at the seam went from 19.9 to 10.7 against a median of 12.3.
- **The older man's back hand:** in old-walk-v2 it is in all 30 frames and moves 12 px sideways (v1: 26 px; up and down 36
  px against 92, mostly the body's bob). What read as clothes clipping is his front arm passing across the waistcoat as the
  stick trails behind; v3 (seed 7, "the stick always stays in front of him") does the same at the same phase, rejected.

| Loop | Clip, source frames | Seam / median | Replaces |
| --- | --- | --- | --- |
| middle-walk2 | middle-walk-v2, 42-73 (31), scarf seam fixed | 0.81 | middle-walk |
| old-walk2 | old-walk-v2, 54-88 (34) | 0.81 | old-walk |
| middle-run2 | middle-run-v3, 62-83 (21) | 0.52 | middle-run |

The run's and the walks' origins are the paint box's centre (no rig hip for a repainted still).

## Open

- Loop length: the older man's 1.42 s cycle played in 1 s; the sequence lanes can carry L seconds (a 2 s, two-cycle loop at
  1.42x is the same speed; 3 s would be 0.94x). For the lead and Roger.
- The older man's stand and seat barely move. Options: keep them still; or another generator for a breath only.
- Nothing here is baked into the widget or wired into the app; the illustrator's look and consent (D-UI-21) are owed first.
