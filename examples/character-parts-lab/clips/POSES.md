# Poses: the pose maker and the catalogue

The figure's still poses, made from words or from a drawing and checked for a natural, physical silhouette. Roger's request
(30 October 2026): "把平台搭建好确保以后我给你不同年龄，姿态的画你都能套入到骨架并生成相应的姿势，姿势准备齐全，我一句话你就能操作那个平台生成"
(build the platform so that any drawing of a pose, for any age, goes onto the skeleton, the poses are complete, and one sentence makes a
pose). His taste: natural before striking ("要自然传神", [working-with-roger.md](../../../docs/working-with-roger.md), "Product taste").

Status: round 4, branch `claude/pose-maker`, 30 October 2026. Nothing here plays in the app; the poses feed the action editor's pose
panel (`lab/editor-poses.js`), the motion tools' `pose` operation (`lab/motion-tune.js`) and the motion library page.

| File | What |
| --- | --- |
| [`lab/pose-maker.js`](../lab/pose-maker.js) | The compiler (recipe → channels), the checks and the fitter (drawing points → channels). Pure and deterministic; Node and pages. |
| [`tools/pose.js`](../tools/pose.js) | The command line: `make`, `check`, `compile`, `sheet`, `list`, `grid`, `fit`, `overlay`, `save`, `landmarks`, `roundtrip`. |
| `tools/pose/` | Its helpers: the character's art and masks, the catalogue (`lab.js`), a PNG reader, the Chromium page that draws poses with her art. |
| `clips/pose-recipes/<family>.json` | **The catalogue's source**: one file per family, format `longroad-pose-recipes`. |
| [`clips/poses.json`](poses.json) | **Compiled** from the recipes by `node tools/pose.js compile`; format `longroad-poses`, as the editor reads it. Do not edit by hand. |
| [`lab/pose-fit.html`](../lab/pose-fit.html) → `build/pose-fit.html` | The annotation page: click the joints on a drawing, export the points, see the fit live. `python3 lab/build.py` builds it. |
| `tools/test_pose_maker.js` | The tests (`--page`, `--editor` for the Chromium checks). |
| [`docs/specs/ui-mocks/poses/`](../../../docs/specs/ui-mocks/poses/) | One contact sheet per family, and [`fit-example/`](../../../docs/specs/ui-mocks/poses/fit-example/): a drawing turned into a pose. |

The recipes live in `clips/pose-recipes/` (a folder), not in one `clips/pose-recipes.json`: four tools (`tools/clip_check.js`,
`tools/test_player.js`, `tools/editor_check.js`, `lab/build.py`) read every top-level `clips/*.json` as a clip and would fail on it.

## From one sentence

