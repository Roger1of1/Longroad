# Pilot: the new older man's walk loop (10 December 2026)

> Made between about 14:54 and 15:10 on 10 December 2026 in Seattle (22:54–23:10 UTC). These are AI-generated design
> proposals, not in the app. Nothing in the app, the widget, `tools/widget-bake/drawn-ages/` or the bake was changed. The
> main line decides whether this loop replaces `old-walk11-3s`.

## Roger's decisions

- 10 December 2026, about 14:35 Seattle: "我喜欢下排。继续。" ("I like the bottom row. Carry on.") The family is final:
  `../final/`, with `../final/older-man.png` as the older man.
- 10 December 2026, about 14:50 Seattle: "试做老人走路" ("Try making the older man's walk.") He set a cap of **3 US dollars**
  for this pilot, separate from the design rounds' 1.77.

## Files

| Path | What |
| --- | --- |
| `frame-00.png` … `frame-89.png` | the loop: 90 frames at 30 fps (3 s), one gait cycle, matted on transparency, 0.48 px a figure unit, canvas 316 × 615, origin (145, 606) |
| `build.json` | the build record in `old-walk11-3s`'s format (clip, start, length, keys, times, ground and face numbers, samples), plus `headPatch`: the blink mend |
| `contact.png` | every 3rd frame, numbered |
| `walk.gif` | the loop on white at 0.7 × size; GIF delays alternate 30/40/30 ms, so 30 fps on average |
| `compare.gif` | `old-walk11-3s` ("现在") beside the new loop ("新老人"), at the same figure height on one ground line, 30 fps on average |
| `keys/key-1.jpg`, `key-2.jpg`, `key-3.jpg` | the three walking key candidates (nano-banana output) |
| `keys/key-1-on-blue.png` | the chosen key, matted and placed on the blue key at 720 × 1280: the exact image Veo was given |
| `keys/pose-ref.png` | `old-walk11-3s` frame 00 on white, the pose reference for key-1 and key-2 |
| `clips/oldnew-walk-v1.mp4` | the chosen clip (1.5 MB) |
| `clips/oldnew-walk-v2.mp4` | the rejected second clip (1.4 MB) |
| `tools/` | this pilot's own scripts and prompts: `matte_white.py`, `veo.py`, `contact_loop.py`, `gifs.py`, `eyes.py`, and the prompt texts |

## Method (the ages lane's, `tools/widget-bake/generation/ages/NOTES.md`)

1. **Walking key.** `google/nano-banana` edited `../final/older-man.png` into a mid-stride pose with the head up, the stick
   planted ahead and the far hand on the small of his back. Three tries:
   - `key-1` and `key-2` also had `old-walk11-3s` frame 00 as a pose-only reference;
   - `key-3` had no pose reference.
2. **On the key.** `tools/matte_white.py` matted key-1 off its white background:
   - the white connected to the border, plus one 9,490 px enclosed gap between the stick and the front leg;
   - soft edges, with their colour un-mixed from the white.

   The lane's `ages/tools/prep.py` then placed it on the blue key (8, 60, 250) at 0.70 px a unit, ground at row 1101 (86 %),
   720 × 1280. It used `--src-ppu 0.889915 --src-ground 1175`, so his height matches `old-walk11-3s`'s: 589 loop px at
   0.48 px a unit, 1,227 units.
3. **Clip.** Veo 3.1 image-to-video (`tools/veo.py`), with `old-walk-v7`'s settings:
   - the key as both first and last frame;
   - 720p, 9:16, 4 s, no audio;
   - seed 7 (v2: seed 11);
   - version `2a3e73bb…`, which is `lib/models.json`'s.

   The prompt is the ages lane's head-up older-man walk (`OLD_WALK7` in `ages/tools/gen.py`): short careful steps; the stick
   lifted, set forward, planted and leaned on; the back arm still; the head up, never looking at the ground. Its look
   sentences were rewritten for the new design.
