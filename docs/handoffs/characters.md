# Characters: other ages and builds on the same rig

Written 30 October 2026 on `claude/character-rig` (from `claude/animation`). For agents. Roger (the owner) asked on 30 October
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
reference**: the pose lane's fitter (`tools/pose.js`, `clips/pose-recipes.json`) fits the skeleton to a picture of a pose and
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
in `character.json` and the registry, are never shipped and are not art (no AI imagery: her pixels, moved). Remove them from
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

## For the app (Swift), later

Out of scope this round; nothing in `Sources/` changed. What it will need:

1. **Art tables per character.** `tools/figure-rig/gen_art.py` writes `FigureRigArt.swift` (boxes, landmarks, painted cells) from
   `art/`; it takes `--lab`, so the shortest route is a table per body (`FigureRigArt` keyed by character, or one generated file per
   character from `characters/<id>/` as its art folder), plus `tools/watercolor-art/build_figure_parts.py` cutting each body's
   images into the app's resources (`figure-part-<character>-<slot>`).
2. **The rig's measures** in `FigureRig`: the body constants the lab now takes from the character (THIGH from the drawn thighs'
   ratio, `KB`, the stand's feet, the hand, the waist from its landmark, `REST_LEAN`, the stand's hip height, the crown, eye and
   hair pivot), and the walk sets' lengths scaled by `KB`, all keeping the reference's numbers bit for bit.
3. **Retargeting in `FigureActionPlayer`**: port `retargetMap`, `retargetClip` and `keepContacts` from `lab/rig.js` rule for rule,
   with goldens from `tools/figure-rig/export_clip_poses.js` run on a test body.
4. **The walk presets** `middle`, `older`, `child` in `WalkGait` (the fixtures' `walks` will carry them when regenerated; the tests
   compare A, B and C only).
5. **Which body to show** is Roger's decision: the spec's body state (the lab's 体型 axis, health-driven) could pick a drawn age,
   or the age could stay the user's own. Ask before wiring it.

## Known limits

- The pivot matcher expects the first PSD's pose (dots matched by least total distance to her places, scaled to the new figure's
  box). A body drawn in a very different pose needs a `landmarks.json` beside the PNGs instead.
- The head's axis is assumed drawn as on the reference (no pivot gives it); the stance's knee bend and lean come from the drawing
  and `character.json` `stand`.
- Hand targets in ground or root space scale with the legs; a body whose arms are relatively shorter reaches full stretch there (a
  lint warning on the child: `crouch_tie_shoe`, `hands_on_knees`, `pick_up`).
- `stand_up` on the elder: its near-hand target has no `fold`, and the elbow's solution flips while that target fades out (a 6 px
  wrist jump, a lint warning). Adding `fold` to the clip fixes it on every body (the clips belong to the feet lane this round).
- The follow-through springs respond to accelerations, which do not scale with the body (an arm's bow, the hair, the scarf).
- The editor edits clips on the reference body (the clips' units); its 人物 picker shows the chosen body in 「场景预览」 and 「状态机」.
- `tools/motion/render.js` loads its own art: pass `loadArt({ src: 'data', character })` there for the motion tools' GIFs on a body
  (the compose lane's file; `context.js` already takes `lab({ character })`).
