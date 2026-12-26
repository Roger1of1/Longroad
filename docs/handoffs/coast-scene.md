# The coast that moves with his steps, on the scene Home (handoff, 25 December 2026)

The specification is [the plan](../plans/2026-12-25-coast-and-pages.md), section 3; this note says what was built, what was decided
where the plan is silent, and what is left. The work around it is [coast-and-pages.md](coast-and-pages.md).

## What this lane builds

On the scene Home (the Internal, Beta and Debug builds) he walks along the coast the owner liked: a bay with a lighthouse far off,
dunes, a sandy path and grass in front of his feet. The path moves back under him by exactly what his planted shoe covers, and the
rest moves with it, slower the farther off it is. Release, the classic Home, the onboarding example and the widgets draw as before.

1. `tools/coast/`: the source art and where it comes from, and the bake that writes `App/Coast/`.
2. The pack (`tools/drawn-home/pack.py`): walks and runs at 30 drawings a second, and for every clip how much ground each drawing
   covers.
3. The pure layout of the four layers and the road's distance (`Sources/SceneRendering`), the views, the light of the day, the
   evening and the night, the road and the sky that are not known, the Recovery page's scale (one road that steepens, with today's
   person on it), and the ink for words and the grabber on the grass.
4. The probe that composes the real art with the Swift layout's numbers, and its pictures.

## State

- Done: 1, the art. `tools/coast/bake.py bake|check` writes and checks `App/Coast/` (28 pictures and `coast.json`, 3.30 MB of the
  5 MB allowed); the folder is a resource of Debug, Internal and Beta, left out of Release by name and by the release harness.
- Done: 2, the pack. `App/DrawnHome/` carries the walks and runs at 30 drawings a second and, for every clip that walks, the ground
  each drawing covers (`road`; `tools/drawn-home/road.py`, `pack.py road|check`); the app reads it (`SceneFrameTable.Clip.road`).
  The folder grows from 27 to 29.6 MB. The child's walking day plays `child.walk`.
- Done: 3, first half. The road's distance (`SceneFramePlayhead.travelled`; each picture's own `SceneFigurePlayer`), the pure table
  and layout (`SceneCoastTable`, `SceneCoastLayout`, `SceneCoastLight`), the pictures (`SceneCoast`), the views (`WatercolorCoast`) with
  day, evening, night, and the pale road and sky; the scene Home draws it (`HomeCoast`, `SceneHomePicture`). SceneRendering 3.42.0.
- Done: 4, the probe's pictures. `tools/coast/probe.py look --out DIR [SHEET ...]` draws what the app draws, at the places the app's own
  Swift gives (`tools/figure-rig/app-probe/run.sh export-coast`): the sheets `slopes`, `lights`, `phones`, `unknown`, `poses`, `feet` (close
  round his shoes) and `headers` (the pages' heads).
- Next: the ink on the grass, the Recovery page's scale as a view, the probe's check of joins and corners.
- Open: nothing yet.

### For the lane of the pages

A page's header is a `SceneView` in one of the close-up compositions; these environment values make it stand on the coast:

- `.environment(\.sceneFigureFrames, DrawnHome.frames)` and `.environment(\.sceneCoast, HomeCoast.coast)`: both are nil in Release,
  which paints today's hill and the illustrator's figure. With a figure in the picture the coast is drawn only where the frames are; a
  picture of the backdrop alone (`SceneLayers.backdrop`, the sky's header) needs the coast only and draws it at rest.
- `.environment(\.sceneCoastTower, 0.64)`: where across the header the lighthouse stands before he has walked, a share of the width
  (0.64 the hill, 0.87 you, 0.9 the sky); nil, Home's 0.84.
- No sun, cloud or rain on the headers but Energy's: that is your layout's (`PlaceholderLayout.showsSkyPiece`), and the coast follows it,
  as it draws the piece through `WatercolorBackdrop` (`drawsPieceAlone`). There is no switch for it in the environment.
- Nothing to do for the walk: every `SceneView` has a player of its own (`SceneFigurePlayer`), so a header does not disturb the Home
  waiting under it, and its road begins where the lighthouse stands. `\.sceneFigurePlayer` is only for a host that rebuilds its picture
  in place and wants the road to go on (`SceneHomePicture`).
- The coast takes the header's ground line and the child's drawn height from `PlaceholderLayout`; the bay hangs from the top only in
  `.fullScreen`, in every other composition it stands on the ground line, or lower where the lighthouse would be cut. It is cut at the
  picture's edges, he is not.

## Decisions

- **The owner's yes to the moving coast and its AI-made bay** came at about 19:12 Seattle on 25 December 2026: D-UI-27, and
  `tools/coast/source/PROVENANCE.md`. Still not recorded: the image tool and its terms, and how the dunes, the path and the grass
  were made.
- **Not built, by the owner's decision of the same evening** (Home stays as clear as it was before the clarity pass; the lane
  `claude/coast-home` does that): the foot card's road mark and the path that brightens at a touch (plan 3.4, first and last
  points). `SceneKeyRow`, `SceneHighlight` and the highlight in `WatercolorBackdrop` are left as they are for that lane to remove; the
  coast does not know them.
