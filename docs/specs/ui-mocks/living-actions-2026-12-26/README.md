# Living actions: the drawn people answer (26 December 2026, Seattle)

The record of the lane `claude/living-actions`: new actions for the child, the grown-up and the older man in the widget. Plan: `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, sections 4 and 5. State: `docs/handoffs/living-actions.md`.
The packs: `tools/widget-bake/drawn-actions/<age>-<name>/`. For the eye: `look/<age>-standing-true.mp4` (the widget's true size: walk, wave, glance, startle, wave standing, trick, enough, one after another) and `look/<age>-seated-true.mp4`; `-large.mp4` three times as large, `-sheet.jpg` every picture, `-gates.json` numbers.
W is the walk's frame 00, S the standing rest, T the seated rest.

## Ledger

Model: `google/veo-3.1-fast`, 0.10 US dollars a second of video without audio. Every call: 4 s, 720p, 9:16, no audio. In full, with prompts and whole hashes: `clips/log.jsonl`.

| Name | Created (UTC) | Seed | First → last key (SHA-256) | Prompt | Price | Prediction | Clip (SHA-256) | Kept |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `child-wave-walk-1` | 2026-12-26T08:47:35Z | 2612 | `child-walk.png` 3144227ff0e8 → `child-walk.png` 3144227ff0e8 | `child-wave-walk-1.txt` | $0.40 | `1jn1sxdkdsrmy0d2p64a9sb4e0` | 9f9387345fa9 | yes: head and far arm |
| `middle-wave-walk-1` | 2026-12-26T08:54:56Z | 2613 | `middle-walk.png` ab4cd80dcbdd → `middle-walk.png` ab4cd80dcbdd | `middle-wave-walk-1.txt` | $0.40 | `1ebx4x3d6hrmt0d2p67t33a7sg` | 1ac44605cd86 | yes: head and far arm (also the flat hand of `middle-enough`) |
| `old-wave-walk-1` | 2026-12-26T08:57:50Z | 2614 | `old-walk.png` 514798db9819 → `old-walk.png` 514798db9819 | `old-wave-walk-1.txt` | $0.40 | `cdab7m0nb5rmy0d2p698dcwc6w` | 77aba298967b | **no**: the head never turned to us, the eyes stayed shut for a second, the mouth a black hole |
| `old-wave-walk-2` | 2026-12-26T09:00:00Z | 2714 | `old-walk.png` 514798db9819 → `old-walk.png` 514798db9819 | `old-wave-walk-2.txt` | $0.40 | `7xtwqgrgrdrmr0d2p6a9nxmv4m` | 0cfd0e6f752f | yes: head and far arm (new words: the face from the front first) |
| `child-startle-1` | 2026-12-26T09:30:29Z | 2701 | `child-walk.png` 3144227ff0e8 → `child-face.png` 830db9e3c319 | `child-startle-1.txt` | $0.40 | `en0pn7qqdxrmy0d2p6qr6za9gg` | f7ffa0b75709 | yes: whole figure |
| `child-trick-1` | 2026-12-26T09:33:25Z | 2702 | `child-face.png` 830db9e3c319 → `child-face.png` 830db9e3c319 | `child-trick-1.txt` | $0.40 | `y457gs59x1rmr0d2p6sb7j7bac` | b9ac6c5e66ff | yes: whole figure; height and time of the hops ours |
| `child-enough-1` | 2026-12-26T09:34:08Z | 2703 | `child-face.png` 830db9e3c319 → `child-stand.png` 2942cce66301 | `child-enough-1.txt` | $0.40 | `g6tev8ag8xrmt0d2p6sshevkmm` | c56869d60c3d | yes: whole figure |
| `middle-startle-1` | 2026-12-26T09:38:04Z | 2711 | `middle-walk.png` ab4cd80dcbdd → `middle-face.png` cd597c9b1e52 | `middle-startle-1.txt` | $0.40 | `qb24jgz9x9rmt0d2p6vappqvtr` | bef69d8115a1 | yes: whole figure; a tie and shirt it invented painted over |
| `middle-trick-1` | 2026-12-26T09:40:05Z | 2712 | `middle-face.png` cd597c9b1e52 → `middle-face.png` cd597c9b1e52 | `middle-trick-1.txt` | $0.40 | `ckkmgzy4p1rmw0d2p6wb8w3514` | aff7d8ca4bb6 | yes: whole figure; the same tie painted over |
| `middle-enough-1` | 2026-12-26T09:41:46Z | 2713 | `middle-face.png` cd597c9b1e52 → `middle-stand.png` 7fc3ee4cce9a | `middle-enough-1.txt` | $0.40 | `1dx92h2czdrmr0d2p6xb9hxmmw` | 7f7f58d11d60 | heads only: its gesture was no use |
| `old-startle-1` | 2026-12-26T09:43:30Z | 2721 | `old-walk.png` 514798db9819 → `old-face.png` cb60a7320cd4 | `old-startle-1.txt` | $0.40 | `2z6geqq3cnrmw0d2p6xtncez6m` | 59d6cea676ab | yes: body until he is upright, then heads only |
| `old-trick-1` | 2026-12-26T09:45:35Z | 2722 | `old-face.png` cb60a7320cd4 → `old-face.png` cb60a7320cd4 | `old-trick-1.txt` | $0.40 | `6mbmnaecy1rmw0d2p6ys8atsyw` | b79dba66afc7 | yes: whole figure; shoes drawn down to the ground |
| `old-enough-1` | 2026-12-26T09:47:46Z | 2723 | `old-face.png` cb60a7320cd4 → `old-stand.png` 9f6d42e79462 | `old-enough-1.txt` | $0.40 | `d7hzh9pd2hrmr0d2p6zsyq2994` | 9738e1fbbbe8 | yes: head, far arm and finger |

**Spent: $5.20 in all** (stage 0: $0.00; stage 1: $1.60 of 2.00; stage 2: $3.60 of 6.00, nine clips, one take each). `glance`, `wave-stand`, `seat-wave`, `seat-laugh` and all mends cost nothing.

## Method: what stands still is never taken from a clip

- **Head and far arm only** (`wave-walk`, `glance`, `wave-stand`, `seat-wave`, `old-enough`, `middle-enough`, `seat-laugh`): legs, shoes, cane, coat, near arm and scarf are the walk's or the rest's own drawings. The head is cut at the scarf's edge, the far arm is laid behind the body, each with its own times (`tools/people.py`, `build_heads.py`, `build_acts.py`). His own far hand is taken away while that arm is up.
- **Whole figure from the clip** (`startle`, `trick`, `child-enough`): the pictures are chosen one by one (`tools/acts.py`), the ground is snapped, planted shoes stay on one spot. How high the child hops, and when, is ours. In `old-startle` the clip's body is used only until he is upright; then it is the rest with laughing heads and shoulders that go up and down.
- **The wave, the wagging finger, the nods** (`tools/bend.py`): the clips' hands hardly move once they are up; the forearm is turned about the elbow by us.
- **Joins with a rest** (`la.settle_heads`, `la.hair_like`): the first new head stands where the rest's head stood, as large, its hair moved to the rest's colour by one table a channel (mean and spread), and goes to its own place over three pictures; backwards at the end. Never two pictures mixed. The rest's own neck stands under it.
- **No loose specks** (`la.one_drawing`): every picture is one connected drawing.
- Files: 10 frames a second, 0.48 px a unit, lossy colour (quality 95), lossless alpha, first and last frame lossless and the neighbour's own bytes. **Play frames 0 to N − 2, then go on with the neighbour.** `footTravelPxPerFrame` in `build.json` is the road's.

To make them again: `tools/make_keys.py REPO keys`, `tools/matte_clip.py clips/X.mp4 WORK/X [0.2 for the older man]`, `tools/make_faces.py WORK keys`, `tools/build_heads.py WORK OUT NAMES`, `tools/build_acts.py WORK OUT NAMES`; then `tools/gates.py`, `tools/joins.py`, `tools/check_walk.py`, `tools/look.py`. The free pieces: `tools/free_pieces.py`.

## The gates, measured (`tools/gates.py`)

Lowest ink: px from the ground line over the action (minus is above it: a stride, a hop). Height: the highest ink over the standing height (limit 1.28; seated ones over the standing height too). Still: the longest stretch without change. End steps: the step into and out of the action over its largest neighbour (limit 1.3).
All ends are exact, no loose part, no paint under clear pixels.

| Action | From → to | Seconds | Lowest ink | Height | Still, s | End steps |
| --- | --- | --- | --- | --- | --- | --- |
| `child-glance` | W → W | 2.0 | -19.9..+0.5 | 0.98 | 0.0 | 0.92, 0.99 |
| `child-startle` | W → S | 3.4 | -33.5..+0.5 | 1.00 | 0.0 | 0.80, 0.41 |
| `child-wave-stand` | S → S | 3.0 | -0.1..-0.1 | 1.04 | 0.0 | 0.21, 0.31 |
| `child-trick` | S → S | 3.3 | -69.5..+0.5 | 1.03 | 0.0 | 0.10, 0.27 |
| `child-enough` | S → S | 2.8 | -0.1..+0.5 | 1.00 | 0.0 | 0.25, 0.49 |
| `child-seat-wave` | T → T | 3.0 | -0.8..-0.8 | 0.67 | 0.0 | 1.28, 1.25 |
| `child-seat-laugh` | T → T | 2.3 | -0.8..-0.8 | 0.67 | 0.0 | 0.34, 0.79 |
| `middle-glance` | W → W | 2.0 | -4.5..-0.0 | 1.01 | 0.0 | 0.85, 0.68 |
| `middle-startle` | W → S | 2.9 | -3.2..+0.5 | 1.01 | 0.0 | 0.80, 0.24 |
| `middle-wave-stand` | S → S | 3.0 | +0.4..+0.4 | 1.00 | 0.0 | 0.27, 1.64 |
| `middle-trick` | S → S | 3.3 | +0.4..+0.5 | 1.01 | 0.0 | 0.10, 0.23 |
| `middle-enough` | S → S | 2.9 | +0.4..+0.4 | 1.00 | 0.0 | 0.15, 0.19 |
| `middle-seat-wave` | T → T | 3.0 | +0.1..+0.1 | 0.70 | 0.0 | 0.77, 0.89 |
| `middle-seat-laugh` | T → T | 2.3 | +0.1..+0.1 | 0.70 | 0.0 | 0.42, 0.98 |
| `old-glance` | W → W | 3.0 | -3.3..+0.2 | 1.01 | 0.0 | 0.93, 0.87 |
| `old-startle` | W → S | 3.0 | -3.2..+0.5 | 1.02 | 0.0 | 1.03, 0.62 |
| `old-wave-stand` | S → S | 3.0 | +0.3..+0.3 | 1.00 | 0.0 | 0.32, 0.29 |
| `old-trick` | S → S | 3.3 | +0.3..+1.0 | 1.01 | 0.0 | 0.50, 0.47 |
| `old-enough` | S → S | 3.1 | +0.3..+0.3 | 1.00 | 0.0 | 0.26, 0.36 |
| `old-seat-wave` | T → T | 3.0 | +1.0..+1.0 | 0.65 | 0.0 | 0.82, 0.80 |
| `old-seat-laugh` | T → T | 2.5 | +1.0..+1.0 | 0.66 | 0.1 | 0.48, 0.73 |

- **Over the limit:** `middle-wave-stand`, the last step, 1.64: the pictures before it hardly move, so the ratio is large while the step itself is small. Of the free pieces `middle-stand-blink` too (1.46 and 1.73): a blink in a picture that otherwise stands still.
- The three `wave-walk` packs were built again (specks): ends exact, end steps 0.69 to 1.03. Legs as in the walk (`check_walk.py`): the grown-up's and the older man's as before; the child's trousers differ from the walk's own by 0 to 6 px a frame.
- **Heads at the joins with S and T** (`tools/joins.py`, picture 0 against 1 and the last two, all 18 packs): top within 1 px, back and front edge within 2 px, the hair's mean colour within 10 of 255 a channel (largest: `middle-seat-wave`, first join, red 133 to 123).

## What is good and what is weak

| Action | Good | Weak |
| --- | --- | --- |
| `child-wave-walk`, `middle-wave-walk`, `old-wave-walk` | The walk goes on under it; the same faces; hand high at 0.7 s | Child and grown-up laugh with an open mouth (accepted by the lead). The older man's face does not change while he waves, only nods; frames 4 to 5 the last of his turn is one step |
| `<age>-glance` | A look at us and on, in the walk | It is the wave's head without the arm: the same laugh |
| `<age>-wave-stand`, `<age>-seat-wave` | Body whole and still; the child's far arm now comes up through two low pictures | The child's far sleeve has a softer outline than the near one, most of all seated. Seated, the older man has a thin dark line under the chin beside the scarf in the first and last three pictures |
| `child-startle` | Skids, gasps, hand at the mouth, laughs: clear at true size | The deepest lurch (frames 5 to 7) is strong |
| `child-trick` | Two star hops, arms wide, lands on the same spot | The jacket swells a little wider than his own while the arms are out |
| `child-enough` | Folds his arms, turns away, one eye back at us | The far hand is only partly drawn in frames 5 and 6 |
| `middle-startle`, `middle-trick` | Reads at once; same man | He turns his whole body to the front, which no other drawing of him does. The tie and shirt the model drew are painted over in the coat's shade: at large size the collar's inside is flat |
| `middle-enough` | A flat hand and a slow shake of the head, closed smile | Put together from two clips; the hand itself is very still |
| `old-startle` | The cane holds him, then he chuckles | For two or three pictures the near hand leaves the cane while the far hand holds it; frame 10 to 11 the face changes in one step |
| `old-trick` | Small heel taps, cane planted all the time | Small: at true size mostly the head and the scarf's tail are seen to move |
| `old-enough` | The finger is clean, the wag is calm | The face hardly changes |
| `<age>-seat-laugh` | Body whole, shoulders and head shake | Only the head and the shoulders live |
| `middle-stop`, `middle-stand-blink`, `middle-start` | 2.4 s, 1.0 s, 3.1 s | The approved drawings of 15 December, every third one, copied; the doubled shoe at the first join is gone (the walk's own frame stands there) | He blinks in the rest and again 0.6 s later as he sets off (the clip's own blink) |
| `child-stretch` | 2.4 s | From sequence A, now from S to S; feet within 0.1 px; no double image at the joins | He begins without a wind-up, as the old drawing does; the hold overhead is about 0.4 s |

Not proven: nobody has seen them on a phone, and binary alpha and a palette (the bake) have not been tried on them. They were looked at as single frames, not as a person watches a moving widget.

## Learned, for the next stages

- Ask for the face "from the front" in the first sentences, with what is seen side by side (eyes, lenses); "only the head turns" was not enough for the older man.
- Do not pay for the legs, the rhythm of a wave or a closed mouth: those are ours to make. Pay for the face, the hands and the big movement.
- The grown-up's body turns to the front as soon as both hands act, and then the model invents clothes under the coat. Ask for one hand, or say what is worn under it.
- A cane changes hands in a clip. Take the clip only while it stands, or keep the rest's own body.
