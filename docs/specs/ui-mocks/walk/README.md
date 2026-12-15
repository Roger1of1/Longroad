# Normal walk: review media

Roger's request of 28 October 2026: get the normal walk right, a somewhat larger-amplitude walk from the original figure's leg
design. Three walks of the illustrator's figure (young, Steady, a 5° slope), on the app's watercolor picture, at 30 fps.
The numbers, the motion spec and how B and C were derived are in
[`examples/character-parts-lab/README.md`](../../../../examples/character-parts-lab/README.md#walk-variants-28-october-2026);
the parameter sets are in [`walk-variants.json`](../../../../examples/character-parts-lab/walk-variants.json).

| Variant | Caption | What changes |
| --- | --- | --- |
| A | A：现在的步子 | The parts lab's version 5, as reviewed on 24 October. |
| B | B：大一点（建议） | Stride +15 % at the same beat (1.18 s), more lift in swing, arm swing 23°; stands up on the stance leg. Recommended. |
| C | C：再大一点 | Stride +30 %, a quicker beat (1.08 s), lift and arm swing (26°) to match; about the largest natural walk for these legs. |

## Files

| File | What | Size |
| --- | --- | --- |
| `walk-review.html` | Self-contained page: the three side by side at app scale (the figure 110 pt tall, as on Home) or one close-up that follows the figure; watercolor or plain background; 5° or level; normal, half or quarter speed. Captions in Chinese. Rebuilt on 12 November 2026 with `build.py --review` (it inlines today's rig and art; the GIFs are the 28 October renders). | 2.5 MB |
| `walk-ABC.gif` | The three side by side at app scale, starting together; C arrives first. 7.0 s, 30 fps. | 1.5 MB |
| `walk-A.gif`, `walk-B.gif`, `walk-C.gif` | One variant each at 1.5× app scale, walking once across a Home-shaped picture. 7.4 s, 6.5 s, 5.2 s, 30 fps. | 1.1–1.4 MB each |

The page and the GIFs use only the illustrator's parts and the app's own art: `watercolor-sky-clear`, `watercolor-hill` and
`watercolor-sun` from `Sources/SceneRendering/Resources`, the wash masks `wash-edge` and `wash-rim` (and `tour-wash-edge`,
`tour-wash-rim` for the wide close-up) from `App/Assets.xcassets`. (Since 14 December 2026 the two wide masks are the parts
lab's own, `examples/character-parts-lab/lab/backdrop/`: the app stopped drawing a wash edge on its wide picture on 23 November
2026.) The close-up adds small pencil ticks on the ground so a sliding foot would show. Every GIF starts and ends with the figure off the picture, so it loops without a jump.

## Rebuild

```sh
python3 examples/character-parts-lab/lab/build.py --review
node examples/character-parts-lab/tools/walk_review_media.js docs/specs/ui-mocks/walk/walk-review.html docs/specs/ui-mocks/walk
```

Build-time tools only (Playwright with Chromium, ffmpeg). Frames are rendered on Linux Chromium (SwiftShader); Safari draws the
same page at the screen's own resolution.

## In the app (branch `claude/walk`)

The app's own output, not the lab's: the poses come from the app's pose source (`RigPoseSource` over `FigureRig`, walk set C,
strip tolerance 3 px), run off the Mac by `tools/figure-rig/app-probe`, and each frame is composed as the app draws Home: the
watercolor picture inside Home's insets, the figure drawn strip by strip as `WatercolorFigure` draws it, then Home's wash edge,
rim and recess on the pad.

| File | What | Size |
| --- | --- | --- |
| `app-walk-C.gif` | Home's normal state (young body, Steady, the gentle 5° slope) at 1.5× app scale, the figure walking in place at u = 0.62 as on Home (Home keeps the figure at its place on the hill; only a focus walk moves it along). 65 frames at 30 fps, two cycles of C; the secondary motion's beat does not repeat exactly, so the loop's seam may show a small jump. Re-rendered on 30 October 2026 from the current code (the eye white under the features while walking). | 0.65 MB |
| `render-rest.png` | The illustrator's drawn pose (`RestPoseProvider`, which the app drew on 30 October for standing, running, reading and resting; since then each posture plays the rig: the breath, the run, the ground seat) on Home's picture, light and dark, @2x. Re-rendered on 30 October 2026: the drawn pose now stands with its hip over the ground point, as the walk does (`FigureOrigin`), 4 pt further back than before. | 0.7 MB |

```sh
tools/figure-rig/app-probe/run.sh export /tmp/walk-poses.json 65
python3 -I tools/watercolor-art/render_figure_walk.py --poses /tmp/walk-poses.json
python3 -I tools/watercolor-art/render_figure_still.py
```

Needs the Swift toolchain (Linux or a Mac) and a Python with Pillow. Python resamples the images (bicubic, 4 × 4 supersampled
clips) where the app uses Core Graphics, so edges can differ by a fraction of a pixel; the composition and the poses are the
app's.
