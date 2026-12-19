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

## How the parts are cut (tools/optd/, 14 November 2026)

The tools are in [`examples/character-parts-lab/tools/optd/`](../../examples/character-parts-lab/tools/optd/), NumPy and Pillow only
(Node and Playwright for the showcase). They read Roger's images and write only to `$SCRATCH/optd/` (default when `SCRATCH` is set;
otherwise the lab's ignored `build/optd/`), and refuse `art/` and `characters/`. Run Python with `/usr/bin/python3 -I`.

```sh
T=examples/character-parts-lab/tools/optd
/usr/bin/python3 -I $T/reference.py                                   # boy-reference.png and .json (byte-identical to the one sent)
/usr/bin/python3 -I $T/cut.py yawn.jpg --name yawn                    # an edit -> parts/yawn/ (features set, head set, check.png)
/usr/bin/python3 -I $T/hands.py hands-sheet.jpg                       # a sheet of hands -> parts/hands/
/usr/bin/python3 -I $T/hidden.py no-arms.jpg                          # an edit without the arms -> parts/no_arms/ (chest, pelvis)
/usr/bin/python3 -I $T/assemble.py                                    # parts/override/ (parts.json + PNGs, the stand-ins' format)
node $T/preview.js                                                    # preview/<item>.mp4, -sheet.png, index.json
/usr/bin/python3 -I $T/test_optd.py                                   # OPTD_NEGATIVES=16.jpg:17.jpg OPTD_BATCH1=dir for the real ones
```

**What Roger actually sent differs from the plan**, and the tools follow it: batch 1 and 2 were edited from an older base (a 605 × 760
composite of the same parts on cream paper, `psd-out/mid-hidden-4.jpg`), which Dreamina stretched into its 3:4 frame (x 2.48, y 2.63:
measured 4-6 % more along y than x); the model re-rendered the whole image crisper, more saturated and posterised; and the faces changed beyond the
features (a yawn past the profile, a head tilted down for sad, a head turned toward the viewer for happy). Roger chose four faces
(half-closed eye, yawn, sad, happy) and no closed or surprised edit: the blink keeps her closed-eye stand-in.

1. **Registration** (`register.py`). The reference is composited from her parts on the edit's own paper colour (the median of the
   edit's border), so a white or a cream base both compare as paper. The initial guess comes from the silhouettes of strong paint
   (sweater, trousers, hair, scarf, shoes: her skin is within 0.05 of a cream paper and would count on one side only): scale along x
   and y from the spread of their pixels, translation from their centroids. The edit is resized by that guess with Lanczos, then an
   affine map is fitted by Gauss-Newton on a four-level pyramid (the coarsest level as a similarity first), with a per-channel gain
   about the paper colour for the colour drift, Cauchy weights on the residuals (restyle and stray changes weigh little), and the
   batch's region left out (for faces: the face, the features and the eye white, 16 px grown).
2. **The verdict.** Refused (exit code 2, nothing cut, `refused.json` and `refused.png` written) when: the map stretches more than
   1.12 × one way or shears more than 3°; the strong-paint silhouettes overlap less than 0.90 (IoU) outside the batch's region; fewer
   than 60 % of the 48 px detail patches (texture in both directions) still correlate with hers (NCC ≥ 0.7) after a local
   Lucas-Kanade shift of at most 6 px; or those patches sit more than 1.5 px (median) or 4 px (90th percentile) from hers. The
   thresholds sit between the synthetic edits and Roger's (patches 92-100 %, 0.03-0.45 px median, IoU ≥ 0.97, anisotropy ≤ 1.06)
   and the two real non-edits (patches 1-4 %, IoU 0.43-0.52, anisotropy 1.31 and 2.0).
3. **The head re-registered.** The model moves and turns the head it redraws (sad: tilted 7.4° down and 16 px; happy: 0.89 × and
   20 px; the three-quarter head 0.93 ×). A similarity is fitted on her hair (its outline and paint away from the features) and
   blended into the global map over the head (16 px grown, 8 px soft), used only when it improves the overlap of the hair's strong
   paint with hers (sad 0.85 → 0.92, happy 0.86 → 0.94) and stays within 30 px, 15° and 0.85-1.15 ×. Cutting the head in that frame
   puts it back in her rest pose: the tilt is the rig's to animate, not baked into the part.
