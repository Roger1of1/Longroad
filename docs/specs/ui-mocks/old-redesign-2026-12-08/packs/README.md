# The grown-up's four packs and the older man's stand and seat (10 December 2026)

> **Out of date since 14 December 2026.** These packs were built from `final/`. Roger replaced that design with Three Ages
> v4 (`docs/ui-artist/three-ages/` on `codex/recommended-coastal-walk`). They were never approved for the app. New packs
> start from v4. The coastal example on that branch plays `middle-walk-new` and `middle-stand-new` (every second frame)
> as stand-ins for the grown-up.

> Made between about 16:45 and 17:15 on 10 December 2026 in Seattle (00:45–01:15 UTC on 11 December). These are AI-generated
> proposals, not in the app. Nothing in the app, the widget, `tools/widget-bake/drawn-ages/` or the bake was changed. Each new
> pack is meant to replace the current pack of the same kind, once the main line takes it.

Roger saw the pilot's v2-loop walk and the cane comparison. On 10 December 2026, at about 16:40 Seattle, he said
"先做大人和老人" ("Do the grown-up and the older man first"). The cap was **$18 for this batch**, separate from the pilot's
$2.517.

## The six packs

| New pack | Figure (final) | Replaces | Frames at 30 fps | Clip, source window | Canvas, origin (0.48 px a unit) |
| --- | --- | --- | --- | --- | --- |
| `middle-stand-new` | `final/grown-up.png` | `middle-stand2b` | 30 | middle-stand-new-v1, 0–6 out and back | 182 × 715, (92, 708) |
| `middle-walk-new` | `final/grown-up.png` | `middle-walk2` | 30 | middle-walk-new-v1, 26–57: one cycle in 1 s | 342 × 717, (152, 709) |
| `middle-seat-new` | `final/grown-up.png` | `middle-seat-b` | 30 | middle-seat-new-v1, 0–7 out and back | 452 × 445, (227, 437) |
| `middle-run-new` | `final/grown-up.png` | `middle-run2-2s` | 60 | middle-run-new-v1, 35–93: three cycles in 2 s | 466 × 780, (231, 773) |
| `old-stand-new` | `final/older-man.png` | `old-stand3b` | 60 | old-stand-new-v1, 0–10 out and back | 204 × 611, (102, 603) |
| `old-seat-new` | `final/older-man.png` | `old-seat3b` | 60 | old-seat-new-v1, 0–8 out and back | 476 × 407, (238, 399) |

Each folder holds `frame-NN.png` with its `build.json`, which follows the current packs' format: clip, start, length,
frames, fps, canvas, pxPerUnit, originPx, keys, times, ground and face numbers, samples, and `headPatch` where a blink was
mended. Each also holds:
- `contact.png`: every 2nd frame for 30-frame packs, every 3rd for 60-frame packs;
- `loop.gif`;
- `compare.gif`: the current pack, labelled "现在", beside the new one, labelled "新的", at the same figure height.

The GIFs average 30 fps.

Also in this folder:
- `family.gif`: the current child, the new grown-up and the new older man. They stand for 2 s, then walk for 3 s. Each is
  placed by its own origin on one ground line at the packs' common 0.48 px a unit. The walk is `pilot-old-walk/v2-loop`.
- `keys/`: every key candidate (`*.jpg`), and the five keys as given to Veo on the blue key (`*-on-blue.png`). The grown-up's
  walk had no key of its own; it starts from his stand key.
- `clips/`: the six Veo clips, 0.5–2.3 MB each.
- `tools/`: the prompts (`k7_*.txt` for the keys, `v7_*.txt` and `v7_*_neg.txt` for the clips), `veo7.py`, `matte_white.py`,
  `packs_out.py` and `family.py`.

## Method (the ages lane's, as in the pilot)

1. **Keys.**
   - The stands are the finals themselves, matted off white (`tools/matte_white.py`).
   - The run and both seats are `google/nano-banana` edits of the finals. Each prompt names image 1 as the character and the
     painting, and the run's and the older man's seat's prompts name image 2, the current pack's frame 00 on white, as pose
     only. The grown-up's seat had no pose reference (see below).
   - The lane's `ages/tools/prep.py` placed each key on the blue key: 0.62 px a unit for the grown-up and 0.70 for the older
     man; 720 × 1280 for the stands, the walk and the run; 1280 × 720 for the seats; ground at 86 %.
2. **Heights.**
   - The grown-up's packs match the current packs' figure heights: stand 1,458 units, run 1,508, seat 894.
   - The older man matches the pilot walk: about 1,240 units standing, and his seat 816, the current seat-to-stand ratio. That
     keeps his new stand, seat and walk consistent with each other and with `old-walk11-3s`. It makes him about 85 % of the
     grown-up's height, where the finals' family sheet has 96 %. If the main line wants 96 %, it is one scale on his three
     packs.
