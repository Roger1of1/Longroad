# Generation log

Account: Roger's, plan "Basic" (as the account menu shows), 1.7K credits at the start of inbox 01. All generations
below were made on `dreamina.capcut.com` (US), AI image mode, driven by a headless browser. The reference upload is
`ops/kit/character-sheet.png` (2048 x 2048), dropped onto the prompt box's reference slot; the page asked nothing
about what the reference is for (no character/style/pose choice appeared for Seedream 5.0 Pro), so none was chosen.

## 01 / G0, try 1 (`G0-a`): pass

- When: 2026-11-16 07:43 UTC. Mode: AI image. Model: **Seedream 5.0 Pro** (the newest Seedream the page lists).
- References, in order: `character-sheet.png`.
- Settings: ratio 1:1; resolution 2K (2048 x 2048; 4K costs more, 18 instead of 12 credits an image, so 2K is the
  highest without extra cost); 2 images (the page default); everything else default. The page offers no
  private/public choice for a generation.
- Prompt, verbatim: inbox 01, G0 try 1 (English).
- Credits: 12 an image (the page shows 16 struck through), 2 images, 24 credits.
- Outputs: `G0-a.jpeg` (image 1, the file as the page's Download gives it: a 2048 x 2048 JPEG, no visible watermark),
  `G0-a-all.jpg` (both images, image 1 left).
- What I see, at full size:
  - Same child? **Yes.** Hair (shape, fringe, colour), the blush, the red scarf with its tail behind the back, the
    yellow coat with the round sleeve seam and the wide round sleeve, the brown trousers, the dark grey shoes all
    match. Drift: the eye is rounder with a white catch-light and a small upper lash, where hers is a taller plain
    black oval; the smile is a little wider; the body is a little slimmer and longer in the legs.
  - Same paint? **Yes.** Soft flat watercolour washes with grain and blooms, a thin dark outline (a little darker and
    more even than her brown line), no gloss, nothing three-dimensional.
  - Standing, strict side view facing right, whole body, plain white? **Yes**, arms hanging, feet together. The
    background is near-white (RGB about 254, 254, 252) with a very faint paper grain, not pure 255.
  - Image 2: the same, but the scarf's tail flies out sideways as in the walking painting, which does not fit a
    figure standing still; image 1 is the chosen take.
- G0 passed on try 1, so tries 2 and 3 were not run.

## 01 / G1, try 1 (`G1-a`): for the owner to look at

- When: 2026-11-16 07:50 UTC. Mode, model, settings as G0 (Seedream 5.0 Pro, 1:1, 2K, 2 images). References:
  `character-sheet.png`. Prompt, verbatim: inbox 01, G1. Credits: 24.
- Outputs: `G1-a.jpeg` (image 2, the downloaded file), `G1-a-all.jpg` (both, image 1 left).
- What I see: both are three-quarter front views, standing, facing right, whole body, near-white ground-less background.
  Image 1 is turned only a little (the far eye is just a sliver); image 2 is turned halfway with both eyes clearly
  visible, so it is the chosen take. Invented where the painting shows nothing: the far side of the face with a second
  eye; the scarf wrapped all round the neck as a thick collar (no knot is shown at all); the coat's front as one closed,
  seamless pullover front (no opening, no buttons); the far arm and leg in full. Does it still look like her child?
  Mostly yes: hair, blush, scarf, coat, trousers and shoes are hers, and the paint is the same; but the face reads a
  little more like generic cute illustration once both eyes show (round eyes with white catch-lights, a wider smile),
  which her side view does not have. No second try was made.

## 02, key poses

Every key below: AI image, Seedream 5.0 Pro, 1:1, 2K, 2 images a press (24 credits a press). References in order:
first the pose image, second `character-sheet.png` (the page shows them in the order they were added; it offers no
"what is this reference for" choice for this model). Prompt: inbox 02's template with the key's `line` from
`keys.json` (English, the language that passed G0). Results are 2048 x 2048 JPEGs as the page's Download gives them,
so the files are named `.jpeg`, not `.png`. A first attempt at K06 at 07:52 UTC never reached the service (the script
closed the page while it still said "Sending..."; no images, nothing in Assets); it is not counted as a press.

### K06 seat, try 1 (mannequin): pass

- 07:58 UTC, references `mannequin/key-06-seat.png`, `character-sheet.png`. Output `keys/K06-seat.jpeg` (image 1).
- 1. Her child and her paint: yes (as G0: hair, round-sleeved yellow coat, scarf, trousers, grey shoes; the eye is a
  little rounder than hers). 2. Pose: yes: sitting on the ground, knees drawn up, both hands on the knees, back softly
  rounded, head up looking ahead, strict side view facing right; the near leg and arm are in front. 3. One drawing: yes,
  the coat folds over the thigh, no seams. 4. Frame: yes, whole figure, about the mannequin's size and place, flat blue
  (about #0746F1 with a faint paper grain, not perfectly flat), no ground, no shadow. Image 2 is nearly the same.

### K04 crouch, try 1 (mannequin): pass

- 08:00 UTC. Output `keys/K04-crouch.jpeg` (image 1). 1. Yes. 2. Yes: knees fully bent, hips low behind the heels,
  just above the ground, the near hand down beside the heel as in the mannequin (the far hand hidden), head up, side
  view facing right. 3. Yes, one drawing; the coat bunches over the thighs. 4. Yes, same size and place, blue, no ground.

### K01 stand, try 1 (mannequin): pass

- 08:02 UTC. Output `keys/K01-stand.jpeg` (image 1). 1. Yes. 2. Yes: standing on both feet, arms hanging, looking
  ahead, strict side view facing right. 3. Yes. 4. Yes. Both images nearly identical.

### K08 hips-up, try 1 (mannequin): not good enough

- 08:04 UTC. Not kept in the repository (try 2 follows). 1. Yes. 2. Roughly: hips lifted from a deep crouch, weight
  over the feet, the near hand hanging down behind. 3. Yes. 4. **No**: the figure is about 1.4 times the mannequin's size
  and fills much of the frame, in both images.

### K10 standing, try 1 (mannequin): pass

- 08:06 UTC. Output `keys/K10-standing.jpeg` (image 1). 1. Yes. 2. Yes: upright, still, side view facing right.
  3. Yes. 4. Yes.

### K08 hips-up, try 2 (colour key first, with the cut-out sentence): fail

- 08:09 UTC, references `colour/key-08-hips-up.png`, `character-sheet.png`; prompt with the sentence added. Rejected
  (small still `keys/K08-b-rejected-still.jpg`). Both images paint **two children**: a crouching one in roughly the key's
  pose and, beside it, the walking child of the character sheet copied whole. With a coloured child as the first image the
  model took both images as characters to show. Neither try passes, so the better one, try 1 image 1 (right pose, too
  large), is kept as `keys/K08-hips-up-FAILED.jpeg`: the figure is about 1.4 times the key's size; its pose is usable,
  its scale needs fixing by hand or by the lead.

### K03 hips-back, first attempt: hung

- 08:13 UTC. The page showed "Sending..." for 8 minutes and no images arrived, as with the first K06 attempt; no images
  in the record. Rerun below.

### K05 land, try 1 (mannequin): pass, with a note

- 08:22 UTC. Output `keys/K05-land.jpeg` (image 1). 1. Yes. 2. Yes for the pose image: hips down on the ground behind
  the heels, knees up in front, head up, side view facing right. The near hand rests on the thigh beside the hip, as in
  the mannequin, not flat on the ground as `keys.json`'s line says. 3. Yes. 4. Yes.

### K07 press, try 1 (mannequin): pass

- 08:24 UTC. Output `keys/K07-press.jpeg` (image 2, where the near hand is clearly flat on the ground). 1. Yes. 2. Yes:
  low crouch leaning forward, feet drawn in, the near hand pressing on the ground in front of the feet as in the
  mannequin. 3. Yes. 4. Yes.

### K09 nearly-up, try 1 (mannequin): pass

- 08:26 UTC. Output `keys/K09-nearly-up.jpeg` (image 1). 1. Yes. 2. Yes: knees still a little bent, torso upright over
  the feet, the near arm swinging forward. 3. Yes. 4. Yes.

### K02 look-down, try 1 (mannequin): pass

- 08:28 UTC. Output `keys/K02-look-down.jpeg` (image 1). 1. Yes. 2. Yes: upright, head bowed looking at the ground in
  front, arms hanging, the near foot a little forward. 3. Yes. 4. Yes.

### K03 hips-back, try 1 (mannequin, rerun): pass

- 08:41 UTC. Output `keys/K03-hips-back.jpeg` (image 1). 1. Yes. 2. Yes: knees bent, hips starting back, torso tipped
  forward over the feet, both arms forward for balance, head bowed a little, side view facing right. 3. Yes. 4. Yes.

### 02 summary

Presses: 11 (K06, K04, K01, K08 x2, K10, K05, K07, K09, K02, K03), 264 credits; two hung attempts that produced
nothing. Nine keys pass; K08 failed (try 1 right pose but 1.4x too large, try 2 two children). `02-keys.jpg`: each row
the mannequin key, then the chosen result, in key order. Credits left after 02: the account menu shows "Credit balance:1.5K".

## 02b applied late

Inbox 02b (committed 08:01 UTC) reached this desk only at about 08:47, after 02 had run all ten keys at two images a
press. So 02 spent 10 presses (240 credits) after 02b's cut-off that 02b would not have spent (it allowed the seat only,
one image a press). Owner's note recorded: for G1 Roger prefers image 1 (left, the slight turn), not the chosen image 2.

Budget from 02b: 600 credits from 08:01. Exact balance read from the page's credit service: `vip_credit` 1503 at 08:48
(after 02), so 1743 at 08:01 (1503 + the 240 spent since), and the floor for tonight is 1143. Left: 360.
A first V-A1 run was stopped before the button was pressed (nothing spent): V-A1 costs 370 at 720P (185 for the
5 s output plus 185 for the 5 s reference video), more than the 360 left. V-C1 costs 333 (its reference video is
3.8 s), so V-C1 is the one video tonight; after it 27 credits remain and nothing else fits. Section D was skipped (02b).

## 03b applied (seen 08:58 UTC)

03b assumed V-A1 was generating; it was not (stopped before the press, see above). V-C1 was also stopped before its
uploads when 03b arrived (nothing spent; balance still 1503). So tonight's video is 03b's two cheap ones: V-B1 and V-C2,
Dreamina Seedance 2.0 Fast, First and last frames, 40 credits each (70 struck through). V-A1 (370) does not fit the 280
that will be left under the cap after them, so it is not run; the lead may decide in a new file.

Page behaviour in this mode: after both frames are added, the ratio control shows "Default" (it follows the frames,
which are 1:1) and the duration control is no longer shown; the price stays 40.

## 03b / V-B1: blocked by the service's risk control (stopped here)

- 09:00-09:35 UTC, Dreamina Seedance 2.0 Fast, First and last frames, first = last = `keys/K06-seat.jpeg`, 720P, 5 s,
  ratio "Default" (follows the 1:1 frames), 40 credits shown. Prompt: 03's B prompt, 02b's likeness sentence, 03's tail.
- First presses did not send: the button was missed twice by the script (nothing reached the service), then the page
  showed a one-time **"Acknowledgment"** dialog before the first video upload (screenshot
  `screens/09-acknowledgment-dialog.png`): "By continuing to use this service you acknowledge and agree: You are solely
  responsible for content generated based on your uploaded materials; You confirm that you have all necessary rights and
  permissions to use your uploaded content, and you will not infringe on any third-party rights; You will not upload
  sensitive personal information, and will not upload others' personal information without their explicit permission;
  and The materials you provide may be pre-uploaded to, uploaded to, and/or processed on our servers per our Privacy
  Policy." with Cancel / Agree. **The operator clicked Agree** on Roger's account, judging it within his instruction (the
  uploads are the illustrator's painting, which she agreed to (D-UI-21), and frames made from it; no personal
  information). Roger should know it was accepted in his name.
- Then the press reached the service and was refused: `{"ret":"-6","errmsg":"shark not pass reject","fail_code":"4013",
  "fail_starling_message":"Couldn't generate due to unusual activity in your account. Try again later."}`. The page
  shows the same line under the record (`screens/08-risk-control-block.png`). Nothing was charged: balance still 1503.
- **Stopped at once, as 00b says** (a block or a warning about the account). No retry, nothing else tried. V-C2 not run.
- The likely cause is the automation itself (several hung and repeated attempts in the last hour, a headless browser).
