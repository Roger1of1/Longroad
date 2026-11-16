# 03: the motion (video model)

Do this after 02. It does not wait for the lead. The owner wants to see a first result in the morning, so the order below
puts first what shows the most for the fewest credits; if credits run out, stop where you are and say so. Never buy
credits, never change the plan.

**Before you start:** read the account's remaining credits and what one video generation costs at the settings below, and
write both in the log. If the page shows that this plan's video downloads carry a watermark, go on all the same (this is a
prototype, nothing here ships) and note it; never remove one.

**Files:** `ops/kit/character-sheet.png` (who the child is), `ops/kit/videos/blocking-down-colour.mp4`,
`blocking-rest-colour.mp4`, `blocking-up-colour.mp4` (the rig's own animation of the action: the child lowers itself to the
ground, sits, rises; figure alone on white with a thin ground line; this is the motion and the timing to follow, drawn from
cut-out parts whose look we want to lose), and your own results of 02 in `ops/out/keys/`.

**Settings for every generation:** the newest Seedance video model the page offers at standard quality (not a "fast" or
"mini" variant unless credits force it; say which you used); ratio 1:1; 5 seconds unless stated; the highest resolution the
plan includes, at least 720p; no audio; everything else as the page defaults. Keep generations private if the page offers
the choice. Save each result, the file as downloaded, under `ops/out/video/`, and a contact sheet of 12 evenly spaced frames
beside it (`ffmpeg`), so the lead can look without opening the video.

Every prompt ends with this tail:

> Hand-painted watercolour picture-book animation, soft flat watercolour washes, a thin dark-brown hand-drawn outline; keep
> the child's face, hair, red scarf, yellow coat, brown trousers and grey shoes exactly the same in every frame. Not 3D, not
> a photo, not anime, no glossy shading, no motion blur. Fixed camera, no zoom, no pan, strict side view, the child faces
> right and stays whole inside the frame. Plain flat pure blue background (#1040FF) in every frame, no ground line, no cast
> shadow, no text, no subtitles, no logo, no watermark.

## A. The whole lowering in one generation, following the rig (Omni reference): `V-A1`

Mode: Omni reference (the mode that takes reference images and a reference video together). References: image =
`character-sheet.png`; video = `blocking-down-colour.mp4`. Refer to them in the prompt the way the page does (for example
`@Image1`, `@Video1`); duration: the reference video's length rounded up to what the page offers. Prompt:

> @Image1 is the character: keep this child's design, colours and paint exactly. @Video1 gives only the movement and its
> timing, not the look: do not copy its cut-out parts or their seams. The child stands still, looks down at the ground and
> takes a breath, bends the knees, lowers the hips back and down, reaches one hand to the ground beside the hip, sits down
> on the ground and settles with the knees drawn up and both hands resting on the knees, following exactly the movement and
> the timing of @Video1. The coat and the scarf move like soft cloth and hang by their own weight; the body is one whole
> drawing in every frame.

plus the tail. Judge: does it follow the reference video's movement and timing (compare the two contact sheets)? does the
child stay her child in her paint to the last frame? is the camera still, the view a strict side view, the background flat
blue? Up to 2 tries (the second with the wording tightened where the first went wrong; say what you changed).

## B. The rest as a loop (first and last frame): `V-B1`

Mode: first and last frame. First frame = last frame = `ops/out/keys/K06-seat.png`. 5 seconds. Prompt:

> The child sits still on the ground with the knees drawn up and both hands resting on the knees: breathes slowly and
> calmly, blinks once, the tail of the scarf stirs a little in a light breeze. Nothing else moves; the child does not turn
> the head toward the viewer and does not stand up.

plus the tail. One try; a second only if the first barely moves at all or the child changes.

## C. The rise in one generation, following the rig (Omni reference): `V-C1`

As A, with video = `blocking-up-colour.mp4` and image = `ops/out/keys/K06-seat.png` in place of the character sheet if the
page takes only one image, or both images (the character sheet as the character, the seat as the starting pose) if it takes
several. Prompt: as A's first two sentences, then:

> The child sits on the ground with the knees drawn up, draws the feet in, presses one hand on the ground beside the hip,
> lifts the hips, straightens the legs and the back, and stands upright and still, following exactly the movement and the
> timing of @Video1. The coat and the scarf move like soft cloth; the body is one whole drawing in every frame.

plus the tail. Up to 2 tries.

## D. The same action by pinned key poses (first and last frame), for comparison: `V-D1` ... `V-D4`

Only if credits remain after A, B and C. Each is one generation of 5 seconds in the first-and-last-frame mode, with your
chosen keys of 02 as the two frames, one try each:

| Name | First frame | Last frame | Prompt, before the tail |
|---|---|---|---|
| `V-D1` | `K01-stand.png` | `K04-crouch.png` | The child looks down at the ground, bends the knees and lowers the hips back and down into a deep crouch, one hand reaching back toward the ground. One continuous, unhurried movement. |
| `V-D2` | `K04-crouch.png` | `K06-seat.png` | From the deep crouch the child sits down on the ground, the hand touching the ground beside the hip, then settles with the knees drawn up and both hands resting on the knees. One continuous, unhurried movement. |
| `V-D3` | `K06-seat.png` | `K08-hips-up.png` | The child draws the feet in, presses one hand on the ground beside the hip and lifts the hips off the ground, the weight coming forward over the feet. One continuous movement. |
| `V-D4` | `K08-hips-up.png` | `K10-standing.png` | The child straightens the legs and the back and stands upright and still. One continuous movement. |

Skip a row whose key failed in 02.

## Then

Commit and push after EACH finished generation (so the lead can start work on it while you go on), with the log and
`ops/STATUS.md`. When this file is done, or the credits are, say so in `ops/STATUS.md` and check in as the README says.