4. **Colour.** A per-channel gain and offset fitted robustly (Cauchy-reweighted least squares) on her unchanged paint round the
   region (hair, skin away from the features, collar); the reference is then laid on the paper colour the fit maps to, so paper is
   never a change. (Anchoring the paper to itself was tried and dropped: with a cast over the whole image it left her skin, which is
   nearly the paper's colour, 15 levels off and the unmixed eye full of faint skin.)
5. **The changed region.** CIE76 ΔE after a 1 px blur, tolerant of a 2 px shift either way (a new stroke differs from everything
   near it in her drawing, a removed one from everything near it in the edit; the restyle's edges move a pixel or two), above a
   threshold of 1.3 × the 99th percentile of that difference on her figure outside the batch's region, clamped to 8-30 (Roger's
   edits: 14.9-16.6, from a restyle p99 of 11.5-12.8). Inside her eye or mouth a pixel also counts when the edit looks more like the
   bare face there than like her part (by 2 ΔE: an eye white painted over with skin, only ΔE 10 from it). Specks under 10 px are
   dropped, holes under 40 px filled; changes outside the batch's parts (+14 px) are reported, not cut.
6. **The features set** (rig v2's slots, the stand-ins' names and boxes, `art/standins/parts.json`): each changed region goes to the
   eye or the mouth whose zone it touches (her `eye.open` and `mouth.smile` 10 and 12 px grown; split at PSD row 473 like the
   stand-ins), its pixels on visible hair to the hair. The new paint is unmixed from the face under it (per pixel the colour most
   different from the plate within 2 px, alpha the projection onto it, raised just enough to stay in gamut, ignoring deviations under
   5 levels; faint pieces without an opaque core dropped), drawn where it changed (2 px grown and feathered), her own pixels
   elsewhere and under the hair. A face change keeps her outline (3 px in) and takes the edit's colour. The set is *complete* when
   under 25 px changed past her face's outline and under 300 px in the face itself.
7. **The head set**, when the features set is not complete (or `--head`, or a preset that asks for it): the whole face as one image
   `face.<name>` (her face, eye white and features with the edit's paint wherever it shows, hers under the hair and the scarf), its
   outline the edit's own (where the edit's paper begins, found by a flood fill from the window's edge over pixels within ΔE 3.5 of
   the paper; her outlines are closed lines, so the fill stops at the figure even though her skin is nearly the paper's colour;
   inside her outline only within 16 px of where she has paper, never where the face lies over the neck), antialiased by unmixing
   against the paper. When the head was turned or tilted (more than 2° or 3 %) or its hair redrawn (over 600 px), the hair goes into
   the same image. It is shown with `eye: none`, `mouth: none` (and `hair: none`). The rig needs no change: `face` is a slot, its
   attachments come from the override's slot list, and `none` hides a slot.
8. **Hands** (`hands.py`, a sheet of new drawings, not an edit). The sheet's pieces of paint, in reading order; each hand's wrist is
   the stretch of its outline with no drawn line; the hand is placed with that cut 8 px under her cuff (her wrist landmark), along her
   forearm, scaled so the cut is as wide as her hand on that line (47 px), coloured by a per-channel curve through paper → white,
   the sheet's skin → her skin, its ink → her outline. Far hands are the same on her far wrist; her far hand is the same skin colour
   as the near one (not darker), so they are not darkened.
9. **Hidden areas** (`hidden.py`). The edit without the arms is registered with the arms left out; the stand-ins `chest` and
   `pelvis` (what rig v2 draws for the torso) keep her alpha and her visible paint; where her near arm covers them (2 px grown, less
   what the scarf also covers) and the edit shows paint at least 4 px inside its own silhouette, the edit's colour-matched paint.
10. **The showcase** (`assemble.py`, `preview.js`): the recommended set of each cut, the hands and the torso fill laid out as an
   override in the stand-ins' format (`parts.json` with images, slots and, per cut, the swaps that show it and its metrics), which
   `tools/load_art.js` lays over the art with `{ override: dir }` or `LONGROAD_ART_OVERRIDE` (default behaviour unchanged). The clips
   are played by the lab's player and drawn by its renderer with her art on the left and the override on the right, the same frames,
   a full figure and a close-up, 30 fps H.264 and an eight-frame sheet each, with `index.json`. Clips that need a lab-only change (a
   swap at a moment, the pointing hand, `optd_point_sky` composed from the pose library's `point_up`) are changed in memory and
   copied to `preview/clips/`; `clips/` is untouched.

### Results

**Synthetic tests** (`test_optd.py`, 11 tests, all pass; the edits are made from her own parts, warped onto a 2K-like canvas with a
colour cast, noise and JPEG at quality 85). The known changed region is the visible difference (ΔE > 8) after the same round trip to
the edit's canvas and back, so the IoU measures noise, cast, compression and the thresholds, not the resolution (a 4 px stroke comes
back about a pixel wider).

| Case | Registration error (PSD px) | Change mask IoU | The cut |
| --- | --- | --- | --- |
| Yawn from her stand-ins (×1.45, 0.8°) | 0.08 | 0.92 | `eye.closed`, `mouth.yawn`; their alpha overlaps her stand-ins' (IoU ≥ 0.7); eye ΔE 4.2 mean / 7.9 p95 against her eye |
| A painted closed lid and open mouth (×1.7, −1.3°, another cast) | 0.06 | 0.90 | `eye.painted`, `mouth.painted`; eye ΔE 3.7 / 8.4 |
| Roger's case: cream paper, stretched 5.3 % across (×1.55) | 0.08 | 0.90 | the stretch found (anisotropy 1.053) |
| A square canvas, the figure smaller, a blot on the sweater | < 1 | ≥ 0.8 | `eye.half` only; the blot reported as a change outside the faces, not cut |
| The reference mirrored; the boy with his limbs turned | refused | | |
| A sheet of two hands made from her hand's shape (×3, turned 40° and −70°) | | | back on her wrist with IoU 0.96 against her hand, scale within 2.5 % |
| The boy without arms, his torso as she painted it | | | chest 17,064 px and pelvis 10,075 px filled, ΔE 0.8 / 1.8 and 0.8 / 2.5 against her sweater |

**Roger's images** (batch 1 and 2, 1500 × 2000, all from the 605 × 760 cream base):

| Edit | Map (x × y) | Residual median / p90 (px), patches, silhouette IoU | Head re-registered on the hair | Changed px (past her outline) | Recommended set | ΔE against her paint in the part (mean / p95) |
| --- | --- | --- | --- | --- | --- | --- |
| eye-half | 1.545 × 1.624 | 0.26 / 0.63, 99 %, 0.99 | no move | 541 (0) | features: `eye.half` | 13.5 / 17.9 against her eye (1.3 / 2.8 against her whole figure: the model's ink is browner than her grey) |
| yawn | 1.539 × 1.627 | 0.45 / 1.18, 99 %, 0.99 | no move | 7,072 (928) | head: `face.yawn` (whole head; the fringe edge redrawn) | 2.2 / 5.3 against her face and features |
| sad | 1.538 × 1.621 | 0.38 / 0.79, 93 %, 0.97 | 16 px, tilted 7.4° (hair 0.85 → 0.92) | 4,486 (899) | head: `face.sad` | 1.7 / 4.3 |
| happy | 1.565 × 1.633 | 0.40 / 1.13, 95 %, 0.98 | 20 px, 0.89 × (0.86 → 0.94) | 5,520 (1,004) | head: `face.happy` | 2.1 / 6.1 |
| head-three-quarter | 1.539 × 1.624 | 0.32 / 1.20, 98 %, 0.98 | 8 px, 2.1°, 0.93 × (0.80 → 0.83) | 14,470 (1,254) | head: `face.three_quarter` | 1.7 / 3.6 |
| no-arms | 1.558 × 1.620 | 0.38, 100 %, 0.98 | | chest 17,347, pelvis 10,518 filled | `chest`, `pelvis` | 3.0 / 5.9 and 2.0 / 5.0 against her visible sweater |
| the base itself (mid-hidden-4.jpg, 605 × 760) | 0.619 × 0.619 | 0.07 / 0.16, 100 %, 0.99 | no move | 61 (0): the 0.62 × copy's softer strokes | nothing cut (under the 120 px a slot not named needs) | |

The change threshold on Roger's edits was ΔE 14.9-16.4 (the restyle's 99th percentile 11.5-12.6). The faces also changed 0-4,600 px
outside the faces' region (the hair's outline round a moved head, the collar): reported as warnings, not cut. Hands from the sheet (`hands.py`): scale 0.23-0.30,
length 0.82-1.25 × hers, skin ΔE 1.5-4.1 mean (2.9-11 p95) against her hand after the colour curve.

