# v4 motion: the grown-up's and the older man's base loops from Three Ages v4 (14–15 December 2026)

> Made between about 22:50 on 14 December and 00:30 on 15 December 2026 in Seattle (06:50–08:30 UTC on 15 December). These
> are AI-generated proposals for Roger's review, not in the app. Nothing in `tools/widget-bake/drawn-ages`, App, Widget or
> the bake was changed. Roger reviews the videos before anything goes into code.

Roger (14 December 2026, about 22:40 Seattle), verbatim: "按你的意见，但是同时因为我晚上要睡觉，我不会去沟通 GPT 让它生成图，所以都得通过你这边连接的那个 API 去做。然后你把预算控制在15刀之内，今晚去按你的思路做吧。整体看来我觉得可以，然后明天我检查一下结果。" He set Three Ages v4 as the character baseline: "v4是对的，final那个已经过时了".

**Baseline:** `docs/ui-artist/three-ages/Three-Ages-v4.png` on `codex/recommended-coastal-walk` (`a07aa0f2`), read only. It was
cut at the README's source crops: middle `736, 0, 800, 2304`; old `1560, 0, 800, 2304`; soles at y = 2198. Nothing from
`final/`, the 10 December packs or the current packs' frames was used as a look reference. The child is not redone here.

## What is here

| Folder | Replaces | Frames at 30 fps | Clip, source window | Height | Canvas, origin (0.48 px a unit) |
| --- | --- | --- | --- | --- | --- |
| `middle-stand-v4` | `middle-stand2b` | 30, out and back | middle-stand-v4-c2, 16–36 | 1,458 units | 181 × 716, (92, 708) |
| `middle-walk-v4` | `middle-walk2` | 30, one cycle | middle-walk-v4-c1, 58–89 | about 1,460 | 350 × 719, (152, 710) |
| `middle-seat-v4` | `middle-seat-b` | 30, out and back | middle-seat-v4-c1, 0–16 | 1,012 | 445 × 505, (221, 498) |
| `middle-run-v4` | `middle-run2-2s` | 60, one cycle played twice | middle-run-v4-c1, 10–32 | 1,540 (key) | 444 × 776, (228, 767) |
| `old-stand-v4` | `old-stand3b` | 60, out and back | old-stand-v4-c3, 76–93 | 1,399 (0.96 × 1,458) | 243 × 689, (119, 681) |
| `old-walk-v4` | `old-walk11-3s` | 90, one cycle played twice | old-walk-v4-c1, 38–77 | about 1,400 | 327 × 693, (153, 684) |
| `old-seat-v4a` | `old-seat3b` | 60, out and back | old-seat-v4a-c1, 80–95 | 1,003 | 392 × 498, (222, 491) |
| `old-seat-v4b` | (choice B) | 60, out and back | old-seat-v4b-c1, 87–95 | 937 | 390 × 466, (196, 459) |

Heights are in figure units at the pack scale (pxPerUnit 0.48). Each pack folder holds:
- `frame-NN.png` with its `build.json`, in the current packs' format, plus `headPatch`, `seamSpread`, `repeat` and the road
  speed where they apply;
- `contact.png`;
- `loop.gif`;
- `compare.gif`: the current pack, labelled "现在", beside the new one, labelled "新的", **at one common scale**, so the
  older man's new upright height shows.

Also here:
- `family.gif`: the current child, the new grown-up and the new older man at one scale on one ground line. They stand
  (2 s), walk (3 s), then sit (2 s), with the older man's seat A and seat B side by side, labelled "老人 A" and "老人 B".
- `coast-middle.mp4`, `coast-old-a.mp4` and `coast-old-b.mp4`, each with a GIF 640 px wide: the review videos in the
  coastal scene (below).
- `keys/`: every key candidate, the chosen ones named `*-CHOSEN.jpg`, and the six keys as given to Veo on the blue key
  (`*-on-blue.png`).
- `clips/`: all 11 Veo clips.
- `tools/`: the prompts (`k8_*.txt` for keys, `v8_*.txt` and `v8_*_neg.txt` for clips, with `2` and `3` marking retries)
  and the scripts.

## Method (the ages lane's, as on 10 December)

1. **Keys.**
   - The two stands are the v4 crops themselves, matted off white (`tools/matte_white.py`: border-connected white, large
     enclosed gaps, edges un-mixed).
   - The other keys are `google/nano-banana` edits, with image 1 the figure's v4 crop and the pose described in words. No
     pose-reference image was used.
   - Each key went onto the blue key (8, 60, 250) with the lane's `ages/tools/prep.py` at 720 × 1280, ground at 86 %: 0.62 px
     a unit for the grown-up and 0.70 for the older man. The seats are on 9:16 keys too, because on 16:9 at these heights
     they would not fit.
2. **Scale: one per figure.**
   - On the v4 sheet the grown-up is 2,094 px tall: 1,458 units, 1.436 px a unit. At the same source scale the older man is
     2,010 px: **1,399 units, 96 %**.
   - Every new key was scaled so its head matches its own stand's head at the pack scale (`tools/headh.py`: crown to the
     scarf's top edge under the face). The grown-up's head is 230.5 units, the older man's 238.1.
   - Nothing was fitted to the current packs' heights. The seats and the run come out at the heights in the table.
3. **Clips.** Veo 3.1 (`2a3e73bb…`), image to video, 720p, 4 s, no audio, 9:16.
   - Stands and seats: the key as first and last frame.
   - Walks and run: the first frame only. Both walks start from their stand key.
   - The prompts are the lane's templates with v4's look sentences: the bright lemon-yellow belted trench coat with its folded
     collar and cuff strap; the plain yellow vest with no quilting and the cream sleeves; the eye visible through the small
     round glasses.
   - Fixes from 10 December:
     - stands and seats ask for no wind, a still scarf and a calm breath with the mouth closed;
     - the grown-up's walk asks for arms swinging clearly in opposition and the scarf swaying only with the steps;
     - the run asks for the coat's inside in the same yellow;
     - the older man's walk asks for the cane set forward and planted with each step, straight and whole, never trailing or
       passing through him;
     - seat B asks for the cane upright and still in both hands.
4. **Loops:** the lane's `lib/extract.py` and `loops/tools/build_walk.py`, with `tools/seams.py` for cycles.
   - Stands and seats: `--pingpong` over a calm window with the eye open.
   - Walks and the run: `--warp-nearest --flow-sigma 16`, the ground at the cycle's lowest foot contact.
   - The older man's walk and the run: one cycle built, its join spread over the last frames (`tools/seam_spread.py`), then
     played twice.
   - Blinks were mended with the lane's `ages/tools/head_patch.py`.