4. **Loop.** With the lane's tools, in a work folder outside the repository:
   - `lib/extract.py --lane ages oldnew-walk-v1` decoded and matted 96 frames at 24 fps;
   - `loops/tools/measure.py` found the best cycle: 52 frames from frame 14 (seam 1.30 against a median step of 3.09);
   - `loops/tools/build_walk.py --lane ages oldnew-walk-3s oldnew-walk-v1 --start 14 --length 52 --frames 90 --still
     oldnew-walk --no-snap --warp-nearest --flow-sigma 16` built 90 frames from that one cycle;
   - `ages/tools/head_patch.py` mended a blink.

   The cycle is 2.17 s of clip, so the 3 s loop plays at 0.72 × the clip's pace. That is about the "one step every second
   and a half" the prompt asked for, and a little slower than `old-walk11-3s`, which plays at 0.98 × its own clip.
5. **The blink.** Source frames 11–17 shut the eye; these are loop frames 0–6, and frame 7 is half open. I laid open-eyed
   heads with `head_patch.py`:
   - loop frame 89's head over frames 0–3 (match 0.935–0.951);
   - frame 9's head over frames 4–7 (match 0.955–0.972).

   Afterwards the eye is open in all 90 frames (`tools/eyes.py`, dark eye pixels per frame). The clip blinks again at
   source 67–72, outside the cycle.

## How the design held up in motion (frame by frame, from the contact sheets and close-ups)

- **Face and eyes:** pass. The face, the dark eye with its highlight, the soft brow, the smile and the blush stay in every
  frame. The glasses stay small and thin, and the eye shows through the lens; they never grow or cover it. The head stays
  up and looks ahead.
- **Vest, shirt, scarf:** pass. The quilted squares, the cream sleeve and the red scarf keep their design. The scarf's tail
  only sways a little. The back arm shows as a cream bulge under the scarf's tail, as in the key.
- **Washes:** pass. They stay the final's soft, even washes, with no stains or blotches. Veo softens the paper grain a
  little.
- **Hands:** pass. The front hand stays a hand on the crook in every frame.
- **Cane:** partly. It stays one straight stick and moves in a real rhythm:
  - lifted and swung forward about frames 18–28;
  - planted well ahead about 30;
  - leaned on as he passes it;
  - trailing back.

  For about a third of the loop (frames 0–14 and 76–88), though, it trails behind his front foot and crosses between his
  legs. The prompt asked for it always a little ahead.
- **Feet:** pass. A walk in place, as in the lane's loops: the feet meet the ground line, and the planted foot holds its
  place while the other steps, with no skating or jitter. In frames 46–52 the passing legs overlap at the knees, which
  reads a little cramped.
- **Join:** small. Seam steps from the lane's `review/loopscan.py`:
  - waist 7.63 and feet 13.87, against medians of 6.13 and 10.03;
  - the head band's seam step is 9.28 against a median of 4.50. It is the largest head step, but by the tool's measure none
    stands out. It comes from the body and scarf at the clip's join, not from the patch: the unpatched loop had 8.73.

  `old-walk11-3s`, for comparison: head 7.34 against 6.72.
- **Holes:** only the real gaps between the legs and the stick, plus three small soft specks (alpha 168–195) at frames
  82–83 by the near foot (`review/holes.py`).

## Not done (for the main line)

- The cane's trailing back between the legs is not fixed. Fixing it means a new clip or the stick laid as its own layer.
- Not baked, not placed against the app's ground slopes.
- No `generations.jsonl` or lane-ledger rows were written; this pilot's own record is below.

## Rejected

- **key-2:** it lost the scarf's tail, painted flatter than the final, and drew a bulky arm wrapped behind the back.
- **key-3** (no pose reference): it lost the scarf's tail and painted flatter, and its back arm reads as a big sleeve
  behind him.
- **Clip v2** (seed 11, a stricter cane wording: "never between or behind his legs … never trails back"):
  - it blinks three times (source frames 11–19, 51–56 and 74–80), so every cycle window would need mending;
  - its stick still trails between the legs (about frames 13–17 and 49–53);
  - its cycle is faster (about 36 frames).

  It is no better than v1, so v1 is kept.

## Prompts

**Key, with pose reference** (`tools/key-prompt-pose.txt`; image 1 `../final/older-man.png`, image 2 `keys/pose-ref.png`):

