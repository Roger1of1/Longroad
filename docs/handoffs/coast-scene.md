# The coast that moves with his steps, on the scene Home (handoff, 25 December 2026)

The specification is [the plan](../plans/2026-12-25-coast-and-pages.md), section 3; this note says what was built, what was decided
where the plan is silent, and what is left. The work around it is [coast-and-pages.md](coast-and-pages.md).

## What this lane builds

On the scene Home (the Internal, Beta and Debug builds) he walks along the coast the owner liked: a bay with a lighthouse far off,
dunes, a sandy path and grass in front of his feet. The path moves back under him by exactly what his planted shoe covers, and the
rest moves with it, slower the farther off it is. Release, the classic Home, the onboarding example and the widgets draw as before.
(Since 28 December 2026 the App Store build has the scene Home and the coast as the others do, D-UI-34: what this page says of Release
below, that it leaves the pictures out and paints the hill, is history.)

1. `tools/coast/`: the source art and where it comes from, and the bake that writes `App/Coast/`.
2. The pack (`tools/drawn-home/pack.py`): walks and runs at 30 drawings a second, and for every clip how much ground each drawing
   covers.
3. The pure layout of the four layers and the road's distance (`Sources/SceneRendering`), the views, the light of the day, the
   evening and the night, the road and the sky that are not known, the Recovery page's one road, and the inks of the words over the
   coast.
4. The probe that composes the real art with the Swift layout's numbers, its pictures and its check; the check of the words' ink.

## State

- Done: 1, the art. `tools/coast/bake.py bake|check` writes and checks `App/Coast/` (28 pictures and `coast.json`, 3.30 MB of the
  5 MB allowed); the folder is a resource of every build (of Release too since 28 December 2026, D-UI-34), and the release harness asks for it in each that ships.
- Done: 2, the pack. `App/DrawnHome/` carries the walks and runs at 30 drawings a second and, for every clip that walks, the ground
  each drawing covers (`road`; `tools/drawn-home/road.py`, `pack.py road|check`); the app reads it (`SceneFrameTable.Clip.road`).
  The folder grows from 27 to 29.6 MB. The child's walking day plays `child.walk`.
- Done: 3. The road's distance (`SceneFramePlayhead.travelled`; each picture's own `SceneFigurePlayer`), the pure table and layout
  (`SceneCoastTable`, `SceneCoastLayout`, `SceneCoastLight`), the pictures (`SceneCoast`), the views (`WatercolorCoast`) with day,
  evening, night, and the pale road and sky, on the scene Home (`HomeCoast`, `SceneHomePicture`) and at the top of the pages; the
  Recovery page's road as a picture (`SceneCoastRoad`); the words' inks (`SceneInkTable.Picture`, `SceneInk(… on:)`).
  SceneRendering 3.42.0.
