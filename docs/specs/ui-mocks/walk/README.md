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
| `walk-review.html` | Self-contained page: the three side by side at app scale (the figure 110 pt tall, as on Home) or one close-up that follows the figure; watercolor or plain background; 5° or level; normal, half or quarter speed. Captions in Chinese. | 1.75 MB |
| `walk-ABC.gif` | The three side by side at app scale, starting together; C arrives first. 7.0 s, 30 fps. | 1.5 MB |
| `walk-A.gif`, `walk-B.gif`, `walk-C.gif` | One variant each at 1.5× app scale, walking once across a Home-shaped picture. 7.4 s, 6.5 s, 5.2 s, 30 fps. | 1.1–1.4 MB each |

The page and the GIFs use only the illustrator's parts and the app's own art: `watercolor-sky-clear`, `watercolor-hill` and
`watercolor-sun` from `Sources/SceneRendering/Resources`, the wash masks `wash-edge` and `wash-rim` (and `tour-wash-edge`,
`tour-wash-rim` for the wide close-up) from `App/Assets.xcassets`. The close-up adds small pencil ticks on the ground so a sliding
foot would show. Every GIF starts and ends with the figure off the picture, so it loops without a jump.

## Rebuild

```sh
python3 examples/character-parts-lab/lab/build.py --review
node examples/character-parts-lab/tools/walk_review_media.js docs/specs/ui-mocks/walk/walk-review.html docs/specs/ui-mocks/walk
```

Build-time tools only (Playwright with Chromium, ffmpeg). Frames are rendered on Linux Chromium (SwiftShader); Safari draws the
same page at the screen's own resolution.