> Image 1 is the character and the painting: keep this old man exactly as he is drawn and painted in image 1: the same face, the same eye with its small highlight seen clearly through the thin round wire glasses, the same eyebrow, nose and gentle smile, the same white side-swept hair, the same mustard quilted vest over the cream long-sleeved shirt, the same red scarf, the same brown trousers and dark shoes, the same wooden walking stick with its crook handle, the same thin dark outline and the same soft watercolour washes, colours and proportions. Image 2 is for the pose only; take nothing else from it, not its colours, its clothes, its face or its painting. Redraw the old man of image 1 in image 2's walking pose: strict side view facing right, caught mid-stride, the near leg stepping forward with its heel just set down and the far leg behind on its toes, short careful steps; his near hand holds the stick by its crook handle, the stick straight and planted a little ahead of his front foot, and he leans a little on it; his far arm is bent behind him, the hand resting on the small of his back. His head is up, his face level, looking straight ahead, never down; his shoulders softly rounded. Full body from head to shoes, nothing cropped, the same size as in image 1. Plain pure white background, no ground, no shadow, no text.

**Key, no pose reference** (`tools/key-prompt-nopose.txt`; image 1 only): the same text, with "Image 2 is for the pose
only; … in image 2's walking pose:" replaced by "Redraw him walking:".

**Clip v1** (`tools/clip-v1-prompt.txt`, negative `tools/clip-v1-negative.txt`):

> An old man painted in a soft hand-painted watercolour picture-book style, seen in strict side view facing right, on a plain flat blue background. He walks in place, as if on a treadmill: he keeps walking but stays in the same spot in the centre of the frame and never moves forward. A slow, careful old man's walk, about one step every second and a half: he looks straight ahead the whole time, his face level and his eye on the way ahead, never down at the ground; his shoulders stay softly rounded and he leans a little on the stick, a little effort in each step, steady and unhurried; his knees a little bent; short steps, the feet lifted only a little and set down carefully. His near hand holds the wooden walking stick by its crook handle: the stick stays one straight stick, always in front of him, its tip planted a little ahead of his front foot; he leans a little on it and, as his body comes level with it, lifts it and sets it forward again; the stick moves from the wrist and elbow. His far arm stays bent behind him exactly as in the first frame, the hand resting on the small of his back; it does not move at all, the whole time. His head stays up: it never drops or nods towards the ground. The red scarf stays wrapped round his neck below his chin; its tail hangs down his back and only sways gently with his steps, it never flies up. His body stays in strict side view and never turns. Smooth, continuous, unhurried motion. Keep exactly the same character as the first frame in every frame: the same face in profile, the same soft round face, the dark eye with its small highlight clearly visible through the thin round wire glasses, the glasses always small and thin and never covering the eye, the short soft eyebrow, the gentle smile, the round blush, the white side-swept hair, the red scarf, the mustard quilted vest with its stitched squares over the cream long-sleeved shirt, the brown trousers, the dark shoes, the wooden stick with its crook handle, the thin dark outline and the soft, even watercolour washes, in the same colours; no stains, no blotches, no new lines or wrinkles on the face. He stays in strict profile facing right the whole time and never turns towards the camera. Locked-off camera: no zoom, no pan, no cut, the framing never changes. No ground, no shadow, no other objects, no text.

Negative: `old-walk-v7`'s, plus terms for the new design (bent, broken or extra sticks; large, thick or dark glasses, or
glasses hiding the eye; stains, blotches, dirty marks; the scarf flying). The full text is in the file.

**Clip v2** (`tools/clip-v2-prompt.txt`, `tools/clip-v2-negative.txt`): v1's, with the stick's sentence made "always in
front of his body and never between or behind his legs … as soon as his body comes level with it he lifts it and sets it
forward again, so the stick never trails back past his front foot". The negative adds "stick between the legs, stick behind
the legs, stick trailing behind, stick sloping backwards".

## Every paid generation