- **Night is painted, not filtered.** Each row of the bay by night takes the colour today's night sky has at that height on Home
  (`watercolor-sky-*-dark.png`, one for each weather), the water a deep blue of its own, and the painting's relief lies over it; the
  strips darken by the ratio of today's night hill to its day. The lighthouse stays pale; no lamp is lit in it, as nothing says so.
- **The evening at the top of a page** (the lead, 25 December, late): the picture is low, so the night dims the whole of it at once, the
  top a little ahead (falling to the horizon it was a dark band over a light picture), and the water is rose and violet within 15% of
  the height under the horizon. And the bay stands lower there wherever the lighthouse would be cut, with 8 pt of sky over its lantern:
  30 to 37 pt lower for the child and for whoever sits, a few points for the older man and on the downhill road.
- **Pale** (an unknown road or sky) is the same art thinned on the page's paper: 30% of its pigment by day, half by night. The dashes of
  an unknown road turn from ink to chalk at once, at 0.62 of the night: mixed of the two they were the gray of the path at 18:45.
- **The bay's soft gradients are encoded finer** (WebP 98 by night and pale, 93 for the rest): at 90 a night sky stood in blocks.
- **The stops and starts stay at 15 drawings a second**; the road moves with them, drawing by drawing. At 30 they exist on
  `claude/v4-motion` only (`docs/specs/ui-mocks/v4-motion-2026-12-15/round2/`): 238 more frames, about 7 MB more in the app and 38 MB
  more of sources in the repository. Whether he looks jerky as he sets off or stops is for the phone to say.
- **The older man sets off at 32 pt a second and walks on at 79**: his start is drawn at less than half his walk's pace, and the road
  goes by the shoe. Before, on a road that stood still, it did not show. Look at it on the phone; the cure would be to play his start
  faster, a change of the figure's own motion.
- **The Recovery page's scale is one road** that steepens from left to right (the lead, later the same evening: three first-time
  readers took the four small roads of the plan for four nights that looked alike). It is baked by day and by night,
  `coast-scale.webp` and `coast-scale-night.webp`, 298 x 104 pt; `coast.json` gives where each tier's person stands on it.

## Checks

| check | result |
| --- | --- |
| `tools/coast/bake.py check` (Pillow 13.0.0, libwebp 1.6.0) | clean: 28 pictures, 3.30 MB, as their sources |
| `tools/coast/tests/test_bake.py` | 18 tests, OK |
| `tools/drawn-home/pack.py check` | 28 clips checked, 29.57 MB |
| `tools/drawn-home/tests/test_pack.py`, `test_road.py` | 31 and 8 tests, OK |
| `tools/linux-check/run.sh --filter "SceneFrame\|SceneMoves\|FigureReach"` | 54 tests passed |
| `tools/linux-check/run.sh --filter BuildVariantGuardTests` | 20 tests passed |

## For the Mac round and the phone
