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
- In progress: 2, the proof (branch `claude/coast-ground`, 26 December 2026): the fonts are baked and checked, and a film is made from them; the widget's own view of it is being built.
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

It is made at the size Roger has decided on since for "a pet on the desktop": he is 0.6 of the widget's height (102 pt instead of 76), and no word is written in the picture. The day's own plays are still drawn at the old size.

**What moves.** One strip, the path with the grass beside it, goes back under him at one pace. The dunes, the bay, the lighthouse and the sky stand still: they are far away. Under the strip the still picture has only the dunes and
the one colour that runs on below.

**How.** One font holds the strip once. In a timer's text the seconds pair becomes a place of the strip: blank, strip, blank, always 2,016 px wide, the blanks telling how far he has come at that second. Twenty relay lanes show it, dated as
the lanes that play him; each lane lies a frame's step further on by a plain offset. So the ground runs on for a whole minute, and its last frame joins its first. The step is even, and he sways: each of his frames is moved by what the
even pace is ahead of his own (0 to 2.71 pt), in the tiles of this play alone (`LRGroundWalk0` ... `19`; the shipped walk is not touched).

**Numbers** (3 pixels a point on a widget 170 pt high):

| | |
| --- | --- |
| step a frame, at 10 frames a second | 21 px (7 pt): 70 pt a second |
| the strip | 1,260 x 144 px (420 x 48 pt) = 60 frames = 6 seconds, 10 a minute, drawn as five pieces of 252 px |
| texts on screen | 120: his 60 and the ground's 60 |
| the strip as a PNG | 177,780 bytes in true colour; **62,981 with a palette of 256** (a mean error of 0.81 of 255; no difference seen at true size); 82,243 at 2 pixels a point, which blurs the stones |
| fonts | 1,897,172 bytes: his 1,790,896, the ground's 106,276. With the widget's 20,129,856 that is 22,027,028 of the 25,000,000 allowed |
| layers of the 60 texts, as wide as the shutters show | small 17.6 MB, medium 37.7 MB; the widget's longest sequence, A, has 38.1. If the phone keeps every line whole: 35.3 and 49.7 against A's 114 to 190 |

**One number sets the size**: `PX_PER_UNIT` in `tools/widget-bake/ground_bake.py`. The step, the strip and its pieces, the heights, the shutters and his tiles follow from it; the widget reads them all from the table. At another size these
fonts are baked anew (`ground_bake.py bake --out RUN`, then `install RUN`): the strip's, its two shutters' and his twenty.

**Where this differs from the lead's design, and why:**

- **The step is a whole number of pixels**, so he is 0.05% larger than asked for. At a broken step the strip would lie between two pixels in most frames and its hard edge would be blurred in each; two lanes rounded apart would show it twice.
- **Neither the path nor the grass was cut and joined anew.** Both close on themselves as they are painted (503 pt and 564 pt at this size), so each is drawn 420 pt long: the path 16.5% narrower, the grass 25.5%. The other way, a strip
  true to its shapes but painted smaller, was made and looked at too: both look right, and this one keeps the path as high against the dunes as the still coast has it.
- **Five pieces, not one picture**, so that a line of text is 2,016 px long and not 3,780. Every side bearing is positive.
- **Only a text's last two digits become a place**, so that "10:07" shows the ground once.
- **The picture is a clear noon whatever the hour and the weather** while this play is picked: the strip exists in that light alone.

**What all walks and lights would cost** (measured with the same tool, base64 in the fonts, clear / cloudy / rain / night):

| | pace | strip | bytes |
| --- | --- | --- | --- |
| the child's walk | 77 pt/s | 1,150 px, 5 s | 89,444 / 95,864 / 99,368 / 87,056 |
| the child's run | 145 | 1,290 px, 3 s | 99,396 / 103,608 / 108,704 / 97,776 |
| the grown-up's walk | 70 | 1,260 px, 6 s | 97,080 / 101,416 / 107,464 / 94,076 |
| the grown-up's run | 119 | 1,440 px, 4 s | 109,316 / 113,588 / 122,232 / 107,952 |
| the older man's walk | 33 | 1,200 px, 12 s | 92,328 / 97,808 / 100,440 / 92,204 |

The twenty strips are 2.0 MB. The dear part is he: this walk's fonts are 1.638 times today's (larger, and every frame dithered at its own place). By that ratio the five walks, 6.1 MB today, would be about 10.0 MB, and the widget's fonts about 26.1 MB
in the place of today's 20.1: over the 25 MB cap. All of today's fonts at the larger size would be about 33 MB by the same ratio. Both are estimates; a smaller cast of clips or a new cap is a decision to take before the engine.

**A pause (not built).** While he stands, the ground's shutters are "train" fonts (a square at the even seconds values 0 to 2(n - 1), nothing for the rest of the minute), and between two trains one plain text of the strip's font, held by window
shutters as a cycle's hold lane is, shows the place where they stopped. The lanes run by the clock, so a pause lasts a whole number of the strip's six seconds, and the ground goes on where it stood.

**Seen and measured** (`ground_bake.py bake` runs the checks; `check` runs them on what is installed):

| check | result |
| --- | --- |
| his planted shoe on the ground, the back of the heel read from the paint, on each road | it slips at most 0.17 pt (0.4 allowed); without the sway more than 1 |
| every value in every lane (1,200 windows) | the strip at its frame, no line but 2,016 px long |
| the minute's 600 frames | each one step on, the last to the first too |
| HarfBuzz on 38,402 timer texts, for the strip and each shutter | as meant |
| the lanes at 1 ms, on time, over two minutes | always two, always the frame due |
| the same, every timer up to 100 ms late on its own (11 runs of 62 s) | never without ground, never a place but the one due or the one before it; one to three lanes |
| the same, 150 ms late | fails, as his own lanes do |
| `tools/widget-bake/tests/test_ground_bake.py` | 12 tests, OK |
| the film (`tools/widget-bake/ground_film.py`), played from the baked glyphs at their dates | the ground goes on 21 px at each of its 79 steps, over the end of a minute too; his heel stays on one spot of the path, on a level road and on a climbing one |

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
