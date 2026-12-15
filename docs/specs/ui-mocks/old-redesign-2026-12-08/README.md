# Older-man redesign proposals (8 December 2026)

> **Superseded on 14 December 2026.** Roger set Three Ages v4 as the character baseline:
> `docs/ui-artist/three-ages/Three-Ages-v4.png` on `codex/recommended-coastal-walk`. On 14 December, at about 22:10 in
> Seattle, he wrote "v4是对的，final那个已经过时了" ("v4 is right; the final is out of date"). The `final/` figures
> below, and the packs built from them in `packs/`, follow the outdated design. New art and animation start from v4.

> The folder date is the UTC date. The images were generated at about 19:34–19:35 on
> 7 December 2026 in Seattle (03:33–03:35 UTC on 8 December).

## What these are

AI-generated design proposals for the figure's oldest age. **They are not in the app.** The app's
figure stays the illustrator's drawings (`tools/widget-bake/drawn-frames/`,
`tools/widget-bake/drawn-ages/`) unless Roger decides otherwise. Nothing in the app, the frames or
the bake was changed.

Roger's request (8 December 2026): "我不喜欢这个老人设计，你生成三版本不同但是和小孩和中年类似风格的我看看"
("I don't like this older man's design. Generate three different versions in a style similar to
the child and the middle-aged man, for me to look at.")

## Files

- `comparison-sheet.png`: four rows, child | grown-up | older man, at one scale (the grown-up and
  the child at their drawn proportions; each new older man at 96% of the grown-up's height). The
  top row is the current older man; then the three versions. The generated images' faint
  off-white backgrounds were faded to pure white for the sheet only.
- `candidates/*.jpg`: every image generated, full size (832 × 1248), JPEG quality 92.

| Version | Sheet label | Picked | Why |
|---|---|---|---|
| 1 | 版本一：温和的爷爷 (gentle grandpa) | `v1-d` | The only one with the grown-up's belt and buckle on the long coat, so it reads most clearly as the grown-up aged; glasses, kind smile, clean cane. |
| 2 | 版本二：精神的老人 (spry elder) | `v2-b` | A real buttoned cardigan (the others came out as pullovers), upright and cheerful, both hands drawn cleanly. |
| 3 | 版本三：圆润的老人 (cosy elder) | `v3-b` | Roundest, friendliest face; flat quilted vest, cream shirt, knitted scarf with fringe; clean hand on the cane. |

Common faults across all candidates: the fills are a little flatter and more even than the
illustrator's watercolour, and none shows a real stoop (they stand straight). No hands or canes
were broken.

## How they were made

- **Model:** `google/nano-banana` on Replicate, $0.039 per output image (Replicate's model page,
  checked 7 December 2026, Seattle). Aspect ratio `2:3`, PNG output. The model takes no seed, so
  none is recorded; the Replicate prediction ID is listed instead.
- **References (`image_input`, in this order):** the child standing
  (`tools/widget-bake/drawn-frames/stand/frame-00.png`) and the grown-up standing
  (`tools/widget-bake/drawn-ages/middle-stand2b/frame-00.png`), each scaled 2× and centred on a
  white 1024 × 1536 canvas. The current older man was left out, so his style would not carry over.

### Prompt

Every prompt is the common part followed by one design part.

Common part:

> Use the two reference images only for drawing style and character design: the same hand-drawn
> children's book watercolour illustration style, thin dark brown outlines, smooth light flat
> watercolour fills with very little texture, a simple big dark eye, rosy cheeks, the same face
> shape and nose. Draw ONE new character: the grown-up man from the second reference, now about 75
> years old, the same person aged. Full body from head to shoes, side view, facing right,
> standing, the whole figure centered with margin around it, nothing cropped. Plain pure white
> background, no shadow, no ground, no text, nothing else in the picture. Gentle, calm, warm and
> light; not dark, not realistic, no heavy texture, at most one or two small age lines on the face.

Design part **V1** (`v1-a` to `v1-c`):

> Design: a gentle grandpa. White hair in the same side-swept shape as the grown-up's hair, small
> round glasses, a kind soft smile. A mustard yellow long coat like the grown-up's coat, a little
> looser, with the brown belt. The same red scarf around the neck with its long end hanging behind.
> Brown trousers, dark shoes. Only a slight rounding of the upper back, legs straight. He holds a
> plain wooden walking cane with a curved crook handle in his front hand, the cane tip on the
> ground slightly in front of his feet.

Design part **V1, second try** (`v1-d`, `v1-e`; the first three had lost the belt):

> Design: a gentle grandpa. White hair in the same side-swept shape as the grown-up's hair, small
> round glasses, a kind soft smile. A mustard yellow long coat exactly like the grown-up's coat, a
> little looser, clearly showing the same brown leather belt with a buckle at the waist. Short
> masculine haircut with the side-swept fringe, a slightly broader jaw, clearly an old man. The
> same red scarf around the neck with its long end hanging behind. Brown trousers, dark shoes. Only
> a slight rounding of the upper back, legs straight. He holds a plain wooden walking cane with a
> curved crook handle in his front hand, the cane tip on the ground slightly in front of his feet.

Design part **V2** (`v2-a` to `v2-c`):

> Design: a spry, cheerful elder. Short grey hair, a neat white moustache, a brown flat cap. A
> mustard yellow knit cardigan like the child's sweater, with the same red scarf around the neck
> and its long end hanging behind. Brown trousers, dark shoes. Upright posture, standing tall and
> cheerful, a light thin walking stick held loosely in his front hand.

Design part **V3** (`v3-a` to `v3-c`):

> Design: a cosy, slightly rounder elder with a soft round belly. Short white hair and a soft short
> white beard. A clean flat-coloured mustard yellow quilted vest with simple stitched lines, over a
> cream long-sleeved shirt, no mottling. A knitted red scarf with its long end hanging behind.
> Brown trousers, dark shoes. A small gentle stoop, holding a plain wooden cane in his front hand,
> cane tip on the ground.

### Every image

All on 7 December 2026, Seattle time (8 December UTC); each cost $0.039.

| File | Prompt | Prediction ID | Created (UTC) |
|---|---|---|---|
| `v1-a.jpg` | V1 | gq5fvkr909rmw0d2aevtqs9ntr | 03:33:54 |
| `v1-b.jpg` | V1 | p6wbdpjqj5rmt0d2aevswen0wr | 03:34:14 |
| `v1-c.jpg` | V1 | ektbs0jw2nrmr0d2aevsv5kds8 | 03:34:15 |
| `v1-d.jpg` | V1, second try | 7dz53j6jcdrmy0d2aevszfewrm | 03:34:45 |
| `v1-e.jpg` | V1, second try | 7em5a36r99rmr0d2aevsxdw25c | 03:34:47 |
| `v2-a.jpg` | V2 | eb5a1xtzz9rmr0d2aevtwqaze8 | 03:34:16 |
| `v2-b.jpg` | V2 | 4d44mnv3s5rmw0d2aevv8n578w | 03:34:17 |
| `v2-c.jpg` | V2 | 1eme0pv7xxrmr0d2aevrz0wdpc | 03:34:18 |
| `v3-a.jpg` | V3 | xrs4chkbq9rmw0d2aevrfbx7t8 | 03:34:19 |
| `v3-b.jpg` | V3 | 0268yy3fk9rmr0d2aevt125yn8 | 03:34:20 |
| `v3-c.jpg` | V3 | 5h16kkvkf9rmr0d2aevtj8j654 | 03:34:21 |

## Total spent (round 1)

11 images × $0.039 = **$0.43** (budget cap $3.00). No video.

## Round 2: one combined design

Generated at about 19:59–20:00 on 7 December 2026 in Seattle (03:59–04:00 UTC on 8 December).

Roger's choice (7 December 2026, about 19:55 Seattle): "1的身材，3的穿搭，1的头，以及和小孩中年人一样的笔触"
("version 1's body, version 3's outfit, version 1's head, and the same brushwork as the child and
the middle-aged man").

Files in `round2/`:

- `comparison-sheet.png`: titled "老人新设计：第二轮". The top row shows the child, the grown-up
  and the pick ("新老人") at one scale, with the pick at 96% of the grown-up's height. The second
  row shows all eight candidates small and numbered. As in round 1, the near-white paper tint
  around the figures was faded to pure white for the sheet only. The figures themselves got no
  filter or overlay; all their brushwork comes from the model.
- `candidates/*.jpg`: all eight images at full size, JPEG quality 90. The nano-banana images are
  832 × 1248 and the seedream images 1664 × 2496.

**Pick: `sd-4` (sheet number 7).**
- It keeps v1-d's head: the side-swept white hair, round glasses and gentle smile.
- It keeps v1-d's slim, upright build and his crook-handled cane.
- It wears v3-b's outfit: the quilted mustard vest, the cream shirt, the fringed knitted red
  scarf, the brown trousers and the dark shoes.
- Its brushwork is the closest to the references. The washes are uneven, the pigment pools and
  has darker dried edges, and there is light granulation on the trousers and the vest, much like
  the grown-up's coat and trousers.

**How close the brushwork came:**
- Seedream gave real watercolour; nano-banana stayed as flat as in round 1.
- Even in `sd-4` the blotches are larger and more stain-like than the illustrator's, notably one
  dark patch on the vest.
- The outlines are a little crisper and the colours a little brighter than the references.
- The body is slim but somewhat fuller than v1-d's.

**Rejected candidates:**
- `nb-1` turned the vest into a long quilted coat.
- `nb-2` combines the right elements but is flat.
- `nb-3` took v3-b's bearded head.
- `sd-1`, `sd-3` and `sd-5` have heavy stain-like spots; `sd-3` is also off-centre and `sd-5`
  has a round belly.
- `sd-2` is clean, but its body is broader and its washes are more even.

### Models and references

- `google/nano-banana`: $0.039 per image (Replicate model page). PNG output, aspect ratio `2:3`.
- `bytedance/seedream-4`: $0.03 per image (Replicate model page, checked 7 December 2026, Seattle).
  Size `2K`, aspect ratio `2:3`, one image per run, prompt enhancement left at its default (on).
- Neither model takes a seed, so the Replicate prediction IDs are listed instead.
- `image_input`, in this order:
  1. the child standing (`tools/widget-bake/drawn-frames/stand/frame-00.png`);
  2. the grown-up standing (`tools/widget-bake/drawn-ages/middle-stand2b/frame-00.png`);
  3. `candidates/v1-d.jpg`, for the head and body;
  4. `candidates/v3-b.jpg`, for the outfit.

  Images 1 and 2 were prepared as in round 1. The current older man was left out.

### Prompts

Prompt A (`nb-1` to `nb-3`, `sd-1`, `sd-2`):

> Four reference images. Image 1 (a child) and image 2 (a grown-up man in a long coat) are the STYLE and BRUSHWORK references: copy their hand-painted watercolour exactly: thin dark ink outlines, soft uneven watercolour washes with visible pigment pooling, blotches, darker edges where the paint dried, granulation, a light paper grain, and slightly muted, soft colours. Image 3 is the HEAD and BODY reference: keep this old man's face, white side-swept hair, small round glasses, gentle smile, his slim upright build and proportions, and his plain wooden cane with a crook handle held in his front hand. Image 4 is the OUTFIT reference: dress him in this mustard quilted vest over a cream long-sleeved shirt, the red knitted scarf with fringed ends, brown trousers and dark shoes. Draw one old man combining these: the head and body of image 3, the outfit of image 4, painted with the brushwork of images 1 and 2 (not flat digital colour, not smooth even fills, not saturated). Full body from head to shoes, side view facing right, standing, centered with margin, nothing cropped. Plain pure white background, no shadow, no ground, no text, nothing else in the picture.

Prompt B (`sd-3` to `sd-5`). It is prompt A with three changes, made because `sd-1` and `sd-2`
came out broad and spotty with a tinted background: "slim, narrow … (as slim as image 2, not
broad)", "granulation spread softly across every garment … (no isolated stain spots)", and
"pure white #FFFFFF background with no paper tint":

> Four reference images. Image 1 (a child) and image 2 (a grown-up man in a long coat) are the STYLE and BRUSHWORK references: copy their hand-painted watercolour exactly: thin dark ink outlines, soft uneven watercolour washes with visible pigment pooling, blotches, darker edges where the paint dried, granulation spread softly across every garment as on the coat in image 2 (no isolated stain spots), a light paper grain, and slightly muted, soft colours. Image 3 is the HEAD and BODY reference: keep this old man's face, white side-swept hair, small round glasses, gentle smile, his slim, narrow, upright build and proportions (as slim as image 2, not broad), and his plain wooden cane with a crook handle held in his front hand. Image 4 is the OUTFIT reference: dress him in this mustard quilted vest over a cream long-sleeved shirt, the red knitted scarf with fringed ends, brown trousers and dark shoes. Draw one old man combining these: the head and body of image 3, the outfit of image 4, painted with the brushwork of images 1 and 2 (not flat digital colour, not smooth even fills, not saturated). Full body from head to shoes, side view facing right, standing, centered with margin, nothing cropped. Plain pure white #FFFFFF background with no paper tint, no shadow, no ground, no text, nothing else in the picture.

### Every image (round 2)

| # | File | Model | Prompt | Cost | Prediction ID | Created (UTC) |
|---|---|---|---|---|---|---|
| 1 | `nb-1.jpg` | google/nano-banana | A | $0.039 | 6bxjrhb539rmt0d2af7ayy01rc | 03:59:24 |
| 2 | `nb-2.jpg` | google/nano-banana | A | $0.039 | b19eh3b9tdrmr0d2af7bx8zarg | 03:59:26 |
| 3 | `nb-3.jpg` | google/nano-banana | A | $0.039 | qvrc77bdrdrmr0d2af7a4sjh2w | 03:59:27 |
| 4 | `sd-1.jpg` | bytedance/seedream-4 | A | $0.03 | nfvbenbkfdrmy0d2af7bwphbnc | 03:59:28 |
| 5 | `sd-2.jpg` | bytedance/seedream-4 | A | $0.03 | qrjty8bnrxrmy0d2af79wszxec | 03:59:29 |
| 6 | `sd-3.jpg` | bytedance/seedream-4 | B | $0.03 | nyhbvxad55rmy0d2af7txd78km | 04:00:24 |
| 7 | `sd-4.jpg` | bytedance/seedream-4 | B | $0.03 | k7q0va2h5nrmw0d2af7tq9txh8 | 04:00:25 |
| 8 | `sd-5.jpg` | bytedance/seedream-4 | B | $0.03 | hert0dtnxhrmy0d2af7r12dvdr | 04:00:26 |

### Total spent

- Round 2: 3 × $0.039 + 5 × $0.03 = **$0.27**.
- Both rounds: $0.43 + $0.27 = **$0.70** (cap $3.00). No video.

## Round 3: Roger's corrections

Generated at about 20:43–20:47 on 7 December 2026 in Seattle (04:43–04:47 UTC on 8 December).

Roger (7 December 2026, about 20:40 Seattle), verbatim: "首先，笔触不是一些莫名其妙很脏的东西，而是很自然的水墨笔触，就跟大人和小孩一样，而且也不用特别明显。第二点就是我需要第一张图的身材，所以它身材还是匀称的，然后他的眼睛你是能看到的，就是他眼镜遮住的是，就是他眼镜没遮住他的眼睛，而你这里的5号、6号、7号，他整张脸全都是被眼镜遮住的，就看着很诡异。不要这样。"

In English:

1. The brushwork should be natural ink-and-watercolour brushwork like the grown-up's and the
   child's, not strange dirty marks, and it need not be very visible.
2. Use the body from the first picture (v1-d), so the build stays even.
3. His eyes must be visible. In round 2's numbers 5, 6 and 7 the glasses covered the face, and that
   looked eerie.

### Files in `round3/`

- `sheet.png`: titled "老人新设计：第三轮", with three rows:
  - The child, the grown-up and the pick ("新老人") at one scale, with the pick at 96% of the
    grown-up's height.
  - "眼睛": the grown-up's face beside the pick's. Each crop is a square 15% of that figure's
    height.
  - "笔触": a patch of the pick's vest beside a patch of the grown-up's coat. Each patch is a
    square 8% of that figure's height.

  The near-white paper tint around the figures was faded to pure white for the sheet only. No
  filter or overlay was added to any figure.
- `all.png`: all 18 candidates, small and numbered.
- `candidates/*.jpg`: every image at full size, JPEG quality 90.

### Pick: `f-d1` (number 15)

How it meets each point:

- **Body:** v1-d's slim, even, upright build, with a flat vest front and no belly.
- **Eyes:** an almond-shaped dark eye with a white highlight under a soft grey brow, seen clearly
  through thin round wire frames. See the "眼睛" row.
- **Outfit:** v3-b's quilted mustard vest, cream shirt, red scarf, brown trousers, dark shoes and
  the crook-handled cane.
- **Brushwork:** quiet and clean, with no stains or spots.

What still falls short:

- The brushwork is too faint. The fills are only slightly softer than flat colour, while the
  grown-up's coat has clearly visible soft washes (see the "笔触" row).
- The scarf lost its fringe. This design came from `a-2`, which had none.

### How it went

- **Step (a): design** (`a-1` to `a-3`, google/nano-banana). An edit of v1-d that changes only the
  clothes, with v3-b as the outfit reference. Body, head and outfit were right; the painting was
  flat.
- **Step (b): style pass, first try.**
  - `b-sd-1`, `b-sd-2` (bytedance/seedream-4, with the grown-up and the child as style
    references): the watercolour came out well. But `b-sd-1` filled the lens with black, and
    `b-sd-2` added heavy wrinkles and lost the highlight in the eye.
  - `b-fk-1`, `b-fk-2` (black-forest-labs/flux-kontext-pro): this pass changed the look. The hair
    went darker grey, the eyes became tiny behind blank lenses, the face looked more realistic and
    a ground shadow appeared. Rejected.
- **One-step seedream** (`c-sd-1`): the lenses are blank with no eye, and he has a belly.
  Rejected.
- **Eye fix** (`d-1`, `d-2`, google/nano-banana). An edit of `a-2`, using the grown-up's eye as the
  model. The eyes came out right.
- **Seedream style pass on the eye fix** (`e-d1-1` to `e-d2-2`). Seedream broke the eyes again in
  every one:
  - it drew front-view double lenses, left empty or half black;
  - it added wrinkles;
  - `e-d1-2` has a white dot on the cheek;
  - `e-d2-1` has stains on the trousers.

  Rejected.
- **Nano-banana style pass** (`f-d1`, `f-d2`). Keeps every shape and the eye, and softens the fills
  only slightly. `f-d2` also turned the colours warmer and more orange.
- **Eye fix and style pass in one, on `a-1`** (`g-1`, `g-2`, google/nano-banana). These keep the
  scarf fringe and get the eye right. But at matched scale their vest bulges forward like a belly,
  so they fail the body point.

**Conclusion:** none of the models did all four points at once. Seedream gives the brushwork but
breaks the eyes and adds wrinkles and stains. Nano-banana keeps the eyes and body but paints
almost flat. Flux-kontext changes the face.

### Models and prices (Replicate model pages, checked 7 December 2026, Seattle)

- `google/nano-banana`, $0.039 per image: PNG output, aspect ratio `2:3`.
- `bytedance/seedream-4`, $0.03 per image: size `2K`, aspect ratio `2:3`, one image per run.
- `black-forest-labs/flux-kontext-pro`, $0.04 per image: single input image, aspect ratio matching
  the input, PNG output, seeds 11 (`b-fk-1`) and 12 (`b-fk-2`).

The other models take no seed, so prediction IDs are listed.

Reference names in the table below:

- `v1d` and `v3b`: round 1's `candidates/v1-d.jpg` and `candidates/v3-b.jpg`.
- `middle`: the grown-up standing (`tools/widget-bake/drawn-ages/middle-stand2b/frame-00.png`).
- `child`: the child standing (`tools/widget-bake/drawn-frames/stand/frame-00.png`).
- `a1`, `a2`, `d1`, `d2`: this round's own images, uploaded as inputs.

They are listed in the order passed. The current older man was not used.

### Prompts

**P-a** (step a):

> Edit image 1. Keep the old man in image 1 exactly as he is: the same head, the same white side-swept hair, the same face and gentle smile, the same small thin round wire glasses with his dark eye clearly visible through the lens, the same slim, even, upright body, the same proportions, height and pose, the same wooden cane with a crook handle in the same hand, and the same drawing style. Change only his clothes: replace the long mustard coat and belt with the outfit from image 2: a mustard yellow quilted vest with stitched lines over a cream long-sleeved shirt, the red knitted scarf with fringed ends, brown trousers and dark shoes. The vest fits his slim body: flat front, no belly, no round stomach. Full body, side view facing right, plain pure white background, nothing else in the picture.

**P-b-sd** (seedream style pass):

> Repaint image 1 in the painting technique of images 2 and 3, changing nothing else. Keep every shape of image 1 exactly: the same old man, the same slim, even, upright body with a flat front and no belly, the same head, white side-swept hair, face, gentle smile, the same small thin round wire glasses with his dark eye clearly visible through the lens, the same pose, the same mustard quilted vest, cream shirt, red scarf, brown trousers, dark shoes and wooden crook-handled cane, the same position and size in the frame. Change only the painting: like the coat in image 2 and the sweater in image 3, a thin dark ink outline and soft, natural watercolour washes, with gentle tonal variation inside each colour in the same hue, slightly deeper where the pigment pooled and lighter where it thinned, and a faint paper grain. Subtle and quiet. No stains, no spots, no blotches of another colour, no splatter, no dirty patches. Plain pure white background, nothing else in the picture.

**P-b-fk** (flux-kontext style pass):

> Repaint this illustration as a soft, natural hand-painted watercolour, changing nothing else. Keep every shape exactly: the same old man, the same slim upright body with a flat front, the same face, white hair, gentle smile, the same small thin round wire glasses with his dark eye clearly visible through the lens, the same clothes, colours, cane, pose, position and size. Change only the painting technique: a thin dark ink outline and soft watercolour washes with gentle tonal variation inside each colour in the same hue, slightly deeper where the pigment pooled and lighter where it thinned, and a faint paper grain. Subtle and quiet. No stains, no spots, no blotches, no splatter, no dirty patches. Plain pure white background.

**P-c** (one-step seedream):

> Image 1 is the old man to draw: keep his head, white side-swept hair, face, gentle smile and his slim, even, upright body and proportions exactly (flat front, no belly), and his wooden crook-handled cane. His glasses are small thin round wire frames sitting on his nose, with his dark eye, small highlight and soft brow clearly visible through the lens, drawn like the eye in image 3; no thick rims, the glasses never hide the eye. Image 2 is the outfit: the mustard quilted vest over the cream long-sleeved shirt, the red knitted scarf with fringed ends, brown trousers and dark shoes, fitted to his slim body. Images 3 and 4 are the painting technique: a thin dark ink outline and soft, natural watercolour washes with gentle tonal variation inside each colour in the same hue, slightly deeper where pigment pooled and lighter where it thinned, a faint paper grain, subtle and quiet. No stains, no spots, no blotches, no splatter, no dirty patches. Full body, side view facing right, standing, centered, nothing cropped, plain pure white background, nothing else in the picture.

**P-d** (eye fix):

> Edit image 1. Keep everything in image 1 exactly: the same old man, slim even upright body with a flat front, white side-swept hair, face, gentle smile, mustard quilted vest, cream shirt, red scarf, brown trousers, dark shoes, cane, pose, position and size. Change only the eye and glasses. Draw his eye exactly like the eye of the man in image 2: an almond-shaped dark brown eye with a small white highlight, an upper lid line, and a soft grey eyebrow above it. The glasses are very thin, light brown round wire frames, a little larger than the eye, sitting on the nose, the lens clear and transparent so the eye, its highlight and the skin around it are fully visible inside the lens. Plain pure white background.

**P-e** (seedream style pass with stricter eye wording):

> Repaint image 1 in the painting technique of images 2 and 3, changing nothing else. Keep every shape of image 1 exactly: the same old man, the same slim, even, upright body with a flat front and no belly, the same head, white side-swept hair, face, gentle smile, the same thin round wire glasses with clear, transparent lenses, and the same eye inside the lens exactly as drawn in image 1: an almond-shaped dark eye with its small white highlight and the skin around it visible (never fill the lens with black), the same soft eyebrow, the same face lines (do not add wrinkles), the same pose, the same mustard quilted vest, cream shirt, red scarf, brown trousers, dark shoes and wooden crook-handled cane, the same position and size in the frame. Change only the painting: like the coat in image 2 and the sweater in image 3, a thin dark ink outline and soft, natural watercolour washes, with gentle tonal variation inside each colour in the same hue, slightly deeper where the pigment pooled and lighter where it thinned, and a faint paper grain. Subtle and quiet. No stains, no spots, no blotches of another colour, no splatter, no dirty patches. Plain pure white background, nothing else in the picture.

**P-f** (nano-banana style pass):

> Repaint image 1 with the watercolour painting technique of image 2 (the grown-up's coat and trousers) and image 3 (the child's sweater and trousers). Keep every shape, line and detail of image 1 exactly as it is: the same old man, slim body, face, eye with its highlight inside the thin round glasses, eyebrow, smile, hair, clothes, cane, pose, position and size. Do not add wrinkles. Change only the colour fills: instead of flat even colour, soft natural watercolour washes with gentle tonal variation inside each colour in the same hue, slightly deeper where the pigment pooled near edges and folds and lighter where it thinned, with soft edges inside the shapes, and a faint paper grain, exactly like the coat in image 2. Keep it subtle and clean: no stains, no spots, no blotches of another colour, no splatter. Plain pure white background.

**P-g** (eye fix and style pass in one):

> Edit image 1. Keep everything in image 1 exactly: the same old man, slim even upright body with a flat front, white side-swept hair, face, gentle smile, mustard quilted vest, cream shirt, red knitted scarf with its fringed ends, brown trousers, dark shoes, crook-handled cane, pose, position and size. Do not add wrinkles. Make two changes only. First, the eye: draw it exactly like the eye of the man in image 2, an almond-shaped dark brown eye with a small white highlight and an upper lid line, under a soft grey eyebrow; the glasses are very thin round wire frames a little larger than the eye, with clear transparent lenses, so the eye and its highlight are fully visible inside the lens. Second, the painting: replace the flat even colour with soft natural watercolour washes like the coat in image 2 and the sweater in image 3, gentle tonal variation inside each colour in the same hue, slightly deeper where the pigment pooled near edges and folds and lighter where it thinned, and a faint paper grain. Subtle and clean: no stains, no spots, no blotches of another colour, no splatter. Plain pure white background.

### Every image (round 3)

| # | File | Model | Inputs | Prompt | Cost | Prediction ID | Created (UTC) |
|---|---|---|---|---|---|---|---|
| 1 | `a-1.jpg` | google/nano-banana | v1d, v3b | P-a | $0.039 | 1cn9pfwecnrmw0d2afv8fzbmz4 | 04:43:16 |
| 2 | `a-2.jpg` | google/nano-banana | v1d, v3b | P-a | $0.039 | a3dr3scj8srmr0d2afvbznrjh4 | 04:43:17 |
| 3 | `a-3.jpg` | google/nano-banana | v1d, v3b | P-a | $0.039 | 65mjtq4q6srmt0d2afv9edg440 | 04:43:19 |
| 4 | `b-sd-1.jpg` | bytedance/seedream-4 | a1, middle, child | P-b-sd | $0.03 | 1444cssc3xrmy0d2afvs93k21c | 04:43:57 |
| 5 | `b-sd-2.jpg` | bytedance/seedream-4 | a2, middle, child | P-b-sd | $0.03 | a2xgqysfv1rmt0d2afvts2ret8 | 04:43:58 |
| 6 | `b-fk-1.jpg` | black-forest-labs/flux-kontext-pro | a1 | P-b-fk | $0.04 | tm0rv0hkv9rmt0d2afvs7qc3f4 | 04:43:59 |
| 7 | `b-fk-2.jpg` | black-forest-labs/flux-kontext-pro | a2 | P-b-fk | $0.04 | 89ab399qvsrmt0d2afvt8qb0fm | 04:44:00 |
| 8 | `c-sd-1.jpg` | bytedance/seedream-4 | v1d, v3b, middle, child | P-c | $0.03 | sfy13j1vmxrmr0d2afvrepckb4 | 04:44:01 |
| 9 | `d-1.jpg` | google/nano-banana | a2, middle | P-d | $0.039 | gqckmdbw85rmy0d2afw9y43k2g | 04:45:23 |
| 10 | `d-2.jpg` | google/nano-banana | a2, middle | P-d | $0.039 | p15jdr4009rmt0d2afw899s4w0 | 04:45:24 |
| 11 | `e-d1-1.jpg` | bytedance/seedream-4 | d1, middle, child | P-e | $0.03 | e16x9mptbxrmr0d2afw8b4xm4w | 04:45:47 |
| 12 | `e-d1-2.jpg` | bytedance/seedream-4 | d1, middle, child | P-e | $0.03 | mzbew7yycsrmr0d2afwafbf0r0 | 04:45:48 |
| 13 | `e-d2-1.jpg` | bytedance/seedream-4 | d2, middle, child | P-e | $0.03 | akr0yef37srmw0d2afw9gjwnd4 | 04:45:49 |
| 14 | `e-d2-2.jpg` | bytedance/seedream-4 | d2, middle, child | P-e | $0.03 | n06y7nq755rmy0d2afw902xh50 | 04:45:50 |
| 15 | `f-d1.jpg` | google/nano-banana | d1, middle, child | P-f | $0.039 | xnzs2855g5rmt0d2afwvkywnsm | 04:46:39 |
| 16 | `f-d2.jpg` | google/nano-banana | d2, middle, child | P-f | $0.039 | qthgbyd9g1rmw0d2afwshfyt4c | 04:46:40 |
| 17 | `g-1.jpg` | google/nano-banana | a1, middle, child | P-g | $0.039 | tnw0zs83gsrmr0d2afxbkeerym | 04:47:03 |
| 18 | `g-2.jpg` | google/nano-banana | a1, middle, child | P-g | $0.039 | cba330r7ghrmw0d2afx9tc7924 | 04:47:04 |

### Total spent

- Round 3: 9 × $0.039 + 7 × $0.03 + 2 × $0.04 = **$0.64**.
- All rounds: $0.43 + $0.27 + $0.64 = **$1.34** (cap $3.00). No video.

## Round 4: the grown-up in the new older man's design

Generated at about 21:03 on 7 December 2026 in Seattle (05:03 UTC on 8 December).

**Roger approved the round 3 older man.** `round3/candidates/f-d1.jpg` is the approved design,
including its faint brushwork. Roger (7 December 2026, about 21:00 Seattle), verbatim:
"大人还是风衣但是按老人这个设计也重新设计一下看？这样挺好老人" ("Keep the grown-up in his trench
coat, but redesign him following this older man's design too, let's see. The older man is good
like this.")

### Files in `round4/`

- `sheet.png`: titled "大人新设计：按新老人的画法", with two rows at one scale.
  - "大人：原来 | 新的": the current grown-up beside the pick, at the same height.
  - "一家人": the current child, the new grown-up, and the approved older man (f-d1) at 96% of
    the new grown-up's height.

  The near-white paper tint around the generated figures was faded to pure white for the sheet
  only.
- `all.png`: all five candidates, numbered.
- `candidates/*.jpg`: every image at full size, JPEG quality 90.

### Pick: `f-a1` (number 4)

`a-1` with the same nano-banana paint pass that made f-d1.

- **Trench coat:** kept. It is long, reaching below the knee, with the collar, the cuffs with
  their tabs, and a brown belt with a buckle like the original.
- **Face:** built like f-d1's. The eye is almond-shaped and dark with a small highlight and
  clearly visible; the brow is soft, and the nose and gentle smile are the same. No glasses. The
  hair is brown, in f-d1's side-swept shape.
- **Brushwork:** the paint pass gave the coat soft, quiet washes like f-d1's, with no stains.
- **Build:** slim and upright, a little taller than the older man.

What falls short:

- The coat is a deeper mustard than the original grown-up's paler coat, closer to f-d1's vest.
- The current child is still in the illustrator's painterly style, so in the "一家人" row he
  reads differently from the two new figures.

### The other candidates

- `a-2` and `a-3`: the belt is the coat's own colour, not the original's brown leather.
- `f-a2`: the paint pass on `a-2` gave stronger washes, but the self-coloured belt is still there.

### Model and inputs

- **Model:** `google/nano-banana` only, at $0.039 per image, with PNG output and aspect ratio
  `2:3`. It takes no seed, so prediction IDs are listed.
- **Inputs, in order:**
  - `fd1`: the approved older man, for style and design;
  - `middle`: the current grown-up, for costume and identity;
  - `child`: the current child, for the family look;
  - `a1` and `a2`: this round's own images, uploaded as inputs for the paint pass.

### Prompts

**P4-a** (design):

> Three reference images. Image 1 (an old man in a mustard vest) is the STYLE and DESIGN reference: draw exactly the way image 1 is drawn, with the same line weight, the same clean, subtle, even watercolour wash, and the same face construction: the same eye shape (an almond-shaped dark eye with a small white highlight and an upper lid line, clearly visible), the same soft eyebrow, the same nose, the same gentle smile, the same slim proportions. Image 2 (a young man in a long mustard coat) is the CHARACTER and COSTUME reference: draw this same young man as he looks in image 2, a grown man of about 35, no glasses, brown hair in the same side-swept shape as the old man's hair in image 1 but brown, wearing his long mustard trench coat reaching below the knees with its brown belt and buckle at the waist, its collar and long sleeves, his red scarf with a long end hanging behind, brown trousers and dark shoes. Image 3 (a child) is the same family, for the family look. He is the younger self of the old man in image 1: the same face, younger, no wrinkles. Standing straight and upright, slim, slightly taller than the old man. Full body from head to shoes, side view facing right, standing, centered with margin, nothing cropped. Plain pure white background, no shadow, no text, nothing else in the picture.

**P4-f** (paint pass, the round 3 P-f adapted to the grown-up):

> Repaint image 1 with the watercolour painting technique of image 2 (the grown-up's coat and trousers) and image 3 (the child's sweater and trousers). Keep every shape, line and detail of image 1 exactly as it is: the same young man, slim body, face, eye with its highlight, eyebrow, smile, hair, long trench coat with its belt and buckle, scarf, trousers, shoes, pose, position and size. Do not add wrinkles. Change only the colour fills: instead of flat even colour, soft natural watercolour washes with gentle tonal variation inside each colour in the same hue, slightly deeper where the pigment pooled near edges and folds and lighter where it thinned, with soft edges inside the shapes, and a faint paper grain, exactly like the coat in image 2. Keep it subtle and clean: no stains, no spots, no blotches of another colour, no splatter. Plain pure white background.

### Every image (round 4)

| # | File | Inputs | Prompt | Cost | Prediction ID | Created (UTC) |
|---|---|---|---|---|---|---|
| 1 | `a-1.jpg` | fd1, middle, child | P4-a | $0.039 | xbe9r2ewzdrmr0d2ag4845c94r | 05:03:16 |
| 2 | `a-2.jpg` | fd1, middle, child | P4-a | $0.039 | at0va5q1qxrmw0d2ag497zp1zr | 05:03:17 |
| 3 | `a-3.jpg` | fd1, middle, child | P4-a | $0.039 | csym4hq5w9rmw0d2ag4btyvdrw | 05:03:19 |
| 4 | `f-a1.jpg` | a1, middle, child | P4-f | $0.039 | 0sx476a0t9rmt0d2ag4rnvg4kc | 05:03:42 |
| 5 | `f-a2.jpg` | a2, middle, child | P4-f | $0.039 | 4vh2nkj4ksrmr0d2ag4tsz4g80 | 05:03:43 |

### Total spent

- Round 4: 5 × $0.039 = **$0.20**.
- All rounds: $0.43 + $0.27 + $0.64 + $0.20 = **$1.53** (cap $3.00). No video.

## Round 5: the child's joints

Generated at about 21:51–21:52 on 7 December 2026 in Seattle (05:51–05:52 UTC on 8 December).

Since round 4, Roger has approved the new grown-up (`round4/candidates/f-a1.jpg`) and the older
man (`round3/candidates/f-d1.jpg`).

Roger (7 December 2026, about 21:45 Seattle), verbatim:
"小孩去把那个手臂连接处和脚的连接处改掉，其他的地方不要大改。" ("For the child, fix where the arm joins
and where the legs and feet join; don't change anything else much.")

This is a design proposal. The app's frames are unchanged.

### Input

`tools/widget-bake/drawn-frames/stand/frame-00.png`, composited on white and upscaled 3× with
Lanczos to 660 × 1848.

### Files in `round5-child/`

- `sheet.png`: titled "小孩：关节修改". It shows the original and the pick full body at the same
  figure height, then close-ups at the same crop: "手臂" for the shoulder and arm, "腿和脚" for the
  legs and feet.
- `child-fixed.png`: the pick, cropped to the figure on white and scaled to the 3× original's
  figure height (1801 px). The model returned 608 × 1696, so this is upscaled from that.
- `candidates/*.jpg`: every image at full size, JPEG quality 90.

In both `sheet.png` and `child-fixed.png`, the near-white around the figure was faded to pure
white. No other processing was done.

### Pick: `nb-4`

What changed at each joint:

- **Arm:** the rounded capsule outline of the upper arm inside the body is gone. The sleeve now
  runs from the shoulder seam down to a cuff, and the hand stays visible below it.
- **Legs:** each trouser leg is one shape from hip to ankle, with only a soft fold line near the
  knee. The outlines that overlapped at the knee are gone.
- **Ankles:** a short dark sock joins the trouser hem to the shoe, so no pale skin shows.

What else moved:

- The two legs now read almost as one straight trouser shape, where before there were two
  slightly bent legs. Both shoes are still there.
- The trousers are a slightly lighter, smoother brown, with less pigment mottling.
- The sweater cuff gained a narrow band.
- The hand is a little larger.

The face, eye, hair, scarf and sweater washes are essentially unchanged.

### The other candidates

- `nb-1`, `nb-2`, `nb-3`: the joints are mended, but the hand went into a pocket, or in `nb-2`
  the arm almost vanished. The sweater was also smoothed.
- `fk-1`, `fk-2` (flux-kontext-pro): rejected. The hair changed to a spiky cut, the overlapping
  knee outlines stayed, an extra hand appeared, and a ground shadow was added.

### Models

- `google/nano-banana`, $0.039 per image: aspect ratio matching the input, PNG output, no seed.
- `black-forest-labs/flux-kontext-pro`, $0.04 per image (Replicate model page): aspect ratio
  matching the input, PNG output, seeds 21 (`fk-1`) and 22 (`fk-2`).

### Prompts

**P5-a** (`nb-1` to `nb-3`):

> Edit this watercolour illustration of a child minimally, only at the joints. Keep everything else exactly as it is: the same face, eye, rosy cheek, hair, red scarf, yellow sweater, brown trousers, dark shoes, the same colours, the same soft watercolour washes and pigment texture, the same thin dark outline, the same proportions, pose and position, side view facing right, plain white background. Fix three things. First, the arm: the sleeve should grow naturally from the shoulder as part of the sweater; remove the rounded outline of the top of the upper arm drawn inside the body, so it no longer looks like a separate capsule pasted on the torso. Second, the legs: each trouser leg is one continuous shape from the hip down to the ankle; remove the outline that curves across the knee where the thigh overlaps the shin, keeping at most a soft fold line, so the legs no longer look like separate rounded pieces. Third, the ankles: the trouser hem meets the shoe cleanly, with no pale skin gap between the trouser and the shoe, at most a little dark sock. Do not redraw or restyle anything else.

**P5-b** (`nb-4`, `fk-1`, `fk-2`): P5-a with a clause to keep the hand and the relaxed stance:

> Edit this watercolour illustration of a child minimally, only at the joints. Keep everything else exactly as it is: the same face, eye, rosy cheek, hair, red scarf, yellow sweater, brown trousers, dark shoes, the same colours, the same soft watercolour washes and pigment texture, the same thin dark outline, the same proportions, pose and position, side view facing right, plain white background. Fix three things. First, the arm: the sleeve should grow naturally from the shoulder as part of the sweater; remove the rounded outline of the top of the upper arm drawn inside the body, so it no longer looks like a separate capsule pasted on the torso. Second, the legs: each trouser leg is one continuous shape from the hip down to the ankle; remove the outline that curves across the knee where the thigh overlaps the shin, keeping at most a soft fold line, so the legs no longer look like separate rounded pieces. Third, the ankles: the trouser hem meets the shoe cleanly, with no pale skin gap between the trouser and the shoe, at most a little dark sock. Keep the hand exactly where it is, visible, hanging relaxed at his side below the sleeve cuff, not in a pocket. Keep the slightly bent, relaxed stance of the legs. Do not redraw or restyle anything else.

### Every image (round 5)

| # | File | Model | Prompt | Cost | Prediction ID | Created (UTC) |
|---|---|---|---|---|---|---|
| 1 | `nb-1.jpg` | google/nano-banana | P5-a | $0.039 | 8ebyqmj5vhrmr0d2agttdzfda0 | 05:51:47 |
| 2 | `nb-2.jpg` | google/nano-banana | P5-a | $0.039 | 4y43p3aaf9rmt0d2agtr44ew4g | 05:51:48 |
| 3 | `nb-3.jpg` | google/nano-banana | P5-a | $0.039 | 49djmrtemhrmy0d2agtsh76ys8 | 05:51:49 |
| 4 | `nb-4.jpg` | google/nano-banana | P5-b | $0.039 | v6mbbyx6f1rmr0d2agtsbcwneg | 05:52:11 |
| 5 | `fk-1.jpg` | black-forest-labs/flux-kontext-pro | P5-b | $0.04 | f7skw05am9rmr0d2agtv20hj9w | 05:52:12 |
| 6 | `fk-2.jpg` | black-forest-labs/flux-kontext-pro | P5-b | $0.04 | j7fbh8xetxrmy0d2agtt6ktgxr | 05:52:14 |

### Total spent

- Round 5: 4 × $0.039 + 2 × $0.04 = **$0.24**.
- All rounds: $0.429 + $0.267 + $0.641 + $0.195 + $0.236 = **$1.77** (cap $3.00). No video.

## Round 6: the child's brushwork on the grown-up and the older man (no generation)

Made by the outside session on 7 December 2026, about 21:20 to 22:05 Seattle, from Roger's words in its conversation:

- After round 4: "可以，但是小孩那种微妙的笔触能不能加到这2个人身上，不用改轮廓但是就是画法笔触" ("can the child's subtle
  brushwork be added to these two, without changing the outlines, only the painting").
- After the first result: "小孩的笔触还是立体一点……特别是头发，不是衣服" ("the child's brushwork is still more
  three-dimensional, especially the hair, not the clothes").
- After the hair: "立体感中老年人强一点" ("more volume for the grown-up and the older man").

Nothing was generated and nothing was spent. The approved figures (round 4's `f-a1`, round 3's `f-d1`) were painted further
by three scripts in `round6-brushwork/tools/`, which change only the fills inside the lines and leave every line as it is:

1. `brushwork.py`: the child's own washes, taken from the illustrator's parts in
   `examples/character-parts-lab/art/original/` (the sweater `torso`, the arm `uarm_near`, the trousers `thigh_near`, the
   scarf `scarf_tail`): each part's colour divided by its median colour, so its soft blooms, gradients and granulation remain
   with their hue. Each fill region of the new figure takes the map of its colour family (yellow, cream, brown, red),
   stretched over the region's box, as a multiply. Skin, white hair, the lines, the shoes and the ground are left alone.
2. `formshade.py`: a soft wash toward the shadow side of each garment, the back and underneath (the figure faces right),
   deeper and warmer where pigment pools, so the clothes read round as the child's do.
3. `hairshade.py`: the hair's volume, the way the child's is drawn. It is darker toward the back and underneath, with a
   soft light on the top front, a little pooling at the back edge and faint strokes along the hair's sweep. White hair is
   shaded toward a warm grey. The hair region is the one its outline encloses around a seed point.

Two levels of volume, for Roger to choose (`formshade.py` strength, `hairshade.py` strength):

- level 1, "强一点": 1.0 and 1.8;
- level 2, "再强一点": 1.6 and 2.6.

The commands, run with Python 3 with numpy, scipy and Pillow, from this folder's parent:

```sh
python3 round6-brushwork/tools/brushwork.py PARTS round4/candidates/f-a1.jpg grown-washes.png 1.0
python3 round6-brushwork/tools/brushwork.py PARTS round3/candidates/f-d1.jpg old-washes.png 1.0
python3 round6-brushwork/tools/formshade.py grown-washes.png grown-form.png 1.6     # level 2 (1.0 for level 1)
python3 round6-brushwork/tools/hairshade.py grown-form.png grown-level2.png 0.497 0.109 2.6 80
python3 round6-brushwork/tools/formshade.py old-washes.png old-form.png 1.6
python3 round6-brushwork/tools/hairshade.py old-form.png old-level2.png 0.46 0.128 2.6
```

`PARTS` is `examples/character-parts-lab/art/original`. The last two arguments of `hairshade.py` are the seed inside the
hair, as fractions of the width and height; the fifth is the line threshold (80 for dark hair, 150 by default for white).

### Files in `round6-brushwork/`

- `grown-up-washes.jpg`, `older-man-washes.jpg`: step 1 only.
- `grown-up-level1.jpg`, `grown-up-level2.jpg`, `older-man-level1.jpg`, `older-man-level2.jpg`: all three steps at each
  level.
- `sheet-washes.jpg`: step 1 beside the child, with close-ups before and after.
- `sheet-hair.jpg`: the hair before and after, beside the child's.
- `sheet-family.jpg`: the child after round 5's joint fix, with the grown-up and the older man at level 1 (top row) and
  level 2 (bottom row). Sent to Roger on 7 December 2026, about 22:05 Seattle; his pick of the level is open.

### Total spent

- Round 6: nothing (no generation).
- All rounds: **$1.77** (cap $3.00).

## Final: Roger's choice (10 December 2026)

Roger, 10 December 2026, about 14:35 Seattle, after the family sheet: "我喜欢下排。继续。" ("I like the bottom row. Go on.")
The bottom row is level 2 of round 6, so the family is now:

- **The child:** round 5's `nb-4` (the joints mended; everything else as the illustrator drew him), `final/child.png`.
- **The grown-up:** round 4's `f-a1` with the child's washes and level 2 volume, `final/grown-up.png`.
- **The older man:** round 3's `f-d1` with the child's washes and level 2 volume, `final/older-man.png`.
- `final/family.png`: the three at one scale (the child 86% and the older man 96% of the grown-up's height).

Each final is on white and cropped to the figure with a margin.

These are still design proposals: the app draws the old figures until new animation frames exist for these designs. Those
frames are a paid generation, started only on Roger's go on a stated budget. The plan is a pilot pack first, then the
rest. The main line packs and ships them.

Spent: $1.77 of the $3 cap, unchanged.
