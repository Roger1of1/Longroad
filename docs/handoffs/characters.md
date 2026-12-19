# Characters: other ages and builds on the same rig

Written 30 October 2026 on `claude/character-rig` (from `claude/animation`); the app side ("Adding a figure to the app",
"For the app (Swift)") 10 November 2026; its status words, "Left for later" and "Known limits" checked against the code on 12
November 2026 (three bodies ship, the cane steps, the run and the ground seat on every body). For agents. Roger (the owner) asked on 30 October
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

If the layers are **not named** (a Procreate export: "图层 86", "从选区", "新建组", every layer the whole canvas) but each part is
still its own layer, it can be animated: map the layers by hand once, as for the older man ("An unnamed Procreate export",
below). If the drawing is **flat** (one layer, or parts painted together in one layer): it cannot be animated. The importer says so ("no layer is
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

## An unnamed Procreate export (the older man, 10 November 2026)

Roger delivered the illustrator's **older man** as a Procreate export: 2571 × 1668 as the contract asks, 35 layers, but none named
as a part and no `pivots` layer, every layer's box the whole canvas, and the figure in **his own pose** (stooped, mid-stride, the
near hand forward on a cane). Two files beside the PSD stand in for what the contract would have given; they are the whole
difference, so the middle-aged man needs only his own two files (he did: "The grown-up and his coat", below):

```sh
cd examples/character-parts-lab
# 1. Look at every layer (psd_read.py lists them; export each one's ink to a PNG and view them): what part is each?
/usr/bin/python3 -I tools/psd_read.py ~/Downloads/figure.psd
# 2. Write deliveries/<id>/layers.json (the layer map) and deliveries/<id>/landmarks.json (the skeleton), then check:
/usr/bin/python3 -I tools/extract_psd.py ~/Downloads/figure.psd --map deliveries/old/layers.json --landmarks deliveries/old/landmarks.json --check
# 3. Import, check, iterate on the landmarks until the check sheet is right (add --replace to import again)
/usr/bin/python3 tools/character.py add ~/Downloads/figure.psd --map deliveries/old/layers.json \
    --landmarks deliveries/old/landmarks.json --name old --title 老人 --age old --family first
/usr/bin/python3 tools/character.py check old
```

