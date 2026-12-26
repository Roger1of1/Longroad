# Living actions: the drawn people answer (26 December 2026, Seattle)

The record of the lane `claude/living-actions`: new actions for the child, the grown-up and the older man in the widget. Plan: `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, sections 4 and 5. State: `docs/handoffs/living-actions.md`.
The packs: `tools/widget-bake/drawn-actions/<age>-<name>/`. For the eye: `look/<age>-standing-true.mp4` (the widget's true size: walk, wave, glance, startle, wave standing, trick, enough, one after another) `look/<age>-own-true.mp4` (stage 3; the child's seated part in it), `look/<age>-nod-true.mp4` and `look/<age>-seated-true.mp4`; `-large.mp4` three times as large, `-sheet.jpg` every picture, `-gates.json` numbers.
W is the walk's frame 00, S the standing rest, T the seated rest.

## Ledger

Model: `google/veo-3.1-fast`, 0.10 US dollars a second of video without audio. Every call: 4 s, 720p, 9:16, no audio. In full, with prompts and whole hashes: `clips/log.jsonl`.

| Name | Created (UTC) | Seed | First → last key (SHA-256) | Prompt | Price | Prediction | Clip (SHA-256) | Kept |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `child-wave-walk-1` | 2026-12-26T08:47:35Z | 2612 | `child-walk.png` 3144227ff0e8 → `child-walk.png` 3144227ff0e8 | `child-wave-walk-1.txt` | $0.40 | `1jn1sxdkdsrmy0d2p64a9sb4e0` | 9f9387345fa9 | yes: head and far arm |
| `middle-wave-walk-1` | 2026-12-26T08:54:56Z | 2613 | `middle-walk.png` ab4cd80dcbdd → `middle-walk.png` ab4cd80dcbdd | `middle-wave-walk-1.txt` | $0.40 | `1ebx4x3d6hrmt0d2p67t33a7sg` | 1ac44605cd86 | yes: head and far arm (also the flat hand of `middle-enough`) |
| `old-wave-walk-1` | 2026-12-26T08:57:50Z | 2614 | `old-walk.png` 514798db9819 → `old-walk.png` 514798db9819 | `old-wave-walk-1.txt` | $0.40 | `cdab7m0nb5rmy0d2p698dcwc6w` | 77aba298967b | **no**: the head never turned to us, the eyes stayed shut for a second, the mouth a black hole |
| `old-wave-walk-2` | 2026-12-26T09:00:00Z | 2714 | `old-walk.png` 514798db9819 → `old-walk.png` 514798db9819 | `old-wave-walk-2.txt` | $0.40 | `7xtwqgrgrdrmr0d2p6a9nxmv4m` | 0cfd0e6f752f | yes: head and far arm |
| `child-startle-1` | 2026-12-26T09:30:29Z | 2701 | `child-walk.png` 3144227ff0e8 → `child-face.png` 830db9e3c319 | `child-startle-1.txt` | $0.40 | `en0pn7qqdxrmy0d2p6qr6za9gg` | f7ffa0b75709 | yes: whole figure |
| `child-trick-1` | 2026-12-26T09:33:25Z | 2702 | `child-face.png` 830db9e3c319 → `child-face.png` 830db9e3c319 | `child-trick-1.txt` | $0.40 | `y457gs59x1rmr0d2p6sb7j7bac` | b9ac6c5e66ff | yes: whole figure; height and time of the hops ours |
| `child-enough-1` | 2026-12-26T09:34:08Z | 2703 | `child-face.png` 830db9e3c319 → `child-stand.png` 2942cce66301 | `child-enough-1.txt` | $0.40 | `g6tev8ag8xrmt0d2p6sshevkmm` | c56869d60c3d | yes: whole figure |
| `middle-startle-1` | 2026-12-26T09:38:04Z | 2711 | `middle-walk.png` ab4cd80dcbdd → `middle-face.png` cd597c9b1e52 | `middle-startle-1.txt` | $0.40 | `qb24jgz9x9rmt0d2p6vappqvtr` | bef69d8115a1 | yes: whole figure; a tie and shirt it invented painted over |
| `middle-trick-1` | 2026-12-26T09:40:05Z | 2712 | `middle-face.png` cd597c9b1e52 → `middle-face.png` cd597c9b1e52 | `middle-trick-1.txt` | $0.40 | `ckkmgzy4p1rmw0d2p6wb8w3514` | aff7d8ca4bb6 | yes: whole figure; the same tie painted over |
| `middle-enough-1` | 2026-12-26T09:41:46Z | 2713 | `middle-face.png` cd597c9b1e52 → `middle-stand.png` 7fc3ee4cce9a | `middle-enough-1.txt` | $0.40 | `1dx92h2czdrmr0d2p6xb9hxmmw` | 7f7f58d11d60 | heads only: its gesture was no use |
| `old-startle-1` | 2026-12-26T09:43:30Z | 2721 | `old-walk.png` 514798db9819 → `old-face.png` cb60a7320cd4 | `old-startle-1.txt` | $0.40 | `2z6geqq3cnrmw0d2p6xtncez6m` | 59d6cea676ab | yes: body until he is upright, then heads only; and his far hand on the cane, for `old-back-stretch` and `old-yawn` |
| `old-trick-1` | 2026-12-26T09:45:35Z | 2722 | `old-face.png` cb60a7320cd4 → `old-face.png` cb60a7320cd4 | `old-trick-1.txt` | $0.40 | `6mbmnaecy1rmw0d2p6ys8atsyw` | b79dba66afc7 | **no longer**: the standing foot slid, and what the tools could save was too small to read; `old-bow-1` in its place |
| `old-enough-1` | 2026-12-26T09:47:46Z | 2723 | `old-face.png` cb60a7320cd4 → `old-stand.png` 9f6d42e79462 | `old-enough-1.txt` | $0.40 | `d7hzh9pd2hrmr0d2p6zsyq2994` | 9738e1fbbbe8 | yes: head, far arm and finger |
| `old-bow-1` | 2026-12-26T11:41:18Z | 2800 | `old-face.png` cb60a7320cd4 → `old-face.png` cb60a7320cd4 | `old-bow-1.txt` | $0.40 | `zh84p8dwfdrmw0d2p8krkv13ym` | 59e4e7cd67fd | yes: `old-trick` |
| `child-sit-1` | 2026-12-26T11:43:10Z | 2801 | `child-stand.png` 2942cce66301 → `child-seat.png` b0d489d7201e | `child-sit-1.txt` | $0.40 | `zjvj6akkphrmw0d2p8mv1m7wdw` | ba98d5eac0a4 | yes; its first pictures, backwards, also end `child-rise` |
| `child-rise-1` | 2026-12-26T11:46:30Z | 2802 | `child-seat.png` b0d489d7201e → `child-stand.png` 2942cce66301 | `child-rise-1.txt` | $0.40 | `5fz0v8kye9rmt0d2p8pa1fscer` | 62169b0d7a4e | yes, up to the squat (at its end he turns away) |
| `child-look-far-1` | 2026-12-26T11:49:31Z | 2803 | `child-stand.png` 2942cce66301 → `child-stand.png` 2942cce66301 | `child-look-far-1.txt` | $0.40 | `e3hz2jt22hrmt0d2p8qtzp10g8` | 71a2d0700f38 | yes |
| `middle-look-far-1` | 2026-12-26T11:51:55Z | 2804 | `middle-stand.png` 7fc3ee4cce9a → `middle-stand.png` 7fc3ee4cce9a | `middle-look-far-1.txt` | $0.40 | `a8z8qdbp61rmy0d2p8rty3brmg` | aae1fa8bc187 | yes |
| `old-look-far-1` | 2026-12-26T11:54:01Z | 2805 | `old-stand.png` 9f6d42e79462 → `old-stand.png` 9f6d42e79462 | `old-look-far-1.txt` | $0.40 | `xb7pfdb1y1rmr0d2p8stkyt6xr` | 64efa3c6744e | yes |
| `old-back-stretch-1` | 2026-12-26T11:56:12Z | 2806 | `old-stand.png` 9f6d42e79462 → `old-stand.png` 9f6d42e79462 | `old-back-stretch-1.txt` | $0.40 | `9825yf319nrmw0d2p8ttdgyyf4` | 14f824e4ff34 | yes |
| `middle-stretch-1` | 2026-12-26T11:58:18Z | 2807 | `middle-stand.png` 7fc3ee4cce9a → `middle-stand.png` 7fc3ee4cce9a | `middle-stretch-1.txt` | $0.40 | `ha1m4kjechrmw0d2p8vt2we56g` | aedef361fb18 | yes |
| `middle-yawn-1` | 2026-12-26T11:59:59Z | 2808 | `middle-stand.png` 7fc3ee4cce9a → `middle-stand.png` 7fc3ee4cce9a | `middle-yawn-1.txt` | $0.40 | `daebf4yq41rmy0d2p8w8bygeyc` | 61fdd1141ea1 | yes |
| `old-yawn-1` | 2026-12-26T12:01:46Z | 2809 | `old-stand.png` 9f6d42e79462 → `old-stand.png` 9f6d42e79462 | `old-yawn-1.txt` | $0.40 | `g2jyh8kvmxrmt0d2p8x8zy1764` | 956005b02e54 | yes |
| `child-nod-off-1` | 2026-12-26T12:03:52Z | 2810 | `child-seat.png` b0d489d7201e → `child-seat.png` b0d489d7201e | `child-nod-off-1.txt` | $0.40 | `qjejt035dhrmy0d2p8ybg4av4m` | 273b081c44e5 | yes |
| `middle-nod-off-1` | 2026-12-26T12:05:54Z | 2811 | `middle-seat.png` b841262fe841 → `middle-seat.png` b841262fe841 | `middle-nod-off-1.txt` | $0.40 | `65bxcat45nrmt0d2p8z8d80jpr` | 8ee8288da7b6 | yes |
| `child-scratch-head-1` | 2026-12-26T12:08:14Z | 2812 | `child-stand.png` 2942cce66301 → `child-stand.png` 2942cce66301 | `child-scratch-head-1.txt` | $0.40 | `2tp7snv47nrmt0d2p90aw18wa0` | 9d8a482e216e | yes |
| `middle-scratch-head-1` | 2026-12-26T12:10:12Z | 2813 | `middle-stand.png` 7fc3ee4cce9a → `middle-stand.png` 7fc3ee4cce9a | `middle-scratch-head-1.txt` | $0.40 | `f4y25t9hb5rmr0d2p9199cpd60` | 45476bcb1f36 | **no**: the hand lay over his eyes and read as a headache; not to be mended by tools |
| `old-stroke-chin-1` | 2026-12-26T12:11:58Z | 2814 | `old-stand.png` 9f6d42e79462 → `old-stand.png` 9f6d42e79462 | `old-stroke-chin-1.txt` | $0.40 | `tdh00vyh31rmy0d2p91r1m3s9c` | ad4b9fb766ea | yes |
| `middle-scratch-head-2` | 2026-12-26T12:14:22Z | 2913 | `middle-stand.png` 7fc3ee4cce9a → `middle-stand.png` 7fc3ee4cce9a | `middle-scratch-head-2.txt` | $0.40 | `a55nh9r3fdrmt0d2p93bd5xnew` | 7c9253dc107a | yes, the pictures without the strokes it draws in the air |

**Spent: $11.60 in all**: stage 1 $1.60 of 2.00; stage 2 $3.60 of 6.00; stage 3 $6.40 of 7.50 (the bow for `old-trick`, fourteen clips, and one second take, `middle-scratch-head`). `old-nod-off` is free: its heads are the clip of 14 December (`old-seat-v4a-c1.mp4` on `claude/v4-motion`).

## Method: what stands still is never taken from a clip

- **Head and far arm only** (`wave-walk`, `glance`, `wave-stand`, `seat-wave`, `old-enough`, `middle-enough`, `seat-laugh`): legs, shoes, cane, coat, near arm and scarf are the walk's or the rest's own drawings. The head is cut at the scarf's edge, the far arm is laid behind the body, each with its own times (`tools/people.py`, `build_heads.py`, `build_acts.py`). His own far hand is taken away while that arm is up.
- **Whole figure from the clip** (`startle`, `trick`, `child-enough`, stage 3 but for `old-nod-off`): the pictures are chosen one by one (`tools/acts.py`), the ground is snapped, planted shoes stay on one spot. How high the child hops, and when, is ours. In `old-startle` the clip's body is used only until he is upright; then it is the rest with laughing heads and shoulders that go up and down.
- **The wave, the wagging finger, the nods** (`tools/bend.py`): the clips' hands hardly move once they are up; the forearm is turned about the elbow by us.
- **Joins with a rest** (`la.settle_heads`, `la.hair_like`): the first new head stands where the rest's head stood, as large, its hair moved to the rest's colour by one table a channel (mean and spread), and goes to its own place over three pictures; backwards at the end. Never two pictures mixed. The rest's own neck stands under it.
- **What stands comes from the rest** (`tools/plant.py`, all S to S packs of stage 3 and `old-trick`): the clip's shoes are laid on the rest's, and from the ankles down, and for the whole cane, the rest's own drawing is used. Seated (`nod-off`): everything below the chest is the rest's (`old-nod-off`: everything but the head).
- **Where a clip stands still we move him:** leaning from the hips, the shoulders' breath, the hand on the chin, the scratching sleeve. No picture is held.
- **`child-sit`, `child-rise`:** S and T stand 46 px apart in the clips (his scarf needs the room). He goes over to T's own place slowly, whole pixels, and `footTravelPxPerFrame` moves the ground with him, so hand, seat and shoes do not slide. **In `child-rise` that number is below zero (the ground goes forward, 46 px in all): the engine has to accept it.** If it does not, set it to 0: he then slides by about 2 px a picture.
- **The cane is held:** in `old-back-stretch` and `old-yawn` the clip took the near hand off and left the cane standing alone. The far hand comes out from behind him and holds it until the near hand is back.
- **No loose specks** (`la.one_drawing`): every picture is one connected drawing.
- Files: 10 frames a second, 0.48 px a unit, lossy colour (quality 95), lossless alpha, first and last frame lossless and the neighbour's own bytes. **Play frames 0 to N − 2, then go on with the neighbour.** `footTravelPxPerFrame` in `build.json` is the road's.

To make them again: `tools/make_keys.py REPO keys`, `tools/matte_clip.py clips/X.mp4 WORK/X [0.2 for the older man]`, `tools/make_faces.py WORK keys`, `tools/build_heads.py WORK OUT NAMES`, `tools/build_acts.py WORK OUT NAMES`; then `tools/gates.py`, `tools/joins.py`, `tools/check_walk.py`, `tools/look.py`. The free pieces: `tools/free_pieces.py`.

## The gates, measured (`tools/gates.py`)

Lowest ink: px from the ground line over the action (minus is above it: a stride, a hop). Height: the highest ink over the standing height (limit 1.28; seated ones over the standing height too). Still: the longest stretch without change. End steps: the step into and out of the action over its largest neighbour (limit 1.3).
All ends are exact, no loose part, no paint under clear pixels.

| Action | From → to | Seconds | Lowest ink | Height | Still, s | End steps |
| --- | --- | --- | --- | --- | --- | --- |
| `child-enough` | S → S | 2.8 | -0.1..+0.5 | 1.00 | 0.0 | 0.25, 0.49 |
| `child-glance` | W → W | 2.0 | -19.9..+0.5 | 0.98 | 0.0 | 0.92, 0.99 |
| `child-look-far` | S → S | 2.8 | -0.1..-0.1 | 1.01 | 0.0 | 0.68, 0.38 |
| `child-nod-off` | T → T | 2.7 | -0.8..-0.8 | 0.66 | 0.0 | 0.41, 2.03 |
| `child-rise` | T → S | 2.6 | -0.8..-0.1 | 1.00 | 0.0 | 1.00, 0.13 |
| `child-scratch-head` | S → S | 2.9 | -0.1..-0.1 | 1.01 | 0.0 | 0.52, 0.65 |
| `child-seat-laugh` | T → T | 2.3 | -0.8..-0.8 | 0.67 | 0.0 | 0.34, 0.80 |
| `child-seat-wave` | T → T | 3.0 | -0.8..-0.8 | 0.67 | 0.0 | 1.26, 1.25 |
| `child-sit` | S → T | 3.2 | -0.8..+0.1 | 1.00 | 0.0 | 0.39, 0.72 |
| `child-startle` | W → S | 3.4 | -33.5..+0.5 | 1.00 | 0.0 | 0.80, 0.41 |
| `child-stretch` | S → S | 2.4 | -0.8..-0.0 | 1.20 | 0.0 | 0.87, 0.65 |
| `child-trick` | S → S | 3.3 | -69.5..+0.5 | 1.03 | 0.0 | 0.10, 0.27 |
| `child-wave-stand` | S → S | 3.0 | -0.1..-0.1 | 1.04 | 0.0 | 0.21, 0.31 |
| `child-wave-walk` | W → W | 3.0 | -19.9..+0.5 | 0.99 | 0.0 | 0.92, 1.03 |
| `middle-enough` | S → S | 2.9 | +0.4..+0.4 | 1.00 | 0.0 | 0.15, 0.19 |
| `middle-glance` | W → W | 2.0 | -4.5..-0.0 | 1.01 | 0.0 | 0.85, 0.68 |
| `middle-look-far` | S → S | 2.8 | +0.4..+0.4 | 1.00 | 0.0 | 0.40, 0.24 |
| `middle-nod-off` | T → T | 2.9 | +0.1..+0.1 | 0.70 | 0.0 | 0.28, 0.26 |
| `middle-scratch-head` | S → S | 3.0 | +0.4..+0.4 | 1.00 | 0.0 | 0.27, 0.29 |
| `middle-seat-laugh` | T → T | 2.3 | +0.1..+0.1 | 0.70 | 0.0 | 0.36, 0.88 |
| `middle-seat-wave` | T → T | 3.0 | +0.1..+0.1 | 0.70 | 0.0 | 0.68, 0.77 |
| `middle-stand-blink` | S → S | 1.0 | +0.4..+0.4 | 1.00 | 0.5 | 1.46, 1.73 |
| `middle-start` | S → W | 3.1 | -6.6..+2.9 | 1.00 | 0.0 | 0.38, 1.02 |
| `middle-startle` | W → S | 2.9 | -3.2..+0.5 | 1.01 | 0.0 | 0.80, 0.24 |
| `middle-stop` | W → S | 2.4 | -3.4..+1.2 | 1.01 | 0.0 | 0.94, 0.16 |
| `middle-stretch` | S → S | 2.8 | +0.4..+0.4 | 1.06 | 0.0 | 0.56, 0.16 |
| `middle-trick` | S → S | 3.4 | +0.4..+0.5 | 1.01 | 0.0 | 0.10, 0.23 |
| `middle-wave-stand` | S → S | 3.0 | +0.4..+0.4 | 1.00 | 0.0 | 0.27, 1.63 |
| `middle-wave-walk` | W → W | 3.0 | -4.5..-0.0 | 1.01 | 0.0 | 0.85, 0.69 |
| `middle-yawn` | S → S | 2.9 | +0.4..+0.4 | 1.02 | 0.0 | 0.31, 1.22 |
| `old-back-stretch` | S → S | 2.8 | +0.3..+0.3 | 1.00 | 0.0 | 0.23, 0.26 |
| `old-enough` | S → S | 3.1 | +0.3..+0.3 | 1.00 | 0.0 | 0.26, 0.36 |
| `old-glance` | W → W | 3.0 | -3.3..+0.2 | 1.01 | 0.0 | 0.93, 0.87 |
| `old-look-far` | S → S | 2.8 | +0.3..+0.3 | 1.00 | 0.0 | 0.43, 0.42 |
| `old-nod-off` | T → T | 2.5 | +1.0..+1.0 | 0.65 | 0.0 | 0.85, 0.47 |
| `old-seat-laugh` | T → T | 2.5 | +1.0..+1.0 | 0.66 | 0.1 | 0.46, 0.72 |
| `old-seat-wave` | T → T | 3.0 | +1.0..+1.0 | 0.65 | 0.0 | 0.74, 0.75 |
| `old-startle` | The cane holds him, then he chuckles with shut eyes; the picture in which nobody held the cane is out | Between 9 and 10 the face changes in one step |
| `old-stroke-chin` | S → S | 3.1 | +0.3..+0.3 | 1.00 | 0.0 | 0.72, 0.74 |
| `old-trick` | S → S | 3.0 | +0.3..+0.3 | 1.00 | 0.0 | 0.51, 0.33 |
| `old-wave-stand` | S → S | 3.0 | +0.3..+0.3 | 1.00 | 0.0 | 0.32, 0.30 |
| `old-wave-walk` | W → W | 3.0 | -3.3..+0.2 | 1.01 | 0.0 | 0.93, 0.87 |
| `old-yawn` | S → S | 2.9 | +0.3..+0.3 | 1.01 | 0.0 | 0.52, 0.61 |

- **Over the limit of 1.3 at an end:** `middle-wave-stand` (1.63), `child-nod-off` (2.03) and the free piece `middle-stand-blink` (1.46, 1.73). In all of them hardly anything moves beside the join, so the ratio is large while the step is small.
- For the older man standing or walking, the check also asks for the cane in every row from under the hand to the ground, in every drawing: whole in all ten packs. Where his near hand stays on the cane, hand, crook and cane are the rest's own drawing.
- Legs of the `wave-walk` packs as in the walk (`check_walk.py`); the child's trousers differ by 0 to 6 px a frame.
- **Heads at the joins with S and T** (`tools/joins.py`, picture 0 against 1 and the last two, stages 2 and 3): top within 1 px, back and front edge within 2 px, the hair's mean colour within 8 of 255 a channel; but `child-rise`, whose head goes 5 px in the first step because he sets off with it.

## What is good and what is weak

| Action | Good | Weak |
| --- | --- | --- |
| `child-wave-walk`, `middle-wave-walk`, `old-wave-walk` | The walk goes on under it; the same faces; hand high at 0.7 s | Child and grown-up laugh with an open mouth (accepted by the lead). The older man's face does not change while he waves, only nods; frames 4 to 5 the last of his turn is one step |
| `<age>-glance` | A look at us and on, in the walk | It is the wave's head without the arm: the same laugh |
| `<age>-wave-stand`, `<age>-seat-wave` | Body whole and still; the child's far arm now comes up through two low pictures | The child's far sleeve has a softer outline than the near one, most of all seated. The turned heads are the wave clip's, a little softer than the rest's drawing |
| `child-startle` | Skids, gasps, hand at the mouth, laughs: clear at true size | The deepest lurch (frames 5 to 7) is strong |
| `child-trick` | Two star hops, arms wide, lands on the same spot | The jacket swells a little wider than his own while the arms are out |
| `child-enough` | Folds his arms, turns away, one eye back at us | The far hand is only partly drawn in frames 5 and 6 |
| `middle-startle`, `middle-trick` | Reads at once; same man; the opening under the scarf is one brown in all drawings | He turns his whole body to the front, which no other drawing of him does; in `middle-trick` 7 and 8 the hands are still a little soft |
| `middle-enough` | A flat hand and a slow shake of the head, closed smile | Put together from two clips; the hand itself is very still |
| `old-startle` | The cane holds him, then he chuckles with shut eyes; the picture in which nobody held the cane is out | Between 9 and 10 the face changes in one step |
| `old-trick` | A gallant bow: the arm sweeps out, he bows low, comes up, chin up; shoes and cane do not move | The mouth opens in a smile while he is down |
| `old-enough` | The finger is clean, the wag is calm | The face hardly changes |
| `<age>-seat-laugh` | Body whole, shoulders and head shake | Only the head and the shoulders live |
| `child-sit`, `child-rise` | A hand behind him, the seat first and softly, then the legs; up over hands and squat. Hand, seat and shoes stay on the ground | He gets up over the squat, not over one knee. From 22 to 23 of `child-rise` one clip follows another: the scarf's tail changes its shape in one step |
| `<age>-look-far` | The hand at the brow, a slow lean, down; reads at true size | Child and grown-up use the near arm (the body is whole without it); the older man's hand is curved, as if at his glasses |
| `old-back-stretch` | He sinks, straightens, chest forward, eyes shut; the far hand keeps the cane | The mouth is open with relief for a second |
| `middle-stretch` | Arms wide, up, behind the head; the coat opens as cloth does; no belly | He does not rise on the balls of his feet: the shoes stay. A bit of the far sleeve shows beside his eye |
| `middle-yawn`, `old-yawn` | Hand before the mouth, one breath, the eyes open late | |
| `<age>-nod-off` | The head sinks in two steps, a start, up again | The older man's body does not go along, only the head |
| `child-scratch-head`, `middle-scratch-head` | Three scratches, puzzled | The child scratches the front of his hair; the grown-up's hand is hidden behind the head, only the sleeve is seen to move |
| `old-stroke-chin` | Thumb and fingers at the chin, eyes up, three strokes | The strokes are ours and pull the mouth's corner along by a few pixels |
| `middle-stop`, `middle-stand-blink`, `middle-start` | 2.4 s, 1.0 s, 3.1 s | The approved drawings of 15 December, every third one, copied; the doubled shoe at the first join is gone (the walk's own frame stands there) | He blinks in the rest and again 0.6 s later as he sets off (the clip's own blink) |
| `child-stretch` | 2.4 s | From sequence A, now from S to S; feet within 0.1 px; no double image at the joins | He begins without a wind-up, as the old drawing does; the hold overhead is about 0.4 s |

Size: the two folders together are 101 MB; the limit at the very end is 80. The cheapest way there is lossy quality 90 instead of 95 for the middle pictures; not done, because it touches packs that are accepted.

Not proven: nobody has seen them on a phone, and binary alpha and a palette (the bake) have not been tried on them. They were looked at as single frames, not as a person watches a moving widget.

## The looks at a finger, and what begins on them (26 December 2026, the morning in Seattle; `claude/instant-answer`)

A touch on the widget is answered in the very picture the finger touches: he turns his head to us and smiles, his legs going on. The new timeline goes on with that picture and has him wave, laugh, do his trick or say enough. Forty-two packs, fourteen an age, **put together from
what was there; nothing was bought or generated**: `tools/build_looks.py MATTES PACKS OUT [AGE...] [NAME...]`. Every picture of them, to look at: `looks/child.webp`, `looks/middle.webp`, `looks/old.webp`.

- **The look** (`face-walk`, `face-stand`, `face-seat`) is the wave clip's head turned to us, with the closed smile of the key F (`make_faces.py`), on the walk's or the rest's own body. Not `glance`'s open laugh: `trick` and `enough` begin on F to the pixel, and a mouth that
  stands open while he looks reads as talking. Under the scarf the drawing is the body's own, byte for byte: what differs ends 125 to 167 px under the top of his hair.
- **From a look to his own posture:** `turn-back` (one round of the walk), `seat-turn-back`. **From the rest to a look:** `turn-to-us`, `seat-turn-to-us`, for an answer after a clip.
- **`look-wave-walk`, `look-wave-stand`, `look-seat-wave`, `look-seat-laugh`, `look-trick`, `look-enough`:** the actions of the same names beginning on the look; the pictures in which the head turned to us are left out. At a rest his arm goes up at once, walking he looks for two
  to five pictures more. From there on `look-trick` and `look-enough` are the older packs' pictures.
- **`stand-laugh`:** the seated laugh's head on the standing rest's body, the shoulders going with it. A laugh is four pictures that come again, seated too: the widget's fonts hold a picture once, however often it is played.

Gates as above (`tools/gates.py`). Every end is its neighbour's own picture, nothing is loose, nothing lies under clear pixels, the cane is whole in every drawing. **Over the limit of 1.3 at an end:** `child-seat-turn-to-us` (1.54: the head's last tenth of a turn of four) and
`middle-look-wave-stand` (1.63, as the older pack: hardly anything moves there).

| Action | From → to | Seconds | Lowest ink | End steps |
| --- | --- | --- | --- | --- |
| `child-look-enough` | look, standing → S | 2.5 | -0.1..+0.5 | 0.77, 0.49 |
| `child-look-seat-laugh` | look, seated → T | 2.1 | -0.8..-0.8 | 1.01, 0.81 |
| `child-look-seat-wave` | look, seated → T | 2.7 | -0.8..-0.8 | 0.21, 1.24 |
| `child-look-trick` | look, standing → S | 3.0 | -69.5..+0.5 | 1.03, 0.27 |
| `child-look-wave-stand` | look, standing → S | 2.9 | -0.1..-0.1 | 0.14, 0.31 |
| `child-look-wave-walk` | look, walking → W | 3.0 | -19.9..+0.5 | 0.93, 1.03 |
| `child-seat-turn-back` | look, seated → T | 0.5 | -0.8..-0.8 | 1.27, 0.80 |
| `child-seat-turn-to-us` | T → look, seated | 0.4 | -0.8..-0.8 | 0.59, 1.54 |
| `child-stand-laugh` | look, standing → S | 1.9 | -0.1..-0.1 | 1.19, 0.39 |
| `child-turn-back` | look, walking → W | 1.0 | -19.9..+0.5 | 0.93, 0.99 |
| `child-turn-to-us` | S → look, standing | 0.3 | -0.1..-0.1 | 0.32, 1.09 |
| `middle-look-enough` | look, standing → S | 2.8 | +0.4..+0.4 | 0.46, 0.19 |
| `middle-look-seat-laugh` | look, seated → T | 2.1 | +0.1..+0.1 | 0.90, 0.88 |
| `middle-look-seat-wave` | look, seated → T | 2.6 | +0.1..+0.1 | 0.39, 0.77 |
| `middle-look-trick` | look, standing → S | 3.1 | +0.4..+0.5 | 0.61, 0.23 |
| `middle-look-wave-stand` | look, standing → S | 2.7 | +0.4..+0.4 | 0.67, 1.63 |
| `middle-look-wave-walk` | look, walking → W | 3.0 | -4.5..-0.0 | 0.85, 0.69 |
| `middle-seat-turn-back` | look, seated → T | 0.6 | +0.1..+0.1 | 1.24, 0.88 |
| `middle-seat-turn-to-us` | T → look, seated | 0.5 | +0.1..+0.1 | 0.67, 0.96 |
| `middle-stand-laugh` | look, standing → S | 2.0 | +0.4..+0.4 | 0.84, 0.24 |
| `middle-turn-back` | look, walking → W | 1.0 | -4.5..-0.0 | 0.85, 0.69 |
| `middle-turn-to-us` | S → look, standing | 0.4 | +0.4..+0.4 | 0.36, 1.08 |
| `old-look-enough` | look, standing → S | 2.9 | +0.3..+0.3 | 0.69, 0.36 |
| `old-look-seat-laugh` | look, seated → T | 2.2 | +1.0..+1.0 | 1.27, 0.72 |
| `old-look-seat-wave` | look, seated → T | 2.5 | +1.0..+1.0 | 0.87, 0.75 |
| `old-look-trick` | look, standing → S | 2.6 | +0.3..+0.3 | 0.50, 0.33 |
| `old-look-wave-stand` | look, standing → S | 2.8 | +0.3..+0.3 | 0.62, 0.30 |
| `old-look-wave-walk` | look, walking → W | 3.0 | -3.3..+0.2 | 0.93, 0.87 |
| `old-seat-turn-back` | look, seated → T | 0.5 | +1.0..+1.0 | 1.08, 0.72 |
| `old-seat-turn-to-us` | T → look, seated | 0.4 | +1.0..+1.0 | 0.58, 1.18 |
| `old-stand-laugh` | look, standing → S | 2.1 | +0.3..+0.3 | 0.74, 0.55 |
| `old-turn-back` | look, walking → W | 1.5 | -3.3..+0.2 | 0.93, 0.87 |
| `old-turn-to-us` | S → look, standing | 0.4 | +0.3..+0.3 | 0.51, 1.00 |

## Learned, for the next stages

- Ask for the face "from the front" in the first sentences, with what is seen side by side (eyes, lenses); "only the head turns" was not enough for the older man.
- Do not pay for the legs, the rhythm of a wave or a closed mouth: those are ours to make. Pay for the face, the hands and the big movement.
- The grown-up's body turns to the front as soon as both hands act, and then the model invents clothes under the coat. Ask for one hand, or say what is worn under it.
- For the older man say which arm acts: "free far arm" was not enough, twice of six the near hand let the cane go. For a scratching hand add "no motion lines" (it draws them even so).
- A cane changes hands in a clip. Take the clip only while it stands, or keep the rest's own body.
