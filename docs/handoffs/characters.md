# Characters: other ages and builds on the same rig

Written 30 October 2026 on `claude/character-rig` (from `claude/animation`); the app side ("Adding a figure to the app",
"For the app (Swift)") 10 November 2026. For agents. Roger (the owner) asked on 30 October
2026: "把平台搭建好确保以后我给你不同年龄，姿态的画你都能套入到骨架并生成相应的姿势，姿势准备齐全，我一句话你就能操作那个平台生成": when he hands over
drawings of the figure at another age or build, an agent fits them to the skeleton, and every pose and action in the library plays
on them, from one sentence. This file is that platform: the commands, what to deliver, how it works, and what is left. The
animation work as a whole is [figure-animation.md](figure-animation.md); changing an action from words is
[prompt-to-motion.md](prompt-to-motion.md); the clip format and its retargeting rules are
[`clips/FORMAT.md`](../../examples/character-parts-lab/clips/FORMAT.md), "Characters and retargeting".

Paths below are under `examples/character-parts-lab/` unless they start with `docs/`. Run Python as `/usr/bin/python3` in the cloud
sessions (the default `python3` has a broken Pillow).

## When Roger sends a drawing

1. Is it layered, with the layers named as the delivery contract says (`thigh_near`, `hand_near.open`, `pivots`, …)? Then:

   ```sh
   /usr/bin/python3 tools/character.py add ~/Downloads/longroad-old.psd --name old --title 老人 --age old
   /usr/bin/python3 tools/character.py check old
   /usr/bin/python3 lab/build.py --actions          # the pages get the new body in their 人物 pickers
   ```

   Several PSDs on one canvas (`longroad-body.psd longroad-hands.psd longroad-face.psd`) or a folder of PNGs (one per layer, each the
   whole canvas, named `<layer>.png`; a `landmarks.json` there may replace the `pivots` layer) work the same way. `--age` is
   `child`, `young`, `middle` or `old` and picks the default walk (`walk-variants.json` `byAge`) and style; `--walk` overrides.
2. Read the report. **Errors** stop the import and nothing is written: a missing body part, missing pivots, a canvas of the wrong
   size, a layer that fills the canvas. **Warnings** are what will show when the body moves (far limbs shorter than the near ones,
   joint ends that stop short of the pivot, holes). **Notes** list what was stood in for (hand, eye and mouth attachments as copies,
   the shoulder cap) and skipped layers.
3. Look at `characters/<id>/check.jpg` (the parts at rest with the pivots and the skeleton; eight key poses over the reference
   figure's light silhouette) and, for a review, `node tools/character_check.js sheets docs/specs/ui-mocks/characters <id>` (every
   clip and pose, the walks, sitting down; GIFs). Show Roger the GIFs in the side panel, in plain Chinese.
4. Commit `characters/<id>/` (it is the art, not a cache) and the sheets.

