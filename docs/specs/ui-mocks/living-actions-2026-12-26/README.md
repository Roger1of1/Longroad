# Living actions: the drawn people answer (26 December 2026, Seattle)

The record of the lane `claude/living-actions`: new actions for the child, the grown-up and the older man in the widget. Plan: `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, section 5. State: `docs/handoffs/living-actions.md`.
The packs: `tools/widget-bake/drawn-actions/<age>-<name>/`. For the eye: `look/<name>-true.mp4` (the widget's true size, two seconds of walk before and after), `-large.mp4`, `-sheet.jpg`, `-head.jpg`; numbers in `-gates.json`.

## Ledger

Model page read before the first call: `google/veo-3.1-fast`, 0.10 US dollars a second of video without audio. Every call: 4 s, 720p, 9:16, no audio, first and last picture the same key. In full, with prompts and whole hashes: `clips/log.jsonl`.

| Name | Created (UTC) | Seed | Key (SHA-256) | Prompt | Price | Prediction | Clip (SHA-256) | Kept |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `child-wave-walk-1` | 2026-12-26T08:47:35Z | 2612 | `child-walk.png` 3144227ff0e8, both ends | `child-wave-walk-1.txt` | $0.40 | `1jn1sxdkdsrmy0d2p64a9sb4e0` | 9f9387345fa9 | yes: head, body, arms |
| `middle-wave-walk-1` | 2026-12-26T08:54:56Z | 2613 | `middle-walk.png` ab4cd80dcbdd, both ends | `middle-wave-walk-1.txt` | $0.40 | `1ebx4x3d6hrmt0d2p67t33a7sg` | 1ac44605cd86 | yes: head and far arm |
| `old-wave-walk-1` | 2026-12-26T08:57:50Z | 2614 | `old-walk.png` 514798db9819, both ends | `old-wave-walk-1.txt` | $0.40 | `cdab7m0nb5rmy0d2p698dcwc6w` | 77aba298967b | **no**: the head never turned to us, the eyes stayed shut for a second, the mouth a black hole; none of it can be mended by tools |
| `old-wave-walk-2` | 2026-12-26T09:00:00Z | 2714 | `old-walk.png` 514798db9819, both ends | `old-wave-walk-2.txt` | $0.40 | `7xtwqgrgrdrmr0d2p6a9nxmv4m` | 0cfd0e6f752f | yes: head and far arm (new words: the face from the front first) |

**Spent: $1.60** (stage 0: $0.00; stage 1: $1.60 of 2.00).

## Method: the walk goes on, and only what answers is new

The model does not keep his step: the child's stride came out about a third shorter, the cycle a fifth slower, and the last picture was passed and left again. Used as it came, he would slide on his road. So the walk is never taken from the clip:

- **Legs, shoes, cane, the ground:** the walk loop's own drawings, frame for frame (frames 0, 3, 6 … of its 30 a second). `tools/check_walk.py`: the two ends are W byte for byte; the lowest 120 px have the walk's own outline (alpha identical for the grown-up and the older man) and
  its colour but for the lossy coding. The planted foot therefore goes back exactly as in the walk.
- **Child** (`tools/build_child_wave_walk.py`, `child_walk_parts.py`): from the clip his body, head and arms; the seam is the jacket's hem, laid on the walk's hem in every frame. What jacket and hand had hidden of the trousers is filled in their own colour, near and far leg apart.
  Since the lead's look at the first push: in every frame a line runs from the jacket's own front corner into the walk's front edge of the trousers, and no paint stands before it (the dark square step at the hem is gone).
- **Grown-up, older man** (`tools/build_wave_walk.py`, `head_and_arm.py`): the walk loop is whole, coat, near arm, cane and scarf's tail included. From the clip come two pieces, each with its own times: the head, cut through the middle of the scarf's wrap (the same drawing in both,
  laid on each other to a tenth of a pixel), and the far arm, laid behind the body. The walk's own far hand is taken away while that arm is up (else he has three).
- **The wave itself** (`tools/bend.py`): in all three clips the hand goes up and then hardly moves. The forearm is waved by us, about the elbow, the hand a little behind it.
- **The older man's mouth** opened and shut in the clip as if he talked. Since the head has its own times, one closed smile stays while the arm goes on, with a small nod.
- Joins: never two pictures mixed. `la.hand_over` gives the small way between clip and key to the next pictures, less and less.
- Files: 10 frames a second, 0.48 px a unit, lossy colour (quality 95), lossless alpha, first and last frame lossless. **Frame 0 and the last frame are both the walk's frame 00: play frames 0 to N − 2, then go on with the walk.** (31 files are 30 frames of play.)

To make them again: `tools/make_keys.py REPO keys`, `tools/matte_clip.py clips/X.mp4 WORK [0.2 for the older man]`, then the two build scripts, `tools/look.py`, `tools/check_walk.py`. The free pieces: `tools/free_pieces.py`.

## What is good and what is weak

| Action | Plays | Good | Weak |
| --- | --- | --- | --- |
| `child-wave-walk` | 3.0 s, three cycles | The turned face is the same boy, two even eyes; hand high at 0.7 s, two and a half waves; reads at true size | He laughs with an open mouth (it stays open, it does not talk); the plan asked for a closed smile. |
| `middle-wave-walk` | 3.0 s, three cycles | Same man, five clean fingers, coat and step untouched | The mouth is open in a steady laugh here too, and opens while he is still in profile (frame 3). The nod is small. In frame 25 the hand coming down is a little loose from its sleeve at large size |
| `old-wave-walk` | 3.0 s, two cycles | Both lenses level, closed smile, cane whole and exactly the walk's | Between frame 4 and 5 the last part of the turn is one step (his eyes are half shut there, as in a blink). The face itself does not change while he waves, only nods. Under his cane hand a trace of the walk's far fingers is left in frames 9, 12, 27 (it is in the walk itself) |
| `middle-stop`, `middle-stand-blink`, `middle-start` | 2.4 s, 1.0 s, 3.1 s | The approved drawings of 15 December, every third one, copied; the doubled shoe at the first join is gone (the walk's own frame stands there) | He blinks in the rest and again 0.6 s later as he sets off (the clip's own blink) |
| `child-stretch` | 2.4 s | From sequence A, now from S to S; feet within 0.1 px; no double image at the joins | He begins without a wind-up, as the old drawing does; the hold overhead is about 0.4 s |

The six gates for the three waves:

1. **Soles and cane:** by construction the walk's own (see above). 2. **Size:** the head's height is steady within 1 to 2 px of 117 (child, grown-up); its width changes only because it turns. For the older man the measure does not hold on white hair; judged by eye. The body is the walk's; the child's is the clip's, looked
at frame by frame: no swelling.
3. **Mouth and eyes:** no talking; one blink on the way to us and one on the way back. The open laugh of two of them is for the lead to judge. 4. **Joins:** the step into and out of the action is 0.6 to 0.95 of its neighbours (limit 1.3).
5. **Like a person:** he goes on walking under it, the head goes first, then the arm. The older man's wave is smaller and calmer than the child's. 6. **Read at true size:** yes, all three, from the outline alone.

The seam at the child's hem (`check_walk.py`, trousers beyond the walk's own visible ones, all thirty frames, also looked at at four times the size): outside the walk's picture 0 px in 25 frames and 4 to 8 px (a line's edge) in frames 5, 6, 15, 16, 25; where the walk's hand had hidden them, up to
1,115 px a frame, which is the fill and has to show, because the clip's hand hangs elsewhere; where its jacket hung, up to 134 px (frame 25; at most 53 in the others), a hem that swings a little higher. So the count is not the 0 that was asked: a strict 0 would leave holes where the walk's hand was.

Not proven: nobody has seen them on a phone, and binary alpha and a palette (the bake) have not been tried on them. Looked at as single frames at true size and large, not as a person watches a moving widget.
The scarf of the child trails behind him in his walk (it is drawn so) and goes on doing it.

## Learned, for the next stages

- Ask for the face "from the front" in the first sentences, with what is seen side by side (eyes, lenses); "only the head turns" was not enough for the older man.
- Do not pay for the legs, the wave's rhythm or a closed mouth: those are ours to make. Pay for the face, the hands and the big movement.
- For actions from S to S the feet stand; the same cut (head and arms from the clip, body from the rest) works wherever the body does not move. Where it does (the laugh, the jump, the jig), the whole clip is needed and the ground is snapped as on 15 December.