- Done: 4. `tools/coast/probe.py look --out DIR [SHEET ...]` draws what the app draws, at the places the app's own Swift gives
  (`tools/figure-rig/app-probe/run.sh export-coast`): the sheets `slopes`, `lights`, `phones`, `unknown`, `poses`, `feet` (close round
  his shoes) and `headers` (the pages' tops). `probe.py check` finds bare corners and visible joins, `tools/coast/ink.py` words that do
  not hold 4.5:1.
- Done: 5, what an outside reading of 26 December found in the moving coast: the old hill that came back, the memory and the decoding,
  the focus session's line by day, the words set large or low and the date in rain, a hard cut from sitting to running, and checks that
  stayed green over each of them. The decisions are below, under the same names.
- Next: nothing in this lane but what the lead's join and the Mac's pictures show.
- Open: the image tool's name and terms, and how the dunes, the path and the grass were made (`tools/coast/source/PROVENANCE.md`);
  the points for the Mac and the phone below.

### For the lane of the pages

A page's header is a `SceneView` in one of the close-up compositions; these environment values make it stand on the coast:

- `.environment(\.sceneFigureFrames, DrawnHome.frames)` and `.environment(\.sceneCoast, HomeCoast.coast)`: both are nil in Release,
  which paints today's hill and the illustrator's figure. With a figure in the picture the coast is drawn only where the frames are; a
  picture of the backdrop alone (`SceneLayers.backdrop`, the sky's header) needs the coast only and draws it at rest.
- `.environment(\.sceneCoastTower, 0.64)`: where across the header the lighthouse stands before he has walked, a share of the width
  (0.64 the hill, 0.87 you, 0.9 the sky); nil, Home's 0.84.
- No sun, cloud or rain on the headers but Energy's: that is your layout's (`PlaceholderLayout.showsSkyPiece`), and the coast follows it,
  as it draws the piece through `WatercolorBackdrop` (`bay`). There is no switch for it in the environment.
- Nothing to do for the walk: every `SceneView` has a player of its own (`SceneFigurePlayer`), so a header does not disturb the Home
  waiting under it, and its road begins where the lighthouse stands. `\.sceneFigurePlayer` is only for a host that rebuilds its picture
  in place and wants the road to go on (`SceneHomePicture`).
- The coast takes the header's ground line and the child's drawn height from `PlaceholderLayout`; the bay hangs from the top only in
  `.fullScreen`, in every other composition it stands on the ground line, or lower where the lighthouse would be cut. It is cut at the
  picture's edges, he is not.
- **The words on a header** need `SceneInk(… on: .coastCloseUp)` where the header is drawn on the coast, and nothing where it is not:
  over the coast the painted sky's inks fall to 1.1:1 at nightfall.
- **The Recovery card's road**: `SceneCoastRoad(HomeCoast.coast, isDark: colorScheme == .dark)`, a view that fills the frame it is
  given (made for 298 x 104 pt) and is nil without a coast. Decorative; who stands on it, the words and VoiceOver's sentence are the
  card's. `air` is the colour at its top, for what stands over it. The baked road is `RecoveryScale.bends` with its `rounding`:
  `SCALE_ROAD` and `SCALE_SMOOTH` in `tools/coast/bake.py`; change both together.

### For the lane of the widget

- **What lies in front of the walking line**: the grass (`bank`) alone, and a focus session's track on it. Back to front: bay, the
  sky's piece, dunes, path, the dashes of an unknown road, his soft shadow, he, the grass. The path shows from 61 to 25 units over the
  walking line (its far edge is ragged) and the grass's blades begin 3 to 46 units under it, so the grass never covers his shoes.
- **A small still picture**: `tools/coast/bake.py` has none for a widget, but its parts make one. `lights_of(layer)` gives every light
  of a layer as an array; `bent(strip, layer, deep)` lays a strip along the Recovery picture's bending road (`scale_ground` and the
  `SCALE_...` numbers: a child of 22 pt, three pixels to a point) and runs its lowest colours on under it; `scale()` lays the path and the
  grass on Home's own bay so (on plain air until 26 December 2026; the bay stands under them at 0.8 of its strength now). For a widget give `bent` the widget's own straight road (`PlaceholderLayout.groundPolyline`) and size, lay the
  bay's part behind it at the same scale, and the dunes with 0.4 of the road's lean about the point he stands on (`SceneCoastLayout.init`).
  A new picture wants its line in `everything()`, so that `check` and `test_bake.py` hold it, and a name that starts with `coast`, by
  which the release harness finds it.
- **The size**: one unit is 0.874 pt where the child stands 196 pt tall, and scales with him (`figureHeight / 196 * 0.874`). Beside a
  widget's child of 60 pt the path is 35 pt deep and one copy of it 370 pt long.
- **His shadow** on the path is an ellipse of `WatercolorArt.Shadow.path` (#482E1C), its strength 0.42 in the middle, 0.26 at 0.55 of
  the way out and 0 at the edge (`WatercolorPathShadow`). Its size comes from the pool the rig's still casts
  (`FigureGroundShadow.pool(under:).lit(by:).onPath`): 1.15 times as long, 0.12 of its length deep, half of its shift with the light.
  It is sheared with the road, drawn under him and over the path. There is none on a road that is not known.
- **The night** takes two sets of pictures: one night picture of the strips serves all weathers, the bay has one for each.

## The words over the coast

The inks are those of the painted picture (`SceneInk`); what changes is when they turn from ink to chalk and how strong the soft veil
behind them is while they do (`SceneInkTable`, `Picture.coast` and `.coastCloseUp`). The painted picture's numbers are untouched. The
clock times are the evening's, whose night falls from 18:00 to 19:30; in the morning it lifts from 5:00 to 6:30 and the turns come in the
opposite order, between 5:37 and 5:57.

| words | ink | the veil | the least contrast found |
| --- | --- | --- | --- |
| Home: the date and the buttons | the day's ink to 18:34, then chalk | 0.08 by day, 0.52 at the turn, 0.02 by night | 4.65:1 (rain, 375 x 667, night) |
| Home: the sentence and the line under it | the day's ink to 18:42, then chalk | none by day and by night, 0.67 at the turn | 4.65:1 (pale sky, 320 x 568, dawn) |
| Home: the same words set large or low, the date with them | the day's ink to 18:42, then chalk | none by day and by night, 0.78 from the turn to 18:48 | 4.54:1 (clear, 440 x 956, dawn) |
| Home: the grabber and the line on the grass | chalk at every hour | the grass's own deep green #16332c, 0.57 by day, gone by 18:45 | 4.66:1 (clear, 440 x 956, level road, dawn) |
| the same on the pale grass of an unknown road | the painted hill's: ink to 18:42, then chalk | the painted hill's | 4.94:1 |
| a page's name, its stamp and the close button | the day's ink to 18:39, then chalk | none by day, 0.57 at the turn, 0.09 by night | 4.62:1 (the road's page, rain at dusk) |
| Energy's stretches of the day | the day's ink to 18:53, then chalk | none by day and by night, 0.46 at the turn | 4.65:1 |
| the dashes of an unknown road (a line: 3:1) | ink to 18:52, then chalk | none; their stroke 0.6 strong, 1 at the turn | 3.42:1 |
| a focus session's line (3:1, with half of what it lies on) | ink to 18:33, on the pale grass to 18:48, then chalk | none | 3.11:1 (rain, 320 x 568, steep, 18:30) |

- **Words set large or low** (`SceneInkTable.Zone.sentenceLow`, 26 December): at a text size over the usual one, or where a landing card
  or the length of the words takes them more than 190 pt under the status bar, down to the figure's head at the most. There the evening
  stays light the longest, and on the sentence's own veil chalk stood under 3:1 for a quarter of an hour, at 2:1 at the worst. They turn
  when the sentence does, on a stronger veil, and the date right over them turns with them, on one veil behind both: on two, of opposite
  tones, its last line stood at 2.2:1 in the largest type. Set large, it is in their ink over a landing card too (in the sky top's own
  turn its third line stood at 2.2:1). A later turn (18:57) would do with 0.71 of a veil, but it stood as a pale slab in a sky that was
  dark already; in chalk it is the night, come down a little further. Their quieter words are in the main ink at every hour, because the
  rainy sea behind them is darker than the sky.
- **The veils of the date and of the sentence reach each other**: the sentence's is drawn later and lies over the date's lower edge,
  light on dark between 18:34 and 18:42. In rain that took the date to 3.97:1, so its own veil is deeper just after it turns. `ink.py`
  lays both. Left as it is: a date on two lines at the usual text size, which only a 320 pt wide screen gives it (a small phone,
  zoomed). In rain its second line stands at 3.6:1 for those minutes.
- **While the night falls or lifts** the quieter words (the date, the line under the verdict) are in the main ink: the quieter one
  needed a veil so strong that it stood as a cloud of its own.
- **Chalk on the grass by day too**: a dark ink there would need a light veil, and a light patch on dark grass looks like fog. The
  veil in the grass's own colour reads as deeper grass.
- **Which script measures it**: `python3 tools/coast/ink.py` (three minutes): the full screen on six phones and the four roads, and the
  tops of the pages (`closeRoad`, `closeChild`, `closeMiddle`, `closeOld`, `closeSeated`, `closeSky`), at noon, at night and every
  3 minutes of the evening's and the morning's fall, in the three weathers and under the pale sky, with the coast wherever the road has
  brought it, the lighthouse behind the words too. `--fit ZONE` finds the veil a zone needs. The painted picture stays with
  `tools/watercolor-art/check_scene_ink.py`. `tools/coast/tests/test_ink.py` holds its numbers to the app's.

## The road under his feet

Measured on the drawings (`tools/drawn-home/road.py`, `test_road.py`), in points on the 402 x 874 pt Home, where the child is 196 pt
tall. "Slip" is the farthest a flat shoe lies from the place on the road where it came down.

| clip | the road's pace | slip |
| --- | --- | --- |
| child's walk | 184 pt/s | 0.04 |
| grown-up's walk | 167 pt/s | 0.03 |
| older man's walk | 79 pt/s | 0.52 |
| the runs | | at most 0.7, but the child's: 2.65 at its loop's seam, 1.47 in one step |
| stops and starts | the older man's start 32 pt/s | at most 1.63 (the grown-up's start), but the child's before his stretch (2.1) and one drawing of the older man's stop (3.3) |

The older man's cane is not on the road's measure: its tip slides 4.7 pt in his walk, 5.2 to 5.4 in his stop, 8.8 in his start.
Every walk holds the plan's 1 pt; the child's run and some drawings of the stops and the starts miss it. `pack.py check` refuses any clip
whose shoe slips further than it does today (`MAX_SLIP`).

## Decisions

- **The owner's yes to the moving coast and its AI-made bay** came at about 19:12 Seattle on 25 December 2026: D-UI-27, and
  `tools/coast/source/PROVENANCE.md`. Still not recorded: the image tool and its terms, and how the dunes, the path and the grass
  were made.
- **Not built, by the owner's decision of the same evening** (Home stays as clear as it was before the clarity pass; the lane
  `claude/coast-home` did that): the foot card's road mark and the path that brightens at a touch (plan 3.4, first and last points).
- **Night is painted, not filtered.** Each row of the bay by night takes the colour today's night sky has at that height on Home
  (`watercolor-sky-*-dark.png`, one for each weather), the water a deep blue of its own, and the painting's relief lies over it; the
  strips darken by the ratio of today's night hill to its day. The lighthouse stays pale; no lamp is lit in it, as nothing says so.
- **The evening on Home**: the night falls from the top to the sea's horizon, where the glow is brightest; under it the water goes over to
  the rose of the sky's middle (0.35 of the way to the foot) and to the zenith's violet at the foot. In gold down to the dunes it looked
  like sand.
- **The evening at the top of a page** (the lead, 25 December, late): the picture is low, so the night dims the whole of it at once, the
  top a little ahead (falling to the horizon it was a dark band over a light picture), and the water is rose and violet within 15% of
  the height under the horizon. And the bay stands lower there wherever the lighthouse would be cut, with 8 pt of sky over its lantern:
  30 to 37 pt lower for the child and for whoever sits, a few points for the older man and on the downhill road.
- **Pale** (an unknown road or sky) is the same art thinned on the page's paper: 30% of its pigment by day, half by night. The dashes of
  an unknown road lie on it behind him and go back with it.
- **The lighthouse begins ahead of him.** Its place is taken once for each picture (`SceneFigurePlayer.began`): 0.84 of the width, or a
  quarter of the width ahead of where he stood when the picture opened, whichever is farther. So it is never behind his head at the
  end of the day's road, and it does not jump when the day's steps move him on. Where Home opens on an old snapshot that is refreshed a
  moment later, it stands up to 35 pt from where it would have begun.
- **The road stands still where he does**: in Reduce Motion, in the still of a device that is critically hot and in a frozen UI test it
  is where the picture began. Small moves in place (a look round, a stretch) carry no road. A focus walk's own way along the picture
  (0.16 pt a second) is not taken off it.
- **A focus session's line** lies on the grass and, between its tufts, on the sand. By day it is ink: in chalk it stood at 2:1 on the
  sunlit sand. It turns to chalk at 0.3 of the night, on the pale ground of an unknown road at 0.55: where the two are as good as each
  other (there chalk would have had 2.5:1 at 0.4, and ink has 4.6).
- **Each picture has a player of its own** (`SceneFigurePlayer`); Home's host keeps it, so a redrawn Home goes on where it was. A picture
  of the backdrop alone draws the coast at rest. Only the layers in sight are decoded.
- **Memory**: his frames 64 MB at most. The coast's decoded pictures (`SceneCoastStore`) 40 MB, and 70 while both the day's and the
  night's show and in the five minutes before (`SceneCoastLight.room`, `SceneDaylight.changesSoon`): what can be on screen at once is
  Home (18 MB in one light) and over it the Energy page's three skies, together 37 MB and 69. In the background and when the system wants
  memory back only what was asked for last stays, of both (`PictureMemory`).
- **When it is decoded**: Home's light while the app starts (`HomeCoast.decodeAhead`), the light to come in the last five minutes before
  the night falls or lifts, both off the main thread; anything else where it is asked for, on the main thread. What was found decoded is
  given as found: until 26 December a picture let go meanwhile left the old painted hill on screen for up to a minute, mostly between
  16:30 and 18:00 with the Energy page open.
- **The bay's soft gradients are encoded finer** (WebP 98 by night and pale, 93 for the rest): at 90 a night sky stood in blocks.
- **The stops and starts stay at 15 drawings a second**; the road moves with them, drawing by drawing. At 30 they exist on
  `claude/v4-motion` only (`docs/specs/ui-mocks/v4-motion-2026-12-15/round2/`): 238 more frames, about 7 MB more in the app and 38 MB
  more of sources in the repository. Whether he looks jerky as he sets off or stops is for the phone to say.
- **No picture gives way in one frame** (26 December). A drawn change of posture cuts only into the clip it ends on. Where the day asked
  for something else while he sat down or stopped (two changes within seconds), he went from sitting to running in one frame: 267 times in
  900 random days (75 hours at 30 pictures a second), now never.
- **The older man sets off at 32 pt a second and walks on at 79**: his start is drawn at less than half his walk's pace, and the road
  goes by the shoe. Before, on a road that stood still, it did not show. Look at it on the phone; the cure would be to play his start
  faster, a change of the figure's own motion.
- **The Recovery page's scale is one road** that steepens from left to right (the lead, later the same evening: three first-time
  readers took the four small roads of the plan for four nights that looked alike). It is baked by day and by night,
  `coast-scale.webp` and `coast-scale-night.webp`, 298 x 104 pt, and follows the page's appearance and not the hour, as it lies on a
  page. Where each tier's person stands on it is the page's (`RecoveryScale`); `coast.json` records it for the bake's own test.

