# The widget with somebody alive in it

Lane `claude/living-widget`, 26 December 2026 (Seattle). Plan: [2026-12-26-picture-alone-and-living-widget.md](../plans/2026-12-26-picture-alone-and-living-widget.md), section 4 (D-UI-31). What the technique can and cannot hold on a
phone: [widget-animation.md](widget-animation.md).

## What this lane builds

The Home Screen widget of the Internal and Beta builds becomes a picture without a word in which a person lives, in six steps, each able to go without the next:

1. No word in any state, the person at 0.6 of the widget's height, and three pencil strokes over his head as the answer to a finger.
2. The engine: a clip of any length up to a minute plays on 20 lanes (60 texts); a clip goes from a posture to a posture; holds; chain fonts; budgets held by code.
3. The scenes and the day: a minute that repeats with up to two short scenes in it, a new minute about every quarter of an hour, the evening on the seat, the night asleep.
4. The touch: stored with its count, answered at the next join of the walk, touches in a row growing.
5. Films of it, drawn from the baked fonts by the lanes' own arithmetic.
6. Later, when the lead says so: the ground's strip (`claude/coast-ground`) and the new actions (`claude/living-actions`).

The public build's painted widget and the Lock Screen keep what they have.

## State

- Done: the layout of the moving widget's picture (`SceneComposition.living`: `PlaceholderLayout(size:canvas:slope:composition: .living)`), with its tests; the table of his life with its
  reader and tests; the bake of its clips into fonts, with its tests; the table in Swift (`DrawnFigureClips`) and the layers of a minute (`DrawnFigureMinute`), with their tests. Nothing draws
  them yet: the widget still shows the picture of 25 December, and the new fonts are not installed.
- Next: step 1 (no word, the larger person, the strokes) with the view that plays a minute.
- Open: everything a phone has to show (below).

## The table of his life

`tools/widget-bake/drawn-minutes/life.json` is the one place that says what he does: every clip with the postures it goes from and to, its length, the road under it and its drawn frames; the
scenes (age, day, hours, weight, cooldown, steps); the answers to the first to fourth touch; the hours of his day. The bake, the widget, the films and the sample page are made from it. Its
`note` explains each field, and `python3 tools/widget-bake/life.py` prints what is drawn, what is missing and what does not fit.

**A new action** is a folder `tools/widget-bake/drawn-actions/<age>-<name>/` (pictures of ten a second at 0.48 px a unit, `build.json` with `from`, `to`, `frames`,
`footTravelPxPerFrame`) and one row in `clips` that `needs` it. The scenes and answers that name it are in the table already; until the folder is there they are left out, and the build is
whole without them. A pack that walks on (W to W) lasts a whole number of the walk's cycles and has the walk's own road.

`drawn-actions/middle-stop`, `middle-start` and `child-stretch` are copies of the packs of `claude/living-actions`: cuts of drawings the app has played since December. **The new drawings
(the waves and what follows) are not on this branch**: Roger sees their videos first.

## The engine

Ten pictures a second, as since 19 November: a **lane** is a picture's text masked by two shutters' texts, and two lanes draw the picture that is due at every moment, so any timer may be 100 ms
late. What is new is that a clip may be of any length up to a minute for the same twenty lanes (60 texts):

- **A clip of N frames shows the pictures 0 to N.** Picture 0 is the picture of the posture it begins in and picture N that of the posture it ends in, pixel for pixel (the bake puts them there),
  so the next clip begins where picture N is due and nothing can be seen where they meet. Lane j opens for two frames round the change from picture j to j + 1, two seconds later round the
  change from j + 20 to j + 21, and so on.
- **Trains.** The shutters show their square for the values 0, 2 ... 2(n - 1) of the minute and then nothing (`LRDrawnLifeTrain<n>`), or the same again half a minute later (`...Twice`), so a
  lane opens as often as its clip needs it, and a walk leaves a gap where he stops.
- **Chain fonts.** A lane needs two values of a font for each window, a font has sixty: several lanes read one font, each its own stretch, and each picture is stored about once.
- **One grid.** 0.21 px a unit, three pixels a point on a widget 170 pt high; the ground point is a whole pixel and the blue noise is laid out from it, so a drawing has the same pixels in every clip.
- **A palette of 255 colours an age** (`--true-colour` keeps the drawn ones), made of the loops and rests alone, so a new action changes no font that is there. It is off by 3 to 4 levels of 255.