1. Read the sentence for the posture (站、坐、蹲、跪、躺、走), then the parts: the back, the head, each arm, the legs, the weight, the face.
   The [vocabulary](#vocabulary) maps Roger's words to recipe keys. Look for a catalogue pose to start from (`node tools/pose.js list`);
   `from` inherits it and the recipe changes only what the sentence changes.
2. Make it: `node tools/pose.js make --inline '{ "name": "...", "title": "中文", "from": "sit_chin_hand", "head": 10 }'` prints the report
   and writes `build/poses/<name>.png` (her art, `--skeleton` for the bones) and `<name>.pose.json`.
3. Read the report: errors must go (an unreachable hand, a joint past its limit, out of balance, under the ground, an arm over the face,
   an overhead arm that reads as broken); warnings are judgements. Then **look at the picture**: numbers do not judge "自然". Fix and
   repeat; two or three variants side by side (`sheet --names a,b,c`) when the words allow more than one reading.
4. Keep it: `node tools/pose.js save build/poses/<name>.pose.json --family <family> --title 中文 --tags a,b` adds the recipe to the family
   file and recompiles `clips/poses.json`. Redraw the family's sheet (`sheet --family <family>`) and show Roger.

Example: "坐在石头上，托着腮想事，头再低一点" →
`{ "name": "sit_think_low", "title": "低头托腮", "from": "sit_chin_hand", "head": { "look": -14 } }`.

## From a drawing

The drawing should be a side view facing right (a drawing facing left: mirror it, or use 左右翻转 on the annotation page).

1. `node tools/pose.js grid drawing.png` writes `build/poses/drawing-grid.png`: the drawing with its own pixel grid, labelled every 50 px
   (`--step`, `--major` to change). Read the joints off it with your eyes (an agent: the Read tool shows the picture).
   Or open `build/pose-fit.html`, click the joints and export the file.
2. Write the points, in the drawing's pixels (x right, y down), as `drawing.landmarks.json`:
   `{ "format": "longroad-pose-landmarks", "version": 1, "ground": 474, "points": { "head_top": [236, 138], "hip": [217, 385], ... } }`.
   Names: `head_top`, `chin`, `neck` (its base), and per side `_near` / `_far`: `shoulder`, `elbow`, `wrist`, `hand` (the fingertips),
   `knee`, `ankle`, `toe`; one `hip`. Optional: `waist` (mid-back, splits the lean between pelvis and chest), `heel_near`, `heel_far`.
   Mark **joint centres**, not the clothes' outline; leave out what you cannot see. `ground` is the image y of the ground line (else
   the lowest foot, knee or seat point is put on the ground).
3. `node tools/pose.js fit drawing.png drawing.landmarks.json --name n` fits and writes `build/poses/<n>.pose.json` and
   `<n>-overlay.png`: the drawing beside the fitted figure over it, the skeleton (near blue, far purple), the marked points joined to
   the model's. Read the report and the overlay; move a point that is off and fit again.
4. `node tools/pose.js save build/poses/<n>.pose.json --family <family> --title 中文` keeps it as a `fitted` entry (the channels, with the
   image and the points it came from). To make it composable, write it as a recipe instead (the fit tells which base and angles).

The example in [`fit-example/`](../../../docs/specs/ui-mocks/poses/fit-example/) is an agent doing exactly this on a drawing of a kneel:
`drawing-grid.png` → `drawing.landmarks.json` (read by eye) → `kneel_from_drawing-overlay.png`. The first reading marked the far knee on
the trouser's outline; the check said "below the ground: the shin by 29 px", and the second reading moved it to the joint. Read by eye,
the fit got the body within 1–8° and the hip's height within 2 px of the truth; the near elbow, hidden in the sleeve, was read 15–30°
off, which the overlay shows.

