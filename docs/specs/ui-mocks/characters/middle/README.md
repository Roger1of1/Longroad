# The grown-up: review renders

11 November 2026. The illustrator's grown-up (`examples/character-parts-lab/characters/middle/`; the
[handoff](../../../../handoffs/characters.md), "The grown-up and his coat"), her painted parts with stand-ins for his far arm and
for his coat's part below the hips (the `skirt` slot). The reference figure (the first PSD, `young`) is labelled 小孩, the grown-up 大人 and the
older man 老人: the first family's three painted ages.

| File | Shows |
| --- | --- |
| [`check.jpg`](../../../../../examples/character-parts-lab/characters/middle/check.jpg) (the lab's own copy) | The lab's check sheet: his parts at rest with the pivots and the skeleton, and eight key poses over the reference's light silhouette. |
| `clips.jpg`, `poses.jpg` | Every clip (six frames each) and every pose of `clips/poses.json` on him, the reference light behind. |
| `walk.mp4`, `walk-sheet.png` | Walking, 6 s: his own middle walk; the coat opens over each stride and closes as the legs pass. |
| `stand.mp4`, `stand-sheet.png` | Standing, 30 s: the breathing hold with the picks (his are the product's table; the older man's his calmer one). |
| Resting and reading | Since 11 November 2026 every body sits on the ground for both: [`bodies-run-seat.jpg`](../../actions/bodies-run-seat.jpg) and [`bodies-sit-stand.mp4`](../../actions/bodies-sit-stand.mp4). The standing rest rendered here first (`rest.mp4`, `rest-sheet.png`) was removed on 12 November 2026 (git history). |
| `sit_down.mp4`, `kick_stone.mp4` (and sheets) | Single actions, 10 s and 7 s (the DEBUG preview's clip, no seat drawn): sitting down, the coat on the lap and hanging from the knees and the hips; kicking a pebble, the coat following the kicking leg. |

Through the app's own pose source (`RigPoseSource`, as Home draws him on a grown-up's day since 11 November 2026, and `-DVFigureBody middle` in DEBUG),
on Home's gentle slope, composed in Python as `WatercolorFigure` draws it. Regenerate:

```sh
tools/figure-rig/app-probe/run.sh export-home /tmp/young-walk.json walking:6
tools/figure-rig/app-probe/run.sh export-home /tmp/middle-walk.json walking:6 --body middle  # standing:30, standing:10 --clip NAME
tools/figure-rig/app-probe/run.sh export-home /tmp/old-walk.json walking:6 --body old
/usr/bin/python3 -I tools/watercolor-art/render_figure_home.py --poses /tmp/young-walk.json /tmp/middle-walk.json /tmp/old-walk.json \
    --labels 小孩,大人,老人 --out docs/specs/ui-mocks/characters/middle/walk.mp4 \
    --sheet docs/specs/ui-mocks/characters/middle/walk-sheet.png --sheet-every 1.5 --zoom --scale 2
cd examples/character-parts-lab && /usr/bin/python3 tools/character.py check middle     # characters/middle/check.jpg
node tools/character_check.js sheets /tmp/sheets middle                                 # middle-clips.jpg, middle-poses.jpg
```
