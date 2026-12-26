# The sky in the coast's paint (handoff, 26 December 2026)

Lane `claude/soft-sky`. The specification is [the plan](../plans/2026-12-26-picture-alone-and-living-widget.md), section 3 (D-UI-32); this note says what was
built, what was decided where the plan is silent, and what is left.

## What this lane builds

The sun, the cloud, the rain and the moon, painted again so that they belong to the watercolour coast behind them: no ink line, no strokes for rays, wet washes
with the bay's own colours and a soft light round the sun and the moon. By our own painter (`tools/watercolor-art/build_sky_pieces.py`), wherever the pieces are
drawn: Home, the Energy page's header, Details' cards, the widget and the classic Home.

## State

- Done: the painter; three directions on the real pictures (the lead chose the first: a pale sun with a warm wet light, a white cloud with a blue shadow, a
  crescent with its soft light); the chosen set painted, placed and drawn everywhere, by day, at dusk and at night, light and dark; its life; the tests and the
  checks that held the old art; the Energy page's nudge; `claude/coast-and-pages` as of c0120640 merged in (the composition of the living widget).
  SceneRendering 3.44.0 (the lead sets the number again at the join).
- Next: nothing of this lane's.
- Open: the Mac round and the phone (below). `SceneLayoutMetrics.LivingSky.fairCloud` keeps its corner at 0.47 on this branch; the cloud as painted has 0.33,
  which the living widget's lane sets.