**A key pose with her shapes** (2 November 2026, `claude/keypose-fit`). When the drawing is the illustrator's sketch of an action's
strongest moment and changes the shape of her parts as well (a sleeve bunched at the elbow, a hand bent), `node tools/keypose.js fit`
fits the skeleton as above and then a small corrective deformation of those parts, which a clip keys as format version 5 `deform`
([FORMAT.md](FORMAT.md#deform-v5)). The annotation page also takes the ground line's two ends (it levels a photo) and outline hints
(点轮廓). The method, the numbers and what to ask her for: [the research note](../../../docs/research/2026-11-02-keypose-from-sketch.md).

**Proportions.** The fitter matches both the points and the bones' directions, so a drawing with other proportions (a child, an elder)
still gives the right joint angles on this figure. A drawing of a new character goes to the character lane first (its art and
landmarks in `characters/<id>/`), and `--character <id>` then fits on that body.

## Recipe format

A recipe is one JSON object; every key but `name` is optional. Distances are in the rig's units (1 = the thigh, the figure 4.87 tall),
angles in degrees; **near** is the side towards the viewer (the figure faces right), **far** the other.

| Key | Meaning |
| --- | --- |
| `name`, `title`, `tags`, `note` | `lower_snake_case`; a Chinese title; tags; a note for the next animator. |
| `from` | A catalogue pose to inherit: its keys, merged key by key with this recipe's (objects merge, anything else replaces). |
| `base` | The posture: a name, or `{ "type": ..., options }` ([Bases](#bases)). Default `stand`. |
| `spine` | The back's bend, + forward: a number, or `{ "bend", "round" }` (`round` 0 hinges at the hips, 1 rounds the upper back; default 0.5), or `straight`, `stoop`, `slump`, `lean_back`, `arch`, `hinge`. `pelvis`, `chest` add to one part. |
| `head` | A number (pitch, + chin down), `up`, `down`, `tilt`, a look (`ahead`, `up`, `sky`, `down`, `ground`, `feet`, `hands`), or `{ "pitch", "look", "follow" }`: `look` is a gaze elevation in degrees or a point `[x, y]`; `follow` how much of the back's bend the head takes (default 0.2: the gaze stays nearly level). |
| `shoulders` | A number (shrug, 0..1) or `{ "shrug", "forward" }` (forward −1..1: −1 draws them back). |
| `arms` | `{ "near", "far", "both" }`, each an [arm](#arms). Arms not given hang down. |
| `legs` | `{ "bend": knee degrees of the standing legs, "near": {...}, "far": {...} }`; a leg: `raise` (the thigh up, the foot off the ground) with `bend`, `foot`; `thigh` (posed), `x`, `dx`, `roll`, `lift` (a foot moved on the ground). |
| `toes` | Up on the toes: `true` (−24°) or the roll. |
| `weight` | −1 (back, on the heels) … +1 (forward, on the balls): where the centre of mass sits over the support. |
| `swaps`, `order` | Hands, eyes, mouth and draw order the pose is meant with (clips/FORMAT.md, "Part swaps"): `{ "hand_near": "open", "eye": "closed" }`, `"nearHandFront"`. A near arm raised high gets `nearArmFront` by itself. |
| `props`, `waits` | A prop the pose shows (`cane`, `book`, `box`, `sack`, `bag`) and the art it waits for: such poses are marked 等画 on the sheets. |
| `allow` | `face` (a hand over the face on purpose), `elbow_back`, `dynamic` (a moment of motion: out of balance by nature). |
| `lean` | `false`: do not bend the back further to reach a low target. |
| `slope` | Make the pose on a slope (degrees); the walk's own via `base.slope`. |

### Bases

| Base | Options (defaults) | What it does |
| --- | --- | --- |
| `stand` | `front` (`near`), `stance` (0.3), `toes` | The player's still stand: feet flat at its contacts; with no other key it is the stand exactly. |
| `step` | `stride` (0.7), `weight` (0.5, back → front), `front`, `bend` (20), `front_roll`, `back_roll` | One foot forward; the back heel lifts as the weight goes forward. |
| `walk` | `phase` (`contact`, `down`, `passing`, `up`, or 0..1), `slope` | A key pose of the chosen walk (variant C), sampled from the walk itself. |
| `seated` | `height` (0.75, the stone), `x` (−0.45), `depth`, `forward`, `feet` (`rest`, `under`, `forward`, `out`, `tucked`, `apart`) or `shins` | On a seat whose front edge is at `x` from the root: the hips on it, the feet by their shins' angle. A bench is about 1.0 high. |
| `ground` | `legs` (`knees_up`, `hug`, `out`, `one_up`, `loose`) | Sitting on the ground. |
| `crouch`, `squat` | `depth` (0.45 / 0.8), `heels` (`up` / `down`), `stance`, `posture` | Hips down over the feet; a crouch on the balls of the feet, a squat with the heels down. |
| `kneel` | `knee` (`far`), `lean` (8), `step` (0.62) | One knee down (toes tucked), the other foot ahead. |
| `kneel_both` | `sit`, `lean` | Both knees down; `sit` sits back towards the heels (as far as the knee's 155° allows). |
| `lie` | `on` (`back`, `front`), `knees` | Lying; the body settles onto the ground by its painted silhouette. Lying on the side cannot be drawn ([Coverage](#coverage)). |
| `pose` | `P` (channels), `pose` (a catalogue name), `posture`, `seat` | A captured or fitted pose, checked but not solved. |

### Arms

An arm is one of:

- **a preset** (a name or `{ "pose": name }`), the upper arm's angle against the world (from straight down, + forward; 180 straight up),
  the elbow's bend and the wrist; any of `raise`, `elbow`, `wrist` overrides it, and `frame: "body"` reads `raise` against the chest:
  `down`, `hang`, `relaxed`, `forward`, `reach_forward`, `up`, `high`, `out`, `swing_forward`, `swing_back`, `akimbo`, `fist_up`, `elbow_out`.
  Lying poses read every arm against the body.
- **a place on the body** (a name or `{ "on": name, "dx", "dy", "dir", "fold" }`): the palm goes there by the arm's IK: `knee`, `thigh`, `shin`
  (the hand's own side; `knee0`/`knee1` name one), `hip`, `lower_back`, `belly`, `pocket`, `chest`, `chin`, `mouth`, `cheek`, `eyes`,
  `forehead`, `head_top`, `head_back`, `neck_back`, `ear`, `hand_near`, `hand_far` (the other hand: hands clasped). `dx`, `dy` move it in the
  bone's frame (x forward of the bone, y along it), `dir` turns the hand, `fold` (`forward`, `back`) picks the elbow's side.
- **a point** `{ "at": [x, y], "space": "ground" | "seat" | "hip" | "feet" | "hand_near" | "hand_far", "rot", "fold", "reach" }`: the fingertips
  (`reach`: `tip`, `palm` or `wrist`) go there; `rot` is the hand's direction (from straight down, + forward).

A low target the arm cannot reach bends the back further, in the recipe's split, up to the spine's limits (`lean: false` stops it). A
hand that still misses is an error past 29 px, a warning under it, and only a note for a far hand that ends hidden behind the body: the far
arm is drawn foreshortened (1.28 units against the near arm's 1.74) until the illustrator's step 2 parts.

### Two examples

Arms crossed and waiting, the weight back (`stand_arms_crossed` in [`standing.json`](pose-recipes/standing.json)):

```json
{ "name": "stand_arms_crossed", "title": "抱着胳膊", "tags": ["stand", "arms", "waiting"],
  "spine": { "bend": -3 }, "head": -4, "weight": -0.35,
  "arms": { "near": { "raise": 18, "elbow": 120, "wrist": -6 }, "far": { "raise": 14, "elbow": 118, "wrist": -6 } } }
```

An elder on a bench with the near hand on a cane, the far hand on the thigh (`elder_sit_cane` in [`age.json`](pose-recipes/age.json)), waiting for the cane's art:

```json
{ "name": "elder_sit_cane", "title": "坐着拄拐", "base": { "type": "seated", "height": 0.9 },
  "spine": { "bend": 18, "round": 0.85 }, "head": { "follow": 0, "pitch": -2 },
  "arms": { "near": { "at": [0.34, 1.34], "space": "ground", "rot": 100, "reach": "palm" }, "far": { "raise": 32, "elbow": 8, "wrist": 14 } },
  "props": ["cane"], "waits": "the cane (illustrator, P3)" }
```

## What the solver does

On the character's own rig (`createRig(ART, …)`, so a recipe retargets to another body), in order: the base places the hips, the feet's
contacts and the seat; the spine, shoulders, head and preset arms are set in FK; then a loop places the hip (its height from the knee bend
and the legs' reach, its x by Newton steps until the **centre of mass** sits at its place over the support), solves the legs onto their
contacts (the rig's two-bone IK, knees forward), the gaze (the rig's look-at) and the hands (the rig's arm IK, elbow side by `fold`, wrist
kept within ±80°). Lying poses then settle onto the ground. The result is decomposed into channels as the editor stores a pose.

Checks (`pm.check(P, ctx)`, also run on captured and fitted poses):

- **Joint limits**: the rig's `JOINT_LIMITS`, the thighs checked against the pelvis (the hip joint, −40..160°) and the pelvis against the
  body's orientation (lying); since 31 October `rig.js` measures them the same way ([rig.js notes](#notes-on-rigjs)). An elbow folded
  back past −50° is allowed with the hand at the head (the drawn projection of an elbow raised out to the side, as in the scratch).
- **Balance**: the centre of mass (Dempster's segment masses) over the support: feet, knees, the seat or the buttocks, planted hands.
- **Contact**: with the masks (points inside each part's paint, carried through the skinned meshes) no painted point more than 17 px under
  the ground (a warning past 11 px; the drawn shoe already reaches 7 px under its contact line), the body on the seat.
- **Broken-looking arms** (Roger, 30 October): an extended arm more than 15° past vertical overhead with the wrist bent back is an error;
  past 25°, a warning.
- **The face**: the near arm drawn in front of the face over more than a quarter of the eyes and mouth is an error; a near hand drawn
  behind the head where it should pass in front, a warning.

## The catalogue

133 poses in nine families. Sheets: [`docs/specs/ui-mocks/poses/<family>.png`](../../../docs/specs/ui-mocks/poses/) (`node tools/pose.js
sheet`); 原有 marks a captured pose, 等画 one waiting for art, ✖ and ! errors and warnings (there are none of the first).

| Family | 中文 | Poses | Holds |
| --- | --- | --- | --- |
| `standing` | 站 | 23 | the stand (and with the far foot in front), relaxed, tired, alert, wide, proud, shy, cold, arms crossed, hands on hips (both, one), behind the back, clasped, in the pockets, weight on the back foot, waiting, on the toes, leaning forward to look, looking down, up and back, breathing in |
| `walking` | 走 | 13 | the chosen walk's contact, down, passing and up (and the far foot's contact), brisk, tired, hands behind; uphill and downhill (11°) at contact and passing; a held step |
| `sitting` | 坐 | 22 | on the stone: sit, upright, hands on knees, leaning back, elbows on knees, legs out, looking up and down, chin on hand, slumped, on the edge, feet tucked, legs crossed, reading (waits for the book); on a bench, leaning back; on a low stone; on the ground: hugging the knees, knees up, legs out, leaning back, one knee up |
| `crouching` | 蹲 · 跪 | 11 | crouch, squat (tying a shoe, resting), crouched looking at the ground, crouched resting; one knee down (either), both knees up, sitting back on the heels, tying a shoe on one knee, kneeling over a flower |
| `reaching` | 弯腰 · 够 · 捡 · 搬 | 14 | hands on knees, bending, reaching to the ground, picking up (bent, squatting), holding up a find, reaching up and forward, looking closely; carrying in front, on the shoulder, at the side, lifting a box (these four wait for props), pushing |
| `gestures` | 手势 | 16 | hand on the head, shading the eyes, pointing ahead, up and down, waving high and low, beckoning, hand on the chest, back of the neck, covering the mouth, thinking with the hand at the chin, listening, wiping the brow, nodding, shrugging |
| `emotions` | 情绪 | 12 | cheer, triumph, joy on the toes, laughing leaning back, slumped, sighing, a startled step back, gasping, nervous, relieved, annoyed, sad hugging the knees |
| `resting` | 休息 · 躺 | 11 | arms up (the stretch), stretching the back and forward, the yawn, breathing out, dozing seated and hugging the knees; lying on the back (flat, knees up, watching the clouds), on the front propped on the elbows |
| `age` | 年龄 | 11 | the elder's stooped stand, hands behind, hand on the sore back, looking up, a stooped step, on a bench, pushing up from it; with a cane standing, walking and seated (waiting for the cane, drawn as a dashed stand-in); a child's stand |

**The earlier 35 poses keep their names.** 28 are captured exactly as they were (`source: captured`). Seven come from recipes:
`stand` (reproduces the player's still stand exactly) and six whose captured versions failed the checks and were rebuilt:
`arms_up` and `cheer` (out of balance on the toes; arms_up's wrists bent back 26°: now over the balls of the feet, the near arm just past
vertical with the shoulders drawn back so it passes behind the face), `wipe_brow` (the near arm covered 48 % of the eyes: the hand now sits
above them), `reach_ground` and `squat_tie` (a hand 23–40 px under the ground, an ankle past 45°), `crouch` (an ankle past 45°).

Honest quality, from the sheets at full size:

- **Good** (reads at a glance, natural): the standing family, the walk's keys, the seated poses on the stone and bench, kneeling,
  reaching to the ground and picking up, the elder's poses, lying on the back, gestures with a clear silhouette (pointing, waving,
  beckoning, hand on chest, covering the mouth), slump, sigh, gasp, the startled step back.
- **Fair**: the deep squats and crouches (her long sweater bunches over the thighs, a heavy silhouette, as `crouch_tie_shoe` was);
  `stand_arms_crossed` and `stand_cold` (the forearms point at the viewer in life and are drawn folded up across the chest instead);
  `hand_neck_back` and `listen` look alike (a hand at the side of the head); `triumph` and `cheer` show the far fist mostly behind the
  head; `lie_front_chin` (propped on the elbows: the sweater lies flat); the carry poses without their props; `joy_toes` (quiet for joy).
- Hands and eyes are stand-ins until the step 2 parts (open, fist and pointing hands are copies of the relaxed hand).

## Coverage

What a side view of this art cannot show, and what the catalogue does instead:

| Wanted | Why not | Instead |
| --- | --- | --- |
| Lying on the side | The camera would see the front or the back of the body: the profile art has no such view. | Lying on the back or the front. |
| Hands behind the head, lying or standing | The elbows point at the viewer: the arm would be drawn foreshortened, which the parts cannot do. | `lie_back_clouds` (hands on the belly). |
| Arms crossed, hugging oneself | The forearms point at the viewer and cross in front of the chest. | Forearms folded up across the chest (`stand_arms_crossed`, `stand_cold`). |
| Arms out to the sides | The arm points at the viewer. | The `out` preset: a little forward and away, softened. |
| Head tilted towards a shoulder, a head shake, a look back | Rotations out of the picture's plane need a three-quarter head (LIBRARY.md). | `tilt`: the chin lifted, the neck forward; `look_back`: the shoulders' twist. |
| Cross-legged on the ground | The thighs point at the viewer. | Knees up, legs out, one knee up. |
| Thumbs up, a pointing finger, a fist | Hand art the illustrator has not drawn (step 2 attachments are copies). | `swaps` name the attachments; the pose waits for them. |
| A cane, a cup, a book, a box, a sack, a bag | No prop art yet (the cane is P3 of the brief). | `props` and `waits`; the sheets draw a dashed cane. |
| Near arm raised forward high (a V, reaching up with the near hand) | It covers the face in profile. | The near arm straight up and a little back, or the far arm raised. |

## Characters and retargeting

`createPoseMaker(ART, WALKS)` builds on that character's rig, so every length, place and contact is its own: a recipe says *what* (sit on a
stone, hand on the knee), not *where*. `--character <id>` loads `characters/<id>/art/` or `characters/<id>/` (`parts.json` and
`landmarks.json`, the lab's art format; `tools/pose/lab.js` `artDirOf`). Head places come from the character's `crown`, `chin`, `mouth`,
`eye`, `nose`, `brow`, `headBack`, `nape` landmarks when it has them, else the first figure's scaled to its head. A test compiles the
catalogue on a made-up body (legs 12 % shorter, a longer torso): 109 of 133 poses pass every check and 19 more fail only on a far hand's
reach (the far arm is foreshortened); without masks a far hand's miss cannot be judged hidden. Captured poses are channels and do not
retarget; recipes do.

## The fitter, measured

`node tools/pose.js roundtrip [--noise px] [--drop names]` draws every catalogue pose's points as a drawing would have them (150 px per
unit, the figure 731 px tall), fits them, and compares the joints (with the hips laid over each other; a drawing shows the body's shape,
not where the rig's root is):

| Points | Joints off (PSD px, mean / 90th percentile / worst) | Main angles off (mean / 90th percentile) | Hip height off |
| --- | --- | --- | --- |
| Exact | 1.9 / 5.0 / 29 | 0.9° / 2.1° | 0.6 px |
| 3 px noise | 8.1 / 10.4 / 28 | 2.6° / 3.9° | 2.9 px |
| 3 px noise, far arm hidden | 7.3 / 10.0 / 30 (the points shown) | 6.2° / 15.6° (the hidden arm included) | 1.9 px |
| 6 px noise, a far elbow and both hands' tips and a far toe hidden | 11.5 / 14.1 / 39 | 5.1° / 7.7° | 7.0 px |

The worst are the shrug (the shoulders' lift is not fitted) and poses with a hand folded close to the body. On the illustrator's own
drawing (her PSD's landmarks) the fit's rms is 24 PSD px on a figure 1,170 px tall, the scale within 1 % of hers: the rig draws both
shoulders at one point and the far limbs at their own lengths, so her far shoulder and far knee cannot be met exactly.

Method: Levenberg–Marquardt over the scale, the image position of the hip and 16 joint angles, within the joint limits (widened where
the drawing's projection goes past them), on the points' distances and the marked bones' directions, with priors for what a drawing
cannot show (the lean's split between pelvis and chest, the head's between neck and head, unmarked limbs hanging); several starts for an
elbow that is not marked. The ground is given, or found under the lowest foot, knee or seat point; the posture is read from the hips'
height, the knees and the thighs.

## Vocabulary

Roger's words, and the recipe keys to start from (then look and adjust; "一点" the small amount, "很/大一点" the large):

| Roger says | Recipe |
| --- | --- |
| 站着 / 坐着 / 坐地上 / 蹲下 / 深蹲 / 单膝跪 / 跪坐 / 躺着 / 趴着 / 迈一步 / 走路 | `base`: `stand`, `seated`, `ground`, `crouch`, `squat`, `kneel`, `{ kneel_both, sit }`, `{ lie, back }`, `{ lie, front }`, `step`, `{ walk, phase }` |
| 坐长椅 / 坐矮石头 / 坐高一点 | `seated` with `height` 1.0 / 0.5 / more |
| 弯腰 / 驼背 / 挺胸 / 往后仰 | `spine`: 30–60 (`round` 0.3) / `stoop` / −6 (`arch`) / −10..−16 |
| 抬头 / 低头 / 看天 / 看地上 / 看手里 / 往前看 | `head`: −12 / +15 / `{ look: "sky" }` / `{ look: "ground" }` / `{ look: "hands" }` / `{ look: "ahead" }` |
| 耸肩 / 肩膀放松 / 缩着 | `shoulders`: `{ shrug: 0.6 }` / `{ shrug: -0.4 }` / `{ shrug: 0.5, forward: 0.5 }` |
| 叉腰 / 背着手 / 手插兜 / 抱臂 / 双手举起 / 往前伸手 | arms `akimbo` / near `lower_back` + far `hand_near` / `pocket` / see `stand_arms_crossed` / `up` (near ≥ 180°) / `forward`, `reach_forward` |
| 手扶膝盖 / 托腮 / 捂嘴 / 手放胸口 / 摸头 / 摸后脖子 / 擦汗 / 手搭凉棚 / 侧耳听 | places `knee`, `chin`, `mouth` (far hand, `farHandFront`), `chest`, `head_top`, `neck_back`, `forehead`, `eyes` (far hand), `ear` |
| 指前面 / 指天 / 指地 / 挥手 / 招手 | presets: `forward` / `{ raise: 148 }` / `{ raise: 38 }` / `wave_high`, `wave_low` / `beckon` (from them) |
| 捡东西 / 够地上 / 够高处 / 搬 / 扛 / 提 | a point `{ at: [x, 0.03], space: "ground" }` (the back bends to reach) / `toes` + an arm up / the `reaching` family |
| 重心往前 / 往后 / 踮脚 | `weight` +0.5 / −0.4 / `toes: true` |
| 腿弯一点 / 抬一条腿 / 两脚分开 | `legs: { bend: 30 }` / `legs: { near: { raise: 60 } }` / `base: { type: "stand", stance: 0.5 }` |
| 老人 / 老一点 / 小孩 | `from: "elder_stand"` (stoop, knees bent, short stance, level gaze) / `child_stand` |
| 累 / 没精神 / 开心 / 害羞 / 生气 / 难过 | `from`: `slump`, `sigh`, `joy_toes`, `stand_shy`, `annoyed`, `sad_hug_knees`; eyes and hands by `swaps` |

## Notes on rig.js

For the rig lane (the first three were settled on `claude/rig-fixes`, 31 October 2026):

1. **World-frame limits: fixed.** `JOINT_LIMITS` had `thigh0/1.rot` in [−45, 125] and `pelvis.rot` in [−35, 70], both measured against
   the world, so `clip_check.js` warned on any lying or deeply seated pose although the hip was fine (13 of the 133 poses held as clips;
   lying on the back needs `pelvis.rot` −88, hugging the knees on the ground a thigh of 141°). Now a thigh's limit is the hip's, the
   thigh against the pelvis (−40..160, `rigJointAngle`), and the pelvis keeps only a range past lying flat (−100..100); the clip lint
   and `tools/motion/stats.js` read them so, and no catalogue pose trips them. `report.rigLint` still compares the raw channels (a
   false note on `lie_front_chin`); `rigLimits` should read `R.jointAngle` (the pose maker's lane).
2. **`createRig` starts on its 5° slope** (`state.slope` 1): a tool that calls `solve('standing')` without `setSlope(0)` gets the stand
   leaning 1.5° with its feet moved. `tools/rig_page.js` and the player's retarget map now set level ground; the default stays (the lab
   page opens on the gentle slope, and every fingerprint sets its slope).
3. **`armReach`'s `hand` option lands a point 0.2 past the wrist**, while the drawn hands reach 0.47 (near) and 0.44 (far) past it. That
   point is the palm, the right contact for a hand on a knee or the head (`sit_down`, the motion tools' `touch`); for fingertips on the
   ground a target wants to be about 0.27 higher. The lints now warn when the drawn fingers (`rig.consts.HAND_TIP`) go into the
   ground: `pick_up` (about 30 px painted) and `crouch_tie_shoe` (about 50 px). The pose maker places the wrist itself from the drawn
   hand's length.
4. **The far arm is 26 % shorter** than the near one (the drawn foreshortening), so the far hand cannot reach the far knee or thigh while
   seated upright; this goes away with the step 2 parts.
5. **Static poses on the toes** fall backwards unless the hip moves forward over the balls of the feet (the captured `arms_up` and `cheer`
   were 48–60 px out of balance); a clip passing through such a frame is fine, a held pose is not.

## Limits

- A drawing's elbow inside a sleeve, a knee under a long coat and the far side's joints are guesses; the overlay shows them, the fit
  cannot know better. The shoulders' lift and forward reach, the toes and the waist (without its point) are not fitted.
- The checks are 2-D: a hand in front of the body overlaps it by design; depth (which hand is in front) is the draw order's.
- Poses are still; timing is the clips' (FORMAT.md). A pose becomes a key of a clip through the editor's 姿势库 or `motion.js` `pose`.
- `clips/poses.json` is generated: edit the recipes, then `node tools/pose.js compile` (`--check` in the tests).
- The pictures are Linux Chromium (SwiftShader) renders.
