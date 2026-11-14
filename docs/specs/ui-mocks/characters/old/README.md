# The older man: review renders

10 November 2026; the walk, the stand and the clips re-rendered 11 November 2026 for his stepping cane and still back hand (Roger:
"老人背后的那个手不用动，前面那个手应该提起拐杖去走"). The illustrator's older man (`examples/character-parts-lab/characters/old/`; the
[handoff](../../../../handoffs/characters.md), "An unnamed Procreate export" and "Props held: the cane (version 2)"), her painted
parts only. 之前 is his walk and stand as of 10 November 2026 (the cane held in one pose, the back arm swinging), 现在 as now; the
reference figure (the first PSD, `young`) is labelled 小孩 and the older man 老人.

| File | Shows |
| --- | --- |
| [`check.jpg`](../../../../../examples/character-parts-lab/characters/old/check.jpg) (the lab's own copy) | The lab's check sheet: his parts at rest with the pivots and the skeleton, and eight key poses over the reference's light silhouette. |
| `walk.mp4`, `walk-sheet.png` | 之前 / 现在, walking 8 s: now the cane lifts, swings forward and plants with his far foot's step, its tip staying on one spot of the ground as he passes over it; his back hand stays behind his back. |
| `walk-cane-close.mp4`, `walk-cane-close-sheet.jpg` | 现在, a close-up of two walking cycles (2.3 s; the sheet one frame every 0.1 s): the cane's lift, swing and plant, the arm working it. |
| `stand.mp4`, `stand-sheet.png` | 之前 / 现在, standing 15 s: the breathing hold with his table's picks; now the cane stays planted in front of him while the breath moves the body. |
| `walk-with-boy.mp4`, `walk-with-boy-sheet.png` | 小孩 / 老人, walking 8 s. |
| Resting and reading | Since 11 November 2026 every body sits on the ground for both, the older man with his cane put down behind him: [`bodies-run-seat.jpg`](../../actions/bodies-run-seat.jpg) and [`bodies-sit-stand.mp4`](../../actions/bodies-sit-stand.mp4). The standing rest rendered here first (`rest.mp4`, `rest-sheet.png`) was removed on 12 November 2026 (git history). |
| `look_around.mp4`, `scratch_head.mp4`, `shade_eyes.mp4` (and sheets) | 小孩 / 老人, single actions, 7 s each (the DEBUG preview's clip); the head scratch and shading the eyes with the far hand, which comes from behind his back. |

Through the app's own pose source (`RigPoseSource`, as Home draws him on an old-timer's day and `-DVFigureBody old` in DEBUG), on
Home's gentle slope, composed in Python as `WatercolorFigure` draws it. 之前 comes from the code at `93da9843`. Regenerate:

```sh
tools/figure-rig/app-probe/run.sh export-home /tmp/old-walk.json walking:8 --body old    # standing:15, standing:7 --clip NAME
tools/figure-rig/app-probe/run.sh export-home /tmp/young-walk.json walking:8
/usr/bin/python3 -I tools/watercolor-art/render_figure_home.py --poses /tmp/young-walk.json /tmp/old-walk.json --labels 小孩,老人 \
    --out docs/specs/ui-mocks/characters/old/walk-with-boy.mp4 --sheet docs/specs/ui-mocks/characters/old/walk-with-boy-sheet.png --zoom --scale 2
/usr/bin/python3 -I tools/watercolor-art/render_figure_home.py --poses /tmp/old-walk.json --labels 现在：两步拐杖 --seconds 3-5.32 \
    --out docs/specs/ui-mocks/characters/old/walk-cane-close.mp4 --sheet /tmp/close.png --sheet-every 0.1 --zoom --scale 3
cd examples/character-parts-lab && /usr/bin/python3 tools/character.py check old     # characters/old/check.jpg
```
