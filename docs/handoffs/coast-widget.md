# The coast behind him in the moving Home Screen widget

Lane `claude/coast-widget`, 25 December 2026 (Seattle), section 5 of [the plan](../plans/2026-12-25-coast-and-pages.md). The coast itself: [coast-scene.md](coast-scene.md). What the moving widget
can and cannot hold on a phone: [widget-animation.md](widget-animation.md).

## What this lane builds

1. **The coast as a still picture behind him** in the widget that moves (Internal and Beta), small and medium, in every weather, by day and by night, on every road, and pale where the road or the sky
   is not known. He, the words, the touch and the timeline stay as they are. Release, the Lock Screen and the painted scene's widget draw as before.
2. **A proof that the ground can move back under him**: a written design with measured numbers, one walk built as a pick of the Internal build, a video. Whether it goes further is decided after the
   phone has shown it.

## State

- Done: 1, the still coast, both sizes, every state, with its checks and pictures. SceneRendering 3.43.0. Not yet seen on a Mac or a phone.
- In progress: 2, the proof (branch `claude/coast-ground`, 26 December 2026): the design below stands and was tried on composed pictures; the fonts, the widget's view and the video are being built.
- Open: the Mac round and the phone (below).

## How it is drawn

`SceneDrawnLightView` draws the coast where its environment carries one (`sceneCoast`); the widget sets its own small set on the backdrop's view alone (`DrawnFigureCoast`, `DrawnFigureLightScene`). Back
to front: the bay with its own sky, the sky's piece, the dunes, the path, the dashes of a road not known or the soft pool of shadow, the grass; then his clip; then the words.

- **Each piece is a picture (or the colours that run on under it) under one transform**: no blend, no mask, no opacity, no group, and nothing over the clip (`SceneDrawnLightCoast`; `WidgetWordsGuardTests`).
- **So the grass is behind him**, where Home has it before his feet. The widget's grass begins softly under his soles: 4 units under the walking line, whole from 9 to 17. Every drawn frame's soles are held over
  it (`tools/widget-bake/tests/test_drawn_clear_of_sky.py`).
- **Every still is the same picture** (Reduce Motion, Always-On in colour, the first second, "Moving widget" off, `LONGROAD_STILL_WIDGET`): they are drawn by the same view, so nothing switches when he sets
  off.
- **One light.** The day's art until the middle of dusk, then the night's, as the light picture's art has turned since 4 December. The evening's glow is a blend, so the widget has none. The widget draws anew
  every half hour of dusk: at 18:30 the sun is low and faint over the day's coast, at 19:00 it is night.
- **Not known** is Home's: the pale art, and the dashes in ink or chalk (`SceneCoastLight.dashes`), 3.82:1 on their path. **One ink and a full sketch** are drawn as before, without the coast.

## Decisions

- **A small set of its own** (`Widget/Coast/`, `tools/coast/bake.py`): 26 pictures, 0.47 MB, at 3 pixels a point of a widget 170 pt high. Decoded, one light takes at most 3.98 MB with the sky's piece (a cloudy
  day; the limit is 4). The widget keeps no light but the one it draws (`keepsOneLight`).
- **Home's whole sky in a low picture.** Over the lighthouse's cap the bay's sky is drawn together, so that both the blue of its top and the warm air over the hills show; from there down it is as painted.
- **Three touches to the art, in the widget's set only.** The near dunes run on under the source's lower edge until they meet (a widget shows what lies there). A cloudy day's dunes are 7% lighter, or the word by the sky's piece
  would hold 4.2:1 on the medium widget's hills. The grass's edge is flatter and its light rim thinner than Home's.
- **The lighthouse stands at one of two or three places a road** (`SceneCoastLighthouse`): the first at which it touches neither him, nor the sky's piece (the sinking sun's whole way), nor a word's room. Few places, so that it stays
  where it is while the day's steps move him on. At the worst (158 x 158, the steepest road, at 0.85 of it) the dunes leave 59% of it in sight, and there is never a second one. Held at forty places on the road on
  every size and slope (`SceneCoastWidgetTests`).
- **On the medium widget's two climbing roads the sky's piece makes room for the grass** (the lead's word on the first pictures). The grass along the path stands higher than the old hill's edge, 12.9 pt of a widget 170 pt high, and the
  cloud's foot stood in it. The piece now keeps at least 3 pt of sky over the grass (`weatherPlaceOverGrass`): on 364 x 170 it stands 18 pt nearer to the middle on the steepest road and 29 pt on the other. On the steepest it can go no
  nearer: it is 3 pt from him in his widest pose at the road's end. (In the last twentieth of that road the far dunes behind the path come nearer than the grass, to 2.1 pt of the sun's lowest ray on 321 x 148 and 2.8 on 364 x 170; that is
  left so.) The words keep the same 3 pt over the grass at every text size. "Medium energy" goes with the piece: on the two largest sizes beside it, in a row of its own under the line's end; on the
  others at the line's end, as before. The line's own room ends before the grass on the steepest road, so that "Tap for more", which stood in it too, is 13 to 35 pt nearer to the middle there. The small widget and the two other roads had
  the room and keep their places. The painted scene (Release, the Lock Screen, and this widget where no clip is found) has no such grass, and its sky's piece stands where it stood.
