# Figure parts v2: the parts specification

> **Step 2 of the illustrator brief**, following step 1 ([`step1-pencil-parts.html`](step1-pencil-parts.html), pencil parts,
> October 2026). The illustrator's version, in Chinese, is [`step2-parts-v2.html`](step2-parts-v2.html); this file is its
> technical counterpart for the team. The evidence images are in [`parts-v2/`](parts-v2/). Research and preparation only: no app,
> widget or Swift code changes; the delivery it asks for has not been commissioned yet (Roger sends the brief).

## 1. Context

- **The art.** The illustrator (Roger's classmate; Procreate on iPad) delivered a first layered PSD of the figure: a young person in
  a yellow sweater, red scarf and brown trousers, with a face, no hat and no backpack, side view, walking right; all hand-made, never
  AI (D-UI-2, D-UI-13). It was cut at the joints into 20 parts: `examples/character-parts-lab/art/*.png`, `parts.json` (boxes in
  PSD pixels, canvas 2571 × 1668, figure 1,168 px from sole to crown) and `landmarks.json` (joints measured by hand). Step 1 asked
  for a hat, a backpack and no face; D-UI-13 replaced that with her painting, so this step builds on what she actually drew.
- **The rig.** `examples/character-parts-lab/lab/rig.js` moves the parts: rigid parts, mesh bending at the joints and curve bending
  along the limbs (flex 0.8). Roger chose the larger, natural walk (variant C in `walk-variants.json`).
- **What comes next.** Keyframed human actions: first sit down and stand up, scratch the head, stretch; later look around, yawn,
  drink, wave, read, rest; then older bodies (middle-aged, older with a cane) and other spirits. Roger's standard: "要自然传神"
  (natural and full of life). Clips are being defined on `claude/action-editor` (part-swap tracks; section 6).

## 2. What the first PSD can and cannot do

Measured with `examples/character-parts-lab/tools/parts_audit.py` (Pillow and NumPy) and posed with
`examples/character-parts-lab/tools/pose_extremes.js` (the lab's rig and WebGL renderer in Chromium). Commands in section 9.

### The three biggest problems

1. **The far limbs are drawn much shorter than the near ones.** Joint to joint: far thigh 198 px against 272 (−27 %), far shin 228
   against 216, far leg 427 against 488 (−12.5 %); far upper arm 155 against 201, far forearm 152 against 217, far arm 307 against
   419 (−27 %). The rig scales the thighs to one length (near × 0.88, far × 1.21, visibly stretched), cannot do the same for the arms
   (each arm keeps its own length, so with both arms overhead the far hand stops 105 px, 9 % of body height, below the near one),
   and has to move the far shoulder about 67 px to sit next to the near one (`shoulderLocal`, round 3). Evidence: `02-near-far-lengths.jpg`,
   `04-arms-up.jpg` ⑤, `00-pivots.jpg`.
2. **The torso is one part.** Every bend of the trunk is mesh bending of the whole sweater: the back curves like a banana when
   bending forward 45° or arching back 15°, the sweater turns as one rigid sack at seat-off, the hem cannot drape on the lap, and
   there is no seat (the thighs' tops come out from under the hem). Evidence: `03-sit-and-stand.jpg` ①②④⑤, `06-bend.jpg` ①②④.
3. **Raised arms and hands have no art.** Raising the near arm swings the sleeve's round top down onto the chest as a U-shaped
   mark; rigidly the shoulder closes only to 154° of flexion (overhead reach needs about 180°); there is one hand shape per side
   (relaxed) and one face (open eyes, smile), so no open hand for the stretch, no claw for the scratch, no fist, no blink or yawn.
   At 150° of elbow flexion the forearm folds onto the upper arm as two rounded tubes. Evidence: `04-arms-up.jpg` ①②,
   `05-hand-at-head.jpg` ①②③, `08-hands-face-now.jpg`.

Also measured: **11 of the 12 covered limb ends carry a dark contour** (the outline shows as a seam once the joint bends; step 1
already asked for none), the far thigh's top does not reach round the hip pivot (the pivot is outside the part), and **the areas
hidden in the drawn pose are painted** (good) but flat: 32 % of the torso (its back, under the near arm) and 56 % of the far thigh are
hidden in the drawing and become large visible areas in every new pose (`07-hidden-areas.jpg`, tinted pink).

### Coat painted under the arm (14 November 2026)

The child's coat (`torso`, or `chest` and `pelvis` in step 2) carries a darker wash on its front half, about the middle of its
height: the near arm's shadow, painted into the coat because in the drawing the arm hangs over it. The arm moves, so wherever it
leaves that place the shadow stays behind and reads as a stain: on the walk's back swing, in the run, and the whole time the figure
sits (resting, reading), where it lies in the open under the horizontal sleeve. Roger, 14 November 2026: the details that
particular actions bring out must be repaired or hidden.

Please paint the coat evenly under where the arm hangs, with no shadow in it. If you want the arm's shadow, paint it as its own
layer (`uarm_near.shadow`, a soft dark wash in the arm's own box, nothing else), and the rig draws it only while the arm is over the
coat. Until then the app ships interim art: your own torso with the shadow lifted out, deterministically, from your pixels only
(`tools/watercolor-art/fill_coat_shadow.py`, applied by `tools/watercolor-art/build_figure_parts.py`; marked `interim` in
`tools/watercolor-art/figure-parts.json`). Your `art/original/torso.png` is untouched. The older man's vest has a dark patch on the
lower trunk that was looked at and left (it reads as the vest's own mottled paint, present in standing frames too); tell us if it
too is an arm's shadow and should go the same way.

### Parts (PSD px)

"Past" is how far the part reaches past the joint at each end of its bone (for the hand, the bone continues the forearm by 96 px);
"width" is across the bone.

| Part | Size | Opaque px | Hidden in the drawing | Bone | Bone length | Past start / end | Width |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `hand_far` | 101 × 109 | 7,374 | 24 % | wristF → handF | 96 | 20 / 7 | 84 |
| `farm_far` | 166 × 191 | 17,363 | 30 % | elbowF → wristF | 152 | 33 / 19 | 97 |
| `uarm_far` | 121 × 238 | 18,569 | 58 % | shoulderF → elbowF | 155 | 44 / 45 | 96 |
| `shin_far` | 222 × 187 | 18,448 | 36 % | kneeF → ankleF | 228 | 26 / 11 | 99 |
| `thigh_far` | 201 × 250 | 33,439 | 56 % | hip → kneeF | 198 | 9 / 55 | 175 |
| `shoe_far` | 70 × 121 | 5,029 | 0 % | | | | |
| `shin_near` | 202 × 242 | 19,246 | 38 % | kneeN → ankleN | 216 | 43 / 13 | 102 |
| `thigh_near` | 270 × 342 | 50,105 | 32 % | hip → kneeN | 272 | 70 / 55 | 157 |
| `shoe_near` | 138 × 76 | 5,896 | 0 % | | | | |
| `neck` | 70 × 83 | 4,472 | 84 % | neckBase → headBase | 61 | 10 / 14 | 66 |
| `torso` | 257 × 516 | 95,515 | 32 % | hip → neckBase | 450 | 61 / 15 | 249 |
| `hand_near` | 93 × 127 | 7,823 | 16 % | wristN → handN | 96 | 18 / 13 | 83 |
| `uarm_near` | 224 × 250 | 27,923 | 39 % | shoulderN → elbowN | 201 | 55 / 48 | 110 |
| `farm_near` | 202 × 276 | 31,596 | 0 % | elbowN → wristN | 217 | 60 / 9 | 127 |
| `face` | 183 × 166 | 20,606 | 32 % | | | | |
| `features` | 65 × 120 | 1,327 | 48 % (the brow is under the hair) | | | | |
| `eye_hi` | 31 × 40 | 748 | 0 % | | | | |
| `hair` | 239 × 224 | 27,954 | 0 % | | | | |
| `scarf_tail` | 326 × 224 | 26,690 | 9 % | | | | |
| `scarf_collar` | 190 × 123 | 14,519 | 0 % | | | | |

The far side is painted about one shade darker than the near side (mean luminance: thigh 59 against 92, upper arm 175 against 203,
shoe 70 against 84); the light comes from above. v2 keeps both.

### Joints

Half width: the limb's half width at the pivot (the radius of the joint disc a round end should fill). Disc cover: the share of
that disc the covered part fills. Rigid range: the anatomical range (flexion positive; the drawn angle plus the turn) over which the
two parts, turned rigidly about the pivot, leave at most 3 % of the disc uncovered ("full" = the whole turn). Needed: typical adult
ranges for the first actions (sitting and the sit-to-stand peak for hip, knee and ankle; overhead reach for the shoulder; a hand on
the back of the head for the elbow).

| Joint | Parent / child | On top | Half width | Covered end: disc cover, contour | Rigid range | Needed |
| --- | --- | --- | --- | --- | --- | --- |
| hip, near | torso / thigh_near | torso | 72 | 0.94, yes | −92 … 140° | −15 … 110° |
| hip, far | torso / thigh_far | torso | 44 | 0.36 (pivot outside the thigh), no | full | −15 … 110° |
| knee, near | thigh_near / shin_near | thigh | 34 | 0.98, yes | full | 0 … 110° |
| knee, far | thigh_far / shin_far | thigh | 29 | 0.91, yes | full | 0 … 110° |
| ankle, near | shin_near / shoe_near | shoe | 11 | 1.00, yes | full | −30 … 20° |
| ankle, far | shin_far / shoe_far | shoe | 11 | 1.00, yes | full | −30 … 20° |
| shoulder, near | torso / uarm_near | upper arm | 41 | (the torso is under) | −206 … **154°** | −40 … 180° |
| shoulder, far | torso / uarm_far | torso | 34 | 0.96, yes | full | −40 … 180° |
| elbow, near | uarm_near / farm_near | forearm | 45 | 1.00, yes | full | 0 … 145° |
| elbow, far | uarm_far / farm_far | upper arm | 36 | 0.95, yes | full | 0 … 145° |
| wrist, near | farm_near / hand_near | forearm | 24 | 0.87, yes | −100 … 67° | −50 … 50° |
| wrist, far | farm_far / hand_far | forearm | 23 | 0.95, yes | full | −50 … 50° |
| neck base | torso / neck | torso | 20 | 0.74, yes | −53 … 73° | −30 … 40° |

So rigidly the joints close well except the shoulder; the problems at the knee and elbow are what shows, not gaps: the contour on
the covered end, the long oval ends (the thigh reaches 55 px past the knee against a 34 px half width), and the rubbery curve bending
at large angles. Round ends centred on the pivot let the rig use less mesh bending there.

### Evidence images (`docs/ui-artist/parts-v2/`, 0.6 MB in all)

| Image | Shows |
| --- | --- |
| `00-pivots.jpg` | The 15 pivots to mark, numbered as in the brief; red: where the far shoulder, elbow, wrist, knee and ankle move with the near limbs' lengths; green: the new waist. |
| `01-parts-pivots.jpg` | The limb parts one by one with their pivots and joint discs; ① the far thigh's top, ② covered ends with a contour. |
| `02-near-far-lengths.jpg` | Near and far leg (A) and arm (B), straightened joint on joint, with lengths. |
| `03-sit-and-stand.jpg` | Seated with thighs horizontal (hip 96°, knee 90°) and seat-off (trunk 37° forward, hip 122°, knee 104°). |
| `04-arms-up.jpg` | Both arms overhead (shoulder 176° / 168°, head up 18°); B with the hidden areas tinted. |
| `05-hand-at-head.jpg` | Scratching the head with the near hand (shoulder 179°, elbow 150°) and with the far hand. |
| `06-bend.jpg` | Bending forward (trunk 45°, spine 28°) and arching back (trunk −15°, spine −16°). |
| `07-hidden-areas.jpg` | The drawn pose and four new poses with the areas hidden in the drawing tinted pink. |
| `08-hands-face-now.jpg` | The one near hand, one far hand and one face there are today. |

The poses are set joint by joint for the evidence; they are not the actions' keyframes.

## 3. Delivery contract

- **Canvas and scale:** the first PSD's canvas, 2571 × 1668 px, the figure where it was, 1,168 px from sole to crown. DPI is
  irrelevant. The easiest route for the illustrator is to duplicate her Procreate file and edit it, which keeps every part aligned
  with `landmarks.json`.
- **Light and palette:** as the first PSD; far-side parts one shade darker.
- **Files:** Procreate → Actions → Share → PSD. If Procreate's layer limit is reached, several PSDs on the same canvas with the
  figure in the same place: `longroad-body.psd` (body parts and `pivots`), `longroad-hands.psd`, `longroad-face.psd`. Delivery in
  batches is expected (1A, then 1B; section 4).
- **Layer names:** `slot` or `slot.attachment`, lowercase ASCII, `[a-z][a-z0-9_]*` on each side of the dot. Unknown names, and any
  name with other characters (Procreate's default "图层 3"), are skipped, so sketches and references can stay in the file.
- **Groups:** a group named like a part is that part (its children, such as line, colour and shading layers, are composited);
  other groups are only folders.
- **Hidden layers count:** attachments of one slot are drawn in place on top of each other, so most will be hidden at export.
- **Pivots:** one layer `pivots` with a solid dot (about 12 px across, a colour distinct from its surroundings) on each pivot in
  `00-pivots.jpg`: 15 dots, 17 with the optional toe split. Attachments are drawn in place on their slot's pivot and need no dot.
- **Joint ends:** round, centred on the pivot, reaching past it by at least the amount below (about the limb's half width plus
  10 px); the covered end fills the whole joint disc and has no contour; the end on top follows the disc.

| Joint | Past the pivot, at least | Today (near / far) |
| --- | --- | --- |
| hip (thigh top) | 80 px | 70 / 9 |
| shoulder (upper arm top) | 60 px | 55 / 44 |
| waist (new: chest bottom, pelvis top) | 70 px | none |
| elbow (both parts) | 55 px | upper arm 48 / 45, forearm 60 / 33 |
| knee (both parts) | 45 px | thigh 55 / 55, shin 43 / 26 |
| wrist (hand into the cuff) | 35 px | 18 / 20 |
| neck (both ends) | 30 px | 10, 14 |
| ankle (sock into the shoe) | 25 px | 13 / 11 |

## 4. Slots, layers and attachments

Back to front, the order of the layers in Procreate from the bottom up and the rig's base draw order. "Slot" is the image's place
in the rig and the `FigurePart` raw value (`Sources/FigureRig/FigurePose.swift`); a slot with attachments shows one at a time,
chosen by the clip.

| Layer(s) | Slot → `FigurePart` | Attachments (default first) | Follows | Batch | Size (PSD px) | Change from v1 |
| --- | --- | --- | --- | --- | --- | --- |
| `hand_far.relaxed` `.open` `.fist` | `hand_far` → `.handFar` | relaxed, open, fist; P2 scratch, hold, palm_up | bone `hand1`, pivot ⑧ | 1B | about 101 × 109 | relaxed = the v1 hand |
| `farm_far` | `.forearmFar` | | `farm1`, ⑦→⑧ | 1A | 217 joint to joint | redrawn, +43 % |
| `uarm_far` | `.upperArmFar` | (P2 `raised`) | `uarm1`, ⑥→⑦ | 1A | 201 joint to joint | redrawn, +30 %, top at the shared shoulder |
| `shin_far` | `.shinFar` | | `shin1`, ⑬→⑭ | 1A | 216 joint to joint | redrawn |
| `thigh_far` | `.thighFar` | | `thigh1`, ⑩→⑬ | 1A | 272 joint to joint | redrawn, +37 %, top round the hip |
| `shoe_far` (`toe_far`) | `.shoeFar` (`.toeFar`, new) | | `foot1` (`toe1`) | fix (1C) | as v1 | optional split at the ball |
| `shin_near` | `.shinNear` | | `shin0` | fix | as v1 | ends, contour |
| `thigh_near` | `.thighNear` | | `thigh0` | fix | as v1 | top to 80 px, contour |
| `shoe_near` (`toe_near`) | `.shoeNear` (`.toeNear`, new) | | `foot0` (`toe0`) | fix (1C) | as v1 | optional split |
| `neck` | `.neck` | | `neck` | fix | as v1 | ends to 30 px |
| `skirt` | `.skirt` (new, 11 November 2026) | | `pelvis` above the hip; below it the thigh in front and the thigh behind, the hem hanging from the knees when seated | P3 | a long coat's or dress's part below the hips | optional: a body in a long coat or a dress (the grown-up; docs/handoffs/characters.md) |
| `pelvis` | `.pelvis` (new) | (P2 `seated`) | `pelvis`, ⑩ hip → ⑨ waist | 1A | about 260 × 360 | new: lower sweater, hem, trousers' seat |
| `chest` | `.chest` (new) | | `chest`, ⑨ waist → ② neck base | 1A | about 260 × 330 | new: upper sweater; replaces `torso` |
| `hand_near.relaxed` `.open` `.fist` `.scratch` `.hold` `.palm_up` | `hand_near` → `.handNear` | relaxed, open, fist, scratch, hold, palm_up | `hand0`, ⑤ | 1B | about 93 × 127 (open up to 120 × 150) | relaxed = the v1 hand |
| `uarm_near` | `.upperArmNear` | (P2 `raised`) | `uarm0` | fix | as v1 | top under the cap, no contour |
| `shoulder_near` | `.shoulderNear` (new) | | `cap0`, ③ | 1B | about 130 × 130 (radius 60 round ③) | new |
| `farm_near` | `.forearmNear` | | `farm0` | fix | as v1 | |
| `face` | `.face` | (1C `up`, `down`; P2 `turn`) | `head` | fix | as v1 | takes the brow from `features` |
| `eye.open` `.half` `.closed` `.up` `.smile` | `eye` → `.eye` (new) | open, half, closed, up, smile | `head` | 1B | about 30 × 50 | replaces `features` (eye) and `eye_hi` |
| `mouth.smile` `.yawn` `.content` | `mouth` → `.mouth` (new) | smile, yawn, content; P2 o, sip | `head` | 1B | about 35 × 15 (yawn 40 × 45) | replaces `features` (mouth) |
| `hair` | `.hair` | (1C `up`, `down`; P2 `turn`) | `head` | keep | as v1 | |
| `scarf_tail` | `.scarfTail` | blown; P2 hang | `tail0..2` | keep | as v1 | |
| `scarf_collar` | `.scarfCollar` | | `chest` | keep | as v1 | |
| `pivots` | (not a part) | | | 1A | dots | new |

Batches, in the order that matters: **1A** body (pelvis, chest, far limbs at full length, the fixes, pivots); **1B** hands,
shoulder cap, eyes and mouths; **1C** optional (the seated check and a seated reference drawing, head up and down, the toe split).
**P2** for the next actions: `cup`, `book.open` / `book.closed`, `hair_tuft_back`, `hair_tuft_front`, the other far hands,
`scarf_tail.hang`, `uarm_*.raised` (only if the cap is not enough), `pelvis.seated` (only if the seated check shows the hem
poking into the thighs), `face.turn` / `hair.turn` / `eye.turn` (a three-quarter look for looking around), `mouth.o`,
`mouth.sip`. **P3** later: middle-aged and older bodies (same slots, one file per body), `cane` (held in `hand_far.hold`, with a grip
dot), spirit faces such as `eye.tired` and `mouth.flat`.

Swift, when the art lands (not part of this change): `FigurePart` gains `pelvis`, `chest`, `shoulderNear = "shoulder_near"`,
`eye`, `mouth` (and `toeNear`, `toeFar`; P2 `cup`, `book`, `hairTuftBack`, `hairTuftFront`; P3 `cane`); `torso`, `features` and
`eyeHighlight` stay only for the v1 art. `PartPose` gains `attachment: String?` (nil = the slot's default), and the image for a
part is `<slot>.<attachment>` when the slot has attachments.

## 5. How the new parts plug into the rig

- **Landmarks:** `landmarks.json` keeps its keys; the far keys move to the marked dots, and v2 adds `waist` (and `ballN`, `ballF`
  with the toe split). The rig keeps its unit (240 px, `THIGH` = 1, `LEG` = 1.93) because `walk-variants.json` is in those units;
  with equal legs both thighs scale by the same 240 / 272 = 0.88, and the far thigh's 1.21 stretch disappears.
- **Pelvis and chest:** `pelvis` rigid on bone `pelvis` (hip → waist) and `chest` rigid on bone `chest` (waist → neck base),
  replacing the torso's mesh blend over ±0.45 units with a short blend across the overlap (about 0.12 units) to hide the seam.
  `PELVIS` and `CHEST` come from the `waist` landmark instead of the 0.47 split. The thighs stay under `pelvis`.
- **Far shoulder:** drop round 3's `shoulderLocal` override once the far shoulder is drawn at the shared point; the marked dot is
  the rest shoulder.
- **Shoulder cap:** new bone `cap0` at the near shoulder, turned by the chest's angle plus half the upper arm's angle against the
  chest (the gain is a tuning value; 0.5 to start); drawn between `uarm_near` and `farm_near`.
- **Hands, eyes, mouths:** attachments of one slot share the slot's bone (`hand0`, `hand1`, `head`); they are drawn in place, so
  the rest bone is the same for all of them and the mesh is built per image from its own box.
- **Toes:** `shoe_*` rigid on `foot*`, `toe_*` rigid on `toe*` (the bones exist for the shoe crease); the `ball*` landmark
  replaces the 0.75 foot-length estimate.
- **Draw order:** the base order is the layer table. Clips change it with a draw-order track: the near arm moves in front of the
  head when it is raised (overhead reach, scratching with the near hand); `hand_far` moves above `hair` for scratching with the far
  hand (`05-hand-at-head.jpg` B).
- **P2:** `cup` follows `hand0` under the hand's fingers; `book` follows `hand0`, with the far wrist reaching for a second grip
  point; hair tufts turn about their own root (two more dots) with a spring, so they follow the head late; `scarf_tail.hang`
  replaces the blown tail when seated or resting.

## 6. Clips: part swaps

`claude/action-editor` is defining the clip format with part-swap tracks; the names here are made to fit:

- A swap track is keyed by **slot**, the `FigurePart` raw value (`hand_near`, `eye`, `mouth`, `pelvis`), and its keys hold an
  **attachment** name, exactly the layer suffix (`scratch`, `half`). Step interpolation; `null` hides the slot (props).
- Every slot has a default attachment (`parts.json`, section 8); a clip that does not mention a slot leaves it at the default.
- Draw-order changes are a separate track of moves (a list of slots placed above a named slot), reset at the clip's end.

```json
{
  "clip": "scratch_head",
  "fps": 30,
  "attachments": {
    "hand_near": [{ "t": 0.0, "name": "relaxed" }, { "t": 0.40, "name": "scratch" }, { "t": 1.90, "name": "relaxed" }],
    "eye": [{ "t": 0.0, "name": "open" }, { "t": 1.00, "name": "half" }, { "t": 1.033, "name": "closed" }, { "t": 1.10, "name": "half" }, { "t": 1.133, "name": "open" }],
    "mouth": [{ "t": 0.0, "name": "smile" }]
  },
  "drawOrder": [{ "t": 0.25, "move": ["hand_near", "uarm_near", "shoulder_near", "farm_near"], "above": "hair" }, { "t": 2.1, "reset": true }]
}
```

A blink is open, half, closed, half, open over about four frames at 30 fps; a yawn holds `mouth.yawn` with `eye.closed`.

## 7. Validating a delivered PSD

1. **Canvas:** 2571 × 1668 (exactly twice that is accepted and halved). Same placement: unchanged parts (hair, scarf) match v1
   pixel for pixel or within a small difference.
2. **Names:** the extractor's `--check` lists missing layers for the batch, unknown ASCII names, duplicates and the skipped
   non-ASCII layers. Nothing required may be missing.
3. **Each image:** not empty; transparent background (no canvas-wide fill); no holes (no pixel with alpha under 0.5 that the
   outside cannot reach, beyond 4 px²).
4. **Pivots:** 15 dots (17 with toes), each within 40 px of its expected place (v1 landmarks; the moved ones where
   `parts_audit.pivots_v2` puts them; the waist anywhere between the elbow height and 100 px either side); the extractor writes a
   check image of the matches.
5. **Lengths:** far thigh, shin, upper arm and forearm within 3 % of the near ones, joint to joint.
6. **Joints:** `parts_audit.py measure` on the new art: every end past its pivot by the table's amount; covered ends fill at least
   97 % of their joint disc, with no contour (rim darkness 0.8 or more); the near shoulder's rigid range reaches 180° with the cap.
7. **Attachments:** each hand covers the wrist disc and stays inside the cuff's silhouette at rest (2 px tolerance); eyes and
   mouths lie inside the face; attachments of one slot match in colour.
8. **Render:** `pose_extremes.js` with the new art (and `--tex` with its hidden-area tint): the poses of `03`–`07` without seams,
   lines across joints or flat unpainted areas; then Roger's review of the rendered poses.
9. **Record:** commit the extracted art, the regenerated evidence and a short validation summary on the work branch.

## 8. Extractor changes (`examples/character-parts-lab/tools/extract_psd.py`)

- **By name, not index:** walk `psd.descendants()`, match `^([a-z][a-z0-9_]*)(\.([a-z][a-z0-9_]*))?$` against a slot table (slot,
  attachments, default, batch, required); composite a group whose name matches (`group.composite()`), descend into other groups;
  include hidden layers. Keep today's index mapping behind `--v1` so the first PSD still extracts (with its torso speck fix).
- **Canvas coordinates:** place each layer's pixels by its offset (`layer.left`, `layer.top`, or `layer.bbox`); `topil()` returns
  the layer's own box, not the canvas.
- **Outputs:** `art/<layer name>.png` (`hand_near.open.png`) and `parts.json` version 2: `{"version": 2, "canvas": [...],
  "images": {"hand_near.open": {"bbox": [...]}, "pelvis": {...}}, "slots": {"hand_near": {"default": "relaxed", "attachments":
  [...]}}}`; the rig, `build.py` and the Swift bundle read the image of a slot's current attachment.
- **Pivots:** connected components of the `pivots` layer → centroids → names by the nearest expected position (section 7, item 4);
  a missing or doubly matched name stops the extraction with the check image. Writes `landmarks.json` with the new keys.
- **Several files:** accept the body, hands and face PSDs together; same canvas required.
- **`--check`:** run section 7's items 1–5 and 7 without writing.

## 9. Reproducing the measures and the evidence

```sh
W=/tmp/parts-v2   # any scratch folder
python3 examples/character-parts-lab/tools/parts_audit.py measure $W        # tables above; $W/parts-audit.json, $W/tex-hidden/
node examples/character-parts-lab/tools/pose_extremes.js $W/poses           # the poses, mesh and rigid; poses.json
node examples/character-parts-lab/tools/pose_extremes.js $W/poses-hidden --tex $W/tex-hidden
python3 examples/character-parts-lab/tools/parts_audit.py figures $W        # docs/ui-artist/parts-v2/*.jpg
```

Python needs Pillow and NumPy; Node needs Playwright with Chromium (preinstalled in the cloud sessions). Build-time tools only.

## 10. Confirmed with Roger (30 October 2026: the recommendations stand)

The brief can go to the illustrator as it is; `step2-parts-v2.html` already follows these answers.

1. Which hand scratches the head: the near hand reads the action more strongly but covers the ear and hair (`05` A); the far hand
   keeps the face and head clear (`05` B). Recommendation: draw the claw for both (near in 1B, far in P2) and choose in the clip.
2. The shoulder cap first, the raised sleeves only if the cap is not enough. Recommendation: yes.
3. The far limbs redrawn in the drawn pose (same angles, new lengths) rather than a new neutral pose. Recommendation: the drawn
   pose, so she edits her own file.