- Open at the join: `claude/coast-and-pages` has gone on (455a5ba3, the new Home, D-UI-30: the child 220 pt high, the road's low end at 0.765 of the height, the
  sky's piece at 0.32), and this sky has not been seen on that Home. The four Home cases of `SceneCoastTests` still hold the places of the old one, the coast's
  as well as the sky's. Only the Mac runs them, and there they will fail until their places and colours are taken anew from `tools/coast/probe.py` on the joined
  tree. `git merge-tree` finds two conflicts: `SceneRendering.swift` (keep both paragraphs) and `check_scene_picture.py` (this lane's loop over `sky_paint`,
  with the new Home's limit of 0.25).

## How it is drawn

- **Nine files**, 280,711 bytes (seven, 209,664 before; the limit was half as much again, 314,496): the sun (one file: it never shines at night), the moon (pale
  paint for the night's sky; for a light card the paper left bare in a dab of blue), the fair cloud, the rain's cloud and the rain (day and night each). The
  painter is seeded, and `--check` holds the files to it.
- **The paint** lies on the coast's own paper grain. The sun is paper left nearly bare in a deeper edge that runs out into the sky; a cloud has a found edge
  above and a lost one below.
- **Places** (`WatercolorSky`, copied in `scene_picture.py`), in weather sizes, 48 pt on Home: the fair cloud is 2.13 wide as seen and stands before the sun's
  lower third; the rain's cloud is 2.21 wide, a step darker than its sky, over a veil that falls from its foot. Both lean toward the picture's edge and are
  turned over in the left half of the sky, so that toward him no piece reaches further than the sun's light (0.893, as before). `SceneGeometry.skyPlace` and
  with it the touch follow the pieces.
- **The hours.** The clouds and the rain take a share of the evening's glow, and pass to the night's paint as the sky at their height does
  (`SceneDaylight.night(at:band:)`). By the clock alone a cloud was half night's paint at 18:45, on a sky that had a fifth of the night at that height, and
  melted into it.
- **Its life** (`SkyLife`). A second coat of the sun's light comes and goes over 16 s, a third as strong at most, where the rays turned and stretched. The
  clouds sway and the rain falls as before; the rain's two copies are added, so that the veil keeps its depth between them. The stars twinkle, and stand clear
  of the cloud. At rest and under Reduce Motion everything is as painted.

## Decisions

- **One set for every build.** The classic Home was looked at with the new pieces: clear, cloudy and rain, six hours, light and dark. They sit in its painted
  wash as well as on the coast. The wide clouds run a little under the picture's torn edge there, as they would on a painted sheet. The files and the geometry
  are the same for all, so there is nothing to guard.
- **The rain has a cloud of its own.** One cloud for two weathers had to be gray in both. By lightness (0 to 100, at noon) the fair cloud is 94 above and 81
  below on a sky of 88, and the rain's 67 and 56 on a sky of 79: the three states differ without their colour too.
- **How much the cloud hides**: 0.30 to 0.38 of the sun and 0.26 to 0.48 of the crescent, through the whole sway, on both sides, at the sizes of the header,
  Home and the classic Home. The lead's limits are a quarter and a half, and `test_sky_pieces.py` measures them on the paint.
- **What counts as a piece's paint** is what one sees: thinner than a sixth it is sky (`check_scene_picture.py`). The old art ended in a line and was counted to
  its last pixel.
- **The Energy page's rain is moved a little to the left**, as its cloud was (`EnergySky`, 0.035 of the width; the lead's word): both clouds lean to the right
  there. A test reads the number from the page and holds every piece within two points of the middle of its words.
- **What the piece takes of the small living widget**, whose weather size is 0.165 of the side: from the piece's place 0.147 of the side toward him and 0.218
  toward the edge; 0.147 up; 0.147 down, or 0.205 while the sun sinks. The lighthouse stands clear of all of it in every picture made.

## What I would still change

Not needed for the join; no more rounds were made on the art after the lead's choice.

- **The rain's cloud at night** is the quietest of the six: 40 above and 28 below on a sky of 31, so its foot melts into the dark. On Home that is right. In the
  small widget I would make it a step lighter.
- **The fair cloud when it is large** (the classic Home, 65 pt): its heads are two, and the line between them is smooth. A third, lower head on the side of the
  picture's edge would make it less of a hill.
- **The veil of rain** starts again after a fifth of its height. Who looks at it for a minute may see the same strokes come back; a second sheet of strokes, by
  day and by night, would hide it for about 36,000 bytes more, a little over the limit.

## Checks

On Linux, 26 December 2026, on the merged tree.

| What | Command | Result |
| --- | --- | --- |
| Types, against the stub SDKs | `tools/linux-check/app-typecheck/build-ui.sh`, `typecheck.sh all both` | SceneRendering, its tests, the app and the widget in debug, release, internal and beta: 0 errors, 0 warnings (run before the rain's cloud was raised by 0.002 of its size) |
| Unit tests | `tools/linux-check/run.sh --filter 'SceneRenderingTests\|WidgetCoreTests\|AppPresentationTests\|NotebookColorTests\|Guard'`, then `DirectorTests` | 826 tests in 130 suites pass; 4 pass |
| The tools' copy of the layout | app-probe `export-layout`, then `check_scene_picture.py --layout` | 156 layouts, 166,668 values match the Swift; the nine sheets hold their paint where `WatercolorSky` says |
| The person clear of the sky | app-probe `Probe check-picture` | all passed |
| The painted widget | `render_widget_words.py check` and `layout` | words 4.95:1 at the least (4.5 wanted); 119,952 values match the Swift |
| The living widget | `render_living_widget.py check` and `layout` | the lighthouse whole in sight; 1.3 pt of sky over the grass at the least (1 wanted: a cloudy sky on the steepest road, medium); 197,568 values match the Swift |
| The coast behind it | `tools/coast/probe.py check`, `tools/coast/bake.py check` | 163 pictures, 0 faults; clean, 4.49 of 4.60 MB decoded at most |
| The painter | `build_sky_pieces.py --check` | nine files, 280,711 bytes, match |
| The tools' own tests | `tools/linux-check/python-tests.sh` | all pass but one, the repository's hygiene: 186 links into folders this worktree leaves out. The widget bake's are skipped (no fontTools here) |
| The rig | `tools/figure-rig/intake.py --check` | the goldens match; it stops at `test_motion_tune.js`, whose files lie in such a folder too |
| The words' table | `python3 tools/strings.py check` | clean |
| **Not run** | the Mac's tests and builds; the words' contrast on the pages (`check_scene_ink.py`, `tools/coast/ink.py`) since the last changes | on an earlier tree of this lane every word had 4.54:1 or more |

## For the Mac round and the phone

- **The tests Linux cannot run.** `SceneCoastTests` draws Home and the living widget in SwiftUI and holds them against the tools' colours; it has places on the
  sky's pieces now, two pictures of them with a cloud at 18:45, where the day's and the night's paint are added. Its three widgets are drawn in the living
  composition since the merge (in the framed one the coast is not drawn any more). `SceneDaylightRenderingTests` holds the evening's light on the sun and the
  clouds, and the moon's two files. Two of their numbers were the old yellow sun's: they are taken anew from the tools and the source here, and have not run.
- **The build**: no warning in the four configurations; the widget's memory step (its coast and the sky's pieces, 4.49 of 4.60 MB decoded at most by
  `tools/coast/bake.py check`).
- **Pictures**: every UI screenshot with a piece of sky is new, the public build's too.
- **On the phone, Home**: clear, cloudy and rain, by day, between 18:00 and 19:00, and at night. The sun's light should come and go so slowly that one does not
  see it start; the clouds drift; the rain's veil falls without a flicker where one copy hands over to the next. Under Reduce Motion all of it stands still.
- **Elsewhere**: the Energy page's header (each piece over its own words), Details' tiles on a light and a dark card, the small and the wide widget, the widget
  tinted and on the Lock Screen (one ink), and the classic Home of the public build.
- **The touch**: a finger on the sun, on the cloud and on the rain opens Energy; the sky beside them opens nothing.

## For the papers

- `docs/progress.md` and `CHANGELOG.md` (the public build's sky changes too), D-UI-32 (done; one set for all pictures), `docs/README.md` (a row for this note),
  and the phone's lines above in `docs/field-validation.md`.
- The store's screenshots made before this show the old sun.
- The frozen mock-ups (`docs/specs/ui-mocks/`: `home-clarity`, `yellow-pad`, `paywall-v2`, `product-v3`) read the package's pieces by name. Rebuilt, they would
  draw the new ones at the old proportions.