- **The layer map** (`deliveries/old/layers.json`, format `longroad-layer-map`): every pixel layer by its index in `psd_read.py`'s
  descendants order (groups counted, back to front), its name as a check (a map for another file, or a reordered one, is
  refused), and what it is: a slot or `slot.attachment` (`thigh_near`, `hand_near.relaxed`), the first PSD's `torso` (the stand-ins
  split it into chest and pelvis at the waist landmark), `cane` (a prop slot), `extra:<name>` (an image kept beside the parts,
  `characters/<id>/extras/`, not drawn: the breath's two puffs), `skip`, or `group` for a group. Layers mapped to one key are
  composited back to front (his torso is four layers: the sweater's lower part, its chest, the vest in grey and in colour). One
  layer holding two parts is `split` by clip boxes (his pupil and mouth are one layer: `eye.open` above y 592, `mouth.smile`
  below). `extract_psd.py` reads the map (`read_map`, `mapped_layers`); `character.py add --map` records it in character.json.
- **Near and far** come from the draw order: the layer painted over the other is the near one. His back thigh is painted over his
  front thigh, so his **near leg is the back leg** (pushing off, toe down) and the far leg is at heel strike; his front arm is
  painted over the torso and the back arm under it, so his **near arm is the front arm** (on the cane). That is the reference's
  gait at the other phase (the near arm swings with the far leg), so the walk and every clip play on him unchanged.
- **The landmarks** (`deliveries/old/landmarks.json`, PSD px, keys starting with `_` are comments): the 15 pivots and the heels,
  toes and eye, read off each part's ends and overlaps on a fine grid (each joint at the centre of the round ends two parts share),
  then moved a few pixels until `--check` names no joint end that stops short and no far limb shorter than the near one (all
  within 3 %). The crown, the hair's pivot, the tufts' roots and the scarf's tip are carried over by the importer. The `mouth` and
  the `brow` (15 November 2026: the middles of his painted mouth and brow; the reference's are in `art/landmarks.json`, the
  grown-up's in his) are set by hand: with both, a hand target in the head's space (a yawn, a brow wipe) lands on his own face,
  which is painted turned down about 18° from the head's axis (clips/FORMAT.md, "Characters and retargeting"). His three
  hidden 95 px circles (at the head, the shoulder and the front thigh, on a near-vertical line) are a balance guide, not joint
  marks: they sit on no joint. His foot is measured on the near shoe, the push-off one: its heel and toe sit on its sole.
- **His stand** (`character.json` `stand.hipHeight` 0.95, the knees a little bent): with the reference's 0.975 his longer legs
  (1.11 of the reference's) left a foot 2.7 px off the ground in the toe poses.

What the check sheet (`characters/old/check.jpg`) shows: the skeleton inside every limb at rest; standing, walking, sitting, arms
up, scratching, crouching, picking up and hands on knees all hold together, the near hand on the cane throughout. The importer's
report: 0 errors, 0 warnings; notes for the stand-ins (the hands' other shapes, the eye's half, closed, up and smile, the yawn
and content mouths are copies of the one drawn; the shoulder cap is cut from the upper arm and the chest). Lints: every clip and
pose plays on him with no error of his own (25 clips, 133 poses).

**What to ask the illustrator next time** (the middle-aged man, and any repaint): name the layers as the contract says and add a
`pivots` layer (that removes both files above); keep each part in its own layer (the pupil and the mouth were one); paint the
eye half-closed and closed (until then he does not blink: the stand-ins are copies), the yawn and content mouths and the far
hand open and as a fist; keep both shoes the same length (his far shoe's sole is 151 px, the near one's 130); say whether the
hidden long scarf tail is his (mapped `skip`: her picture has none; `scarf_tail.blown` in the map draws it); a dot at the cane's
tip in the `pivots` layer would replace `holds.tip`.

## The grown-up and his coat (11 November 2026)

Roger delivered the illustrator's next file (`figure.psd`, not committed): 2571 × 1668, 97 layers, unnamed, with a **Display P3**
colour profile. The visible layers are **the grown-up** (Roger: 中年), imported as `middle` (大人, age `middle`, family `first`,
the `middle` walk, tempo 1.05): standing upright in a side view, the feet together, a long yellow coat with a belt reaching below
the knees, a red scarf with a long tail. His two files are `deliveries/middle/layers.json` and `deliveries/middle/landmarks.json`:

```sh
cd examples/character-parts-lab
/usr/bin/python3 tools/character.py add ~/Downloads/figure.psd --map deliveries/middle/layers.json \
    --landmarks deliveries/middle/landmarks.json --name middle --title 大人 --age middle --family first
/usr/bin/python3 tools/character.py check middle
```

What else the file holds (all mapped `skip`): the hidden group `男生`, which is **the first PSD's painting itself**, not a repaint
(the same 20 layers at the same places, every layer's alpha identical; only the two scarf layers sit under the head's group
instead of over it, and the colours are stored as Display P3 numbers: converted to sRGB they match `art/` within one level), so the
reference is unchanged; a girl figure (`女生`) that Roger chose not to import; an earlier painting of the young man; a close-up
of him shading his eyes; pencil sketches, among them the grown-up walking in his coat (layer 88, the pose to paint next); and
reference pictures.

- **Colour.** `psd_read.py` now reads the file's profile name (`Psd.icc_name`) and `extract_psd.py` converts a Display P3 file's
  colours to sRGB (`p3_to_srgb`), as the first PSD's parts and the app's PNGs are. The older man was imported before this: his
  images hold P3 numbers read as sRGB, a few levels duller than she painted them (3 to 7 levels on average). Importing him again
  (`character.py add … --replace`, his map and landmarks as above) fixes it; only colours change, not his geometry or goldens.
- **Near and far.** The darker leg (layers 63, 64, in the first PSD's far-thigh colour) is painted under the lighter one, a few
  px behind it: it is **her far leg**, used as painted. The two shoes are the same pixels (the far one hidden behind the near).
  **Only the near arm is painted**: the far arm is a stand-in (`make_standins.py`, marked `interim`): the near upper arm, forearm
  and hand moved to the far shoulder (8 px back, 6 down, where `landmarks.json` puts the far arm's pivots) and darkened by the
  first PSD's own far-over-near ratio for each part (upper arm about 0.86, forearm 0.89, hand about 1.0, as hers). The importer
  accepts a delivery without the far arm when the whole near arm is there (a note, not an error).
- **His skeleton** (`landmarks.json`): each joint at the middle of the overlap two parts share, the waist at the belt, the hip
  50 px below the top of his thighs' paint (under the coat). Two warnings stay, both his file's: joint ends shorter than the spec asks (the
  thighs' and the knees' ends are under the coat; the elbow's overlap is 93 px where the spec asks 140), and 7 px of holes in the
  scarf tail. **His stand** (`character.json` `stand`): `lean` [0, −3, 13], because he is drawn upright while the reference is
  drawn leaning 13° forward mid-stride, so the drawn-lean rule would stand him leaning back 13°; his pelvis takes the reference's
  stand angles and his chest and neck keep their drawn bends. `hipHeight` 0.95 (at 0.975 the far foot was 6 px over the ground in
  six toe poses). Measured: 1,478 px tall (1.26 of the reference), 7.0 heads tall; legs 1.36, torso 1.10, arms 1.36, head 1.02.
  Lints: 25 clips with no error of his own (4 warnings), 133 poses with no contact error.
- **The coat.** Layers 67, 68 and 69 (the coat to the hem, its upper part, the belt) are his `torso`. A torso that reaches below
  the knees is a long garment, and the stand-ins cut it at the hip line across the pelvis's axis: above it the chest and the
  pelvis (no seat; the pelvis fades out over 0.05 units into the same paint below), below it a new optional slot, **`skirt`**
  (with 0.1 units of paint above the line, under the pelvis). The slot (`lab/rig.js` `RIG_SLOTS` and `skirtMesh`; Swift
  `FigureSlot.skirt`, `SlotSkin.skirtBinding`, four blended bones in `FigureSkin`) is drawn after the legs and the neck, under the
  pelvis. Above the hip line it moves with the pelvis; below it the legs take over within a quarter of the thigh's length; across
  its width its front follows the thigh in front and its back the thigh behind (the two thighs' maps blended by how far one knee
  is ahead of the other, so they trade places smoothly where the legs pass; over 0.8 of the thigh's length since 26 November 2026,
  when 0.08 units made the coat shake: [the pitfall](figure-animation.md#pitfall-a-part-that-switches-what-it-follows-faster-than-a-frame-26-november-2026)); the hem below the knees turns to hang from the knees
  along the shins as the hip flexes past 40–80°, and the back turns to hang from the hip, unturned, as the hip flexes past
  45–105°. How it reads (`docs/specs/ui-mocks/characters/middle/`): walking, the coat opens into an A over each stride and closes
  as the legs pass, as her walking sketch draws it; seated, it lies on the lap, hangs from the knees and drapes over the seat
  behind; crouching or picking up, its back hangs from the hips to the heels; kicking and stepping, it follows the moving leg. The
  legs never show through it on the renders. Limits: at full stride the hem's front corner flares like a bell; the coat's front
  bends at the hip line, a soft corner; seated with no seat drawn (the DEBUG clip preview), the trousers show under the thighs
  between the hanging back and the hanging front; in a deep crouch a faint crease where the coat's back crosses its front.
- **A lab bug the goldens found on him.** The lab's player retargeted a playing clip a second time when it measured the clip's
  exit fade on a still (a clip with its feet named by stance is a new object, which the "already retargeted" set did not hold).
  With his legs 1.36 of the reference's the doubled scale made a 1-unit gap and a 0.58 s fade where the app's player (which never
  retargets twice) faded in 0.4 s; fixed in `lab/rig.js` (`startInstance`). The reference and the other bodies are unchanged (their
  gaps stayed under the threshold; their goldens are bit for bit as before).
- **In the app**: `figure-body-middle.json` (25,091 bytes) and 36 images `figure-part-middle-*.png` (206,710 bytes; about 56 KB of
  them stand-in copies), about 232 KB. The bundled catalog's first family now has a middle age: `resolve(family: "first", age:
  .middle)` is him. Release draws him on a grown-up's day (the daily age's phase 2 wired the choice of body the same day); any
  build draws him with `-DVFigureBody middle` (DEBUG).

**What to ask the illustrator** (for the grown-up, and any figure in a long coat or a dress):
1. **The far arm** as its own layers (upper arm, forearm, hand), even though mostly hidden: it shows in front of the coat in
   every walking step and in the far-hand actions (shading the eyes, the head scratch). Until then it is a darker copy of the near
   arm. Name them `uarm_far`, `farm_far`, `hand_far`.
2. **The coat's lower part as its own layer** (`skirt`: from just above the hips to the hem), and the upper coat (`torso`, or
   `chest` and `pelvis`) ending a little below the hip with its edge painted to lie over it. Better still, the skirt's front and
   back panels as two layers (`skirt_front`, `skirt_back`): the rig already moves the front with the thigh in front and the back
   with the thigh behind, and two panels would let the front overlap the back with her own edge instead of one sheet stretching.
3. **A walking pose like the first figure's** (near leg at heel strike, far leg pushing off, near arm back; her sketch in layer 88
   is that pose in the coat): the rig fits a figure drawn standing, but the coat's look in a stride is then the rig's, not hers.
4. **Named layers and a `pivots` layer** (the contract above): that removes both his hand-made files.
5. **The far shoe a little darker** than the near one, as she painted the far leg; the eye **half-closed and closed** (he cannot
   blink yet) and the yawn and content **mouths**; the near hand **open, as a fist, scratching, holding and palm up**; the pupil and
   the mouth in **separate layers** (one layer here, split by boxes).
6. **Joint ends** long enough past the elbow (about 70 px each way at his size) and round at the knee and the hip, even under the
   coat: a sleeve whose elbow bends far (the stretch, waving) shows its cut ends.
7. Say whether the hidden `男生` group in her file is meant as a repaint (it is the first PSD's painting, unchanged) and export
   **in sRGB** if Procreate offers it (the importer converts Display P3 either way).
## Props held: the cane (version 2, a step of its own) and the still far arm

Since 11 November 2026 (Roger, of the older man's walk: "老人背后的那个手不用动，前面那个手应该提起拐杖去走", the back hand need not
move, the front hand should lift the cane and walk with it) the older man's cane steps and his far arm keeps still. Both are data in
`character.json`, carried into the app's body table by `gen_art.py` (`arms`, `holds.plant`); version 1 (below) stays as the arm's
fallback and as the rule for a body whose `holds` has no `plant`.

```json
"arms": { "far": "still" },
"holds": { "hand": "near", "prop": "cane", "tip": [1126, 1521], "pose": { … version 1 … },
           "plant": { "with": "far", "stance": 0.45, "ahead": 60, "lift": 34, "tilt": [14, -8],
                      "stand": { "ahead": 200, "tilt": 8 } } }
```

- **The gait** (`plant.with`, `stance`): the cane moves with the leg opposite its hand, the far leg, and lands with that foot's heel
  strike: the two-point cane gait clinicians teach (the cane in the hand opposite the weaker leg, the two advancing and landing
  together), and the arm's own pattern in any walk (the near arm swings forward with the far leg), so from the side the arm works
  as it would swing. It stands for 45 % of the cycle from its landing (the far foot stands 63 %): the cane lifts a little before
  that foot's toe-off, so a stooped man's cane spends most of the cycle under him or ahead of him rather than trailing behind
  (with 63 % it ended about 220 px behind the shoulder). One step per stride, about 0.6 s planted and 0.6 s in the air on Home's
  older walk.
- **The tip** (`lab/rig.js` `plantPlan`, Swift `RigSkeleton.plantPlan`): planted, it is a point of the ground, `hipX − D·p` plus
  `ahead` (PSD px ahead of the hip in the stance's middle) and half the stance's travel, constant while it stands, so it moves with
  Home's in-place ground exactly as a planted foot does and never slides. In the swing it goes one stride forward (`D`, the quintic
  ease: no speed at either end) in an arc `lift` px high in the middle (the feet's bump). The lean (`tilt`, degrees, + forward: the
  tip ahead of the hand) runs from 14° at the landing to −8° at the lift while it stands, and back in the swing at the same rate at
  both ends (a Hermite), so the cane turns over its tip as the body passes. Standing (`stand`), it stays 200 px ahead of the stand's
  root (not its swaying hip) at 8°, as the drawing leans it; the breath and the sway move the body, not the tip.
- **The arm** (`plantArm`): the grip (the drawn wrist on the cane) is where the lean puts it over the tip; the near arm reaches it
  by two-bone IK from the shoulder, the elbow on the side it is drawn (back), its reach softened from 0.96 of the arm (`PLANT_REACH`)
  so it never snaps straight; the hand and the cane turn together to the lean (the cane slot is rigid on the hand). Where the grip at
  the plan's lean would be further than 0.91 of the arm, the lean eases towards the cane in line with the shoulder (`PLANT_SOFT`,
  by e² / (e² + k²): no jump), and a shoulder further from the tip than the cane and the arm together lifts the tip a little. On the
  walk the elbow bends 25–82°, the wrist turns 15–52° against the forearm (the rig's limits are 155° and ±90°), the grip stays 0.76–
  0.98 of the arm from the shoulder (`node tools/character_check.js holds old` prints these for the stand, the walk, a start and a
  stop on level ground and 5°, every body row's stride).
- **Stops and starts** (the player's `plantNow`, Swift `FigureActionPlayer.plantNow`): the walk's plan and the stand's are blended
  by the walk's weight, as the locomotion's channels are, and the tip lifted over the way between them (up to the step's lift, the
  more the further apart: `4w(1 − w) · lift · dx² / (dx² + lift²)`), so the cane takes one small step to its standing spot instead
  of sliding. A clip that moves the root (the step clips) takes the stand's spot along by the share it owns the root.
- **Clips**: the hold still overrides every clip's near arm, its IK targets and its hand swaps while the hips are high. On the
  ground seat he keeps the stick (since the merge of `claude/product-v3` into the work branch, 17 November 2026; built there on 14
  November, Roger: "这个姿势还是穿透模型了 ... 目前这个还是像木偶一样"; `SeatedCane.swift`, `RigSkeleton.plantSeated`, `seatTipX`,
  `LabJoints.cane`; the lab's `plantSeated`, `seatTipX`): in the lowering the tip is set down just beyond the toes of the foremost
  foot in the beat before the hips go back (by the weight of the clips' hip target on the ground, lifted in a small arc, never
  slid) and stays pinned there until he stands; the stick's top turns round the tip from the hand to the line over his near
  shoulder by the time the hips are half way down, so it never crosses his face; the hand keeps the stick the whole way, sliding
  down the shaft towards the knee as he sinks (never above the middle of his chest) and up again as he rises. Seated, the shaft
  rests on the shoulder and what is left of it runs on behind the neck, under the collar and the head; the near arm is the clips'
  where they bring that hand to the chest (the book) or to the face (the seated yawn, since the same merge: the stick stays on
  the shoulder while the hand is at the mouth), the stick staying where it is. Before: from 11 November 2026 (SceneRendering
  3.19.0) sitting put the cane down, laid behind the hips; lane E1 of the action pruning (15 November 2026: `propShares`,
  `carryPlan`, `releaseProp`, `LabJoints.caneAt`) replaced the jumping hand-over of that laying-down by one keyed to the hips'
  height. Both are gone with the merge (Roger, 16-17 November 2026: product v3's way into and out of the seat and its stick win);
  E1's other half, a covered clip's IK target giving way while the new clip's own lets go (`FigureActionPlayer.coverTargets`), is
  kept.
- **The still far arm** (`arms.far`: `still`, default `swing`; `stillArm`, Swift `RigSkeleton.stillArm`): in the walk and the stand
  the far arm keeps its drawn pose against the chest, the hand behind his back, turned only as the chest turns (the breath's small
  movement shows), with no swing, follow-through or bow. The player retargets every clip against this stand (`retargetMap`'s
  offsets: the still stand's far arm minus the reference's), so the standing hold (`idle_breathe`) keeps the hand behind the back
  and a clip moves the far arm from there; the clips that use the far hand on purpose still play and reach where they reach on
  the reference: the head scratch, shading the eyes (both on the older standing table), the yawn and wiping the brow (on no table
  since the seats got their own, 3.19.0), by their hand targets.
- **What still looks wrong** (none of these is on his tables): `wave` keeps the near hand on the cane instead of doing what the
  clip's hand does; `pick_up`, `crouch_tie_shoe` and the stone seat's chain take the hips below 2.05 units without sitting on the
  ground, so the hand lets go and the cane stops part of the way to its laid place, lifted (it hung part of the way before 15
  November 2026 too), and `hands_on_knees` (its hips at 1.99) loosens the hand on the cane by up to 1.6 px; a rock to sit on will
  want its own place for the cane; in `step_forward` and `step_back` the tip slides along with the step instead of stepping; `stretch` and
  `cheer` raise the far arm about 30° less high than the reference does (their arms have no targets, so they move from the hand
  behind the back). A clip that uses the near hand would need it to let go of the cane (a hand target that replaces the hold for a
  while, the cane leaning on the body or the ground).
- **Fixed on the way** (the lab only; the Swift player was right): a clip whose feet are named by stance (`footFront`, `footBack`)
  was retargeted twice when its exit measured its last still, so on another body the gap fade read that still with twice the body's
  offsets. Bit for bit no change on the reference and the test bodies; it showed on the older man once his far arm moved.

## Props held: the cane (version 1)

A body may hold a prop in its near hand, declared as data in `character.json`:

```json
"holds": { "hand": "near", "prop": "cane", "tip": [1126, 1521],
           "pose": { "stand": { "uarm": 2.81, "farm": -37.95, "hand": -11.4 }, "walk": { "uarm": 7.12, "farm": -33.63, "hand": -7.09 } } }
```

- `prop` is a prop slot the body has art for (`cane`: a rig v2 slot, optional, drawn just behind the near hand and **rigid on the
  hand's bone**, as the cup and the book are); `tip` is its tip in the drawing (PSD px).
- **The rule** (`lab/rig.js` `holdArm`, Swift `RigSkeleton.holdArm`): while a body holds a prop, its near arm does not swing and
  does not follow a clip's near-arm channels, IK targets or hand swaps: it keeps one pose against the chest, the drawn upper arm,
  forearm and hand (with the prop) each turned by the pose's angle, as the chest turns from the drawing. The walk uses the walk's
  pose, the stand and every clip the stand's (the player blends them by its walk share). When the tip would go under the ground
  (seated, crouching: the shoulder is lower), the hand with the prop turns forward about the wrist until the tip is on the ground,
  ahead of the hand; it never goes through the ground.
- **The poses are calibrated** by `node tools/character_check.js holds <id> --write`: at the still stand the prop is upright as
  drawn, its tip on the ground as far ahead of the shoulder as in the drawing, the wrist above it and the elbow bent as the drawn
  arm bends (a two-bone solution); then the whole arm turned about the shoulder so the tip touches the ground at **the lowest point
  of the body's bob**, over twelve seconds of the breathing stand (the stand's pose) and six of the walk (the walk's), and is clear
  of it elsewhere. On him: walking, the tip rises 0–44 px over each step and touches at the bottom of the bob; standing, 0–16 px over
  the breath.
- Where it runs: the lab's walk and stand (`solve`), the player's final pose (`compose`) and its stills (`evalStatic`); in Swift
  `WalkSolver.step`, `FigureActionPlayer.compose`, `FigureActionPlayer.still`; `FigureBody` reads `holds` from the body's table
  (gen_art.py copies it) and refuses one that is not in the near hand or names a prop slot without its image. The reference and
  every body without `holds` are bit for bit as before (their goldens unchanged).
- An older body's standing table (`FigureActionTriggers.older`, `FigurePostureTriggers.forAge`): calmer picks, every 4–10 s, from
  a look around, a shift of the weight, a deep breath, a look up, a nod, a head scratch and shading the eyes with the far hand, a
  shrug; without the pebble kick and the stretch (a stretch swings the cane off the ground with the chest), and a deep breath at a
  focus session's end. Resting keeps its table (all its picks suit him). The walk's own stretch at a session's end is unchanged.

**The planted cane** this section once sketched for a later lane is version 2, above. Still open: the lints' foot rules for the tip
(`tools/test_characters.js` holds them for the walk and the stand: no sliding, never under the ground), and a near hand that lets go
of the cane for a clip.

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
  toes, props and hair tufts, and `skirt` (a long coat's or a dress's part below the hips, which follows both legs: "The grown-up
  and his coat"). A group named like a part is that part (its line, colour and shading layers are composited, Multiply
  and clipping masks included); other names are skipped, so sketches can stay in the file.
- **Props** (`cane`, `cup`, `book`) each in its own layer, named as the slot; a body that holds one gets `holds` in
  character.json (above).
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
Home; since 11 November every build draws a shipping body on its age's days (item 5 below). From a delivered PSD (the middle-aged man, `middle`) to the app drawing him, from the repository's root:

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
in every build once committed, and Release draws him on his age's days (the choice of body is wired: item 5 below). A TEST-ONLY body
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
   every widget's (`WidgetStoreAccess.figureBody`, `LayeredSceneView`), the Lock Screen's included. The seam, pure and tested:
   `FigureBodyCatalog.resolve(family: String, age: FigureAge) -> FigureBodyCatalog.Entry` (the family's body at that age, else its
   nearest painted age on the scale child < young < middle < old, the younger of two as near, else the reference), with
   `SceneFigureBody.resolved(family:age:catalog:) -> SceneFigureBody?` and `.environment(\.sceneFigureBody, …)` on Home's picture
   beside the DEBUG override (`HomePicture`). A new body therefore shows on its days as soon as it is in `figure-bodies.json`.
   Painted so far in the first family (11 November 2026): the reference (young, Roger's 小孩), the grown-up (`middle`, 大人) and the
   older man (`old`, 老人), one for each level of the day's age; in the bundled catalog `child` and `young` resolve to the
   reference, `middle` to the grown-up, `old` to the older man. DEBUG adds the TEST-ONLY bodies of `App/Debug/FigureBodies` to the
   catalog (`SceneFigureBody.resolved(family:level:includingBodiesIn:)`), so the child level draws `test_child` in DEBUG; the shipped
   older man comes first at `old`, so the UI-test scenario `homeOldTimer` draws him with his cane; `-DVFigureBody <id>` still wins
   over the day's age. The family picker is not built (one family painted); it writes `AppPreferences.figureFamily`, the one seam:
   the person would pick the figure's family (sex and look: onboarding, then Settings; the default from Health's biological sex).

Left for later (also "Known limits"; "What's left" as of 11 November 2026): the onboarding example keeps the reference (its
sample has no age); the widgets draw the day's body but keep the reference's bounds for their tap target and the sketch's mask
(a sketch is always the reference); the family picker; the child's-day moment (design note §8 item 3); a body drawn in the first PSD's 20 parts (not in step 2 slots) is not read; the Metal path; the strip
budget's thresholds are the reference's; `family` is not an option of `character.py add` yet (edit character.json). Done since:
the reading book on every body (3.19.0: reading sits on the ground and the far hand holds the book, after the body's torso
slot).

Previews of the two TEST-ONLY bodies through the app's pose source (Linux, composed in Python as `WatercolorFigure` draws):
[`docs/specs/ui-mocks/characters/app/`](../specs/ui-mocks/characters/app/) (`walk`, `stand`, `rest`, `wave`, `sit`; an MP4 and a
contact sheet each, the reference beside them).

## Known limits

- The grown-up (11 November 2026): his far arm is a darker copy of the near one and he does not blink (no half or closed eye
  painted); the coat's limits are in "The grown-up and his coat" (a bell-like hem at full stride, a soft corner at the hip line,
  the trousers under the thighs when seated with no seat drawn). The skirt slot is drawn on `Canvas`; the Metal path draws the
  reference only, as for every other body.
- The older man (11 November 2026): the cane steps and plants (version 2, above); the clips that use the near hand keep it on the
  cane, a deep crouch hands the arm to version 1's quickly, and the step clips slide the tip (the list above). His eyes do not
  blink (no half or closed eye painted). The
  importer bundles the stand-ins that are copies (eye, mouth, hands: about 34 KB of his 235 KB) as images of their own.

- The pivot matcher expects the first PSD's pose (dots matched by least total distance to her places, scaled to the new figure's
  box). A body drawn in a very different pose needs a `landmarks.json` beside the PNGs instead.
- The head's axis is assumed drawn as on the reference (no pivot gives it); the stance's knee bend and lean come from the drawing
  and `character.json` `stand`.
- Hand targets in ground or root space scale with the legs; a body whose arms are relatively shorter reaches full stretch there (a
  lint warning on the child: `crouch_tie_shoe`, `hands_on_knees`, `pick_up`).
- `stand_up` on the elder: its near-hand target had no `fold`, and the elbow's solution flipped while that target faded out (a 6 px
  wrist jump, a lint warning). Fixed on `claude/rig-fixes` (31 October 2026): `fold: forward`, bit-identical on the reference.
- The follow-through springs respond to accelerations, which do not scale with the body (an arm's bow, the hair, the scarf).
- In the app: another body draws on `Canvas` only (the Metal path is the reference's), and only on the app screen's picture and
  the widgets (the onboarding example draws the reference); its drawn pose is its rest skeleton (no bundled posture draws it).
  Since 11 November 2026 Home and the widgets draw the day's body (the daily age's phase 2), and every body runs, sits on the
  ground and reads with the book (3.19.0).
- The editor edits clips on the reference body (the clips' units); its 人物 picker shows the chosen body in 「场景预览」 and 「状态机」.
- `tools/motion/render.js` loads its own art: pass `loadArt({ src: 'data', character })` there for the motion tools' GIFs on a body
  (the compose lane's file; `context.js` already takes `lab({ character })`).