3. **Clips.** Veo 3.1 (`2a3e73bb…`), image to video, 720p, 4 s, no audio.
   - Stands and seats: the key as first and last frame.
   - Walk and run: the first frame only, as the lane's walks and runs.
   - The prompts are the lane's templates (`ages/tools/gen.py`: `MIDDLE_STAND`, `MIDDLE_WALK2`, `MIDDLE_RUN3`, `MIDDLE_SEAT`,
     `OLD_STAND3`, the `old-seat-v3` text), with the new design's look sentences, and still scarves for the stands and seats
     ("No wind at all: the red scarf and its tail hang completely still").
4. **Loops**, all built with the lane's tools:
   - `lib/extract.py --lane ages` decoded and matted each clip. The older man's seat used `--keep-near 0.6`: at 0.2 the matte
     dropped the cane lying in front of his feet.
   - `loops/tools/build_walk.py --lane ages --no-snap`:
     - stands and seats with `--pingpong` (eased out and back) over a calm window from the key;
     - the walk and the run with `--warp-nearest --flow-sigma 16` and `--ground-src` at the cycle's lowest foot contact.

   Windows and cycles were chosen with `tools/seams.py`: walk seam 0.38 × the median step, run 0.30.
5. **Blinks.** The run blinks at loop frames 24–30, and `ages/tools/head_patch.py` mended it:
   - frame 23's head over 24–27 and 28 (match 0.90–0.95);
   - frame 31's head over 29–30 (0.89–0.95).

   Frame 28 was first patched from 31. That left a pale sliver and a stray chin line between the jaw and the scarf (match
   0.82), so it was redone from 23. The other packs' windows have no blink.

## Checks, pack by pack (contact sheets, face close-ups, the lane's `review/loopscan.py` against the current pack)

- **middle-stand-new: done.** The final grown-up as drawn: the trench coat with its collar, cuff tabs, belt and buckle; the
  red scarf. The scarf hangs still. Only a breath moves him, about as much as in the current stand. Eye open; no step stands
  out.
- **middle-walk-new: done.**
  - The walk: heel strike and roll, arms in opposition, the coat's hem opening over the stepping leg, the scarf's tail
    swinging a little with each step.
  - Seam: head 5.76, waist 10.88, feet 16.65, against medians of 5.67, 11.18 and 19.38. Nothing stands out.
  - Two small things: a dark speck by the back shoe in frame 06, and the feet soft as they pass in frame 20.
  - His arms swing less than in `middle-walk2`.
- **middle-seat-new: done.**
  - He sits on the ground with his knees up and his hands on his knees. The trench coat is spread round him, the scarf's
    tail hangs still down his back, and his eye stays open.
  - The belt is hidden behind his arm in this side view, and the coat's front pocket flap shows.
  - The clip has him talk from about source frame 21. The window stops at 7, before it.
- **middle-run-new: done.**
  - An upright jog: elbows bent, the hands loosely closed, the near arm never straight, a flight phase, the heel kick.
  - The coat flares and shows its orange lining, as the current run's vent did. The scarf streams behind.
  - The blink is mended; no step stands out.
- **old-stand-new: done.**
  - He stands upright, one hand on the crook of his stick, the tip planted. The eye shows clearly through the thin glasses,
    and the scarf hangs still.
  - It is calm: a breath, with a small rise of the head (loopscan marks frames 19–22 and 37–40 as the largest steps, 0.22
    against a median of 0.02).
  - From source frame 12 Veo had him look up, blink, open his mouth and puff out a breath; the window stops at 10, before it.
- **old-seat-new: done.**
  - He sits on the ground with his knees up and both hands on his knees. His stick lies straight and whole on the ground in
    front of his feet, never through his body. The eye shows through the glasses, and the scarf is still.
  - Almost still: a breath.
  - From about source frame 13 Veo had him smile wider, talk and nod; the window stops at 8.
  - The stick is the lowest thing drawn, so the ground line is the stick's underside and his seat sits a few pixels above
    it, as in `old-seat3b`.

**What still falls short:**
- The new stands and seats move very little. In the stands it is a breath; in the seats it is barely visible. That is close
  to the current packs, and longer windows run into the clips' blinks and talking.
- The grown-up's walk swings his arms a little less than the current walk.
- The older man's height is 85 % of the grown-up's here, against 96 % in the finals. See Heights, above.
- The flared coat in the run shows its orange lining; the finals do not draw the lining.

## Rejected

- **Keys:**
  - `walk-1` to `walk-4` all fail. Every one either blows the scarf out sideways (1, 2, 4), loses its tail (3), puts a hand
    in a pocket (2, 4) or reaches the hand out awkwardly (1, 3). The walk clip starts from the stand key instead: the final
    as drawn, with Veo stepping off.
  - `run-2`: the face was redrawn.
  - `mseat-1` and `mseat-2`: with the current seat as pose reference, they copied its look (its coat, hair and mottled
    painting) instead of the final's. They were re-run without a pose reference, which gave `mseat-3` (kept) and `mseat-4`
    (scarf fringe added, chosen against).
  - `oseat-1`: good, but `oseat-2` shows the stick's crook. Both are fine.