| Name | Model | Inputs | Seed | Cost | Prediction ID | Created (UTC) | Kept |
| --- | --- | --- | --- | --- | --- | --- | --- |
| key-1 | google/nano-banana | older-man, pose-ref | none | $0.039 | tarx4hpyy1rmy0d2c8n9rchwkm | 22:55:06 | yes, the key |
| key-2 | google/nano-banana | older-man, pose-ref | none | $0.039 | apwy55q3x1rmt0d2c8nacze4jm | 22:55:07 | no |
| key-3 | google/nano-banana | older-man | none | $0.039 | 0qq4wzq7t1rmw0d2c8n8qzwwr4 | 22:55:08 | no |
| oldnew-walk-v1 | google/veo-3.1 (`2a3e73bb…`) | key-1-on-blue (sha256 bc7cd097…), first and last frame | 7 | $0.80 | dt8zj8hn0drmr0d2c8pb34ferr | 22:56:34 | yes, the loop |
| oldnew-walk-v2 | google/veo-3.1 (`2a3e73bb…`) | the same key | 11 | $0.80 | 1xqc7fdrb1rmt0d2c8rtc7gcqr | 23:02:35 | no |

Prices are from the models' Replicate pages, read 10 December 2026: nano-banana $0.039 an image; Veo 3.1 $0.20 a second
without audio. All on 10 December 2026 (UTC; 14:55–15:03 Seattle).

**Total: $1.717 of the pilot's $3.00 cap** (3 × $0.039 + 2 × $0.80). No other paid calls.

## Not in git

The 96-frame raw and matted sequences of both clips and the loop's intermediates are in the session's scratch work folder
(`genwork/ages/work/`, `genwork/ages/oldnew-walk-3s.unpatched`), which is not durable. Everything else above is here.

## Retry for the cane (10 December 2026, evening, Seattle)

> Made between about 16:10 and 16:45 on 10 December 2026 in Seattle (00:10–00:45 UTC on 11 December).

Roger saw `compare.gif` and said, on 10 December 2026 at about 16:05 Seattle: "再试一次拐杖" ("try the cane once more"). He
liked the rest: the face, the eyes, the vest and the washes. The budget was what was left of the pilot's $3, about $1.28.

### Recommendation: `v2-loop/`, rebuilt from clip v2 for free

- **Where it comes from:** clip v2 (seed 11), source frames 58 to 94. That is the gait cycle in which the cane trails least,
  with a seam of 0.91 × the median step (`tools/seams.py`).
- **Timing:** it is one 1.5 s cycle, built as 45 frames and played twice in the 3 s loop. That is 0.8 × the clip's pace,
  and the same tempo as `old-walk11-3s`, which plays two cycles in 3 s. One cycle stretched over 90 frames was tried first.
  At 0.5 × pace every step was small, so the join stood out: 3.4 × the median step at the waist.
- **Built with the lane's tools:**
  - `loops/tools/build_walk.py --lane ages oldnew-walk2c oldnew-walk-v2 --start 58 --length 36 --frames 45 --still
    oldnew-walk --no-snap --warp-nearest --flow-sigma 16`;
  - a blink (source 74 to 80, cycle frames 20 to 28) mended with `ages/tools/head_patch.py`: the head of frame 19 over
    20–24 (match 0.94–0.97) and the head of frame 29 over 25–28 (match 0.96–0.98). The eye is open in all 90 frames.
- **The join:** the cycle did not quite close at the waist. The torso sat a few pixels further back at the end, and the
  hand and crook sat differently. `tools/seam_spread.py` spreads that last step over the cycle's last 8 frames (37–44, weights
  1/9 to 8/9) along one optical flow from frame 44 to frame 0, smoothed with sigma 11. It uses `lib/build_loop.py`'s flow
  and warp, and is recorded in `build.json` as `seamSpread`. No tearing was seen in those frames.
- **Then repeated:** frame k is cycle frame k mod 45, recorded in `build.json` as `repeat`.
- **Canvas:** 305 × 613, origin (136, 598), 0.48 px a unit.
- **Join, measured by `review/loopscan.py`:** no step stands out anywhere.

  | Band | Seam step | Median step |
  | --- | --- | --- |
  | Head | 2.53 | 4.90 |
  | Waist | 10.33 | 8.65 |
  | Feet | 4.73 | 15.36 |