## Checks

| check | result |
| --- | --- |
| `tools/coast/bake.py check` (libwebp 1.6.0) | clean, as their sources: Home's 28 pictures, 3.30 MB, and the widget's 26 |
| `tools/coast/tests/test_bake.py`, `test_ink.py` | 26 and 13 tests, OK |
| `tools/coast/ink.py` | every word holds 4.5:1, the dashes and a focus session's line 3:1 (the table above) |
| `tools/coast/probe.py check` | 163 pictures, each with a layer's join in its middle: nothing behind the coast shows anywhere, and no join changes more than 0.77 times what the art does elsewhere |
| `tools/watercolor-art/check_scene_ink.py` (the painted sky and hill) | every word holds, as before |
| `tools/drawn-home/pack.py check` | 28 clips checked, 29.57 MB |
| `tools/drawn-home/tests/test_pack.py`, `test_road.py` | 31 and 9 tests, OK |
| `tools/linux-check/run.sh --filter "Guard\|SceneCoast\|SceneFrame\|SceneFigure\|SceneInkTable\|SceneTextColumn\|SceneRoad\|SceneDaylight\|SceneMoves\|CloseUpLayout"` | 188 tests passed |
| `tools/linux-check/app-typecheck`: `build-real.sh`, `build-sys.sh`, `build-upper.sh`, `build-ui.sh`, `typecheck.sh`, `silcheck.sh` | the app's and the widget's Debug, Release, Internal and Beta: no error, no warning |