- **Clips:** none rejected. Every clip had a usable window or cycle, so no second clips were bought.

## Prompts

The key prompts are `tools/k7_walk.txt` (and `k7_walk2.txt`), `k7_run.txt`, `k7_mseat.txt` (and `k7_mseat2.txt`, which has
no pose reference) and `k7_oseat.txt`. The clip prompts and negatives are `tools/v7_<kind>.txt` and `v7_<kind>_neg.txt`,
for `mstand`, `mwalk`, `mrun`, `mseat`, `ostand` and `oseat`. Each file holds the full text sent.

## Every paid generation (all 11 December 2026 UTC; 10 December, 16:46–16:49 Seattle)

| Name | Model | Inputs | Seed | Cost | Prediction ID | Created (UTC) | Kept |
| --- | --- | --- | --- | --- | --- | --- | --- |
| walk-1 | google/nano-banana | grown-up, pose-middle-walk2 | none | $0.039 | vz5vckp6y1rmw0d2ca8b5p17v4 | 00:46:25 | no |
| walk-2 | google/nano-banana | grown-up, pose-middle-walk2 | none | $0.039 | s1dk7debkxrmw0d2ca888003pm | 00:46:26 | no |
| run-1 | google/nano-banana | grown-up, pose-middle-run2-2s | none | $0.039 | 6hregsyfj9rmw0d2ca8bk80hew | 00:46:27 | yes, the run key |
| run-2 | google/nano-banana | grown-up, pose-middle-run2-2s | none | $0.039 | 600x7p6kj9rmy0d2ca8af4y5vm | 00:46:28 | no |
| mseat-1 | google/nano-banana | grown-up, pose-middle-seat-b | none | $0.039 | sprdv8yqbsrmr0d2ca8bx0s7ec | 00:46:29 | no |
| mseat-2 | google/nano-banana | grown-up, pose-middle-seat-b | none | $0.039 | hxc7ye6w55rmy0d2ca89qzqmd8 | 00:46:30 | no |
| oseat-1 | google/nano-banana | older-man, pose-old-seat3b | none | $0.039 | 4ga1wayz7srmt0d2ca8bmgnrq0 | 00:46:31 | no |
| oseat-2 | google/nano-banana | older-man, pose-old-seat3b | none | $0.039 | gcwd1ef30hrmt0d2ca892evvy8 | 00:46:32 | yes, the older man's seat key |
| walk-3 | google/nano-banana | grown-up, pose-middle-walk2 | none | $0.039 | rq1c16k06nrmr0d2ca8v32hgxc | 00:47:04 | no |
| mseat-3 | google/nano-banana | grown-up | none | $0.039 | 4197bbv49nrmr0d2ca8tppfgqw | 00:47:05 | yes, the grown-up's seat key |
| walk-4 | google/nano-banana | grown-up, pose-middle-walk2 | none | $0.039 | phxdmbb8g1rmw0d2ca8vemfvsc | 00:47:06 | no |
| mseat-4 | google/nano-banana | grown-up | none | $0.039 | frt2dhbcj1rmy0d2ca8r7gkcxm | 00:47:07 | no |
| middle-stand-new-v1 | google/veo-3.1 | middle-standnew key, first and last, 9:16 | 23 | $0.80 | gnsr0fnxadrmt0d2ca981hdkv0 | 00:48:33 | yes |
| middle-walk-new-v1 | google/veo-3.1 | middle-standnew key, first only, 9:16 | 23 | $0.80 | 08cb0y62nsrmw0d2ca9axna7br | 00:48:34 | yes |
| middle-run-new-v1 | google/veo-3.1 | middle-runnew key, first only, 9:16 | 11 | $0.80 | b2rn5ypaenrmy0d2ca9badr7h8 | 00:48:36 | yes |
| middle-seat-new-v1 | google/veo-3.1 | middle-seatnew key, first and last, 16:9 | 23 | $0.80 | m3pzmxyjfhrmw0d2ca9berqcar | 00:48:39 | yes |
| old-stand-new-v1 | google/veo-3.1 | old-standnew key, first and last, 9:16 | 11 | $0.80 | fbvktxpt3drmr0d2ca9bqedj04 | 00:48:40 | yes |
| old-seat-new-v1 | google/veo-3.1 | old-seatnew key, first and last, 16:9 | 11 | $0.80 | mrgrh0q241rmr0d2ca9akg4qac | 00:48:43 | yes |

Prices are from the models' Replicate pages: nano-banana $0.039 an image; Veo 3.1 $0.20 a second without audio.

**Batch total: $5.268 of the $18.00 cap** (12 × $0.039 + 6 × $0.80). All six packs are done, and nothing is left from this
batch.

## Not in git

The 96 raw and matted frames of each clip, and the unpatched run, are in the session's scratch work folder, which is not
durable. The clips, keys and prompts above are enough to rebuild them.
