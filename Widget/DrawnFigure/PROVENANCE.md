# The drawn-figure prototype's drawings: where they come from

Not bundled: project.yml's widget target excludes this file in every configuration. The table the widget reads is
`drawn-figure.json` beside it; the first paragraph below was its `provenance` field until 17 November 2026.

| Drawing (`drawn-figure.json` key) | File | Made by |
| --- | --- | --- |
| standing | `drawn-standing.png` | AI (Seedream 5 Pro) |
| walking | `drawn-walking.png` | the illustrator, by hand: her original painting, not generated |
| knees | `drawn-knees.png` | AI (Veo 3.1, face by Seedream 5 Pro) |
| seated | `drawn-seated.png` | AI (Seedance 2.0) |
| seatedYawn | `drawn-seated-yawn.png` | AI (Seedream 5 Pro, from the seated drawing) |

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