5. **Road speed** (`tools/roadspeed.py`, in each walk's `build.json`). It is the median horizontal optical flow of the pixels
   within 6 px of the ground line, frame to frame, which is where the planted foot (and the planted cane tip) is. The raw
   list is kept as `roadPxPerFrameRaw`. At double support the pushing-off foot reads low or even negative, so
   `roadPxPerFrameList` is a five-frame circular median with negatives filled; `roadPxPerFrame` is its mean. All in canvas
   px a frame at 0.48 px a unit.

   | Loop | Mean | Range | Natural cycle |
   | --- | --- | --- | --- |
   | Grown-up's walk | 13.0 | 9.2–17.5 | 31 frames at 24 fps, **1.29 s**, played in 1.0 s |
   | Older man's walk | 4.9 | 1.4–7.4 | 39 frames, **1.63 s**, played in 1.5 s, twice in 3 s |
   | Run | 26.3 | 23.1–31.6 | 22 frames, **0.92 s**, played in 1.0 s, twice in 2 s |

## Checks, pack by pack

Contact sheets, face close-ups, the torso's area per frame (`tools/torso.py`), dark eye pixels per frame
(`tools/eyes.py`), and the lane's `review/loopscan.py` and `review/holes.py`.

- **middle-stand-v4.**
  - The v4 grown-up as drawn: lemon trench coat, folded collar, belt and buckle, cuff strap; the scarf hanging still; the
    eye open.
  - A gentle breath: head steps median 2.7, waist 3.6; nothing stands out; the seam is 0.3.
  - Take 1 was rejected. It held still for 17 frames, then swelled 13 % (the chest ballooning) and blinked.
  - Take 2's window starts after its blink (source 8–13).
- **middle-walk-v4.**
  - Heel strike and roll; both arms swing clearly in opposition (more than in `middle-walk2`); the coat's hem opens over
    the stepping leg; the scarf sways a little with the steps.
  - Seam: head 4.0, waist 10.1, feet 17.5, against medians of 5.8, 10.2 and 22.3.
- **middle-seat-v4.**
  - On the ground with knees up, both hands on the knees and the coat spread round him. The belt shows; the scarf tail
    hangs still.
  - A breath of about 3 % of the torso's area, out and back; the clip has him talk later, outside the window.
- **middle-run-v4.**
  - Upright, the elbows bent and the near arm never straight; a flight phase; the heel kick; the scarf trails.
  - The coat's inside reads as a deeper yellow, not the old orange lining, though it is a little darker than the outside.
  - From source 33 to 50 his eyes close, so the cycle (source 10–32) avoids it. Two or three whole cycles across it closed
    badly (seams 1.3–1.4 × the median step), so one cycle is played twice.
- **old-stand-v4.**
  - Upright, near hand on the crook, the cane's tip planted, the eye clear through the glasses, the scarf still. A calm,
    small breath.
  - Take 1 was rejected: still for 18 frames, then the belly ballooned 10 % and he blinked and looked away.
  - Take 2 was rejected: he lifted his hand off the cane and gestured (source 9–37).
  - Take 3 pinned the hand to the crook. Its window was first 26–50, but there his mouth is an open smile with the dark
    inside showing; out and back, it read as talking or chewing (the outside session's review of 15 December).
  - **Now 76–93:** a closed smile as v4 draws it, the eye open, the head steady, in all 60 frames (checked on a fixed-crop
    head grid). Source 21–54 is the open smile, 67–72 slightly open, and 5–19 and 95 are blinks.
- **old-walk-v4.**
  - Short careful steps, head up. The cane stays one straight, whole stick and is planted at or ahead of the front foot
    through most of the cycle; for a few frames it stands level with the front shoe.
  - The clip's cycle did not close (seam 1.67 × the median step). Its join is spread over the last 8 frames (no tearing
    seen), and the cycle is played twice.
  - A blink at cycle frames 6–12 is mended: the head of frame 5 over 6–9 and of frame 13 over 10–12, match 0.94–0.98. The
    head steps 1.9 × the median at 12→13, where the mended head meets the drawn one; small at 30 fps.
- **old-seat-v4a.**
  - On the ground with knees up, both hands on the knees; the cane lies straight and whole on the ground in front of his
    feet, never through him; the scarf is still; the eye shows through the glasses.
  - The first window, 0–14, ran into a nod. In the loop's middle his head dropped and his eyes closed, which reads as dozing
    off (the review of 15 December).
  - **Now 80–95:** head up, eye open, mouth closed, in all 60 frames (fixed-crop head grid). The breath is small.
  - The matte needed `--keep-near 0.6` to keep the cane.
  - **For the planned `old.seatDoze` move:** clip `old-seat-v4a-c1` (`clips/old-seat-v4a-c1.mp4`, prediction
    332h32h5q5rmy0d2f1xsbvyk5g) nods off twice: the head drops and the eyes close over **source frames 3–24** and **50–75**,
    rising again at 25–27 and 76–79. Between them, 27–47, he talks with the mouth open. The clip is kept.
- **old-seat-v4b.**
  - On the ground with knees up; the cane stands upright in front of his feet, the tip on the ground, both hands on its
    crook; it stays still and never passes through his legs. The scarf is still.
  - The first window, 0–12, ran into a slow eye-close: a wedge inside the glasses at loop frames 18–42, reading as dozing
    or a very slow blink (the review of 15 December).
  - **Now 87–95:** eye open and mouth closed in all 60 frames (fixed-crop head grid). Its breath is the smallest of the
    seats.
  - Elsewhere the clip has slow eye-closes at source 7–14 and 72–85, and talking with drawn breath marks at 15–70.

**Face check, every frame of all eight packs** (15 December, after the review): fixed-crop head grids, where the box round
frame 0's head is kept for every frame so a nod shows. Checked:
- the eye is open;
- the mouth is closed (the run and walks included);
- no nod;
- no blink.

The grown-up's seat deepens its closed smile a little at loop frames 11–14; the mouth stays closed. `tools/eyes.py` had
not flagged the three faults, so these grids replace it as the check.

**What still falls short:**
- **Breath.** The seats breathe visibly. The stands breathe only gently: a clearly visible breath made Veo inflate the body,
  so the stands were re-made with a calm one. The grown-up's stand moves more than the older man's.
- **The older man's stand and seats** breathe only a little. Their clips are calm, with the face as v4 draws it, only in
  short windows (17, 15 and 8 source frames), each played out and back over 2 s. Seat B moves least.
- **The run's coat inside** is a slightly deeper yellow than the outside.
- **The older man's walk** has a small head step where the blink was mended, and the cane stands level with the front shoe
  for a few frames rather than always ahead.
- **Brushwork.** The keys from nano-banana (the seats and the run) are a little flatter than the v4 sheet's watercolour;
  the stands and walks start from v4's own painting.
- **Transitions.** There is no sit-down or stand-up drawing; the review videos cross-fade between states.

## Review videos: the figure in the coastal scene

`coast-middle.mp4`, `coast-old-a.mp4` and `coast-old-b.mp4` (H.264, 1280 × 720, 30 fps, 15 s), with GIFs 640 px wide at
15 fps. They are made by `tools/coast.py` from `examples/coastal-walk/Journey/` on `codex/recommended-coastal-walk`, laid out
as `App/CoastalWalk.swift`:
- a frame 1000 units tall;
- `bay.jpg` 2571 × 857 at top 0, its lighthouse at 0.86 of the width, moving at 0.061 × the road;
- `dunes.png` strip 967 × 148 at y 555, moving at 0.29 ×;
- `path.png` strip 1380 × 132 at y 662, moving at 1 ×;
- the ground at y 723;
- a soft brown shadow ellipse 112 × 11 at the feet;
- `bank.png` strip 1547 × 300 at y 705, moving at 1.18 ×, drawn over the figure.

The grown-up is 281 units tall (1,458 pack units), and the older man is at the same factor, so 96 % of that. The timeline:
- **0–6 s:** walking, with the road moving by the walk's measured foot travel (`roadPxPerFrameList`), so the planted foot
  does not slide;
- **6–10 s:** standing;
- **10–15 s:** seated (seat A or B).

There are 0.3 s cross-fades between the states, since no sit-down drawing exists.

## Ledger (Replicate; prices from the model pages: nano-banana $0.039 an image, Veo 3.1 $0.20 a second without audio)

All on 15 December 2026 UTC (14 December, 22:52–23:18 Seattle).

| Name | Model | Input | Seed | Cost | Prediction ID | Created (UTC) | Used |
| --- | --- | --- | --- | --- | --- | --- | --- |
| mseat-1 | google/nano-banana | v4 middle crop | none | $0.039 | fzedye23x5rmy0d2f1wtfmd384 | 06:52:22 | yes: middle-seat key |
| mseat-2 | google/nano-banana | v4 middle crop | none | $0.039 | 7ff7pwa7m1rmw0d2f1ws18k1tw | 06:52:23 | no: faces left |
| mrun-1 | google/nano-banana | v4 middle crop | none | $0.039 | p34xcttbkxrmw0d2f1wrjxtgwc | 06:52:24 | no |
| mrun-2 | google/nano-banana | v4 middle crop | none | $0.039 | r773vgaff9rmw0d2f1wrgnvsa8 | 06:52:25 | yes: run key |
| oseatA-1 | google/nano-banana | v4 old crop | none | $0.039 | n0jmtvjkjnrmt0d2f1wrkrer1w | 06:52:26 | yes: seat A key |
| oseatA-2 | google/nano-banana | v4 old crop | none | $0.039 | 0antyyaqa9rmt0d2f1ws1xg9n4 | 06:52:27 | no: faces left |
| oseatB-1 | google/nano-banana | v4 old crop | none | $0.039 | 9e50haav61rmr0d2f1wvwpyhn8 | 06:52:28 | no: scarf fringe |
| oseatB-2 | google/nano-banana | v4 old crop | none | $0.039 | atm5n4jz3srmy0d2f1wr6z6tkm | 06:52:29 | no: scarf tail lost |
| oseatB-3 | google/nano-banana | v4 old crop | none | $0.039 | f8zssbk2z5rmw0d2f1wt19kc0w | 06:52:30 | yes: seat B key |
| middle-stand-v4-c1 | google/veo-3.1 | middle-standv4 key, first and last | 23 | $0.80 | 9r2jypfrssrmw0d2f1x83g29vr | 06:54:14 | no: swelled, blinked |
| middle-walk-v4-c1 | google/veo-3.1 | middle-standv4 key, first only | 23 | $0.80 | a0demkfyp9rmt0d2f1xazwhx40 | 06:54:16 | yes |
| middle-seat-v4-c1 | google/veo-3.1 | middle-seatv4 key, first and last | 23 | $0.80 | 3qvjjv06jxrmr0d2f1xsxfm7vc | 06:54:18 | yes |
| middle-run-v4-c1 | google/veo-3.1 | middle-runv4 key, first only | 11 | $0.80 | qag6cf8e71rmr0d2f1xvxa7ez8 | 06:54:20 | yes |
| old-stand-v4-c1 | google/veo-3.1 | old-standv4 key, first and last | 11 | $0.80 | ac17znrpn5rmt0d2f1xty9b0gm | 06:54:22 | no: swelled, blinked |
| old-walk-v4-c1 | google/veo-3.1 | old-standv4 key, first only | 7 | $0.80 | fdrc8wryzsrmr0d2f1xth74x8w | 06:54:24 | yes |
| old-seat-v4a-c1 | google/veo-3.1 | old-seatv4a key, first and last | 11 | $0.80 | 332h32h5q5rmy0d2f1xsbvyk5g | 06:54:26 | yes |
| old-seat-v4b-c1 | google/veo-3.1 | old-seatv4b key, first and last | 11 | $0.80 | fptr50se4drmw0d2f1xs9w8qew | 06:54:28 | yes |
| middle-stand-v4-c2 | google/veo-3.1 | middle-standv4 key, first and last (calm breath) | 7 | $0.80 | dh7yk3tahxrmy0d2f26ahzjsd8 | 07:13:09 | yes |
| old-stand-v4-c2 | google/veo-3.1 | old-standv4 key, first and last (calm breath) | 23 | $0.80 | mre2cb2gznrmt0d2f2696r5094 | 07:13:11 | no: gestured |
| old-stand-v4-c3 | google/veo-3.1 | old-standv4 key, first and last (hand pinned) | 5 | $0.80 | w2mk0z7zzhrmr0d2f28ap19svg | 07:18:18 | yes |

**Batch total: $9.151 of the $15.00 cap** (9 × $0.039 + 11 × $0.80). No call failed. All eight packs are done. The fixes of
15 December (new windows for old-stand-v4, old-seat-v4a and old-seat-v4b) needed no new clip.

## Round 2 (15 December 2026): still rests, blinks and real transitions

Authorized by Roger on 15 December 2026 (about 12:20 Seattle). Cap: $15.00, separate from round 1. Everything is in
`round2/`.

### What Roger said about round 1

On the coastal videos and the family GIF, verbatim:

> 现在大人和老人做下来的动画，从我看到的情况下来看，就是大人会抽搐2下，然后突然画面一闪就变成坐下了，然后包括他坐下的时候肚子一鼓一鼓的，实在是太离谱了，这种小细节根本就不需要。然后其他也是同理，就是整体做的不够细致吧。然后老人这边的话，我喜欢 A， 因为 B 的话根本就不符合逻辑，然后再去优化一下吧。

In short: the grown-up twitches twice, then the picture flashes and he is suddenly seated. Seated, his belly pulses,
which is not wanted at all. The rest is likewise not refined enough. For the older man, seat A, not B.

A minute later, verbatim:

> 而且你要注意，老人也是走了一下后，突然突兀的停下，然后直接就闪下，然后坐下去了，就是完全没有衔接动作，也没有灵性，这就非常不好。

In short: the older man too stops dead, flashes, and is seated, with no connecting movement and no life.

### What changed, and why

- **The rests are still.** Each rest (grown-up stand and seat, older man stand and seat A) is one picture, held:
  `round2/rest-*/rest.png`, the round-1 pack's frame 00.
  - There is no out-and-back breath any more: that was the "twitch" and the "belly pulsing".
  - The same picture is used at every join.
  - Seat B is dropped; its files stay.
- **A blink for each rest** (`rest-*/blink/`, 7 to 9 frames, 0.23 to 0.30 s). It starts and ends on `rest.png`
  exactly, and only the eye changes.
  - Grown-up: his own clips' blinks (stand: `middle-stand-v4-c2` source 9–14; seat: `middle-seat-v4-c1` 65–69),
    patched over the eye only (`tools/blink.py`).
  - Older man: patched blinks doubled the glasses' rims, so the lid is painted on the eye only, in the eye's own
    colours (`tools/lid_blink.py`).
  - The app plays it every 3 to 6 s, irregularly (`build.json` `play`).
- **Eight transitions**, each a Veo 3.1 clip with both a first and a last frame (`round2/keys/`, laid out so every
  pack's origin sits where the coastal layout draws it, `tools/r2_keys.py`):
  - Grown-up: `middle-stop`, `middle-start`, `middle-sit`, `middle-rise`, 4 s clips.
  - Older man: `old-stop` and `old-start` (6 s clips), `old-sit` and `old-rise` (8 s clips).
  - Prompts are in `round2/tools/prompts/v9_*.txt`. They ask for a strict side view, a static camera, no wind, eyes
    open, mouth closed, the cane straight and never through him, no sliding, and calm, unhurried motion with intention:
    he slows over his last steps; the older man glances out to sea, leans on the cane, lowers himself, lays the cane
    in front of his feet and settles.
- **The older man's walk** (`round2/old-walk-v4b`): the small sideways head step at the mended blink (frames 12–13)
  is gone.
  - The head of frames 6–13 is re-placed on a smooth path between the untouched frames 5 and 14
    (`tools/head_path.py`); the vertical bob is kept.
  - The repeated cycle's frames 51–58 are the same.
- **One continuous scene per figure**, no cross-fades: `round2/coast-middle-v2.mp4` (27.1 s) and
  `round2/coast-old-v2.mp4` (32.0 s), H.264 1280×720 30 fps, a single keyframe, with GIFs 640 px wide.
  - Order: walk → stop → stand still with one blink → sit down → seated still with two blinks → stand up → a moment
    standing → start → walk.
  - Timelines: `round2/timeline-*.json`; assembler: `tools/coast2.py`.

### How a transition is made (`tools/r2_trans.py`, `tools/build_trans.sh`)

1. **Matte and scale.** The clip is matted (lane `extract.py`; the older man's sit and rise with `--keep-near 0.6`
   for the cane on the ground). Each frame is scaled to 0.48 px a unit about the stage origin, so it lands where the
   packs are drawn.
2. **Ground snap** (sits and rises). Each frame is moved up or down so its lowest point is on the ground line
   (offsets smoothed over time). The older man's rise floated up to 38 video px above the ground while he got up
   (source 40–140), and the grown-up's sat up to 8 px below it.
3. **Resample to 30 fps.** Each frame is the nearer source frame moved by its own optical flow to the sample time:
   one picture per frame, never two mixed.
   - The walking parts of stop and start play at the walk loop's own pace (`rateMap`). The older man's loop plays his
     clip at 0.54× real time, so Veo's real-time walking would have doubled his speed just before he stopped.
   - Stretches can be cut out (`skip`); see below.
4. **End on the canonical picture.** Veo does not land exactly on the last frame it is given: the grown-up's rise
   reached his rest stand at source 88, then drifted away. So the end is searched (`endSearch`, `joinsLoopAt`): the
   source frame that best matches the rest picture, or any frame of the walk loop. The walk continues from that
   loop frame.
5. **Join by morph, not fade.** 4 frames at each join (2 at the grown-up's start-to-walk join) are morphed: each
   picture moved along the optical flow towards the other, so there is no double image.
   - Frame 0 and the last frame are the canonical pictures exactly.
   - At a walk join, each frame is morphed with the loop's own frame at that moment, the loop going on.
6. **The road.** During stop, start and the older man's rise, the planted foot's travel is measured (the backward
   flow in the lowest 6 px the figure stands on) and written as `roadPxPerFrameList`.
   - At walk joins it is eased from the loop's own speed.
   - Dips at double support are filled only where the walk goes on at both sides.
   - The figure never moves; the road moves under him.

### Polish pass (15 December evening, after the outside session's frame-by-frame scan of a98e45f4; no new clips)

1. **Encoder pulses.** x264's default keyframe every 250 frames changed the whole still picture for one frame
   (round 1's "jump at 8.33 s" too). Now: `-preset slow -crf 16 -g 9999 -keyint_min 9999 -sc_threshold 0`. ffprobe
   shows frame 0 as the only I frame in both videos.
2. **Scenery glides.** Bay, dunes, path and bank are drawn at sub-pixel positions: whole pixels, then one shared
   fraction by a cubic resample of the layer. A strip's tiles sit exactly one tile width apart, so a slow layer no
   longer steps a pixel (the bay's 1.29 at frame 81, the road's 1.84 at 186). The figure stays on whole pixels.
3. **Road bursts.** In stop and start the road speed is a centred 5-frame average (3 frames where 5 would let the
   planted foot drift more than 1 px), with each transition's total travel kept. Largest drift of the foot off its
   ground mark, in video px:

   | Transition | Drift | Window |
   | --- | --- | --- |
   | middle-stop | 0.89 | 5 frames |
   | middle-start | 0.80 | 3 frames |
   | old-stop | 0.77 | 3 frames |
   | old-start | 0.30 | 5 frames |
   | old-rise | 0.10 | 5 frames |

4. **The older man's rise: no slow settle, no slide.** His last 2 s were not settling: the whole standing figure slid
   25 px left and sank 9 px (source 122–186) while Veo eased him onto the key. Now:
   - each frame is snapped to the ground (above);
   - the figure is moved 14 px back sideways while he rises (source 88–128, eased), so he is upright where the rest
     stand is;
   - the clip ends at source 152 (residual 9.8, then the 4-frame morph) instead of 186;
   - from source 88 the road takes the planted feet's remaining travel (0.1 px drift).

   The rise is 6.4 s (191 frames), not 7.8 s.
5. **The older man's stop: the hesitation is cut.** Watched at full speed, source 18–27 read as a stutter:
   - mid-stride he stops with his feet together;
   - his near hand lets go of the cane and swings open beside it while the cane stands by itself;
   - then he grabs it again.

   Source 17 and 28 differ by 31, the size of one ordinary frame step there (20–32), so a plain cut joins them. It
   plays as one step: a morph there doubled his legs and cane. He now slows over his last steps without a break
   (`review/old-stop-cut.png`).
6. **The older man's start: one stride cycle cut** to bring his scene near 32 s. His walk after setting off repeats
   every 42 source frames: 77 and 119 differ by 9.9, less than one frame step (12–23). They are joined by a morph
   over 2 frames each side; the join is clean at 2×. The eye patch was redone on the new frames (below).

The older man's scene is now 32.0 s (961 frames):

| Part | Frames |
| --- | --- |
| walk | 24 |
| stop | 154 |
| stand, one blink | 66 |
| sit down | 230 |
| seated, two blinks | 90 |
| stand up | 191 |
| standing | 15 |
| start | 161 |
| walk | 30 |

The grown-up's scene stays 27.1 s.

### Windows used

| Transition | Clip | Source frames | Frames at 30 fps | Ends on | Notes |
| --- | --- | --- | --- | --- | --- |
| middle-stop | mstop-c1 | 0–64 | 73 (2.4 s) | rest stand | starts from walk loop frame 0 |
| middle-start | mstart-c1 | 3–88 | 94 (3.1 s) | walk loop frame 0 | flow σ 1 at the leg crossing |
| middle-sit | msit-c1 | 4–80 | 96 (3.2 s) | rest seat | ground snap |
| middle-rise | mstand-c1 | 0–88 | 111 (3.7 s) | rest stand | ground snap; source 88 is where Veo met the key |
| old-stop | ostop-c1 | 0–95, 18–27 cut | 154 (5.1 s) | rest stand | walking at 0.5 source frames a frame |
| old-start | ostart-c1 | 10–136, 78–118 cut | 161 (5.4 s) | walk loop frame 0 | eye patched |
| old-sit | osit-c2 | 2–185 | 230 (7.7 s) | rest seat A | take 2; ground snap |
| old-rise | ostand-c1 | 0–152 | 191 (6.4 s) | rest stand | ground snap, sideways ease, road from 88 |

Residuals at the joins before the morph: 3.5 to 9.8 (mean abs grey 0–255 over the figure). Each `build.json` lists
them.

### Checks

- **The final MP4s, every frame, the whole picture in four regions** (`tools/r2_scan_mp4.py`;
  `review/*.mp4scan.json`). Regions: sky (y < 300), road right of the figure, bank (y ≥ 620), the figure's box. A
  spike is a frame above 3 times its local median (±7 frames) and above 0.3.

  | Region | Grown-up | Older man |
  | --- | --- | --- |
  | Sky | 0.31 | 0.40 |
  | Road | none | none |
  | Bank | 0.89 | 0.60 |
  | Figure | none | none |

  - The sky's are the bay gliding at about 0.4 px a frame: differences alternate about 0.07 / 0.3 with the sub-pixel
    phase. Before, it stepped a whole pixel (1.29).
  - The bank's are the road starting to move: the grown-up's start (frame 630), the older man's rise (676).
  - Only I frame: frame 0, in both.
- **The figure layer, every frame** (`review/*.scan.json`): none above 3 times its local median.
  - The first scan (before this pass) flagged four jumps of 13 in the grown-up's rise. The cause: two-digit frame
    names sorted `frame-100` before `frame-11`. Transitions now use three digits.
  - It also flagged 1–2 at the rest joins. The cause: each picture was scaled separately. The assembler now puts
    every picture on one stage at whole pixels, so a rest picture and a transition's last frame give identical video
    pixels.
- **2× close-ups of every join** (`review/joins-*.png`) and of the two cuts (`review/old-stop-cut.png`; the start's
  at scene frame 894).
  - The first build blended still pictures into moving frames; walk-to-stop and seat-to-rise showed double legs.
    That is why joins are now morphs, with the loop going on.
  - Now none shows a double image, a jump or a pose swap.
- **Faces** (`review/faces-*.png`, every 5th or 8th frame, the crop following the head; `review/blink-*.png`).
  - Eyes are open, mouths closed, no talking.
  - The grown-up blinks naturally a few times, inside the clips.
  - The older man's start had a closure of over a second (his clip's blink, slowed to his pace). The eye is opened
    with an eye-only patch from open frame 66 (`tools/eye_patch.py`), leaving one blink of 7 frames (0.23 s);
    there the patch doubled the rim. A second closure fell in the cut stride; what remains of it is a 4-frame
    blink.
  - His rise squints while he pushes himself up (about 1.7 s). A patch could not follow his tilting head, so it is
    left as drawn.
- **Contact sheets and previews:** each transition has `contact.png` (every 4th or 8th frame) and `preview.gif`.
- **The older man's sit, take 1 rejected:** while he bent, the scarf stood straight out behind him, as if blown, for
  about a second (source 48–76), and there was no glance. Take 2's prompt says the tail hangs from his neck under its
  own weight, and asks for the glance (about one second, looking far ahead) before he lowers himself.

### What still falls short

- **The older man walks a little faster in stop and start** (0.5 source frames a frame) than in his loop (0.433),
  eased at the joins.
- **The scarf in the older man's sit** still angles back a little while he is bent (take 2, source about 130–150). It
  hangs, but not straight down.
- **The older man's glance** in take 2 is small: he lifts his head slightly before lowering his gaze.
- **His rise ends with a morph across a residual of 9.8**, the largest of any join. At 2× it reads as him
  straightening, but it is the least exact join.
- **The grown-up's start-to-walk join** keeps a faint softness at the feet for 2 or 3 frames, where his legs cross in
  the clip (source 88–90).
- **The grown-up's sit and rise:** after the ground snap, their join residuals are 7.5–7.8 (were 5.6–6.7). No double
  image shows at 2×.
- **Mid-transition blinks are Veo's.** Inside the transitions, the blinks are the clips' own, not the rests' blinks.
- **The rise squint** (above) is left as drawn.

### Ledger, round 2 (Veo 3.1, 720p, 9:16, no audio, $0.20 a second)

| Clip | Prediction | Created (UTC) | Seconds | Cost | Used |
| --- | --- | --- | --- | --- | --- |
| ostand-c1 | xazjnthnpsrmw0d2fdkrcqas70 | 20:31:31 | 8 | $1.60 | old-rise |
| mstop-c1 | qc7sryy0nhrmy0d2fdkvj98ewm | 20:32:06 | 4 | $0.80 | middle-stop |
| mstart-c1 | 7ddyfw9nmdrmy0d2fdmbrtz7fr | 20:32:36 | 4 | $0.80 | middle-start |
| msit-c1 | 5ag3pcxd31rmr0d2fdmbbw7ye8 | 20:33:07 | 4 | $0.80 | middle-sit |
| mstand-c1 | n1f0jy8zknrmy0d2fdmt9vx568 | 20:33:36 | 4 | $0.80 | middle-rise |
| ostop-c1 | 1q9v3xwmh9rmr0d2fdmtrndtzm | 20:34:06 | 6 | $1.20 | old-stop |
| ostart-c1 | zffnk4r9ynrmr0d2fdnbbh5hr4 | 20:34:36 | 6 | $1.20 | old-start |
| osit-c1 | 6mwabm3zghrmr0d2fdnaem0hjg | 20:35:06 | 8 | $1.60 | no: the scarf blew out behind him, no glance |
| osit-c2 | bkaw1npdm5rmw0d2fdvvs8fxe4 | 20:49:38 | 8 | $1.60 | old-sit |

- Seven submissions were refused with HTTP 429 (rate limit) before any prediction was created. Nothing was charged
  for them, and they were sent again one by one.
- The blinks, the walk fix, the morphs, the polish pass and the scenes cost nothing.
- **Round 2 total: $10.40 of $15.00.** Rounds 1 and 2 together: $19.551.
- The records, with prompts and the sha256 of the first and last frames, are in `round2/clips/log.jsonl`.

## Belly (16 December)

Roger, on the seated grown-up: "肚子太夸张" (the belly is far too big). On 16 December 2026, about 08:28 Seattle, he
approved the fix: "可以改肚子". Budget: $1.00, google/nano-banana only. Everything is in `round2/belly/`.

### What the belly was

In `round2/rest-middle-seat/rest.png` (frame 0 of `middle-seat-v4-c1`, the key mseat-1), the coat's front edge leaves
the collar notch, about pack px (205, 190), and slants forward to about (240, 265), where it meets the forearm and the
knee. That wedge reads as a round belly. Below the forearm, the coat is hidden behind the thighs.

### How the candidates were made

1. **Plain edit: no change.** nano-banana was asked to make the belly smaller (three strengths, `edits/slight-1`,
   `medium-1`, `flat-1`). It left the silhouette where it was, and removed the belt instead.
2. **Guided edit: no change.** A red guide line was drawn where the new edge should run (`inputs/guide_*.png`). It left
   the edge again, and kept part of the red line.
3. **Cut, then clean-up (used).** I cut the wedge myself: everything right of the new edge line, between the scarf and
   the forearm, painted the key blue, with the trousers kept (`inputs/cut_*.png`). nano-banana was asked only to draw
   the thin brown contour along the cut and let the wash meet it (`tools/prompts/p_clean.txt`).
   - **The shape of each candidate is my line; the drawing of the edge is nano-banana's.**
4. **Composite** (`tools/belly_comp.py`):
   - the edit is registered to the key and matted with the lane's own matte;
   - it is taken to the pack exactly as the rest was;
   - only a soft band about 5 px either side of the new edge, plus what the edit made transparent, comes from the
     edit; everything else is `rest.png`, pixel for pixel (checked);
   - loose dots and thin trails of the old outline, which nano-banana redrew, are removed inside the band;
   - where the belly recedes, the gap is transparent.

### The candidates

The edge moves back at the forearm by the amounts below (pack px). The edge is unchanged at the collar.

| Folder | Label for Roger | Edge moves back | Alpha removed | Edit |
| --- | --- | --- | --- | --- |
| `light/` | 轻一点 | 7.8 px | 233 px | `c-medium-1` |
| `medium/` | 中等 | 12.6 px | 387 px | `c-mid2-1` |
| `flat/` | 平 | 16.8 px | 472 px | `c-flat-1` |

A first "slight" (`c-slight-1`, 1.5 px) could not be told from the current rest at the review scale, so it was
dropped, and a stronger "medium" was made.

**Recommendation: 平 (`flat/`).** The coat then falls nearly straight from the chest to where the arm crosses it, like
the November seat's slim upright torso. The others still read as a rounded front at the size the figure is shown.

Each candidate folder has:
- `rest-middle-seat/rest.png`, with `belly-band.png` (the composite mask);
- `rest-middle-seat/blink/frame-00` to `07`;
- `middle-sit/` and `middle-rise/`: 30 fps, the same frame counts (96 and 111), canvas, origin and pxPerUnit as
  `round2/middle-sit` and `round2/middle-rise`, so they repack unchanged;
- `build.json` records on each.

### The joins (`tools/belly_joins.py`)

- **Ramps.** The belly change is carried into the sit's last frames (72–95, his settle) and the rise's first frames
  (0–8, before he leans forward). Beyond those the pose is no longer close to the rest.
- **The edge moves; nothing fades.** The coat's front edge is measured row by row on the old and new rest. Each frame
  is registered to the rest by alpha. One smooth horizontal displacement field moves the edge back by `w` times the
  shift; `w` eases in (smoothstep).
- **At the joins:**
  - the sit's last 8 frames settle into the new rest by a flow morph, with smoothstep weights;
  - the rise's first 3 frames are morphed out of it, inside the belly band only;
  - the sit's last frame and the rise's first frame are the new rest exactly.
- **The wedge the belly leaves** (old rest opaque, new rest clear, widened by 2 px). Every in-between pixel there is
  decided, in or out:
  - the threshold follows the morph's weight, from 35% to 65%, so the old shape is kept early and gone late;
  - nothing thinner than 3 px is kept;
  - the edge is anti-aliased by a 0.6 px blur.

  So the outline is a crisp line at its interpolated place, the vacated area is fully transparent, and the ledge
  where the old outline ran along the forearm shrinks as a shape.
- **The settle is smoother than round 2's.** Round 2's sit got faster into the join: its last step into the rest was
  the largest (0.54 against a local median of 0.05). The new sit's last steps rise gently, then fall to 0.017.

**Fix of 16 December** (the coordinating session's review of c1828223). In the first version the belly partly faded:
the flow morph mixed the old and new shapes, leaving semi-transparent coat in the wedge. That showed as a pale smear
near the arm-thigh junction, at the end of the sit and the start of the rise. In the flat sit it was 126–214
partly transparent pixels in frames 88–93, up to 142 of them more than 1.5 px from the outline. Now:

| | Partly transparent pixels in the wedge, per changed frame | More than 1.5 px from the outline |
| --- | --- | --- |
| light | 14–60 | 0 |
| medium | 26–83 | 0 |
| flat | 31–97 | 0 |

- What remains is the outline's own anti-aliasing: about 1.5 px along an edge that crosses up to 57 rows. The
  untouched frames just after the ramps have 23–57 of the same kind.
- Per frame: `review/wedge-*.json` (`tools/belly_wedge.py`).
- Zoomed torso tiles of every changing frame: `review/torso-tiles-*.png`.

### The blink

The round-2 seat blink, eye only: an ellipse round (222, 77), 14 × 12 px, where the figure is opaque
(`tools/belly_blink.py`). Every blink frame equals the new rest outside that ellipse, pixel for pixel (checked).

This exposed a round-2 bug: the existing seat blink frames differ visibly from the rest in about 5,200 pixels outside
the eye. `blink.py` saved colour composited on white with the rest's alpha, so the outline's semi-transparent pixels
are lighter during a blink, a faint flicker of the outline. The new blinks do not have it. The grown-up's stand blink
was made the same way and has the same flicker; it is not touched here.

### For Roger

- **Still:** `review/belly-candidates.png`: the current rest, then each candidate, same scale, on white, labelled
  现在、轻一点、中等、平.
- **Clips:** `clips/belly-now.mp4`, `belly-light.mp4`, `belly-medium.mp4`, `belly-flat.mp4`.
  - Each is 9.3 s at 15 fps, in place on plain paper, no road: stand, sit down, seated with one blink, stand up,
    stand.
  - H.264 with one keyframe only (`keyint=infinite:scenecut=0`); ffprobe shows frame 0 as the only I frame.
  - The flat clip is the one recommended; the others cost nothing.

### Checks

- **The figure, every frame of each candidate clip** (`clips/*.scan.json`): no spikes (above 3× the local median ±7
  and 0.5). The current clip has one at the sit's last step (0.54), the round-2 settle above.
- **Exact ends:** the sit's last frame and the rise's first frame equal the new rest exactly, in all three.
- **Close-ups:** every changing frame of each candidate (`review/torso-tiles-*.png`; `flat-joins-torso.png` and
  `flat-joins-edge-4x.png` are the flat set) and the rests' edges at 4× (`review/edges-4x.png`).
- **The wedge, every frame:** `review/wedge-*.json`, as above. No partly transparent pixel lies more than 1.5 px from
  the outline in any changed frame.

### Doubts

- **The ledge's last remnant.** Where the old outline ran along the top of the forearm, the last bit is a small solid
  patch with no outline, about 6 px, for one frame (sit 91, rise 2), then gone. It is crisp, not a smear.
- **The ramps are short:** about 0.8 s into the seat and 0.3 s out of it. Earlier in the sit and later in the rise the
  pose differs too much to carry the change, so the belly is round there, as before. In the sit he is still lowering
  his arms at that point.
- **The new edge's outline** is nano-banana's drawing on my cut. At 4× it is a clean, thin contour, slightly smoother
  than the hand-painted outline elsewhere.
- **Found, not fixed (round 2's `middle-rise`):** while he stands up, his height overshoots by 6.6%: 744 px against
  698 for the rest stand, at rise frame 65. He then shrinks back over about 1.5 s, as Veo eases into the key. The
  ground snap keeps his feet down, so this shows as a slow shrink. A per-frame scale correction (frames 55–110) would
  fix it at no cost.

### Ledger (google/nano-banana, $0.039 an image)

| Edit | Prediction | Created (UTC) | Cost | Used |
| --- | --- | --- | --- | --- |
| slight-1 | 8jxnwwqgq1rmr0d2fysv5qtb3m | 16:33:48 | $0.039 | no: silhouette unchanged, belt removed |
| medium-1 | z1939e8f9nrmr0d2fyt9r84yc8 | 16:33:56 | $0.039 | no: same |
| flat-1 | krx6qk9eanrmr0d2fyta5jx548 | 16:34:04 | $0.039 | no: same |
| g-slight-1 | 11648dxdg5rmw0d2fytryfhecc | 16:35:42 | $0.039 | no: guide ignored |
| g-medium-1 | 8dry9weaysrmt0d2fytrkwb6rm | 16:35:50 | $0.039 | no: guide ignored |
| g-flat-1 | p1ywq9qa35rmt0d2fyts2wdbeg | 16:35:58 | $0.039 | no: guide ignored, red left |
| c-slight-1 | 1c55zm7js1rmt0d2fyv90b9y64 | 16:37:05 | $0.039 | no: too slight to see |
| c-medium-1 | 4y0atngh1srmw0d2fyvrh719vg | 16:37:13 | $0.039 | `light/` |
| c-flat-1 | b1p7hksge1rmy0d2fyvrrmb9h0 | 16:37:21 | $0.039 | `flat/` |
| c-mid2-1 | x8k5cwnxnnrmr0d2fyxv941tt4 | 16:42:19 | $0.039 | `medium/` |

- **Belly total: $0.39 of $1.00**, ten calls, all succeeded.
- The records, with prompts and input sha256, are in `round2/belly/edits/log.jsonl`.

## Ground contact (16 December)

Roger chose 平 (flat) for the belly on 16 December 2026, about 12:30 Seattle. He then saw: "现在坐着都出现了悬空问题"
(now both seated poses float). The app drops every frame so that its lowest ink is on the ground line.

- **The grown-up:** his coat's hem was the lowest ink, and his shoes hovered 12 px above it.
- **The older man:** the cane lying below him was the lowest ink. His seat and shoes floated 49 px above it (pack
  px), and in his sit he rose as the cane landed.

No generation, no spend. Everything is in `round2/ground/`.

### The grown-up (on the 平 candidate) — `tools/ground_feet.py`

- **The warp.** Each frame's feet (the lowest ink in the right 120 px of the figure) are measured against the lowest
  ink (the coat's hem, when seated). The gap is closed by a vertical warp:
  - it rises smoothly from 0 at 150 px above the shoes' bottom to the full gap at 40 px above it, so the shins
    lengthen a little and the shoes and ankles not at all;
  - it fades in over 20 px left of the feet, so the coat never moves.
- **Gaps.** They are smoothed over time (1.5 frames), with a 1 px dead zone so standing feet are not touched. In the
  sit the gap grows from 0 as the coat reaches the ground (up to 20 px while he lands), then settles at 12; in the
  rise it falls back to 0 by frame 8.
- **The rest** moves 12 px at the shoes. The blink gets the rest's own warp, so it still differs only at the eye.
- **Exact ends:** the sit's last frame and the rise's first are the new rest exactly (`tools/place_rest.py`).

### The older man (seat A) — `tools/ground_old.py`

- **The cane** lying on the floor is found as the ink not joined to his body, or, while he holds it, as the wood (and
  its grey tip) in the band it lies in, never the hand.
- **Lift and re-stand.** The cane on the floor is lifted by exactly the frame's move down, so it stays on the ground
  line. Then the frame is moved down so his seat and shoes (the lowest trousers or shoes ink, away from the cane and
  his hand) stand on the ground line. The moves are smoothed over 3 frames, so his landing is spread out and he
  never rises as the cane lands.
- **The rest:** the cane lifted 49 px, the figure moved down 49 px. It lies in front of his shoes and the bottom of his
  trousers, as an object lying in front of him would; its crook, which curls down, touches the ground.
- **The blink:** the same lift and move, so it differs only at the eye.
- **Exact ends:** the sit's last frame and the rise's first are the new rest exactly.

### Checks (`review/contact-*.json`, `clips/*.scan.json`)

- **Ground contact, per frame**, only where it applies: the grown-up's seated frames (coat on the ground), the older
  man's frames with the cane lying on the floor.

  | Clip | Frames checked | Within 2 px | Before |
  | --- | --- | --- | --- |
  | middle-sit | 51 | 47 | 11 of 51 |
  | middle-rise | 36 | 36 | 29 of 36 |
  | old-sit | 86 | 85 (frame 125: 3 px) | most frames off by up to 49 px |
  | old-rise | 43 | 43 | — |

  - In the grown-up's sit, three frames are 3 px off and in frame 60 the hem reaches 6 px below the line. These come
    from round 2's ground snap as he lands, not from the feet.
- **The head's height above the ground:** no step, except 2 px once in old-sit (frame 134). The old rise's 8 px steps
  at frames 46–47 are gone.
- **Review clips:** no spikes. Each has one keyframe only. The sit's last and the rise's first frame equal the rests.

### For Roger

- **Stills:** `review/still-middle.png` and `review/still-old.png`, before and after, same scale, on white, with a thin
  ground line, labelled 现在 / 修好.
- **Clips:** `clips/ground-middle.mp4` (9.3 s) and `clips/ground-old.mp4` (16.4 s), with `-now` versions to compare.
  - In place, 15 fps: stand, sit down, seated with one blink, stand up.
  - A thin ground line and a soft shadow under whatever touches it.
  - The older man's is longer than 9 s because his sit and rise alone take 7.7 s and 6.4 s.

### Doubts

- **His hand dips below the ground.** While he lays the cane down (sit 129–148) and picks it up (rise 34–48), his
  hand holds the cane on Veo's floor. His arm is drawn reaching about 49 px below his seat, so with his seat on the
  ground his hand goes up to 10 px (sit) and 14 px (rise) under the ground line, and is cut there. Nothing more than
  2 px under the line is kept. The cane itself stays on the line. Making the hand meet the cane on his ground would
  need the arm redrawn, which is generation, so it is left and reported.
- **The cane in front of him** hides most of his shoes and the bottom of his trousers in the seated rest. Because its
  crook curls down, its shaft lies about 22 px above the ground.
- **The grown-up's shins** are a little longer while he sits (12 px over about 110 px). No stretch shows at the
  ankle.

### Ledger

No calls; $0.00. The belly total stays $0.39 of $1.00.

## Older man's seat, redone (17 December)

Roger saw the cane-laying frames of `round2/ground/`:
- with the shaft lifted, the cane tore and left white streaks;
- its tip seemed to break off;
- his fingers were cut at the ground line.

On 16 December 2026, about 17:10 Seattle, he approved "老人重做": regenerate the older man's seated pose, his sit and
his rise, with the cane on his own ground. Budget: $10.00. Everything is in `round2/old-seat2/`.

### The seat (`rest-old-seat/`, `tools/seat2_cane.py`)

- **nano-banana could not do it.** Asked twice to add a cane lying flat on his ground (`edits/cane-1`, `cane-2`), it
  drew the crook curling below the ground both times, the old problem.
- **So the seat is made from the painting itself:**
  - his body moves down 49 px (pack) onto the ground line;
  - the rest's own cane is laid flat on the same line in front of his feet, its crook cut at the shaft's lower
    edge, so the handle's rounded top stays and nothing dips below the ground;
  - his shoes stay readable above the shaft.
- **Head and blink.** His head, face and eye are the old ones moved by a whole 49 px, so the painted blink still
  fits; it differs from the new rest only at the eye (checked).
- **The Veo key.** It is the same change on the source frame on blue (`keys/key-old-seat2.png`: body down 72 px,
  the cane's shaft on row 1102, the stand key's ground).

### The sit and the rise (Veo first and last frames)

- **Prompts** (`tools/prompts/v10_*.txt`):
  - the cane laid flat in front of his feet, and picked up again;
  - his hand going down only as far as the ground his seat and feet rest on, and nothing ever below that line;
  - the scarf hanging straight down when he bends;
  - his eyes open, never squinting, even when he makes an effort;
  - a glance far ahead of about one second;
  - a calm settle at the end.
- **Drafts first, at half price.** Veo 3.1 Fast takes first and last frames at $0.10/s: two 8 s drafts, $1.60.
  - Both drafts got the ground right: his hand lays the cane down and picks it up at the ground line, and his eyes
    stay open through the rise.
- **One full Veo 3.1 take of the sit** ($1.60), to compare the scarf. It was worse: the scarf streamed straight out
  behind him for half a second (`review/full_mid.png`).
- **So the two Fast drafts are the finals.**
- **Pipeline.** Round 2's pipeline: matte, 0.48 px a unit, 30 fps by optical flow, ground snap. The ends are searched
  against the rests (`endSearch`). The joins morph over 10 frames with smoothstep weights, so the still clip settles
  into the rest, and the end frames equal the rests exactly.
  - old-sit: source 0–190, 239 frames. Residuals 7.9 (stand) and 11.2 (seat).
  - old-rise: source 0–187, 235 frames. Residuals 11.5 (seat) and 7.2 (stand).

### Checks (`clips/old-seat2-slow.scan.json`; the contact files were replaced by the retime below)

- **Nothing under the ground:** deepest ink 0 px (sit) and 1 px (rise, antialiasing). Round 2's was 5 px, and the
  hand was cut.
- **Ground contact, where the cane lies on the floor:**

  | Clip | Within 2 px of one line | Notes |
  | --- | --- | --- |
  | old-sit | 13 of 21 | frames 122–142, 2–9 px |
  | old-rise | 9 of 10 | frame 31, 3 px |

  - In the sit, while he lays the cane down, the check reads his seat 5–9 px above the cane in a few frames. There the
    cane lies along the bottom of his seat and hides its edge from the check; at 2× he is seated on it.
  - His hand, when down, is 0–6 px above the ground, resting on the cane.
- **The head's height** (the top of the figure over 25 px thick, so the cane held above him does not count): no step
  but 2 px once in each, and 6 px at rise frame 98, where the cane's crook passes his head.
- **Review clip:** no spikes, one keyframe, and the sit's last and the rise's first frames equal the new rest.

### For Roger

- **Still:** `review/still-old-seat.png`, before and after, on white, with a ground line, labelled 现在 / 修好.
- **Clip:** `clips/old-seat2-slow.mp4` (it was `clips/old-seat2.mp4` until the retime below), 18.1 s at 15 fps: stand, sit down, seated with one blink, stand up. It has a ground
  line, a soft shadow and one keyframe. His sit and rise take 8.0 and 7.8 s, so it is longer than 16 s.

### What still falls short

- **The scarf.** It still angles back behind him while he bends in the sit (Fast take, about frames 60–75), less than
  in the full take.
- **The cane's handle.** It is the old crook cut flat: a short rounded end rather than a hook lying on its side.

### Cheaper video models on Replicate (prices read from the model pages on 17 December 2026; no calls)

| Model | Price | First and last frame |
| --- | --- | --- |
| google/veo-3.1 | $0.20/s without audio ($0.40 with) | yes (`image`, `last_frame`) |
| google/veo-3.1-fast | $0.10/s without audio ($0.15 with) | yes (`image`, `last_frame`) |
| kwaivgi/kling-v2.5-turbo-pro | $0.07/s | yes (`start_image`, `end_image`) |
| kwaivgi/kling-v2.1 | price not shown on the page | yes (`start_image`, `end_image`) |
| minimax/hailuo-02 | $0.27 a 6 s video at 768p, $0.45 for 10 s; $0.48 a 6 s video at 1080p; $0.10 / $0.15 at 512p | yes (`first_frame_image`, `last_frame_image`) |
| minimax/hailuo-02-fast | $0.10 a 6 s video, $0.15 for 10 s (512p) | yes |
| bytedance/seedance-1-lite | $0.036/s at 720p ($0.018 at 480p, $0.072 at 1080p) | yes (`image`, `last_frame_image`) |
| wan-video/wan-2.2-i2v-fast | $0.11 a video at 720p ($0.05 at 480p) | yes (`image`, `last_image`) |
| pixverse/pixverse-v5 | $0.30 for 5 s at 360p (a units table) | yes (`image`, `last_frame_image`) |
| lightricks/ltx-2-fast | $0.04/s at 1080p | no (`image` only) |

- Veo 3.1 Fast is already in use: half the price, and here it did better than the full model.
- For drafts, Seedance 1 Lite (about $0.29 for 8 s at 720p), Wan 2.2 i2v fast ($0.11 a video) and Kling 2.5 Turbo Pro
  ($0.56 for 8 s) all take first and last frames. They are untried on this watercolour figure, whose look must not
  drift.

### Ledger

| Call | Model | Prediction | Created (UTC) | Cost | Used |
| --- | --- | --- | --- | --- | --- |
| cane-1 | google/nano-banana | xvtj3gxjghrmr0d2g6a9m08sv8 | 01:18:55 | $0.039 | no: the crook dips below the ground |
| cane-2 | google/nano-banana | dx7cbk68z1rmw0d2g6aaq0j3rg | 01:19:01 | $0.039 | no: same |
| osit-fast-1 | google/veo-3.1-fast, 8 s | nd5zmjnb3srmt0d2g6b858z9eg | 01:21:04 | $0.80 | old-sit |
| ostand-fast-1 | google/veo-3.1-fast, 8 s | xmjhjtfpjhrmt0d2g6b8hfwqtm | 01:21:24 | $0.80 | old-rise |
| osit-full-1 | google/veo-3.1, 8 s | y7x9qxxj0xrmy0d2g6cbp6zqxg | 01:23:17 | $1.60 | no: the scarf streamed out behind him |

- **Total: $3.278 of $10.00.**
- The records, with prompts and the sha256 of the first and last frames, are in `round2/old-seat2/clips/log.jsonl`.

## Older man's seat, quicker rhythm (17 December)

Roger, about 19:15 on 16 December (Seattle), on the clip above: "停顿时间太长了才坐下，节奏可以快一点". He waits too long
before he sits down; the rhythm can be quicker. This is a retime of the same two Veo 3.1 Fast takes: no generation and
no spend. The ledger above is unchanged at $3.278.

### What changed (`tools/build-retime.sh`)

- **The rate map.** `r2_trans.py --rate-map` sets how many source frames each output frame advances (0.8 is real
  time, 24 to 30 fps), linear between the points, so the speed changes smoothly and nothing jumps.
- **The cuts are in the still parts.** The lowering, the laying down and the picking up of the cane, and the push up
  all run at real time (0.8), so his careful pace in the effort is kept.
- **old-sit:**
  - the still lead-in (source 0–16) runs at 3.0 and eases to real time by 21: about 0.2 s out of the stand;
  - the pause in the deep squat (101–110) runs at 1.6;
  - the small settle (132–141) at 1.2;
  - the still tail (146–190) at 5.0, so it is about 0.3 s;
  - the end is the same source frame as before (190), on the seat rest.
- **old-rise:**
  - the start is kept, at real time;
  - the first dip (28–35) runs at 1.5 and the second (58–71) at 1.0;
  - the still tail (133 on) at 5.0;
  - the end search now looks in source 135–160 and finds 159, before a slight late shift. That shift (source 160–173)
    read as a twitch once it was compressed, a 1-unit spike in the scan. The end morph is 10 frames (6 in the sit).

| Clip | Before | After |
| --- | --- | --- |
| old-sit | 239 frames, 8.0 s (source 0–190) | 161 frames, 5.4 s (source 0–190) |
| old-rise | 235 frames, 7.8 s (source 0–187) | 160 frames, 5.3 s (source 0–159) |
| review clip | 18.1 s | 13.3 s |

- The sit is a little over the 5 s asked for, and the rise a little under 5.5 s. The lowering and the push up at real
  time take most of each; cutting more would mean speeding up his effort.
- The two folders `old-sit/` and `old-rise/` are replaced in place: frames, `build.json` (with the `rateMap`),
  `contact.png`, `preview.gif`. The frames past the new counts are removed.

### Checks (`review/contact-old-*.json`, `clips/old-seat2.scan.json`)

- **The ends are exact.** The first and the last frame of each equal the rests, to the pixel (premultiplied): the stand
  pack frame and the new seat rest.
- **Nothing under the ground:** deepest ink 0 px (sit) and 1 px (rise, antialiasing), as before.
- **Ground contact** where the coat or the cane lies on the floor:
  - old-sit: 7 of 16 within 2 px. The others are the same artefact as before: the cane along the bottom of his seat,
    read 1–7 px off.
  - old-rise: 5 of 7. Frame 31 is 3 px, as before. Frame 41 is the moment he starts to lift the cane: one end is
    already off the floor.
- **The head's height:** no steps, except 8 px at rise frame 90, where the crook passes his head (6 px at frame 98
  before; it moves a little faster now).
- **Frame to frame:** no spikes in either transition.
- **Review clip:** no spikes, one keyframe, and the sit's last and the rise's first frames equal the seat rest.

### For Roger

- `clips/old-seat2.mp4`, 13.3 s at 15 fps: stand, sit down, seated with one blink, stand up. It has a ground line, a
  soft shadow and one keyframe, labelled 加快.
- `clips/old-seat2-before-after.mp4`, 18.1 s: the old timing on the left (之前) and the new on the right (之后). They
  start together, with a clock on each, and the new one holds its last frame until the old ends.
- `tools/side_by_side.py` makes it.