**In Swift** (`Sources/WidgetCore`, pure, tested on Linux): `DrawnFigureClips` reads the table the bake writes (`drawn-clips.json`: clips, shutters, scenes, answers, hours), an entry it cannot read is
left out. `DrawnFigureMinute(clips:age:posture:begins:steps:)` lays a minute: the steps are clips and stays that last 600 tenths of a second from the tenth `begins` of the clock's minute; what it gives is
the list of layers, each one picture's text with two shutters (or none for a picture held all minute), their dates as tenths before the reference, the number of texts and the bytes, and what is
due at any tenth. A clip that meets a loop in the middle of its round, or begins where he is not, is an error, not a jump. Lanes that can be one are one: a walk that pauses twice, a stop played
again exactly half a minute later, two blinks 6 seconds or a multiple of that apart.

What a minute costs: a walk 60 texts, any clip 60 more (a short one three a frame), a held picture 3 or 1, a blink 12. Two scenes a minute that both stop and set off share those lanes if they lie half
a minute apart, so stop, stretch, set off beside stop, look, set off is about 260. The most is 300 texts and 60,000,000 bytes.

`tools/widget-bake/clip_bake.py`: `bake --out RUN` (about a minute and a half; its last line is the bytes), `install RUN`, `installed RUN`, and `pictures --out DIR` for a page that plays the table
in a browser: the drawn pictures 0 to N of every clip, `DIR/<age>.<clip>/NNN.png`, with canvas, ground point and road in `DIR/pictures.json`.

**Bytes.** Everything drawn on 26 December, 41 clips with 622 pictures (the child's wave among them), is 11.05 MB in 160 fonts; the fonts of 25 December were 20.13 MB in 415. A new picture is about
11 KB for the child, 16.5 KB for the grown-up and 17 KB for the older man, for both widgets and all four slopes. The cap stays 25,000,000.

## Decisions

(What the plan does not say and this lane chose; filled as it is built.)

- **The road ends where an arm raised a quarter of his height over his hair still fits** (`SceneLayoutMetrics.livingArm`), so on the steepest road it is 34 per cent of the small picture's
  width instead of 39. The other three slopes keep the length their numbers give them.
- **The sky's piece keeps clear of the grass with the real room of the new sky's pieces** (the light's disc, the fair cloud with its round ends, the rain cloud, the rain;
  `SceneLayoutMetrics.LivingSky.rooms`, the numbers of the sky lane). Only the steepest road of the wide widget moves it, to the middle of the picture (0.53 of its width).

- **Every tenth of a second is a real drawing.** The transitions of 16 December kept every second of their thirty pictures a second; the ones a tenth of a second needs between them (137) lie in the
  same commits of our history (`drawn-ages/ages.json` names them) and are in the folder `odd/` of each transition now. The kept frames are byte for byte those commits'; the odd ones of sitting down
  and getting up were laid beside their neighbours (the cane's foot, shoes, seat, hands) and lie between them.
- **The child's lids are painted, not generated** (`tools/widget-bake/child_lids.py`, `drawn-minutes/child-*-lids`): the child had no shut eye on either rest picture, so they could neither
  blink nor sleep. Only the eye changes. It is a small new drawing: Roger should see it with the others. Without the folder the build is whole: they sit at night with open eyes, never blink, and
  seated the strokes are their whole answer.

## Checks

| check | result |
| --- | --- |
| `run.sh --filter SceneRenderingTests` (Linux) with the layout | 227 tests in 29 suites passed |
| `run.sh --filter DrawnFigureMinuteTests` (Linux): every tenth of every minute laid, each timer on time or up to 100 ms late, each on its own | 11 tests passed |
| `tools/widget-bake/tests/test_life.py` | 20 tests passed |
| `tools/widget-bake/tests/test_clip_bake.py` (the bake's environment) | 18 tests passed, 2 of them skipped until the fonts are installed |
| `tools/drawn-home/tests/test_pack.py` with the folders `odd/` there | 31 tests passed |

## For the Mac round and the phone

## For the papers

