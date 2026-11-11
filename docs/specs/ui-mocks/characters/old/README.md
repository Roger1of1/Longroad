# The older man: review renders

10 November 2026. The illustrator's older man (`examples/character-parts-lab/characters/old/`; the
[handoff](../../../../handoffs/characters.md), "An unnamed Procreate export" and "Props held: the cane"), her painted parts only.
The reference figure (the first PSD, `young`) is labelled 小孩 and the older man 老人.

| File | Shows |
| --- | --- |
| `check.jpg` | The lab's check sheet: his parts at rest with the pivots and the skeleton, and eight key poses over the reference's light silhouette. |
| `walk.mp4`, `walk-sheet.png` | Walking, 6 s: his own older walk; the cane held in the near hand, its tip touching at the bottom of each step's bob. |
| `stand.mp4`, `stand-sheet.png` | Standing, 30 s: the breathing hold with the picks; his are the older body's table (a look around, a deep breath, …). |
| `rest.mp4`, `rest-sheet.png` | Resting, 15 s: the resting table, the same for both. |
| `look_around.mp4`, `scratch_head.mp4`, `shade_eyes.mp4` (and sheets) | Single actions, 7 s each (the DEBUG preview's clip); the head scratch and shading the eyes with the far hand. |

Through the app's own pose source (`RigPoseSource`, as `-DVFigureBody old` draws him in DEBUG; Release draws the reference), on
Home's gentle slope, composed in Python as `WatercolorFigure` draws it. Regenerate:

```sh
tools/figure-rig/app-probe/run.sh export-home /tmp/young-walk.json walking:6
tools/figure-rig/app-probe/run.sh export-home /tmp/old-walk.json walking:6 --body old    # standing:30, resting:15, standing:7 --clip NAME
/usr/bin/python3 -I tools/watercolor-art/render_figure_home.py --poses /tmp/young-walk.json /tmp/old-walk.json --labels 小孩,老人 \
    --out docs/specs/ui-mocks/characters/old/walk.mp4 --sheet docs/specs/ui-mocks/characters/old/walk-sheet.png --zoom --scale 2
cd examples/character-parts-lab && /usr/bin/python3 tools/character.py check old     # characters/old/check.jpg
```