If the drawing is **flat** (one layer, or layers not named as parts): it cannot be animated. The importer says so ("no layer is
named like a part ... a flat drawing cannot be animated; it can only be a pose reference"). A flat drawing can still be a **pose
reference**: the pose lane's fitter (`tools/pose.js`, `clips/pose-recipes/`) fits the skeleton to a picture of a pose and
writes a pose into `clips/poses.json`, which then plays on every body. Tell Roger plainly: to move, the figure has to be painted
in parts.

### Example: the TEST-ONLY elder, imported from its layered delivery

```text
$ /usr/bin/python3 tools/make_test_bodies.py     # writes each test body as a delivery, then runs character.py add on it
Read test_elder: 23 images, 25 landmarks.
  warning: far thigh 188 px against the near 258 px (-27 %): the rig stretches it to match
  …
  warning: joint ends too short (they can show a gap or a cut edge when the joint bends): thigh_near past hip 66 px (wants 78); …
  note: hand_near: no open, fist, scratch, hold, palm_up yet (stand-ins: copies of hand_near.relaxed)
  note: no shoulder_near: a stand-in cap is cut from the upper arm and the chest
Added test_elder (测试：老人, 老年) in characters/test_elder: 23 images from the delivery, 12 stand-ins for what it lacks (…).
  Measured: 1145 px tall (0.98 of the reference), 5.5 heads tall; legs 0.95, torso 1.05, arms 0.97, head 1.00 of the
  reference's; drawn lean against the reference: pelvis +0°, chest +14°, neck +0°.
  Walk: older (老年：步子小、慢、膝微弯、前倾); style: spirit 1, clips at tempo 1.15.

$ /usr/bin/python3 tools/character.py check test_elder --quiet
  Art: 23 images, 25 landmarks; 0 errors, 5 warnings.
  Lints on test_elder: 20 clips, 0 with errors of their own, 5 warnings; 35 poses, 0 with contact errors.
  Contact image: characters/test_elder/check.jpg
```

The warnings are her first PSD's own (the test bodies are made from it): the step 2 brief asks the illustrator to fix them.

## What to deliver for a new age or build

The same contract as the step 2 parts ([parts-v2-spec.md](../ui-artist/parts-v2-spec.md), sections 3–8), one set per body
("P3: middle-aged and older bodies, same slots, one file per body"):

- **Canvas** 2571 × 1668 px (exactly twice is halved), the figure in **the same drawn pose** as the first PSD (walking right, near
  leg at heel strike, far leg pushing off, near arm back), standing on the same ground line. A smaller body (a child) is simply
  drawn smaller; a stooped one is drawn stooped (the rig keeps the stoop it is drawn with). The easiest route is to duplicate her
  Procreate file and redraw each layer.
- **Layers by name**, lowercase ASCII, `slot` or `slot.attachment`: the body parts `hand_far`, `farm_far`, `uarm_far`, `shin_far`,
  `thigh_far`, `shoe_far`, `shin_near`, `thigh_near`, `shoe_near`, `neck`, `pelvis`, `chest` (or one `torso`, split at the waist
  for her), `hand_near`, `uarm_near`, `farm_near`, `face`, `eye` (`eye.open` …), `mouth`, `hair`; optional: `shoulder_near`, the
  other hand, eye and mouth attachments, `scarf_tail`, `scarf_collar` (a body without a scarf works; its scarf is not drawn), the
  toes, props and hair tufts. A group named like a part is that part (its line, colour and shading layers are composited, Multiply
  and clipping masks included); other names are skipped, so sketches can stay in the file.
- **A `pivots` layer**: a solid dot about 12 px across on each of the 15 pivots (head base, neck base, both shoulders, elbows and
  wrists, the waist, the hip, both knees and ankles, the scarf knot; optional the balls of the feet and the tufts' roots). They
  become the skeleton. Heel, toe, scarf tip, crown, eye and the hair's pivot are carried over from the first PSD by each part's
  shape, so draw those parts in the same pose.
- **Joint ends** round and long enough past each pivot (hip 80 px, shoulder 60, waist 70, elbow 55, knee 45, wrist 35, neck 30,
  ankle 25, scaled with the body), the covered end without an outline; far limbs as long as the near ones; light and palette as
  the first PSD. Hand-made, never AI (D-UI-2).

What the agent does not need from Roger: landmarks measured by hand, a rig, or any change to the clips.

## How it fits together

```
delivery (PSD / PNGs) ─character.py add─▶ characters/<id>/ (parts, landmarks, stand-ins, character.json) ─▶ characters/index.json
                                                │
lab/rig.js createRig(ART with `character`) ─────┘ measures the body against the reference (art/landmarks.json)
createActionPlayer ── retargets every clip (retargetMap, retargetClip) and keeps contacts (keepContacts) ──▶ the same clips, poses
walk-variants.json ── the body's walk (character.json `walk`), its lengths scaled to the body's legs
tools/load_art.js loadArt({ character }) · lab/build.py (pickers) · tools/motion/context.js lab({ character })
```

- **The reference figure** is `young`: the illustrator's first PSD, in `art/` (many tools read it; it is not moved). The clips,
  `clips/poses.json` and `walk-variants.json` are written in its units. Its numbers are untouched: the walk and player fingerprints
  in `tools/test_player.js` and the Swift goldens are bit for bit as before.
- **A character** is a folder `characters/<id>/` with `character.json` (title, age, `testOnly`, `walk`, `style` {spirit, tempo},
  `stand` {hipHeight, lean}, `measured`, `source`), the art as `extract_psd.py` writes it (`parts.json` version 2, `<key>.png`,
  `landmarks.json`) and `standins/`. `tools/load_art.js` `loadArt({ character })` returns its art with `character` and the
  reference's landmarks; the rig sees `ART.character` and measures.
- **Retargeting** (FORMAT.md has the table): positions on the ground, the seat and the root scale by `k`, the body's leg over the
  reference's; `hip.y` by the ratio of the two stands' hip heights; spine, head and arm rotations keep their difference from the
  stand; legs keep their angles; IK targets scale with their space (the head by its size, a bone space by that bone); the stage's
  seat by `k`. Then the feet of every leg a clip moves, and the hands near the ground, go where the reference's would be, scaled
  (`keepContacts`). On a body that is the reference scaled, every clip and pose is exactly the reference's scaled
  (`tools/test_characters.js`).
- **Walks by age** (`walk-variants.json` `middle`, `older`, `child`; sources in the lab README, "Walks by age"): shorter steps, a
  slower beat, more knee bend, a forward lean and less arm swing for `older`; a quicker beat for `child`. C (Roger's chosen walk)
  is untouched. Roger has reviewed none of them.
- **Style**: `style.tempo` plays a body's clips slower (an older body 15 %) or faster; `style.spirit` is the spirit its walk shows
  in the pages.

## The TEST-ONLY bodies

No second illustration exists yet. `tools/make_test_bodies.py` makes `test_elder` and `test_child` from her own parts by
deterministic transforms (scaling about the joints, the elder's chest turned 14° forward at the waist), writes each as a layered
delivery with a `pivots` layer, and imports it with `character.py add`, so the whole path is exercised. They are marked TEST-ONLY
in `character.json` and the registry, are never shipped and are not art (no AI imagery: her pixels, moved). Since 10 November 2026 they are also the app's
fixtures: their tables and images in `App/Debug/FigureBodies` (Debug builds only, `-DVFigureBody test_elder`), the goldens of the
Swift port (`tools/figure-rig/fixtures/lab-character-<id>.json`, `CharacterGoldenTests`) and the app-probe's check; keep them
there when real bodies arrive. Remove them from
`characters/index.json` (and their folders) when real bodies arrive, or keep them as fixtures; `tools/test_characters.js` and
`tools/test_character.py` use them.

What they show (sheets in [`docs/specs/ui-mocks/characters/`](../specs/ui-mocks/characters/)): every clip and pose plays on both
with no lint error of their own; the elder stands and walks stooped with bent knees and sits on a stone sized to it; the child sits
on a smaller stone and reaches its head. Honest view: they look like her scaled and bent, not like an older person or a child (a
child's face and hands, an older face and posture, need drawing); the stooped elder's head is kept upright by turning it back at
the head base, so the neck can look kinked at the extremes; the stand-in shoulder cap and hands are copies.

## Checks

```sh
cd examples/character-parts-lab
node tools/test_characters.js                     # retargeting exact on a scaled body, contacts, the test bodies' lints, walks by age
/usr/bin/python3 tools/test_character.py          # the importer on a test body as PNGs and as PSDs (groups, two files, errors)
/usr/bin/python3 tools/test_psd_read.py           # the PSD reader on PSDs it writes (raw and RLE, Unicode names, groups, hidden)
node tools/test_player.js && node tools/clip_check.js   # the reference figure bit for bit, the clips' lints
node tools/character_check.js lint <id>           # every clip and pose on one body
/usr/bin/python3 tools/make_standins.py --dir characters/<id> --check
```

## Adding a figure to the app

Since 10 November 2026 a new body reaches the app as data alone: import it into the lab, regenerate, and a DEBUG build draws it on
Home. From a delivered PSD (the middle-aged man, `middle`) to the app drawing him, from the repository's root:

```sh
# 1. Into the lab (as "When Roger sends a drawing" above): the body's parts, landmarks, stand-ins and character.json
/usr/bin/python3 examples/character-parts-lab/tools/character.py add ~/Downloads/longroad-middle.psd --name middle --title 中年 --age middle
/usr/bin/python3 examples/character-parts-lab/tools/character.py check middle
#    (a figure of another family, a woman, a look: add "family": "woman" to characters/middle/character.json now; default "first")

# 2. The app's tables and images (both scripts take every registered body; the reference's files do not change)
/usr/bin/python3 -I tools/figure-rig/gen_art.py                  # Sources/FigureRig/Resources/figure-body-middle.json, figure-bodies.json
/usr/bin/python3 -I tools/watercolor-art/build_figure_parts.py   # Sources/SceneRendering/Resources/figure-part-middle-<key>.png
#    or steps 1 and 2 at once, with any clips in the delivery:
#    python3 -I tools/figure-rig/intake.py ~/Downloads/delivery --figure middle --title 中年 --age middle

# 3. The checks (Linux)
/usr/bin/python3 -I tools/figure-rig/gen_art.py --check && /usr/bin/python3 -I tools/watercolor-art/build_figure_parts.py --check
FIGURE_TESTS_DIR=/tmp/ft tools/figure-rig/ci-tests.sh --small-stack   # FigureRig: the reference bit for bit, the bodies' goldens
tools/figure-rig/app-probe/run.sh check                               # the app's pose source; Release's poses as before

# 4. A look off the Mac: Home's picture with him walking, beside the reference (the app's own pose source, composed in Python)
tools/figure-rig/app-probe/run.sh export-home /tmp/young.json walking:4
tools/figure-rig/app-probe/run.sh export-home /tmp/middle.json walking:4 --body middle    # --clip wave: an action instead
/usr/bin/python3 -I tools/watercolor-art/render_figure_home.py --poses /tmp/young.json /tmp/middle.json --labels 年轻,中年 \
    --out docs/specs/ui-mocks/characters/app/middle-walk.mp4 --sheet docs/specs/ui-mocks/characters/app/middle-walk.png --zoom --scale 2

# 5. On the Mac (DEBUG): Home drawn as him, with any other figure argument
xcrun simctl launch booted com.longroad.app -DVUITest homeCalibrated -DVFigureBody middle [-DVFigureClip wave] [-DVFigureAt 2]
```

Commit `characters/middle/`, the two generated tables and his images (about 125 KB at the app's scale), the sheets. His files ship
in every build once committed, but Release keeps drawing the reference until the choice of body is wired (below). A TEST-ONLY body
(`--test-only`, its id `test_…`) goes to `App/Debug/FigureBodies` instead, which only the Debug configuration bundles.

What happens on the way (and what to look at when it does not):
- **gen_art.py** writes `figure-body-<id>.json` (format `longroad-figure-body`, version 1): each step 2 image's box and painted
  cells (his layers over the stand-ins the importer made for what he lacks), his landmarks, slots, the ground his drawn soles
  stand on, his walk (character.json's, else his age's: `middle`), style and stand; and `figure-bodies.json`, the index of the
  bodies that ship (`FigureBodyCatalog.bundled`). It refuses a body whose `parts.json` is not version 2 (the app draws another
  body in its own step 2 slots), and a TEST-ONLY id without `test_`.
- **build_figure_parts.py** cuts each image onto the app's 0.375 grid as it cuts the reference's (`figure-part-<id>-<key>.png`, the
  key's dot an `@`: `figure-part-middle-eye@open.png`); the renderer places each from its box by the same grid.
- **FigureRig** reads the table (`FigureBody(json:)`, refusing a file with a missing landmark, a missing body part or painted
  cells that do not fit), measures him against the reference (`RigSkeleton`, the lab's rules), walks his walk on his legs, plays
  every clip retargeted onto him (`ClipRetarget`) at his tempo, and draws him in his slots (`PartPose.image`).
- **SceneRendering** draws a `SceneFigureBody` (the environment's `sceneFigureBody`) with his own pose source
  (`FigurePoseSources.source(for:)`) and images; a body whose images are not all found draws as the reference. The Metal path
  draws the reference only.

## For the app (Swift)

Done on 10 November 2026 (items 1–4; SceneRendering 3.13.0 for the DEBUG drawing; Release draws the reference exactly as before:
the figure tests unchanged on 512 KB stacks and the app-probe's `release-poses` all as before):

1. **Art tables per character: done.** `tools/figure-rig/gen_art.py` writes every registered body but the reference as
   `figure-body-<id>.json` (FigureRig's resources, or `App/Debug/FigureBodies` for a TEST-ONLY body); the reference keeps
   `FigureRigArt.swift` and its resources byte for byte. `tools/watercolor-art/build_figure_parts.py` cuts each body's images into
   `figure-part-<id>-<key>.png` beside them; no image of a body is bundled twice.
2. **The rig's measures: done.** `RigSkeleton` is one instance per body (`FigureBody`, the public handle; `.reference` by default
   everywhere): the thigh from the drawn thighs' ratio, `kb` scaling the stand's feet, sway and breath, the hand, the shoulder's
   follow, the pivot band, the walk sets' lengths and the player's step lift and breath, the waist, eye, crown, hair pivot and
   tufts from the body's landmarks, the stand's hip height and the drawn lean. The reference's numbers keep their expressions.
3. **Retargeting in the player: done.** `ClipRetarget` ports `retargetMap`, `retargetClip` and `keepContacts` rule for rule;
   `FigureActionPlayer(body:)` retargets each clip once as it is added, keeps the contacts in its compose and in the stills, and
   plays at the body's tempo. Goldens: `node tools/figure-rig/export_clip_poses.js --character <id>` writes
   `tools/figure-rig/fixtures/lab-character-<id>.json` (the measures, the walk and stand from rest, the slots' meshes, ten player
   sequences and every clip's stills on the body); `CharacterGoldenTests` holds test_elder and test_child to it within 0.0008 px
   (20 sequences step for step with the same events, slot swaps and locomotion; 306 stills). `intake.py` regenerates and checks
   them with the reference's.
4. **The walk presets: done.** `WalkGait.middle`, `.older`, `.child`; `preset(named:)` reads walk-variants.json's keys and
   `preset(forAge:)` its `byAge`.
5. **Which body to show: wired (11 November 2026, the daily age's phase 2; pending the Mac round).** Each morning's recorded age
   (`SceneParameters.figureAge`) and the person's figure family (`AppPreferences.figureFamily`, default `first`; the widget reads it
   from the same App Group JSON, `WidgetCore.FigureFamilyPreference`) pick the body: `SceneFigureBody.resolved(family:level:)` (child
   → `.child`, middle → `.middle`, old → `.old` on the catalog's scale), set on Home's picture (`App/Home/DrawnFigure.swift`) and on
   every widget's (`WidgetStoreAccess.figureBody`, `LayeredSceneView`), the Lock Screen's included. A new body therefore shows on
   its days as soon as it is in `figure-bodies.json`: the older man (`old`, family `first`) on old-timer's days; until the
   middle-aged man is painted, grown-up's days draw the nearest painted age (the younger of two as near: the reference). DEBUG adds
   the TEST-ONLY bodies of `App/Debug/FigureBodies` to the catalog (`SceneFigureBody.resolved(family:level:includingBodiesIn:)`), so
   the UI-test scenario `homeOldTimer` draws the TEST-ONLY elder; `-DVFigureBody <id>` still wins over the day's age. The family
   picker is not built (one family painted); it writes `AppPreferences.figureFamily`, the one seam. Before this, the person picks
   the figure's family (sex and look: onboarding, then Settings; the default from Health's biological sex) and the day's age level
   (`child`, `middle` or `old`, a daily score against their own normal, 10 November 2026) picks the age. The seam, pure and tested:
   `FigureBodyCatalog.resolve(family: String, age: FigureAge) -> FigureBodyCatalog.Entry` (the family's body at that age, else its
   nearest painted age on the scale child < young < middle < old, the younger of two as near, else the reference), with
   `SceneFigureBody.resolved(family:age:catalog:) -> SceneFigureBody?` and `.environment(\.sceneFigureBody, …)` on Home's
   picture beside the DEBUG override (`HomePicture`). Until then `-DVFigureBody <id>` (DEBUG) draws a chosen body, and every
   build resolves to the reference.

Left for later (also "Known limits"; "What's left" as of 11 November 2026): the onboarding example keeps the reference (its
sample has no age); the widgets draw the day's body but keep the reference's bounds for their tap target and the sketch's mask
(a sketch is always the reference); the family picker; the child's-day moment (design note §8 item 3); a body drawn in the first PSD's 20 parts (not in step 2 slots) is not read; the Metal path; the reading book
on another body (its chest and pelvis stand for the torso); the strip budget's thresholds are the reference's; `family` is not an
option of `character.py add` yet (edit character.json).

Previews of the two TEST-ONLY bodies through the app's pose source (Linux, composed in Python as `WatercolorFigure` draws):
[`docs/specs/ui-mocks/characters/app/`](../specs/ui-mocks/characters/app/) (`walk`, `stand`, `rest`, `wave`, `sit`; an MP4 and a
contact sheet each, the reference beside them).

## Known limits

- The pivot matcher expects the first PSD's pose (dots matched by least total distance to her places, scaled to the new figure's
  box). A body drawn in a very different pose needs a `landmarks.json` beside the PNGs instead.
- The head's axis is assumed drawn as on the reference (no pivot gives it); the stance's knee bend and lean come from the drawing
  and `character.json` `stand`.
- Hand targets in ground or root space scale with the legs; a body whose arms are relatively shorter reaches full stretch there (a
  lint warning on the child: `crouch_tie_shoe`, `hands_on_knees`, `pick_up`).
- `stand_up` on the elder: its near-hand target had no `fold`, and the elbow's solution flipped while that target faded out (a 6 px
  wrist jump, a lint warning). Fixed on `claude/rig-fixes` (31 October 2026): `fold: forward`, bit-identical on the reference.
- The follow-through springs respond to accelerations, which do not scale with the body (an arm's bow, the hair, the scarf).
- In the app (10 November 2026): another body draws on `Canvas` only (the Metal path is the reference's), and only on the app
  screen's picture and the widgets (the onboarding example draws the reference); its drawn pose is
  its rest skeleton; the reading book, drawn only where the manifest draws reading (not today), would go with its chest. Since 11
  November 2026 Home and the widgets draw the day's body (the daily age's phase 2); the onboarding example keeps the reference.
- The editor edits clips on the reference body (the clips' units); its 人物 picker shows the chosen body in 「场景预览」 and 「状态机」.
- `tools/motion/render.js` loads its own art: pass `loadArt({ src: 'data', character })` there for the motion tools' GIFs on a body
  (the compose lane's file; `context.js` already takes `lab({ character })`).
