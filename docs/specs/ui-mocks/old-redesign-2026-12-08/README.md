# Older-man redesign proposals (8 December 2026)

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