## For the Mac round and the phone

The Mac's own tests cover what Linux cannot: `SceneCoastTests` decodes every picture and draws five coasts in SwiftUI, whose colours must
be the probe's (within 12 of 255) at two to nine places each, the sky's pieces among them; `BuildVariantGuardTests` and
`tools/check-release-harness.sh` hold that no `coast*` file is in Release.

Look at, on the Mac's screenshots:

1. The scene Home of the three ages on the four roads against the probe's sheets: his shoes on the path, the soft shadow round them, the
   grass in front of the path, the lighthouse clear of him.
2. The pages' tops at 18:45 and by night: name, stamp and close button; the whole lighthouse.
3. The line "Tap the road, the sky or the person" on the grass by day, in the regular and in the largest text size it stands in.
4. Home at dusk (18:45) in a large text size: the date and the words in one ink, on one soft veil, no cloud with an edge. The same with a
   landing card between them, each on a veil of its own.
5. A focus session's line by day (ink) and by night (chalk).

On the phone:

1. Walk with him for a minute: does the road go by evenly, and does a shoe that is down stand still on it? Then let him stop and set
   off (15 drawings a second there), and the older man set off (slow, then faster).
2. Look for a thin line in the path or the grass every six to seven seconds, where one copy of the art ends and the next begins.
3. Open a page and close it: Home's road goes on where it was; the page's own begins with the lighthouse where it belongs.
4. Leave Home open for ten minutes, by day and between 18:00 and 19:30, the only time of the day with masks and two sets of pictures:
   is the phone warm, and does the battery drop faster than on the last build?
5. A Home opened from the background after some hours: does the lighthouse jump?
6. Reduce Motion: he and the road stand still. Increase Contrast and Reduce Transparency: the line on the grass.
7. Open the app cold: is the coast there in Home's first picture, never the old painted hill? Leave the Energy page open between 16:30 and
   18:00, and send the app to the background and back.