- **The word in the ground is chalk by day too**: the grass is dark green. Its room begins 0.06 of his height under the line (3.7 pt on a widget 170 pt high; 3 on every size before), which keeps the word its size and gives it 4.66:1 at the least.
- **The lighthouse and the layers are placed in Swift that builds on Linux**, and the Python that draws and measures the picture copies it. `render_widget_words.py layout` holds the copy against the Swift's own numbers.

## The ground that moves

Lane `claude/coast-ground`, 26 December 2026 (Seattle). Roger, 25 December 2026: the background has to move back so that "不会显得人在原地踏步" (he does not look as if he were marching on the spot). **A proof for one walk
(the grown-up's) in one light (a clear day)**, small and medium: a play picked in the Internal build's "Widget clip (beta)" row, never the day's own. The Beta, the public build and every other play stay as they are.

**What moves.** One strip, the path with the grass beside it, goes back under him at one pace. The dunes, the bay, the lighthouse and the sky stand still: they are far away. Under the strip the still picture has only the dunes and
the one colour that runs on below.

**How.** One font holds the strip once. In a timer's text the seconds pair becomes a place of the strip: blank, strip, blank, always 1,920 px wide, the blanks telling how far he has come at that second. Twenty relay lanes show it, dated as
the lanes that play him; each lane lies a frame's step further on by a plain offset. So the ground runs on for a whole minute, and its last frame joins its first.

**Numbers** (3 pixels a point on a widget 170 pt high):

| | |
| --- | --- |
| step a frame, at 10 frames a second | 16 px (5.33 pt) |
| the strip | 1,200 x 132 px (400 x 44 pt), 8 of them a minute, drawn as five pieces of 240 px |
| texts on screen | 120: his 60 and the ground's 60 |

**Where this differs from the lead's design, and why:**

- **A step of 16 px, not 15.72, and he is 1.8% larger** (62.3 pt instead of 61.2). At 15.72 px a frame the strip would lie between two pixels in 24 of 25 frames, and its hard edge would be blurred in each; two lanes rounded apart would show it
  twice. So the step is a whole number of pixels, and he is drawn as much larger as makes his own step the same.
- **The strip is 400 pt long, not 393.** The path's picture is 376.6 pt long and the grass's 422.2 (the coast's unit on this widget is 0.273 pt), so neither could be cut to 393. The path is drawn 6.2% wider and the grass 5.3% narrower instead: no new seam.
- **Five pieces, not one picture**, so that a line of text is 1,920 px long and not 3,600.
- **The picture is a clear noon whatever the hour and the weather** while this play is picked: the strip exists in that light alone.

## Checks

| check | result |
| --- | --- |
| `tools/coast/bake.py check` | clean, as their sources: Home's 28 pictures, 3.30 MB; the widget's 26, 0.47 MB of 1.2, at most 3.98 MB decoded for one light |
| `tools/coast/tests/test_bake.py` | 26 tests, OK |
| `tools/widget-bake/tests/test_drawn_clear_of_sky.py` | 5 tests, OK |
| `tools/watercolor-art/render_widget_words.py check` (14 sizes, 4 slopes, 41 places, 14 lights, walking and running) | least 4.66:1 (the word in the ground, a clear day, the level road, 169 x 169); by the sky's piece 5.18:1; the line 5.45:1; on the steepest road at least 3.0 pt of sky between the grass and the sky's piece (321 x 148), 3.4 pt to the word by it and 3.8 pt to the line, both at the largest text size |
| `render_widget_words.py layout` | matches the Swift: 7,056 pictures, 317,520 values |
| `tools/linux-check/run.sh --filter "SceneCoast\|SceneLine\|SceneSky\|SceneRenderingPackage\|SceneDrawn\|WidgetWords\|Guard\|UIStringCatalog"` | 135 tests in 29 suites, passed |
| `tools/linux-check/app-typecheck`: `build-ui.sh`, then the widget in debug, release, internal and beta | SceneRendering, its tests and the widget: 0 errors, 0 warnings. The other packages and the app: the same on the merge with the lead (`e81546a1`), before the sky's piece was moved |
| `tools/strings.py check`, `tools/repo-check` | clean; the links repo-check misses lead into folders this lane's sparse checkout leaves out |

## For the Mac round and the phone

- **The Mac:** the widget's build with no warnings, SceneRendering's tests (`SceneDrawnFigureTests` draws the light picture), the release harness (Release: no `coast*` file in the widget; Internal and Beta: `coast-widget.json` and
  the 26 files it names), and the memory step of `tools/widget-sim-check.sh`: the coast replaces a sky and a hill of about 3.8 MB, so the reading should not move by much.
- **The phone,** by day and at night: he moves over the coast and nothing flickers or shows as a box round him; no line between two copies of a strip; his shoes on the path with the grass under them; the lighthouse clear of him, of the sun and of the
  words; the picture the same before and after he sets off.
- **To take the coast out** of a build whose widget misbehaves: remove `.environment(\.sceneCoast, DrawnFigureCoast.coast)` from `DrawnFigureLightScene` and pass `isOnCoast: false` to `DrawnFigureWords`; the wash and the hill are back.
