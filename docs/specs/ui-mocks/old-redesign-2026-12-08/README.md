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

## Total spent

11 images × $0.039 = **$0.43** (budget cap $3.00). No video.
