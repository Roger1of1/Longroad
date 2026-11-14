# Option D prototype: generated parts for the reference boy (14 November 2026)

Roger, 14 November 2026, after Dreamina (Seedream 5.0 Pro) redrew the reference boy from behind and in profile: "我觉得这个方法就行了，
现在以这个小人为proto测试你需要几张什么角度照片能完成一套完美版动画" (this method will do; use the boy as the prototype and find out how
many images, at which angles, a complete animation set needs).

## Rules for the prototype

- **Lab only.** Nothing generated goes into `examples/character-parts-lab/art/`, `characters/`, the app or the widget. D-UI-2 (shipped
  art is hand-made) is unchanged until Roger decides after seeing the prototype; the alternatives then are (a) the illustrator repaints
  over the generated drafts, or (b) Roger amends D-UI-2. Note for that decision: in the United States, purely machine-generated
  imagery is not protected by copyright, and the figure is the brand's face.
- **Generated images are not committed.** Roger generates them in Dreamina from the reference below and sends them in the chat; they
  stay in the session's scratchpad. Tools and measurements may be committed.
- The illustrator should be told before her art is uploaded to a third-party service.

## The reference image

Every prompt edits one image: the boy composited from his 20 original parts (`art/original/*.png`, placed by `art/parts.json` in
layer order, higher `layerIndex` on top), cropped to the PSD box `(349, 168, 1405, 1576)` (the figure's bounds plus 120 px, padded to
3:4), on white: 1056 × 1408 px. Because the reference is built from the rig's own parts, an edit that keeps the pose can be registered
back to PSD coordinates and cut along the part boundaries exactly.

In Dreamina: AI image, Seedream 5.0 Pro, ratio **Auto** (keeps the reference's frame), 2K, two images per prompt.

## What a complete set needs: parts, not body angles

The figure is a side-view cut-out rig: the body stays in profile and the skeleton moves her parts. One body view (the existing side
view) carries every clip; the gaps are substitution parts, revealed areas, bends and the head's yaw (the research note's gaps a, e, g, h,
[2026-11-14-sketch-to-animation.md](2026-11-14-sketch-to-animation.md), section 6). About 23 images in five batches:

| Batch | Images | What | Unlocks |
| --- | --- | --- | --- |
| 1 Faces | 6 | half-closed eye, closed eye, yawn, surprised, tired, happy | blinking; the spirit readable from the face |
| 2 Hands | 6 | fist, holding a cup, palm up, scratching, pointing, waving | wave, point at the bird, drink, scratch the head |
| 3 Hidden areas | 3 | without the arms, without the near leg, without the scarf | revealed areas painted instead of flat (gap a) |
| 4 Bends | 4 | elbow at 90°, elbow fully bent, seated knee, scarf hanging still | cloth-like bends (gap g); `scarf_tail.hang` |
| 5 Head turn | 4 | three-quarter, facing the viewer, looking back, three-quarter with the eye closed | looking around, greeting, looking back (gap h) |

Batch 4's inputs are rig renders of the posed boy (the bends as the rig draws them today), which the edit repaints as cloth. Full front
and back bodies are not needed for the current clips; they would be for scenes walking toward or away from the viewer.

### Batch 1 prompts (sent to Roger, 14 November)

Each starts with: *Edit the reference image. Keep everything else exactly the same: pose, size, position, clothes, colors, line style,
white background.* Then:

1. *Change only his eye: half closed, the upper eyelid a short dark curve covering the top half of the eye.*
2. *Change only his eye: fully closed, drawn as a short dark downward curve.*
3. *Change only his face: eyes closed, mouth wide open in a big yawn.*
4. *Change only his face: eye opened wider, mouth a small round "o", surprised.*
5. *Change only his face: tired, eyebrow tilted down, eye half closed, mouth corners turned down.*
6. *Change only his face: very happy, eye closed in an upward arc, mouth open in a big smile.*

## First results (before the reference above existed)

Roger uploaded an earlier composite and asked for a back view and a side view. Both kept the palette, the scarf, the sweater's seams,
the knee lines, the blush and the eye; the side view is a mirrored redraw of the original pose, so only the back view tests a new
angle. Both drifted toward realism: the head is about 1/5 of the height in her drawing, about 1/5.5 in the side view and about 1/6.5
in the back view (measured by eye on the images), and the hands gained fingers. Later prompts lock "the same big head and short body
proportions" and "the same simple rounded hands".

## How the parts are cut (tool to come)

1. Register the edit to the reference (similarity transform from the unchanged regions, robust to the changed one).
2. The changed region: per-pixel difference above the paper and watercolour noise, cleaned and limited to the parts the prompt names.
3. Map into PSD coordinates, cut along the original part's alpha where the part keeps its outline, colour-match to her paint, and write
   the part as a lab attachment (`features.yawn`, `hand_near.point`, …) outside `art/`.
4. Judge: registration error, the palette difference to her paint, line weight against hers, and the clips that show the part
   rendered before and after, as a page for Roger.
