# The drawn-figure prototype's drawings: where they come from

Not bundled: project.yml's widget target excludes this file in every configuration. The table the widget reads is
`drawn-figure.json` beside it; the first paragraph below was its `provenance` field until 17 November 2026.

| Drawing (`drawn-figure.json` key) | File | Made by |
| --- | --- | --- |
| standing | `drawn-standing.png` | AI (Seedream 5 Pro) |
| standingYawn | `drawn-standing-yawn.png` | AI (Seedream 5 Pro, from the standing drawing) |
| walking | `drawn-walking.png` | the illustrator, by hand: her original painting, not generated (colour brought to the others') |
| knees | `drawn-knees.png` | AI (Veo 3.1, face by Seedream 5 Pro) |
| seated | `drawn-seated.png` | AI (Seedance 2.0 frame, re-posed by Seedream 5 Pro) |
| seatedYawn | `drawn-seated-yawn.png` | AI (Seedream 5 Pro, from the re-posed seated drawing) |

Prototype drawings of the child (D-UI-21), 17 November 2026, generated on Replicate from the illustrator's originals (she agreed
to their use as the reference) and the rig's key poses: standing, Seedream 5 Pro (pose from the stand key, likeness from her
character sheet); knees, a Veo 3.1 first/last-frame in-between of the hips-back and land keys, its face repainted by Seedream 5
Pro; seated, a frame (2.6 s) of a Seedance 2.0 first/last-frame clip from the knees drawing to the land key. Matted from a blue
key with tools/figure-frames/ingest/matte.py; originPx is figure space's origin (the ground point under the standing hip;
FigureRig units, one PSD pixel) in each PNG's pixels, the ground taken at the lowest opaque row. seatedYawn: the seated drawing
with a yawn (the near hand over the mouth, the eye shut, the head tilted up) repainted by Seedream 5 Pro, the illustrator's
character sheet as the style reference.

walking (`drawn-walking.png`, 17 November 2026): **the illustrator's own hand-painted original, not generated.** Her child as
she painted it, mid-stride, side view, facing right: her 20 original parts (`examples/character-parts-lab/art/original/*.png`,
untouched, already with alpha) each at its box in `examples/character-parts-lab/art/parts.json` on her 2571 x 1668 PSD canvas,
in her layer order (`layerIndex`, bottom to top), as the character sheet of `tools/figure-frames/kit/make_kit.py` (branch
`claude/v3-figure-frames`) composes them, but on a transparent background instead of white (no matte). The composite's ink
covers PSD x 556–1198, y 288–1456. Scaled with Pillow 12.3.0's Lanczos (premultiplied alpha) on a grid where an image pixel is
exactly 0.48 PSD pixels' worth (`pxPerUnit` 0.48; a figure unit is one PSD pixel), then cropped so that every pixel with any
alpha is 6 px inside the edge: 326 x 577 px, its top-left corner at PSD (537.5, 270.833). `originPx` [133.68, 568.88]: x from
her `hip` landmark (`examples/character-parts-lab/art/landmarks.json`, PSD pixels: 816, as FigureRig's `FigureOrigin.drawnHip`),
y from her ground line, the bottom edge of the composite's lowest opaque row (row 1455, the near sole, so y 1456; her landmark
`heelN` is at the same y), each as (PSD − corner) × 0.48. The far foot is drawn toe-down behind, about 22 PSD px (11 image px)
above that line, as she painted it.

Revised the same day after the idle-action research (`reports/Idle animation for a glanceable pet.md` outside the repository;
its recommendations: hands on knees only after exercise, tired keeps the head up and yawns, every still must read as a one-colour
silhouette at about 60 pt) and Roger's notes:
- **standingYawn** (`drawn-standing-yawn.png`, new): the standing drawing repainted by Seedream 5 Pro (2K) with the illustrator's
  character sheet as the style reference: the near hand loosely in front of the open mouth, fingers curled, the elbow forward at
  chest height (a gap between arm and body), the head tipped back, the eye shut; at mouth height, so it never reads as a wave (a
  first try with the hand raised high did, and was dropped). Same framing as standing: 0.9375 px a unit at 2000 px, origin x
  1020.8, ground at the lowest opaque row.
- **seated** (`drawn-seated.png`, replaced): the seated frame re-posed by Seedream 5 Pro: leaning back on the far hand, knees up
  with a clear gap before the chest, the near hand on the knee (the tight hug of the first version shrank to a blob in
  silhouette). Framing as before (0.9375 px a unit at 2000 px from the 960 px clip frame, origin x 1020.8).
- **seatedYawn** (`drawn-seated-yawn.png`, replaced): the new seated drawing yawning, the near hand loosely in front of the mouth
  with the elbow out (the first version's flat hand over the mouth merged with the head in profile).
- **walking** (`drawn-walking.png`, colour only): Roger preferred the generated drawings' brighter, more vivid colour, so her
  painting's colour was brought to theirs, its pixels and alpha otherwise unchanged: per pixel in HSV, value x1.05; yellows (hue
  25–60 degrees) turned 4 degrees towards yellow with saturation x1.12; every other hue saturation x1.25. Measured on the coat:
  hue 39.3 -> 43.3 degrees, saturation 0.53 -> 0.60, value 0.92 -> 0.96 (the standing drawing's: 42.9, 0.60, 0.97).