**The two real non-edits are refused**, each for several reasons: the back view (16.jpg) stretches 1.31 × one way, its silhouette
overlaps 0.52, 1 % of her detail patches are found; the mirrored side view (17.jpg) stretches 2.0 × and shears 30°, overlaps 0.43,
4 % of the patches, 2.0 px off.

**The showcase** (`preview/`, nine MP4s at 30 fps, 2.2-5.0 s, 187-407 KB each, a contact sheet each, `index.json`): a blink with the
generated half-closed eye; the yawn with the yawning head; the slow Recover walk with the sad head; the cheer with the happy head (and
the generated fists); look_around with the three-quarter head at the glance back over the near shoulder; the wave with the open hand
and the three-quarter head; scratch_head with the generated far scratching hand; a point at the sky (`point_up`) with the pointing
hand; the normal walk with the torso filled under the near arm.

What reads and what does not, judged on the sheets: the half-closed eye and the four whole heads read at once and stay in her palette
(ΔE 2 against her face), but they are the model's drawing, not hers: a browner, softer ink line, a pinker blush, and (happy,
three-quarter) a second eye and a front view her side-view rig was not drawn for, so the swap from her profile pops. The hands read as
gestures and match her skin, but they are realistic hands (fingers, nails, knuckles), not her mittens, and a little small in the cuff
(scaled to her wrist, which narrows into the sleeve). The torso fill is visible only where the arm swings off the chest and shows the
model's side seam and armhole line, which she did not draw. Separately: her `eye.open` stand-in drew the eye white over the pupil
(`tools/make_standins.py` `face_parts` laid `eye_hi` over `features`; the PSD has it under), so rig v2's default eye on both sides of
the showcase was mostly white. Fixed the same day (SceneRendering 3.21.0, docs/progress.md): the stand-ins lay the features over the
white, and the showcase was rendered again with her eye as she drew it.
