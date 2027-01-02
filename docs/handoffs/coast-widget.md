# The coast behind him in the Home Screen widget in which he lives

Lanes `claude/coast-widget` (25 December 2026, Seattle; section 5 of [the plan](../plans/2026-12-25-coast-and-pages.md)) and `claude/coast-ground` (26 December; section 4.6 of
[the living widget's plan](../plans/2026-12-26-picture-alone-and-living-widget.md)). The coast itself: [coast-scene.md](coast-scene.md). The widget that draws it: [living-widget.md](living-widget.md). What a moving
widget can and cannot hold on a phone: [widget-animation.md](widget-animation.md).

## What these lanes build

1. **The coast as a still picture behind him** in the widget that moves (Internal and Beta; every build since 28 December 2026, D-UI-34), small and medium, in every weather, by day and by night, on every road, and pale where the road or the sky
   is not known. Since 26 December in **Home's own composition**, for the picture without a word (D-UI-31): sea in sight, the path at its full width under his feet, grass only along the lower edge. Release, the
   Lock Screen and the painted scene's widget draw as before.
2. **A proof that the ground can move back under him**: a written design with measured numbers, fonts for two walks, and a film played from them. Whether it goes further is decided when Roger has seen the film and a
   phone has shown it.

## State

- Done: 1, the still coast in Home's composition, both sizes, every state, with its checks and pictures. Not yet seen on a Mac or a phone.
- **It has to be merged together with the lane that lays the widget out** (`claude/living-widget`: `SceneRenderContext(composition: .living)`, and no words). The small pictures are cut for that composition alone, so in any other
  one `SceneDrawnLightCoast` draws nothing and the painted sky and hill are there, as before 25 December; on this branch by itself the moving widget still is in that state.
- Done: 2, the proof: `tools/widget-bake/ground_bake.py` makes and checks the fonts of the ground under the grown-up's walk and under the child's, `ground_film.py` plays them in a film. **Roger has not seen the film yet.**
- **Not built: the play in the Internal build** ("Widget clip (beta)"). The widget's engine is being replaced in `claude/living-widget`; its last step takes the strip. What it needs is in "For the engine" below.
- Open: the Mac round and the phone (below).
- To look at, in [docs/reviews/media/2026-12-26-coast-ground/](../reviews/media/2026-12-26-coast-ground/): `coast-sheet.jpg` (the four roads, both sizes; clear, cloudy, rain, night), `ground-moves.mp4` (12 seconds: the grown-up on the level
  road, the child on the one down, both sizes) and `ground-feet.jpg` (a second of their feet, frame by frame). They are drawn with the sky's pieces of `claude/soft-sky`.

## How it is drawn

`SceneDrawnLightView` draws the coast where its environment carries one (`sceneCoast`) and its picture is laid out as `SceneComposition.living`; the widget sets its own small set on the backdrop's view alone
(`DrawnFigureCoast`, `DrawnFigureEntryView`). Back to front: the bay with its own sky, the sky's piece, the dunes, the path, the dashes of a road not known or the soft pool of shadow, the grass; then his clip.

- **Home's composition.** Every layer lies where Home has it (`App/Coast/coast.json`), as much smaller as he is: the bay hangs 737 units over the line he walks on, so on a level road the sea meets the sky at 0.46 of the picture's height;
  the dunes begin 168 units over that line, the path 61, the grass with its painted tufts 18 (a unit is 0.365 pt on a widget 170 pt high). On a level road the grass is the lowest 6 to 8 per cent of the picture. On the other roads the bay stays level and
  the rest leans, as on Home.
- **Each piece is a picture (or the colours that run on under it) under one transform**: no blend, no mask, no opacity, no group, and nothing over the clip (`SceneDrawnLightCoast`; `WidgetPictureGuardTests`).
- **So the grass is behind him**, where Home has it before his feet. Where the lowest of his soles comes there is sand and not the tip of a blade (`tools/widget-film/phone.py`, whatever he does; until 1 January 2027 `test_clip_bake.py`, every clip).
- **Every still is the same picture** (Reduce Motion, Always-On in colour, the first second, "Moving widget" off, `LONGROAD_STILL_WIDGET`): they are drawn by the same view, so nothing switches when he sets
  off.
- **One light.** The day's art until the middle of dusk, then the night's, as the light picture's art has turned since 4 December. The evening's glow is a blend, so the widget has none. The widget draws anew
  every half hour of dusk: at 18:30 the sun is low and faint over the day's coast, at 19:00 it is night.
- **Not known** is Home's: the pale art, and the dashes in ink or chalk (`SceneCoastLight.dashes`), 3.82:1 on their path. **One ink and a full sketch** are drawn as before, without the coast.

## Decisions

- **A small set of its own** (`Widget/Coast/`, `tools/coast/bake.py`): 26 pictures, 0.64 MB, from the same art as Home's. Of every layer it holds what the largest widget shows on any road at any place on it, and little more; the strips at 3
  pixels a point of a widget 170 pt high, the bay pixel for pixel as painted (a widget draws it 1.3 times as large). Decoded, one light takes at most 4.51 MB with the sky's piece (a cloudy day). The limit is 4.6 MB since 26 December, 4 before: he
  and the coast stand 1.34 times as large now, and the sea and the whole width of the path are in sight. The widget keeps no light but the one it draws (`keepsOneLight`).
- **One touch to the art, in the widget's set only.** The near dunes run on under the source's lower edge until they meet (a widget shows what lies there). The three others of 25 December (the sky drawn together, lighter dunes under
  cloud, a flatter dark edge of the grass) were made for the words and went with them.
- **The lighthouse stands on the medium widget at 0.6 of the width** (`SceneCoastLighthouse`), in the clear between him and the sky's piece; at 0.35 once he stands before it or is past it, on the level road and the one down; on the steepest road, where the
  sky's piece is in the middle, at 0.3, and at 0.4 at that road's end. It is whole in sight wherever it stands, touches neither him in his widest pose nor the sky's piece wherever the sun sinks to, and changes its place once along a road at the
  most. **The small widget has none**: between him and the cloud there is no room for it.
- **The layers and the lighthouse are placed in Swift that builds on Linux**, and the Python that draws and measures the picture copies it (`tools/watercolor-art/widget_coast.py`). `render_living_widget.py layout` holds the copy against the Swift's own numbers.
- **The words' contrast is measured on the painted picture alone** (`render_widget_words.py check`): the widget in which he lives has none.

## The ground that moves

Roger, 25 December 2026: the background has to move back so that "不会显得人在原地踏步" (he does not look as if he were marching on the spot). **A proof, for two walks in one light**: the grown-up's and the child's, on a clear day, small and
medium. No build carries it; the film shows it, played from its fonts.

**What moves.** One strip, the path with the grass beside it, goes back under him at one pace. The dunes, the bay, the lighthouse and the sky stand still: they are far away. Under the strip the still picture has the dunes, and from the line he walks
on down only the soft colours that run on below the grass (`below` in the table), so that nothing stands still while the ground goes by.

**How.** One font holds the strip once. In a timer's text the seconds pair becomes a place of the strip: blank, strip, blank, always as wide, the blanks telling how far he has come at that second. Twenty relay lanes show it, dated as
the lanes that play him; each lane lies a frame's step further on by a plain offset. So the ground runs on for a whole minute, and its last frame joins its first. The step is even, and he sways: each of his frames is moved by what the
even pace is ahead of his own.

**Numbers** (3 pixels a point on a widget 170 pt high, he at 0.6 of its height):

| | the grown-up's walk | the child's walk |
| --- | --- | --- |
| step a frame, at 10 frames a second | 21 px (7 pt): 70 pt a second | 23 px (7.7 pt): 77 pt a second |
| the strip | 1,260 x 144 px (420 x 48 pt) | 1,380 x 144 px (460 x 48 pt) |
| it repeats after | 60 frames, 6 seconds, 10 times a minute | the same |
| texts on screen | 120: his 60 and the ground's 60 | the same |
| his sway | 0 to 2.7 pt | -0.6 to 0.9 pt |
| the strip as a PNG: true colour / **a palette of 256** / 2 pixels a point | 188,364 / **65,043** / 85,347 bytes | 205,356 / **70,847** / 91,769 bytes |
| fonts: the ground's (with its two shutters) and his | 109,184 and 1,791,936 bytes | 117,652 and 1,358,384 bytes |
| layers of the 60 texts, as wide as the shutters show | small 17.6 MB, medium 37.7 MB | the same |
| the same, if the phone keeps every line whole | 35.3 and 49.7 MB | 37.5 and 51.9 MB |

The palette (a mean error of 0.87 of 255) shows no difference at true size; at 2 pixels a point the stones blur. The yardstick for the layers is the longest sequence today's widget plays, A: 38.1 MB, or 114 to 190 if every line is kept whole.

**One number sets the size**: `PX_PER_UNIT` in `tools/widget-bake/ground_bake.py`. The step, the strip and its pieces, the heights, the shutters and his tiles follow from it.

**Where this differs from the lead's design, and why:**

- **The step is a whole number of pixels**, so the grown-up is 0.05 per cent larger than asked for, the child 0.32 per cent smaller. At a broken step the strip would lie between two pixels in most frames and its hard edge would be blurred in
  each; two lanes rounded apart would show it twice.
- **The strip takes a whole number of the lanes' rounds of two seconds.** The child's could close after 5 seconds; it takes 6, or a pause of one strip would swap the lanes' even and odd seconds.
- **Neither the path nor the grass was cut and joined anew.** Both close on themselves as they are painted (503 pt and 564 pt long at this size), so each is drawn as long as the strip: the path 17 per cent narrower for the grown-up and 9 for the
  child, the grass 26 and 18.
- **Five pieces, not one picture**, so that a line of text is 2,016 px long and not 3,780 (the child's 2,208 and not 4,140). Every side bearing is positive.
- **Only a text's last two digits become a place**, so that "10:07" shows the ground once.

**What all walks and lights would cost** (measured with the same tool, base64 in the fonts):

| | pace | strip | clear | cloudy | rain | night |
| --- | --- | --- | --- | --- | --- | --- |
| the child's walk | 77 pt/s | 1,380 px, 6 s | 108,376 | 116,012 | 123,376 | 107,588 |
| the child's run | 143 | 1,720 px, 4 s | 132,744 | 140,416 | 152,804 | 129,884 |
| the grown-up's walk | 70 | 1,260 px, 6 s | 99,900 | 108,684 | 116,944 | 99,856 |
| the grown-up's run | 120 | 1,440 px, 4 s | 113,680 | 121,808 | 128,808 | 114,004 |
| the older man's walk | 33 | 1,200 px, 12 s | 95,752 | 103,380 | 106,780 | 95,272 |

The twenty strips are 2,316,068 bytes. The pale coast, of a road or a sky not known, stands still.

**Seen and measured** (`ground_bake.py bake` runs the checks, `check RUN` runs them on a bake; the same for both walks unless told):

| check | result |
| --- | --- |
| his planted shoe on the ground, the back of the heel read from the paint, on each road | it slips at most 0.17 pt (the grown-up's) and 0.35 pt (the child's); 0.4 allowed; without the sway more than 1 |
| every value in every lane (1,200 windows) | the strip at its frame, every line equally long |
| the minute's 600 frames | each one step on, the last to the first too |
| HarfBuzz on 38,402 timer texts, for the strip and each shutter | as meant |
| the lanes at 1 ms, on time, over two minutes | always two, always the frame due |
| the same, every timer up to 100 ms late on its own (11 runs of 62 s) | never without ground, never a place but the one due or the one before it; one to three lanes |
| the same, 150 ms late | fails, as his own lanes do |
| `tools/widget-bake/tests/test_ground_bake.py` | 13 tests, OK |
| the film (`tools/widget-bake/ground_film.py`), 12 seconds over the end of a minute, read back from the encoded pictures | the ground goes back 21 px (the child's 23) at each of its 119 steps, on all four widgets |

### For the engine that takes it

What `claude/living-widget` needs for its last step, beside the strip's fonts and the table (`drawn-ground.json`):

- **The order**, back to front: the bay, the sky's piece, the dunes; the still colours from the walking line down, leaning with the road; the strip's lanes; the pool of shadow; his lanes. The still path and grass are not drawn then. The strip and
  he are bent about the same point, the one he stands on. Since 28 December he is bent another way than the strip (his face stays straight, D-UI-33, [widget-animation.md](widget-animation.md)): his planted shoe
  still lies on the road, but on a hill it goes back a little slower than the strip up the road from that point and a little faster down it, by up to a fifth at the ends of his longest stride on 18 degrees. The slips
  in the table above are for the bend of before; measure them again, and film them, before the ground is built in.
- **His sway can be laid in whole pixels by each glyph's own place**, so that the pictures stay shared between clips: for the grown-up's ten frames 0, 1, 4, 6, 3, 3, 6, 8, 6, 2 px further on, for the child's 0, 2, 2, 0, -2, 0, 2, 3, 0, -1. His
  shoe slips at most 0.17 pt then, the child's 0.47.
- **A pause.** The strip's lanes go by the clock as the engine's loops do, so a pair of shutters a lane opens them in one or two runs a minute (60 texts, with two pauses too), and the strip held in a gap is 3 texts more. A pause lasts a whole
  number of the strip's periods (`lengthPx` by `stepPx`, in frames: 6 seconds for both walks), or the ground would lie elsewhere when he sets off. Its shutters have to be as wide as the widget (516 and 1,140 px, 144 high; `build` makes one from
  its seconds values): the engine's own are squares as high as his picture.
- **Where he stops and where he sets off his steps are not even**, and the strip can only go at its pace or stand. If it stands from the 13th tenth of the grown-up's stop on and goes again two tenths into his start, he has to be laid up to 24 pt
  behind his place, and walks forward to it over the standing ground; the child up to 20 pt behind at his stop and ahead at his start. His shoes keep to the ground, but the picture stops while he goes on: to be looked at in a film before it is built. (A ground that
  slows down with him takes three texts for every tenth.)
- **What it takes of an entry's budget** (300 texts and 60 MB of layers in that engine): 60 texts, and 17.6 MB on the small widget, 37.7 on the medium one. A scene for which the grown-up stops (his walk, the stop, what he does, setting off) is about
  240 texts and 44 MB: with the ground 300 texts, and 61 or 81 MB. One he plays while he walks on is 120 texts and 22 MB: with the ground 40 or 60 MB. So for the first kind the budget has to grow, if the phone bears it, or the medium
  widget's strip has 2 pixels a point (16.8 MB, the stones blurred).

## Checks

| check | result |
| --- | --- |
| `tools/coast/bake.py check` | clean, as their sources: Home's 28 pictures, 3.30 MB; the widget's 26, 0.64 MB of 1.2, at most 4.51 MB decoded for one light |
| `tools/coast/tests/test_bake.py` | 25 tests, OK |
| `tools/watercolor-art/render_living_widget.py check` (14 sizes, 4 roads, 41 places, walking and running, 3 weathers and none) | the lighthouse 100 per cent in sight at the least and never a second one; sea along 48 per cent of the width at the least (348 x 157, the steepest road's start); 5.9 pt of sky over the grass (1.3 pt with the sky lane's wider clouds, to the tip of one tuft on the steepest road); the dashes 3.82:1 |
| `render_living_widget.py layout`, `render_widget_words.py layout`, `check_scene_picture.py` | match the Swift: 7,056 pictures and 197,568 values; 7,056 and 119,952; 156 layouts and 143,736 values |
| `tools/watercolor-art/render_widget_words.py check` (the painted picture of the public build) | least 4.95:1 |
| `tools/widget-bake/tests/test_drawn_clear_of_sky.py` (since 26 December `test_clip_bake.py` and `SceneLivingLayoutTests` hold it) | 5 tests, OK |
| `tools/linux-check/run.sh --filter "SceneCoast\|SceneLiving\|SceneLine\|SceneSkyClearance\|Guard"` | 135 tests in 31 suites, passed |

## For the Mac round and the phone

- **The Mac:** the widget's build with no warnings, SceneRendering's tests (`SceneDrawnFigureTests` draws the light picture), the release harness (Release, Internal and Beta: `coast-widget.json` and
  the 26 files it names), and the memory step of `tools/widget-sim-check.sh`: the coast replaces a sky and a hill of about 3.8 MB, so the reading should not move by much.
- **The phone,** by day and at night: he moves over the coast and nothing flickers or shows as a box round him; no line between two copies of a strip; his shoes on the sand, the grass under them; the lighthouse whole, clear of him and of the sun; the picture
  the same before and after he sets off.
- **The ground that moves, when a build plays it:** (1) the text of a timer gets its glyphs from a chain rule and a multiple substitution: if the system shapes it otherwise, the ground jumps or is not there; (2) no seam between two pieces of the strip,
  and none where its foot goes over into the still ground on a road that climbs or falls; (3) the pool of shadow is a still picture over timers: it must not show as a box; (4) the memory with 120 texts of these sizes.
- **To take the coast out** of a build whose widget misbehaves: make `coast` nil in `DrawnFigureEntryView.scene`; the wash and the hill are back. The Internal build does so by "Widget clip (beta)", no coast.