- **Holes:** only the real gaps between the legs and the stick, plus one 49 px soft speck (alpha 68) at frames 36 and 81
  by the front shoe.

### The cane, counted frame by frame (the cane tip against the front foot, feet strips at full size)

| Loop | Tip behind the front foot, between the legs | Tip level with the front shoe | Tip clearly ahead |
| --- | --- | --- | --- |
| v1's loop (`frame-*.png` above) | about 30 of 90 (0–14 and 74–88) | about 16 (58–72) | the rest |
| **v2-loop** | **8 of 90** (cycle frames 26–29, twice) | 42 (cycle 0–5 and 30–44, twice) | 40 (cycle 6–25, twice) |

In v2-loop the stick trails only for a moment, as the near leg swings through past it. For the rest of the cycle the tip
is planted ahead, or beside the front shoe while he leans on it. It is not always ahead of the toe: for about half the
cycle it stands at the front shoe. In every frame it stays one straight stick.

`cane.png` shows v1's trailing frames (0, 4, 8, 12, 76, 80, 84, 88), labelled "原来的试做", above the same frames of
v2-loop, labelled "再试一次".

The design holds as in v1, frame by frame: the face, the eye seen through the thin glasses, the vest, the scarf, the washes
and the hands. The feet stay on the ground line with no sliding. In cycle frames 26–29 the legs cross at the knees.

### Files

- `v2-loop/`: `frame-00.png` … `frame-89.png`, `build.json`, `contact.png` (every third frame), `walk.gif`, and
  `compare.gif` (`old-walk11-3s` as "现在" beside v2-loop as "新老人"). The GIFs average 30 fps.
- `cane.png`.
- `clips/oldnew-walk-v3.mp4`: the new clip, which was rejected.
- `tools/`: `seam_spread.py`, `seams.py`, `loopfeet.py`, `cane.py`, `clip-v3-prompt.txt` and `clip-v3-negative.txt`.

### The new clip v3 (rejected)

v3 is Veo 3.1 with the same key on blue as first and last frame, 720p, 4 s, no audio, and seed 23. Its prompt is v1's with
the stick's sentence replaced by a description tied to the far leg. Everything else, including the design words and the
negative prompt, is v1's.

> His near hand holds the wooden walking stick by its crook handle, and the stick stays one straight stick. He walks the way a person with a cane really walks, the stick moving together with his far leg: his far leg and the stick swing forward together and land together, the stick's tip set down on the ground a little ahead of his front foot; then he steps through with his near leg while he leans a little of his weight onto the stick; just before his body comes level with the stick, he lifts it again and swings it forward together with his far leg for the next step. So the stick's tip is always ahead of his front foot, in front of his body; the stick moves from the wrist and elbow, its tip lifted only a little.

Rejected:
- it still trails between the legs at about source frames 12–22;
- from about 33 to 53 it swings the stick far out ahead with the tip in the air, which reads as waving the stick;
- it blinks at about 23–27 and 45.

It is no better than v2's best cycle. No new key was made: v1's key already has the stick planted beside the front foot.

### Paid in the retry

| Name | Model | Inputs | Seed | Cost | Prediction ID | Created (UTC) | Kept |
| --- | --- | --- | --- | --- | --- | --- | --- |
| oldnew-walk-v3 | google/veo-3.1 (`2a3e73bb…`) | key-1-on-blue, first and last frame | 23 | $0.80 | 74mzaf3dtsrmy0d2c9r8thkry0 | 00:11:05, 11 December | no |

**Pilot total: $2.517 of the $3.00 cap.** That is 3 × $0.039 for the keys and 3 × $0.80 for the clips. The $0.48 left does
not cover another Veo clip, so the pilot's paid work is finished.

### If the main line wants the tip always ahead

A stick laid as its own layer would do it. It needs:
- per frame, the hand's grip point (from the wrist and crook);
- one straight stick drawn from the grip to a tip planted ahead of the front foot, following its own simple plant, lean
  and lift curve;
- the stick painted from the key's own stick pixels;
- the video's stick removed under it, filling the trousers and shoes behind it from the neighbouring frames, as the round
  10 tools did at the waist (a master plus a per-frame carry).
