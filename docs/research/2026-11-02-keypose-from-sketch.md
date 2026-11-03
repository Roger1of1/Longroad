# Key poses from the illustrator's sketch: fit, deform, key

2 November 2026. Branch `claude/keypose-fit`, from `claude/player-smooth` at `97eaffc0`. Lab (JavaScript) only: the Swift port and
the app are unchanged, and no clip in `clips/` changed or was added. The direction Roger agreed: **the illustrator draws, the
program connects.** For the hardest actions (first `scratch_head`, then `crouch_tie_shoe`) she sends a quick pencil sketch of the
action's strongest moment. We fit her figure to it, both the skeleton's angles and the shapes of her painted parts, and the player
draws the in-betweens. Every frame stays her painted parts: the parts only move and bend, nothing is drawn or generated (owner rule
D-UI-2). Her sketch has not arrived yet, so this lane builds and proves the pipeline on test sketches traced from her own figure.

Units: PSD px (the figure is 1,168 px tall; 240 px is one rig unit, about the thigh). "Sketch px" are pixels of the photographed
sketch; the test sketches put the figure about 950 px tall, so 1 sketch px is about 1.2 PSD px.

## Summary

- **It works on the test sketches.** A pencil sketch photographed at a slant on unevenly lit paper is levelled by its ground line
  (to within 0.1–0.3°), the ink is found, her figure is placed on it by a dozen clicked joints, and the parts whose outline differs
  from the sketch get a small, smooth correction. Where the sketch changed a part's shape, the worst miss of that part's visible
  outline against the true line drops from 4.9–10.2 PSD px to 2.1–3.8; where nothing changed, the correction stays under 2.3 px and
  makes nothing worse (table below).
- **Skeleton and shape both.** The skeleton comes from the existing pose fitter (`tools/pose.js fit`) or from the clip's own pose at
  that moment. Where the drawing's skeleton differs from the clip's (the hand curled 14° further), the difference is measured
  (+14.2°) and can be taken into the clip's keys. Only what the bones cannot do is left to the deformation.
- **A format proposal, version 5: `deform`.** Per part, a lattice of control offsets over her drawn art, a few named shapes, and a
  weight key track per shape, sampled with the same easings as every channel and layered like the channels. The player moves each
  mesh vertex's rest point by the lattice, then skins it as before. Existing clips play bit for bit (`test_player.js`'s fingerprints
  are unchanged).
- **The keyed clip plays smoothly.** `scratch_head_keyed` (one shape keyed at the scratch's peak) has no new pops in
  `motion.js smooth`, no side-view warnings in `motion.js audit`, and at the vertex level its deformation's keys add at most 1.5 px/s
  of velocity change to the sleeve (17 px/s to the hand, whose angle changed).
- **What we need from her:** one sheet per moment, the side view facing the same way as the figure, the whole figure about
  15–20 cm tall with a drawn ground line, pencil outlines only, photographed straight from above in daylight ([the spec](#what-we-need-from-the-illustrator)).
- **Not done here:** the Swift player does not read version 5 yet ([the Swift side](#the-swift-side), about 2–3 days and a Mac round);
  her real sketch may hold surprises the test sketches do not ([limits](#limits)).

## How other tools let a drawing correct a rigged pose

Concepts only. No code was copied and no package was added.

**Spine (Esoteric Software).** A mesh attachment is her image on a fixed triangle mesh; each vertex is weighted to one or more bones
([weights](https://esotericsoftware.com/spine-weights)). An animation can add a **deform key** (a "mesh key") at any frame: a
full set of vertex offsets. The runtime's `DeformTimeline` stores one vertex array per key and, between two keys, sets each vertex to
`prev + (next − prev) · percent`, where `percent` comes from the key's curve, linear, stepped or Bézier
([Animation.ts, `DeformTimeline`](https://github.com/EsotericSoftware/spine-runtimes/blob/4.2/spine-ts/spine-core/src/Animation.ts)).
For a weighted mesh the offsets are added to each vertex **in each bone's local space before the bone transforms it**
(`VertexAttachment.computeWorldVertices`,
[Attachment.ts](https://github.com/EsotericSoftware/spine-runtimes/blob/4.2/spine-ts/spine-core/src/attachments/Attachment.ts)),
so a corrective key turns and bends with the arm. The setup pose's offsets are zero, and a deform track mixes in and out by its
alpha like any timeline. Animators use deform keys exactly for what the rig cannot do: a sleeve that bunches, a hand's silhouette,
the "pose correction" at a strong key ([forum: mesh keys](https://esotericsoftware.com/forum/d/4053-mesh-keys)). The mesh's
triangles never change ([MeshAttachment.ts](https://github.com/EsotericSoftware/spine-runtimes/blob/4.2/spine-ts/spine-core/src/attachments/MeshAttachment.ts)).

**Live2D Cubism.** The artist draws the character at key angles, and the model interpolates between those drawn "key forms" by
parameter values. Deformation is done by **warp deformers** (a grid of Bézier control points that bends everything inside it, nested
in a hierarchy) and rotation deformers. Each deformer and art mesh stores a form at each key of the parameters it depends on,
blended between keys and combined across parameters. Since Cubism 5, **blend shapes** add forms on top of that grid of keys. A blend
shape parameter runs from 0 to 1, default 0, and each object holds its own blend shape key form
([Blend Shape](https://docs.live2d.com/en/cubism-editor-manual/blend-shape/);
[Modeling menu](https://docs.live2d.com/en/cubism-editor-manual/modeling-menu)). Note: docs.live2d.com was not reachable from this
session, so this paragraph rests on the search results' summaries of those pages and on how Cubism models are known to work.

**Rive.** A mesh is a fixed set of vertices and triangles over an image. Vertices can be bound to bones with weights, and in Animate
mode they can also be keyed directly, "for total control" ([intro to meshes](https://rive.app/blog/intro-to-meshes);
[bones](https://rive.app/docs/editor/manipulating-shapes/bones.md)). In the runtime, a vertex's `x` and `y` are ordinary
properties. When a vertex moves the mesh is marked dirty, the skin deforms the vertices, and the index and UV buffers are immutable
and shared ([mesh.cpp](https://github.com/rive-app/rive-runtime/blob/main/src/shapes/mesh.cpp)).

**What transfers to us.**

| Idea | Theirs | Ours |
| --- | --- | --- |
| Corrective shape on a skinned mesh, keyed in time | Spine deform keys, Rive keyed vertices | `deform`: per part, shapes with weight key tracks |
| Offsets in the bones' frame, so a correction travels with the limb | Spine's bone-local deform offsets | offsets on the **rest** point, before skinning (the same thing for our one-mesh-per-part rig) |
| Fixed topology, only vertices move | all three | her parts' meshes are untouched; a vertex keeps its UV in her painting |
| Forms blended by a parameter rather than per-vertex keys | Live2D parameters, blend shapes 0..1 | a shape is stored once and keyed by a 0..1 weight, so the curve is an ordinary channel with our easings, slopes and cyclic seams |
| A lattice that bends whatever is inside, independent of the mesh | Live2D warp deformers | a cubic B-spline lattice in PSD px, so the lab's 22 px grid, the GPU plan's graded mesh and the app's strips all evaluate the same field |
| Drawn key poses, in-betweens by the program | Live2D key forms | the sketch is the key form; the player's interpolation does the rest |

Not taken: per-vertex keys (Spine and Rive). They tie a clip to one mesh resolution, and the app will change resolution (the GPU
plan's graded mesh), so a lattice is resolution-free. Also not taken: nested deformer hierarchies (Live2D). One level over the bones
is enough for corrections.

## The method

Commands run in `examples/character-parts-lab/`. The code: `tools/keypose.js` (the command line, the pipeline, the presets),
`tools/keypose/image.js` (the sketch), `tools/keypose/figure.js` (her figure on an image), `tools/keypose/fit.js` (registration
and deformation), `tools/keypose/testsketch.js` (test sketches) and `tools/keypose/page.js` (pictures). The player's side is in
`lab/rig.js`. Pure Node, no packages; JPEG and HEIC through ffmpeg, pictures through Playwright.

1. **Clicking** (`build/pose-fit.html`, the existing annotation page, extended). A person clicks the joint centres, skips hidden
   joints, clicks the **two ends of the drawn ground line**, and, where the sketch changes a part's shape, **2–5 points on that
   part's outline** ("点轮廓", per part). The page exports the points file the pose fitter reads, with `ground_line` and `outline`
   added (and `mirror: true` for a drawing facing left).
2. **The sketch** (`keypose.js prep`). It goes to grey, is levelled (turned about its centre by the ground line's slope) and
   mirrored if needed. Then the light is flattened: each pixel is divided by the paper around it (the brightest value within about
   1 % of the image, smoothed), so a phone photo with a shadow or a lamp's falloff reads as even paper. The contrast is stretched so
   the darkest 0.5 % is full ink; ink is darkness above 0.35 of that, specks under 6 px are dropped, and nothing counts as ink
   outside the photo. Last, a distance map to the nearest ink.
3. **The skeleton**, two ways.
   - `--skeleton fit`: the existing fitter (`lab/pose-maker.js` `fit`) on the clicks. One fix was needed: a hidden shoulder (the
     far one, behind the scarf) left an arm overhead starting from the hanging stand, and the fitter stopped at the limit. It now
     starts such an arm from the neck's direction. On `scratch_elbow` this took the joints from 44 to 4 PSD px off the truth.
   - `--skeleton clip --clip c --at t`: the clip's own pose at time t, as the player plays it, placed on the sketch by a scale and
     an offset that lay its landmarks on the clicks. The fitter still runs, and every channel where the drawing differs from the
     clip by 8° or more is reported. `--adopt hand1.rot` (or `advised`) takes that difference into the pose before the shapes are
     fitted, but only for channels the clip keys at that moment and no IK target takes over (an arm under a hand target cannot be
     adopted this way; that is reported).
4. **Registration.** Before any part is deformed, the whole figure's scale, turn and place are refined so that the visible outlines
   of the parts not being deformed lie on the sketch's lines (4 rounds, point-to-line, robust). The clicks place the figure to a few
   px and the ground line levels it to a few tenths of a degree; the lines do better, which keeps placement error out of the shapes.
5. **The shapes** (`fit.js`, an iterated closest-point fit on a lattice, 6 rounds).
   - Each chosen part gets a lattice over its art (every attachment's box, so a swapped hand stays inside), one cell beyond the
     art on each side, about 40 PSD px a cell, 2 to 8 cells across. A forearm gets 8 × 9 control points, a shin 9 × 10.
   - Her figure is posed with the current offsets and drawn as coverage: per pixel, which part is on top, by her own alpha, in
     draw order. Each part's outline is the boundary of her painted pixels, bound to the mesh's triangles. An outline point is
     **visible** when the part itself is just inside it and, just outside, something that is not the same surface. The sleeve's two
     halves are one surface, so the elbow's seam is not a line.
   - For each visible point, the sketch's line is searched along its normal. The match is the nearest ink within a radius that
     shrinks from 0.12 to 0.035 units, looking inwards no further than half the part's own thickness, and skipping ink that another
     part's visible outline is nearer to. A residual within 1 sketch px of the stroke's middle counts as none: a pencil line has a
     width, and without this the lattice followed the pencil's wobble. An outline hint pulls the part's nearest outline point onto it.
   - Least squares on the control offsets, through each vertex's local map from rest offset to sketch px (measured by shifting the
     part 1 px in x and in y through the real skinning). The terms are point-to-line, a little point-to-point, and the hints at 10
     times a point's weight. Regularisation: second differences (0.6) and first differences (0.05) along both lattice axes, so
     neighbours move together; a small pull to zero (0.02), so the rig alone wins where the sketch says nothing; and **seams**: at
     every joint the part shares with another (elbow, wrist, knee...), the two parts' offsets are held together at the pivot and on
     two rings around it. A part that is not deformed holds its neighbour still there, so no covered end is uncovered and no seam
     opens.
   - **Guarantees.** Each step is halved until no triangle of the part's meshes (every attachment) turns over or keeps less than 0.3
     of its area at rest, the drawn mesh posed too (where the pose has not already folded the limb), and no vertex moves more than
     28 PSD px. `clip_check.js` repeats the rest-pose check on any clip with `deform`.
6. **Into a clip** (`keypose.js key`). The fitted shapes become `deform.<part>` with one shape each (`sketch`), weight 0 → 1 at the
   moment → held → 0. Adopted channels get the same curve: each key moves by the difference times the curve there, with keys added at
   the curve's own times. Between keys the moved keys' own tangents keep the channel within 1° of base + difference × curve.

### The format: `deform`, version 5

Full text in [`clips/FORMAT.md`, "Deform (v5)"](../../examples/character-parts-lab/clips/FORMAT.md#deform-v5); the schema in
`clips/clip.schema.json`. In short:

```json
"deform": {
  "farm_far": {
    "box": [878.4, 727.17, 1134.6, 997.83], "lattice": [8, 9],
    "shapes": { "sketch": [[0, 0], [0.4, -1.2], "... 72 offsets, PSD px, x right, y down"] },
    "weight": { "sketch": [{ "t": 0.4333, "v": 0 }, { "t": 1, "v": 1 }, { "t": 2.0333, "v": 1 }, { "t": 2.3333, "v": 0 }] }
  }
}
```

- The offset at a rest point is `Σ weight · Σ N(u − i) N(v − j) offset[j·nx + i]`, with `N` the uniform cubic B-spline. It is C2,
  never larger than the largest control offset, and zero two cells outside the box.
- Every vertex of the part's mesh moves its rest point by it and is skinned exactly as before, with the bone weights and the limb
  curve's segment of its undisplaced point. The correction is in the part's own drawn frame, so it turns and bends with the bones.
- Layering as the channels: an override clip replaces what is below by its weight, an additive one adds. With `overlap`, a part's
  weights lag with its bone.
- The player's frame carries `deform` only while a shape weighs anything. `rig.pose(J, frame.deform)` draws it; the scene, the
  motion tools' pictures and GIFs, and the character pages pass it on.
- Names: the `swaps` names; the first PSD's `torso` is the slots' `pelvis` and `chest` and back. On another character the lattice
  is dropped, because it is in one painting's pixels.
- Version 5 because readers reject unknown keys (FORMAT.md, "Versioning"). `test_player.js` now refuses version 6 where it refused
  5, and has one new test for version 5; its fingerprints did not move.

## Proving it without her sketch

**Test sketches** (`node tools/keypose.js testsketch <preset> --jpeg`). Her figure is posed at a moment of a clip as the player plays
it, optionally changed as a drawing would change it:
- the skeleton (a channel offset);
- her shapes, as a warp of the posed parts **in the image**: a sleeve widened across its bone around a point (a bunch), a hand turned
  about the wrist. This is a different model from the fit's rest-space lattice, so the fit has to approximate it.

Then the figure is traced: the lines between pixels of different surfaces, as a person draws them. The lines are drawn with a
wobbly (0.9 px), broken (about 10 % gaps), sometimes doubled pencil on paper with grain and a 30 % lighting falloff, and
"photographed": turned 4°, scaled 0.85 and saved as JPEG. The clicks get 1.5 px of error, and a hidden joint placed by eye gets 6 px.
The true pose and the true lines are kept for scoring. Nothing is generated: the lines are her parts' own outlines.

| Sketch | What the drawing changed | Skeleton |
| --- | --- | --- |
| `scratch_null` | nothing: `scratch_head` at 1.0 s as played | the clip's |
| `scratch_peak` | the sleeve bunched on the raised forearm (15 px each side, over about 32 px of arm), the hand curled 14° further | the clip's, `hand1.rot` adopted |
| `scratch_elbow` | the far elbow bent 20° further and the upper arm 8° lower; the sleeve bunched (11 px); the far elbow, behind the head, placed by eye | fitted from the clicks |
| `crouch_knee` | `crouch_tie_shoe` at 2.0 s, the near trouser leg bunched just below the knee (10 px) | the clip's |

**Numbers** (the committed JPEG sketches, `docs/specs/ui-mocks/actions/keypose/*.keypose.json`; the test recomputes them).
Each part's visible outline is measured against the **true** lines, in PSD px: median / 90th percentile / worst.

| Sketch | Part | Rig alone | Rig + deformation | Largest vertex offset |
| --- | --- | --- | --- | --- |
| `scratch_null` | far upper arm | 0.41 / 1.23 / 1.55 | 0.33 / 0.87 / 1.15 | 2.3 |
| | far forearm | 0.52 / 0.94 / 1.26 | 0.44 / 1.08 / 1.40 | |
| | far hand | 0.38 / 1.06 / 1.77 | 0.40 / 0.98 / 1.41 | |
| `scratch_peak` | far upper arm | 1.29 / 4.02 / 4.85 | 1.02 / 1.94 / 2.10 | 11.8 |
| | far forearm (the bunch) | 0.56 / 5.45 / 7.94 | 1.03 / 3.05 / 3.82 | |
| | far hand | 0.49 / 1.12 / 1.51 | 0.81 / 1.55 / 2.55 | |
| `scratch_elbow` | far upper arm | 1.45 / 2.17 / 3.86 | 0.62 / 1.24 / 1.50 | 10.3 |
| | far forearm | 4.90 / 9.05 / 10.24 | 1.01 / 2.15 / 2.94 | |
| | far hand | 4.19 / 7.67 / 9.21 | 0.63 / 1.38 / 2.28 | |
| `crouch_knee` | near thigh (18 visible points) | 1.23 / 2.21 / 3.41 | 1.76 / 2.72 / 2.90 | 8.4 |
| | near shin (the bunch) | 4.57 / 8.59 / 9.57 | 1.17 / 2.18 / 2.63 | |

The skeleton and the placement:
- **Levelling:** −3.73° to −3.91° for a photo turned 4°. The registration took the rest.
- **The clicks:** within 2.9–3.5 PSD px rms (6.6 in the crouch, whose hidden far leg is clicked by eye).
- **`scratch_elbow`, fitted from the clicks:** the joints within 4.1 PSD px of the truth on average (worst 12), every angle within
  2.3° (the far upper arm −1.7°, the elbow +2.3°, the wrist +1.8°).
- **`scratch_peak`'s hand:** +14.2° measured, +14° drawn, adopted into the clip's `hand1.rot`.

Read honestly:
- **Where the drawing changed the shape, the worst miss drops by 50–75 %** and the 90th percentile comes within about 2–3 PSD px,
  which is 2–2.5 sketch px, about a pencil line's width.
- **Medians can rise by up to 0.5 px.** The lattice is smooth, so fixing a 10 px bunch nudges the neighbouring outline by about a
  pixel. The peak's hand gets 1 px worse at its worst point: it was already right once its angle was adopted, and its seam with the
  sleeve moves it a little.
- **With nothing to correct (`scratch_null`), the deformation stays under 2.3 px and nothing gets worse.** Before the 1 px pencil
  tolerance, it followed the pencil's wobble and moved outlines about 1 px off the truth.
- **What each step brings** (`scratch_peak` in the test's in-memory PNG version, the bunched forearm's worst miss): all steps
  2.96 px; without the three outline hints 5.03; without the registration 3.16. The registration brought the outlines of the parts
  that are not deformed from a median of 1.23 to 0.92 PSD px of the sketch's ink in `scratch_peak` and `crouch_knee` (1.83 to 1.53
  in `scratch_elbow`); in `scratch_null` they were already there.

**Guarantees, checked from the results** (`test_keypose_fit.js`): no triangle turned over or squeezed below 0.3 at rest or posed;
seams agree within 0.2 px at every pivot (0.07–0.18); no vertex beyond 28 px (at most 12.7); no step had to be halved in any of the
committed fits.

**Pictures**:
- `docs/specs/ui-mocks/actions/keypose/<sketch>-fit.jpg`: the sketch levelled as the fit reads it, her figure with the rig alone,
  her figure with the deformation, and close-ups (red: her outline with the rig alone, green: with the deformation, blue: the
  sketch's ink).
- The sketches themselves: `<sketch>.jpg`, with the clicks `<sketch>.landmarks.json` and the truth `<sketch>.truth.json`.

**The keyed clip**: `docs/specs/ui-mocks/actions/keypose/scratch_head_keyed.json`, version 5. It is `scratch_head` with the
`scratch_peak` shapes on the far upper arm, forearm and hand, weight 0 at 0.43 s, 1 at 1.0 s (the sketch's moment), held to 2.03 s,
0 at 2.33 s, and `hand1.rot` +14.2° on the same curve. Every other key is `scratch_head`'s. It stays outside `clips/`: the canonical
clip is Roger's choice, and the app's player does not read version 5.

- `clip_check.js`: 0 errors, and the one warning `scratch_head` has too (the hand target at full reach).
- `motion.js audit`: clean (so is `scratch_head`).
- `motion.js smooth scratch_head scratch_head_keyed.json`: **0 pops** for both. 7 C1 breaks against 6, all at the scratch's own
  keys and 4–10 % stronger because the hand is curled further (242 → 253 px/s at 1.63 s). The seventh is the key at 1.9 s crossing
  the 60 px/s floor at 61. This measure sees joints only.
- `keypose.js smooth scratch_head_keyed.json --against scratch_head`, every vertex of the three deformed parts at 240 Hz: the sleeve's
  largest velocity change is 1.01–1.02 times the original's at the same moment, and the deformation's own keys add at most 0.7–1.5
  px/s there. The hand adds at most 17 px/s there and is at most 1.10 times the original. One substep of the hand crosses the 300 px/s
  pop floor (301 px/s at 1.63 s, the scratch's own key, about 285 in the original). That is the curl, not a new discontinuity.
- **GIFs** (30 fps): `scratch_head_keyed.gif` (the whole figure, `scratch_head` beside it) and `scratch_head_keyed-closeup.gif` (the
  arm, about 2.5 times larger). The sleeve fills out as the arm rises, stays bunched through the scratching and lies back as the arm
  comes down; the hand curls in with it.

## Limits

- **Test sketches are not her sketch.** They are traced from her own figure, so their proportions are exactly the rig's, and their
  lines are exactly her parts' outlines. A real sketch will differ in proportions (a longer arm, a smaller head), will leave lines
  out, will add lines that are no outline (folds, hatching, construction lines), and her hand may simplify shapes. Mitigations:
  - the spec below asks for outlines only and a figure drawn to the figure's proportions (best: over a printout of the clip's
    frame);
  - outline hints mark what matters;
  - `--parts` limits the fit to the parts she meant to change;
  - the fit's report and picture show at once where it went wrong.

  Expect a round of looking and re-clicking on her first sketch.
- **A deformation reshapes her outline; it cannot add detail.** A sleeve can get wider, narrower or bent, a hand can change its
  angle and its silhouette a little. New folds drawn inside the sleeve, a fist instead of an open hand, or a part seen from another
  side need her to paint a new part or attachment (the step 2 slots), which a clip then swaps.
- **The fitted pose is one moment.** The in-betweens are the player's interpolation of the shape's weight. A correction that
  should change during the motion (a sleeve that bunches only as the elbow passes 90°) needs more keys or a second shape. A shape
  driven by a joint angle (Live2D's parameters) would be the next step if Roger wants it.
- **Hidden joints are guessed.** A joint the drawing hides (the far elbow behind the head) is either clicked by eye or left out. Left
  out, an overhead arm can fit with the elbow on the wrong side. The fix to the fitter's starting point helps, but a clicked guess is
  still better.
- **Deformation also absorbs small skeleton errors.** In `scratch_elbow` part of the hand's correction is the fitted wrist being 2°
  off. Fine for a key, but it means the shape is not purely "her drawing's shape"; adopt the channel when the advice reports one.
- **Thresholds:** the pencil tolerance (1 sketch px) and the 40 px cell were tuned on these four sketches only.
- **Characters:** a lattice is in one painting's pixels; on another body the sketch must be fitted again with that body's art.

## The Swift side

Nothing in `Sources/` changed. The work to play version 5 in the app (about 2–3 days of agent work and one Mac round):

1. **`FigureClip`**: read `deform` (box, lattice, shapes, weight keys) with the lab's checks (`parseClip`), accept version 5, and
   refuse a version 4 file that uses it. A small `ClipDeform` model type.
2. **Sampling**: each shape's weight with the existing scalar sampler (`FigureClip.value(of:at:seam:)`), clamped to 0..1; with
   `overlap`, at the part's bone's lag (`DEFORM_BONE`).
3. **`FigureActionPlayer`**: layer the parts' shapes in `compose` as `lab/rig.js` does (override: below × (1 − w) plus own × w;
   additive: plus own × w; weight-0 shapes dropped), and hand them to the pose (`FigurePose` gains a list of `(part, lattice,
   offsets, weight)`).
4. **`FigureSkin.deform(_:_:)`**: before skinning a rest point, add the lattice offset (`latticeOffset`: 16 kernel products, in
   PSD px, the Swift side's own unit), and keep the bone weights and the limb curve's segment of the undisplaced point. Each shape's
   per-vertex offsets are constant and can be computed once per mesh; a frame only multiplies by the weight.
5. **Drawing**:
   - Today's strips follow `deform`, so they take the correction as they are, with possibly more strips in a deformed region.
   - The GPU mesh plan poses its vertices on the CPU with the same `deform`, so the correction comes for free. Topology stays
     fixed; only vertex positions change.
   - Uploading per-vertex offsets as a second attribute and mixing them on the GPU is possible later, not needed.
6. **Art sets**: the app draws the first PSD's 20 parts; the `torso` ↔ `pelvis` + `chest` alias carries over.
7. **Goldens**: a version 5 test clip in `tools/figure-rig/export_clip_poses.js`, and the skinned vertices compared with the lab's
   within 0.01 px (as `LabGoldenTests.mesh` does).
8. **Bundling**: `sync_clips.py` copies `clips/` into the app. A version 5 clip must not enter `clips/` until the Swift reader has
   it, which is why the keyed clip lives in `docs/specs/ui-mocks/actions/keypose/`. The other lane working on a mesh in
   `Sources/FigureRig` should make room for step 4 in its vertex path.

## What we need from the illustrator

**English (for the record):**

- **Which moment.** The action's strongest moment, the one frame that says the action:
  - for the head scratch, the hand on top of the head mid-scratch;
  - for tying the shoe, the lowest point with both hands at the shoe.

  We send her the clip's frame at that moment as a reference.
- **Which view.** The same side view as the figure, facing the same way (to the right). Facing left is fine; we mirror it. The
  whole figure, head to feet, standing on a **drawn ground line** that runs past both feet.
- **Size.** One figure per sheet (A4 or Letter), the figure about 15–20 cm tall. Keep the figure's own proportions (head, arms,
  legs as in her painting). Best of all, draw over a light printout of the reference frame at that size: then her changes are the
  only differences.
- **Pencil is fine**, HB to 2B, dark enough to photograph.
  - Draw **outlines only**: the figure's silhouette, and the lines where one part lies over another (the sleeve over the body, the
    hand on the head). Draw a bunched sleeve or a bent hand as its outline, not as shading.
  - No hatching or shading inside the figure. Erase construction lines, or keep them very light.
- **Optional marks.** A small dot at each joint she can place (elbow, wrist, knee, ankle, hip) helps us click hidden joints. A
  short note of what she changed ("sleeve bunched at the elbow") tells us which parts to fit.
- **Photo.** Paper flat on a table, in daylight, without hard shadows. The phone straight above and parallel to the paper (not at
  an angle), the whole sheet in frame. No zoom, no filters. Send the original file, not a screenshot or a chat-compressed copy. A
  scan is also fine.
- **One sheet per moment.** Several moments of one action are welcome; each becomes one key.

**中文（给 Roger 转给画师）：**

> 请画动作里**最关键的那一瞬间**（挠头：手在头顶正在挠的那一下；系鞋带：蹲到最低、两手在鞋上那一下），我们会先把动画里那一帧发给你做参考。
>
> - **侧面**，和你画的人物同一个方向（朝右；朝左也可以，我们翻过来），**整个人**从头到脚，脚下**画一条地面线**，两头超出双脚。
> - 一张纸只画一个人，人大约 **15–20 厘米高**，比例和你画的人物一样。最好把我们打印的参考帧垫在下面描着改，这样只有你改动的地方不同。
> - **铅笔就行**（HB–2B），线要清楚。**只画轮廓线**：外轮廓，和一块盖在另一块上面的线（袖子压在身上、手放在头上）。袖子堆起来、手弯过去，就画出它的轮廓；里面不要排线、不要涂阴影；辅助线擦掉或画得很淡。
> - 可以在关节（肘、手腕、膝盖、脚踝、胯）点个小点；再写一句改了哪里（比如"肘那里袖子堆起来"）。
> - **拍照**：纸平放在桌上，白天光线，不要有硬影子；手机在纸的**正上方**、和纸平行，整张纸都拍进去；不要放大、不要滤镜；发**原图文件**（不要截图，不要聊天软件压缩过的）。扫描也可以。
> - 每个瞬间一张纸。同一个动作画几张不同瞬间也欢迎。

## Reproduce

```sh
cd examples/character-parts-lab
node tools/keypose.js presets
node tools/keypose.js testsketch scratch_peak --jpeg --out ../../docs/specs/ui-mocks/actions/keypose
K=../../docs/specs/ui-mocks/actions/keypose
node tools/keypose.js fit $K/scratch_peak.jpg $K/scratch_peak.landmarks.json --clip scratch_head --at 1.0 \
  --parts uarm_far,farm_far,hand_far --adopt hand1.rot --truth $K/scratch_peak.truth.json --out $K --picture --jpeg
node tools/keypose.js key scratch_head $K/scratch_peak.keypose.json --at 1.0 --from 0.4333 --hold 2.0333 --to 2.3333 \
  --name scratch_head_keyed --title "挠头（照草图：袖子堆起、手更弯）" --out $K/scratch_head_keyed.json
node tools/keypose.js smooth $K/scratch_head_keyed.json --against scratch_head
node tools/motion.js compare scratch_head $K/scratch_head_keyed.json --labels 原来,照草图 --gif plain --focus -0.7,3.6,0.9,5.4
node tools/test_keypose_fit.js
```

The other three sketches as listed in `test_keypose_fit.js` (`CASES`):
- `scratch_null`: `--clip scratch_head --at 1.0`.
- `scratch_elbow`: `--skeleton fit --clip scratch_head --at 1.0`.
- `crouch_knee`: `--clip crouch_tie_shoe --at 2.0 --parts thigh_near,shin_near`.

With her sketch:
1. Open it in `build/pose-fit.html` (built by `lab/build.py`); click the joints, the ground line's two ends and a few outline
   points on what she changed; export.
2. Run `keypose.js fit <photo> <points> --clip <clip> --at <t> --picture`.
3. Read the picture and the advice; adopt channels if any.
4. Run `keypose.js key ...`, then `motion.js compare`, and show Roger.

## Files

- Player and format:
  - `examples/character-parts-lab/lab/rig.js` (version 5: `latticeOffset`, `skinDeformed`, `parseClip`, `sampleClip`,
    `compose`);
  - `clips/FORMAT.md` ("Deform (v5)", "Version 5");
  - `clips/clip.schema.json`.
- Tools:
  - `tools/keypose.js` and `tools/keypose/`;
  - `tools/pose/png.js` (`writePNG`);
  - `lab/pose-fit.html` (the ground line's two ends, outline hints, `mirror`);
  - `lab/pose-maker.js` (a hidden shoulder's arm starts from the neck);
  - `tools/clip_check.js` (the deform lint);
  - `tools/motion/` and `tools/motion.js` (frames carry `deform`; `--focus` close-ups);
  - `lab/scene.js` and `tools/character_page.js` (pass `deform`).
- Tests:
  - `tools/test_keypose_fit.js` (new);
  - `tools/test_player.js` (a version 5 test; version 6 is now the refused one);
  - `tools/test_pose_maker.js` (the page's new exports).
- Media: `docs/specs/ui-mocks/actions/keypose/`.
