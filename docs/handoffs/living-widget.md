# The widget with somebody alive in it

**Since January 2027 the widget plays one long film and not the clips described here** (D-UI-35; [widget-film-engine.md](widget-film-engine.md), [the plan](../plans/2027-01-01-widget-film.md)). What stays true of this page: the day and its hours, the touch and its record, the receipt (its steps are others now), what the phone said and what a process holds.
The commands below that put a bake into the widget (`bake.sh --life`, `clip_bake.py life`) went with the clips: after a new drawing or a change of the film it is `tools/widget-bake/bake.sh --film` ([widget-film-fonts.md](widget-film-fonts.md)).

Lane `claude/living-widget`, 26 December 2026 (Seattle). Plan: [2026-12-26-picture-alone-and-living-widget.md](../plans/2026-12-26-picture-alone-and-living-widget.md), section 4 (D-UI-31). What the technique can and cannot hold on a
phone, learned since November: [widget-animation.md](widget-animation.md) (the widget it describes is gone, its lessons are not). The coast behind him: [coast-widget.md](coast-widget.md).

## What this lane builds

The Home Screen widget of every build (until 28 December 2026 of the Internal and Beta builds alone, D-UI-34) is a picture without a word in which a person lives:

1. No word in any state, the person at 0.6 of the widget's height, and three pencil strokes over his head as the answer to a finger. **Done.**
2. The engine: a clip of any length up to a minute plays on 20 lanes (60 texts); a clip goes from a posture to a posture; holds; chain fonts; budgets held by code. **Done.**
3. The scenes and the day: a minute that repeats with up to two short scenes in it, a new minute about every half hour, the hour before he sleeps on the seat, the night asleep, and no minute in which he is not seen to move. **Done.**
4. The touch: three pencil strokes in the very picture the finger touches, and with the new timeline, a second or two later, he looks at you and answers. Stored with its count, touches in a row growing. **Done.** That he looks at you at the
   finger is built (`claude/instant-answer`, 26 December) and **out of the widget again since 29 December**: it kept the finger out ("The touch").
5. Films of it, drawn from the baked fonts by the lanes' own arithmetic. **Left for later** (below).
6. The new actions ([living-actions.md](living-actions.md)): **Done**, in since 28 December 2026, about 18:50 (Roger: "你先全都放进去吧"). The ground's strip: **left for later** (below).

The Lock Screen keeps what it has. In the App Store build he can also be locked (the trial has ended, nothing is bought): he sits and waits, asleep at night, answers no touch and says "Unlock in Longroad" to
VoiceOver; the entry stands at the trial's end (`SceneWidgetTimeline.capped(by:)`, `DrawnFigureLife`, `EntitlementAccessTests`, `DrawnFigureLifeTests`).

## State

`claude/coast-and-pages` as of `014ba966` is merged in, the new Home and the sky in the coast's paint with it ([soft-sky.md](soft-sky.md)); `SceneRendering` is 3.46.0 here.

Everything of 1 to 4 is in the code, type-checked in the four builds and tested where Linux can (below). On a Mac since the evening of 28 December 2026, in a simulator: no picture is blank and the first seconds are clean, the touch test moves (the drawn widget itself was seen to keep still there, and the check let it pass: "What the phone said"); the memory and the
touch were not right at the first two checks and are mended since ("What the process holds", "The touch"). **On a phone since 29 December, in the Beta 2905.2, where it stood still: "What the phone said", next.** The fonts and the table of his clips are installed: 102 clips, 1,830
pictures, 244 fonts, 29,848,456 bytes since 1 January 2027 (103, 1,837 and 245 in 2932.2; 35 clips, 154 fonts and 10.51 MB before the new actions; the widget of 25 December had 415 fonts, 20.13 MB).

An independent review of 26 December found seven faults in it. They are mended, and this page describes the widget as it is since: [2026-12-26-living-widget.md](../reviews/2026-12-26-living-widget.md).

**The forty-three new actions and the look at a finger** (`claude/living-actions-in` and `claude/instant-answer`) are in since 28 December 2026, about 18:50, after Roger had seen their films. [living-actions.md](living-actions.md), "What is in it", says what he does with them;
the table below is what he did before, with the drawings of November and December alone.

What he did until then (a dash: not drawn, so he did without):

| | the child | the grown-up | the older man |
| --- | --- | --- | --- |
| goes about | walks, runs, stands, gets his breath back, sits | walks, runs, stands, sits, sleeps | walks, stands, sits, sleeps |
| by himself | stops and looks; stretches; yawns on a tired day | stops and looks, blinking; sits for a while and gets up; seated, gets up or takes a stroll | as the grown-up |
| between the postures | stops, sets off; sitting down is a change of picture | stops, sits down, falls asleep, wakes, gets up, sets off | as the grown-up |
| touched, he walks | 1 stops and goes on; 2 stops and stretches | 1 stops, looks, goes on; 2 sits down for a moment; 3 stops and looks; 4 stops, sets off | as the grown-up |
| touched, he sits | yawns | 1 blinks at us; 2 gets up and sits down again; 3 gets up | as the grown-up |
| touched, he sleeps | - (at night he sits with open eyes: his shut eye is a new drawing) | opens his eyes, looks, falls asleep | as the grown-up |

## What the phone said (29 December 2026)

Roger, about 18:20, with Beta 1.0.0 (2905.2) on the phone: "主要的问题就是那个 widget 完全就是静止不动的，视觉效果倒还可以" (the widget stands completely still; its look is all right). The mend is `claude/widget-alive`, the same evening.

- **Certain: he kept still by design far too often.** On a tired day he stood or sat, before his first day's data he sat and waited, from 20:00 he sat; in nearly half of the minutes of all these he only blinked. The simulator check said so of the drawn widget itself on 28 and
  29 December ("2 distinct picture(s), 2 change(s): CHANGED ONCE OR TWICE") under a green verdict, because it asked only the touch test, whose old man always walks, to move.
- **Likely, and only a phone can say: the system never put the moving pictures up.** It draws a whole timeline ahead and keeps it in one file. A day out walking was 2,400 to 3,000 texts, some 10 to 15 MB of it (3 to 5 KB a text on the simulator); the simulator had never been given more than 1,600, and the build
  that did move on this phone (2343.2) had about 1,000. A widget's process has some 30 MB. A timeline that is not drawn to its end leaves what was there before: the placeholder, or the first second, in which he stands still.
- **Possible: a single one of its pictures is slow to put up.** What the timers draw every second was 60 to 138 texts and 5 to 14 MB of layers in the build that did move; in 2905.2 it was more than 220 texts and 35 MB in half of all entries, up to 297 and 56 MB. On 27 November the
  phone did move two widgets of up to 300 texts side by side (2171.2), but only after a long wait ("要等半天").
- **Likely as well: the first entry stood still by design, and the phone never went on to the second.** A widget that had not moved lately began with one still second, and he moved with the entry after it. The phone does not always put the next entry up when it is due: 2171.2 (eight still
  seconds) stood for a long, unpredictable time; 2062.2 (20 November), whose first entry moved, walked within seconds. The still second was there to cover a black start, and the placeholder has been a finished picture since 26 November.

Roger, about 23:49 the same evening: "你要确保新包出来的 widget 它是能动的，目前现在是不能动的，你要知道" (make sure the next package's widget moves). So motion comes before variety: a new widget begins with the least there is and is given more step by step.

What has changed:

1. **He is seen to move in every minute, whatever the day is** ("The day"). `DrawnFigureLifeTests.neverStill` looks at every hour of fine, tired, resting and waiting days at every age: never a minute without a movement of his.
2. **No entry stands still, the first one neither** (30 December). What the system draws first is him walking; no switch to a second entry is needed for him to move. The still picture is the placeholder's, the gallery's and the snapshot's alone.
3. **It begins with the lightest there is and climbs** (`DrawnFigureWeight`, `DrawnFigureReceipt.next`; whole days simulated at every age and state, 30 December):

   | weight | what he does | texts in a timeline | one entry |
   | --- | --- | --- | --- |
   | `bare` | walks, whatever the hour and the day, and nothing else (a workout, a focus session and the lock are kept); to a finger he waves | 242 on the average, 300 at the most | 60 texts, 9 to 11 MB; his wave 180 and up to 34 |
   | `light` | walks and turns his head to us once a minute; sits, falls asleep and sets out at his hours; every answer | 560, and 1,020 at the most | half of them 60 texts and 10 MB, nine in ten within 141 and 22; his ways from one posture to another up to 273 and 47 |
   | `whole` | stops and looks at us, sits for a while, takes a stroll, everything seated and asleep | 1,048, and 1,614 at the most | half of them 60 texts and 10 MB, nine in ten within 207 and 35; the most 285 and 50 |

   The widget keeps a receipt (`DrawnFigureReceipt`, in the App Group's Caches beside its record): what it gave, and which entries the system has had it draw. **Drawn to its end: the next one is a step heavier. Another process of the widget finds that it was not: the next one is a step lighter,** and the second time at the
   same weight that is the most this build gives this phone; `bare` is given again and again. In its first hour, while there is more to come, the widget asks for the next timeline after five minutes instead of an hour or two, so he looks at us after about five minutes and has the whole day after about ten, if the
   system comes when it is asked to. `DrawnFigureLifeTests.aNewWidget` and `onlyWalking` hold it.
4. **No picture that stays is heavier than what this phone has moved.** A minute he plays over and over has at most 300 texts and 40 MB (`DrawnFigureMinute.roundBytesAtMost`; sequence A, which moved in November, had 300 and 38), and one that is on the screen for less than a minute (an answer, a way from one posture to
   another, a scene that comes once) 50 MB (`bytesAtMost`, 60 until then; 52 were on one screen in November, in two widgets). **What this leaves out for now:** in the middle of the walk he no longer stops to stretch, to look far, to scratch his head or to yawn (the older man: to stretch his back, to stroke his chin), 41 to
   49 MB a minute each; he does all of it where he stands or sits. Seated, the child's and the grown-up's jump at a third touch gives way to the laugh. They come back when a phone has shown the whole day moving: raise `roundBytesAtMost`, or play such a scene in two entries, or the idea below.
5. **In its first hour he is up and out walking, whatever the hour and the day** (`DrawnFigureLife.newFor`): whoever has just added the widget, or a new build, looks at it then. After that he sits down or goes to sleep by himself, where the day has him do so.
6. **He walks where his day cannot be read** (30 December, `DrawnFigureReading`). Before the provider reads the person's day it leaves a mark in the App Group's Caches, and takes it away with the answer. A process that is ended in between, or a reading that never comes back, gives WidgetKit no timeline at all, and he
   would stand in the placeholder for good; no simulator check has a day to read, so none would show it. Where two processes in a row did not come back, the next one gives him as he waits for a day, out walking, and the day is read again five minutes later. His arithmetic itself was tried on 2,000 days put together at
   random, 10,000 timelines (`DrawnFigureLifeTests.anyDayAtAll`; 60 days in the quick suite): none stopped it, and he moves in every one.
7. **"Share diagnostics" in Settings has the receipts** as "Moving widgets", in every build. "Given" is the weight of the last timeline, with what this phone has not drawn to its end ("light, missed whole", "bare, missed light, at most bare"). How to read it when a widget stands still:

   | the table says | it is |
   | --- | --- |
   | None | the system has never asked for a timeline: remove the widget and add it again, restart the phone |
   | "to its end": no | the process was ended while drawing, or is drawing yet; "bare" and "no" for an hour: this phone does not draw even him walking (Settings, Privacy & Security, Analytics Data: `JetsamEvent`, `LongroadWidget`) |
   | "figure" not "moves" | the switch "Moving widget", a setting of the phone (Reduce Motion, Always-On), or fonts that are not registered (it says how many) |
   | drawn to its end, and "moves" | the phone has the pictures and does not run the timers; on a hill, look at the bend first: the projection of 28 December (`projectionEffect`, [widget-animation.md](widget-animation.md), "His face straight") lies over all of his lanes, and no phone has shown it; on a level road there is none |

   **And without the report:** a screenshot late in the evening. By 23:00 he sits or sleeps (once his first hour is over). If he stands there in the middle of a step, the phone has never put up what came after.

8. **The simulator check asks the drawn widget itself to move**, at every hour, and writes how many timelines were drawn to their end, with their texts, milliseconds and size.

**If a phone wants the whole day lighter too** (an idea, not tried). A minute with a stop in it is heavy because every clip has fonts, and so lanes, of its own: the walk, the stop, the stretch and the setting off are 60 texts each. A font can name one picture under many values, and a
timer's text has its minutes as well as its seconds: 3,600 values in place of 60. One set of twenty lanes for an age, whose fonts read both, could play anything he does, a different minute each time, for up to an hour in one entry, at 60 texts. It asks for one tile round all of an age's
drawings, for clips that begin at a tenth that suits their lanes, and for a proof on a phone that such a rule is read as surely as today's; no new drawing. The day would be a script of an hour in place of a minute that repeats for half of one.

## What the phone said (1 January 2027)

Roger, about 14:50, with Beta 1.0.0 (2932.2): "现在组件能动了" (the widget can move now). So the first entry that moves and the lightest timeline first were right, and the phone went on to at least the second weight: Roger saw the older man turn his head. The same message names what is wrong with how it moves:
it stalls twice while it walks and its switches stall and then cut; the road stands still under the walk; it does too little; the older man's turned head and smile are uncanny; an older man is a child from one moment to the next. The touch and the answer are good.

**Two of the cuts were wrong pictures, and are mended in this engine too** (the same afternoon, found while the film was being written). The child's two sequences are drawn at 12 pictures a second and played at 10; the table's numbers count the played ones, as Home's do, and `life.frame_file` looked them up among the drawn
ones. So the child's stop ended in the middle of a step and cut to standing, and his setting off began with both arms over his head, the end of the stretch. It now reads a sequence as it is played (`played_files`), and a test holds it. And the child's yawn on a seat is two open-mouthed pictures with nothing before or after
them: he was yawning from one tenth to the next. Its two scenes are out (`seatYawn`, `sleepYawn`); nodding off is in their place. The bake and its checks had passed both: they hold a clip's ends against the postures and never looked at the steps in between. Every act was measured step by step the same day (picture against
picture at the widget's size); none of the others has a cut of that kind.

**What follows from it:** the engine described on this page is replaced by one long film for each age, the idea of the paragraph above with the ground added to it: [2027-01-01-widget-film.md](../plans/2027-01-01-widget-film.md), branch `claude/widget-film`. This page describes 2932.2 until then.

## The table of his life

`tools/widget-bake/drawn-minutes/life.json` is the one place that says what he does: every clip with the postures it goes from and to, its length, the road under it and its drawn frames; the
scenes (age, day, hours, weight, cooldown, steps); the answers to the first to fourth touch; the hours of his day. The bake and the widget are made from it. Its
`note` explains each field, and `python3 tools/widget-bake/life.py` prints what is drawn, what is missing and what does not fit.

**A new action** is a folder `tools/widget-bake/drawn-actions/<age>-<name>/` (pictures of ten a second at 0.48 px a unit, `build.json` with `from`, `to`, `frames`,
`footTravelPxPerFrame`) and one row in `clips` that `needs` it. The scenes and answers that name it are in the table already; until the folder is there they are left out, and the build is
whole without them. A pack that walks on (W to W) lasts a whole number of the walk's cycles and has the walk's own road. Then:

    tools/widget-bake/bake.sh --life        # bakes, checks, installs, tests; about two minutes

After a change of scenes, answers or hours alone, `clip_bake.py life` writes the installed table anew and no font changes.

**A look at a finger** is a posture of its own: `looks` names, for the walk, the standing and the seated rest, the one in which he looks at us (`faceWalk`, a loop with the walk's own legs and road; `faceStand` and `faceSeat`, a picture each).
No scene and nothing of the day goes there, only a finger. The answers stand on the look (`"on": "faceWalk"`), the older rows behind them for a finger he did not see coming and for an age whose look is not drawn; a row with `"looks": true` is only for
an age that has it. Without those drawings everything is as it was. A clip that is drawn and that nothing plays is not baked: eighteen at present, the older waves, seated laughs, tricks and enoughs.

### How the new actions came in: one command

They are in since 28 December 2026, about 18:50. This is how it was done, and how another set of packs would come in; every row that needs them was in the table before:

1. raise `TOTAL_FONT_BYTES_CAP` in `tools/widget-bake/drawn_bake.py` to `30_000_000` (the lead's decision of 26 December; with all 43 packs the fonts are 27.32 MB);
2. in a checkout of the branch they go to:

```sh
git fetch --no-tags --filter=blob:none origin claude/living-actions && git restore --source=FETCH_HEAD --worktree -- tools/widget-bake/drawn-actions && tools/widget-bake/bake.sh --life --lids
```

3. `git add --sparse tools/widget-bake/drawn-actions tools/widget-bake/drawn-minutes Widget/DrawnFigure Widget/Info.plist App/Info.plist`, and the tests named under "Checks".

`--lids` paints the child's two shut eyes (`child_lids.py`), which are new drawings too: he then blinks, sits asleep at night, and looks about when touched there.
(Where `claude/living-actions` is merged instead, its packs come with it, and the last part, `tools/widget-bake/bake.sh --life --lids`, is all.)

**Tried** on 26 December with the 43 packs of `1d336f9f` in a copy of the tree, the cap raised there: 79 clips, 1,695 pictures, 200 fonts, 27,322,324 bytes, no fault, nothing left undrawn; and the Swift tests on that table: every clip clear of the
picture's edge and the sky's piece, every minute of every day within the budget. They found one thing, mended here: a fourth touch in a row could go unanswered ("The touch"). One number to look at: the last picture of `child-nod-off` is off the seat's
own by 1.9 levels of 255 (the others by none); the bake lays the seat's picture there.

`drawn-actions/middle-stop`, `middle-start` and `child-stretch` are here already: cuts of drawings the app has played since December.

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
again exactly half a minute later, two blinks 6 seconds or a multiple of that apart. `DrawnFigureMinuteView` (`Widget/DrawnFigure`) draws the layers, each lane under its own two masks and nothing round them all but
the frame, its clip and the slope's transform (since 28 December one that leaves his face straight: [widget-animation.md](widget-animation.md), "His face straight").

**The toggle's other state** is made from the minute too (`DrawnFigureLooks`): the same minute with the look in place of every stay of a second or longer in a posture that has one, on lanes of the same arithmetic, and the windows in which a piece of the
backdrop covers him. The piece comes a tenth after those lanes and goes a tenth before them, so with any timer up to 100 ms late, each on its own, there is no moment without him; in those two tenths both stand there, one body in one step, and the head
that looks at us is on top. It is held to 130 texts beside the minute's own; the most is 79, and 14 MB.

What a minute costs: a walk 60 texts, any clip 60 more (a short one three a frame), a held picture 3 or 1, a blink 12. Two scenes a minute that both stop and set off share those lanes if they lie half
a minute apart, so stop, stretch, set off beside stop, look, set off is about 260. An answer out of the walk (he looks, looks ahead, stops, turns to us, laughs) is 225 to 246, and 261 to 282 with the blinks of the fifteen seconds in which the day
takes him on; a whole minute's blinks after it would be more than the phone draws. The most is 300 texts and 50,000,000 bytes, 40,000,000 where the minute is played over and over ("What the phone said", 4), and a minute over either is not laid.

**What the process holds** (28 December 2026). At its first two checks on a simulator the widget's process held 66 and 64 MB, over the check's 58, and the largest part was not his pictures. For the pool of shadow under him the widget poses the old rig
once (`FigurePoseSources`), and a rig laid out for that one still kept the corners of every strip of its skin, for both ways of wearing the hair: 29 MB for the two bodies on the screen (`memory-regions.txt` in the report's commit, `d0dcdd6d`). A still works
out the corners it needs and keeps none now, and the two ways of wearing the hair share everything but the hair (`StripLayout.Corners`; a figure that moves keeps them as before, once). Measured on Linux: half a megabyte a body in place of fifteen, and no pose
changed by a bit (`StillCornersTests`). A phone gives a widget about 30 MB in all, so its own reading comes first in the list for the phone.

**Files.** `Sources/WidgetCore`: `DrawnFigureClips` (the table), `DrawnFigureMinute` (the layers), `DrawnFigureLooks` (him looking at a finger), `DrawnFigureProgramme` (his day), `DrawnFigureLife` (a timeline of it), `DrawnFigureTimeline` (when the next one is asked for), `WidgetTouch`.
`Sources/SceneRendering`: `SceneLayoutMetrics.living` (the picture), `SceneTouchPlace`, `SceneTouchStrokes`. `Widget/DrawnFigure`: the widget, its provider, its views, the touch and the look (`DrawnFigureLooksView`). `tools/widget-bake`: `clip_bake.py`, `life.py`, `child_lids.py`.

## The day

Written down in `DrawnFigureProgramme` and `DrawnFigureLife`; the hours and the scenes are in `life.json`.

- **What he does on the whole** is the day's state: he walks, runs in a workout, gets his breath back after one, sits where the day is for resting (after a workout, on a very low morning). **On a tired day he walks too** (on Home he stands or sits then; the widget has to be seen to live, and his gait and his yawns say
  that he is tired). An hour before his usual bedtime, or at 22:00 where the picture does not know it, he sits down by the road; from the bedtime, or 23:00, he sleeps, until 6:00 or until the day's new picture is there (since 2 January 2027 until that picture is there, whatever the hour: [widget-film-engine.md](widget-film-engine.md), "His night"). **With no data for the day he is out walking** on a level road in the pale light, and a touch opens the app.
- **He is seen to move in every minute.** Walking he does. Seated he looks up at us, twice a minute, laughs or nods off, and once every half hour he gets up, stretches or takes a stroll of three to six minutes; asleep he opens his eyes, looks up at us, nods.
- **A part** is a minute that repeats, with up to two scenes, at 10 and at 40 seconds past the minute. There is a new part every half hour; a scene that comes once (he sits for a minute or two, gets up and stretches) stands at its beginning, and one light part follows it for the rest of the half hour.
- **Which scenes** is drawn from the half hour, his age and his state, so every process and every timeline finds the same ones. A scene has its hours, its weight and a rest before it may come again, and never comes twice in a row
  while there is another.
- **Where two parts meet** (a second before the whole minute) both show him doing the same thing in the same step, and go on alike for 11 seconds, because the system may put an entry up late. A rest blinks at the same tenths of every minute.
- **From one posture to another** he goes by himself, in a part of its own that is on the screen for half a minute.
- **The timeline** holds at most six parts of his day, less where they would be more than 1,200 texts with what follows them, and asks for the next one when they are over, within two hours (an hour while he waits). Without a touch that is 24 to 38 times a day. Nothing waits for the app.
- **Where the system is late** his day goes on for 24 hours after the last part, in minutes without a scene where he walks and with the lightest one where he keeps still: one at each later change, that is at the app's own pictures, at the hours of his day and at the end of the dawn. Only what is new to the eye
  counts, and at most six of them. Where there are more, a change of the picture alone (rain) goes first and comes with the next one, then the lights that are missed for the shortest time; never what he does, and before any other light seven in the
  evening stays, when the picture turns to the night's. He goes from one posture to the next by himself there too, once, within the hour after the next timeline is due, in an entry of its own; later the picture changes. An entry stands at every start of a UTC day.
- **How much that is** (whole days simulated at every age and state, 30 December): 1,048 texts a timeline on the average and 1,614 at the most, 15 to 32 timelines a day; a light one 560 and 1,020, 22 to 28 a day; a bare one 242 and 300, 12 to 24 a day.
- **A scene that comes once is played late too.** A timeline often ends where such a scene begins, and the system asks for the next one a moment after that. The record says how far the last timeline laid his day: a scene of the running half hour that
  nobody has laid comes as soon as he is at rest, or at the turn of the minute after that, if it is over before the next change. The app's reload in the middle of it does not begin it again.
- **It goes on where the last one was.** The widget keeps every entry it gave the system (`DrawnFigureRecords`: a small file in the App Group's Caches, removed by Delete All Data), so a timeline asked for in the middle of a scene, or not until the
  next morning, begins with the very minute on the screen. No entry stands still, a new widget's first one neither.

## The touch

- **At once three pencil strokes** stand about 5 pt over his hair, in the ink of the sky's light (dark by day, pale at night). The place over him is a `Toggle` that is always off: WidgetKit has both its states drawn, and the finger brings the other one
  without waiting for the widget's process. The strokes are drawn once for the whole entry, so they lie over the highest of the postures he is in during it, looking at us too (`DrawnFigureMinute.tops`): never on him, and a little high while he sits in a
  minute in which he also stands. The state everybody sees all day shows nothing; the scene and he lie under the toggle.
- **Then he looks at you and answers.** `TouchHimIntent` stores the touch with its count (`WidgetTouch`, by the widget's kind and size). The timeline asked for after it goes on by the same clock with him in the same step or the same seat, his head turned to
  you, smiling (`DrawnFigureProgramme.meetings`); on a simulator it is there about two seconds after the finger. He looks at you until the first join at least 0.6 s after the touch (`life.json`, `touch.soonest`) and 1.5 s after the timeline was made
  (`touch.margin`), walking the end of a round, at rest any tenth, and answers from there. The margin is for the phone, which has to draw the timeline before anyone sees it. After four seconds he goes back by himself to what the day has him do.

  | the table's answers | he walks | he stands | he sits |
  | --- | --- | --- | --- |
  | 1 | waves as he walks on | waves | waves |
  | 2 | looks ahead, stops, laughs, sets off | laughs | laughs |
  | 3 | looks ahead, stops, his trick | his trick | gets up, his trick |
  | 4 | looks ahead, stops, has had enough, sets off | has had enough | laughs |
  | he was in the middle of a clip | finishes it, then 1 a start and a laugh (he was busy and did not see the finger coming), 2 stops, turns to us and laughs, then his trick, enough | finishes it, turns to us, the answer above | the same |

- **Stopped out of the walk he sets off again twelve or thirteen seconds after his answer as a rule** (36 at most), in the day's next part, and blinks until then: with the set-off in the same minute it would be about 345 texts. Where
  he had stopped already when you touched him, the set-off is in the answer's own minute.
- **What he is about to begin he begins, if it is before the new timeline is sure to be seen** (`DrawnFigureProgramme.meetings`: `touch.margin` and a tenth): the state the finger brought was drawn before the finger came and goes on to it. He looks at you, stops
  or sits down as he was going to, and answers at the join after that; about one touch in twenty, and the only price is that this answer comes later. What he would have begun after that he does not begin: he is looking at you. Touched again just
  before he answers, he gives the first answer and then the one that touch asks for. Only where the answer after such a clip is more than the phone draws he looks on and does not begin it, and then a late timeline makes him jump, as every one did at first.
- **The timeline that answers is a short one**, so that it is drawn sooner: at most four parts, and after them the same quiet day.
- **Touches in a row** (each within a minute of the last) go through the answers, and enough comes last and holds for all that follow. **He does not greet you the same way twice running:** after a minute of peace a new row of touches begins, and each takes the
  next of four orders (`life.json`, `touch.orders`): 1 2 3 4, then 2 1 3 4, then 1 3 2 4, then 3 1 2 4. So his first answer is a wave, a laugh, a wave, his trick, and round again; within a row nothing comes twice before enough. The count of the rows is kept
  with the touch (`WidgetTouch.earlier`).
- **A finger is always answered.** Where what he is doing and his answer together are more than a phone draws (he was just setting off, and is to stop, show that he has had enough, and set off again), the answer ends where he gave it and the day takes
  him on from there; where even that is too much, the answer before it comes again, and at the very last he blinks at us (the sixth quick touch on a seated man who has just laughed twice).
- **Beside him**, and wherever he stands still for good (Reduce Motion, Always-On, "Moving widget" off, no data yet), a touch opens the app.
- **VoiceOver** has the day's sentence and the picture by its names, as before, whose action opens the app, and him ("Figure"), where a double tap is a finger's touch. (Until the evening of 28 December the control on him was hidden from it; that is one of the
  suspects in the next item, and somebody who cannot see him may touch him too.)
- **He was to look at you at the finger, and does not yet** (29 December 2026). It is built (`DrawnFigureLooks`, `DrawnFigureLooksView`): the toggle's other state would hold him as he looks at you, his legs going on by the same clock, over a piece of the backdrop
  that covers him as he was (the same view with the pool of shadow, cut to a box round his tiles, no wider than high because a shutter is a square). **With that inside the control the finger goes through it and the app opens.** Five simulator checks in one night say so.
  The last two drew him in twenty-four ways (`1dad5f5a`, `ef5217f4`), and came to the same: in all fifteen whose control held the look, or had his picture for its label, the app opened, whatever lay under the control; in all nine others the finger was taken, over his whole moving picture too, with its sixty
  timers, shutters, bend, accent and voice. So the widget hands the toggle nothing but the strokes, and he turns to you with the new timeline.
- **What in the look is to blame is its ticking** (the sixth check, green, 01:12 to 01:27 on 29 December, report `b2ca4ad2`: the look taken apart in twelve kinds, `TouchKind` in `TouchTestWidget.swift`, the Internal build's alone). Sixty timers in the system's own
  letters, each on its own tenth of a second, kept the finger out with nothing else in the control; the same sixty on one second did not, nor did the piece of the backdrop, nor the whole look with its pictures held. So his fonts, his shutters, the view of the scene and the
  backdrop are cleared. The likeliest reason, not proved: what the control holds changes ten times a second, and a press does not live from finger down to finger up across such a change.
- **Two ways round it do nothing:** the toggle's place said to be a rectangle for fingers (`contentShape(.interaction, ...)`) and a look that takes no touches opened the app like the look itself. **The third is still open:** the look outside of every control, there while the widget waits
  for the new timeline (`invalidatableContent`), leaves the control its finger, and nothing of it was seen in the first second; but the touch test lifted every redaction at its root (`.unredacted()`), and that is what the view waits for ("Notes on the green check"). The touch test has the
  widget's own root now (`unredactedSample`) and asks nothing but that: the whole look, the still one and a bare square, each outside of the control (`waiting`, `waiting-still`, `waiting-plain`), beside the widget as it is and the still look in the control. The next check, the Mac's last step after the full round, says.
- **A still look works:** it was there in the first pictures after the tap, and he answered as the widget itself does. And the system holds the picture right after a finger anyway: in the simulator's pictures, 0.6 to 1.0 s after the tap began, his legs do not move by a pixel, while the strokes come
  up over about a quarter of a second. So the look comes back in the next build in any case: whole, if the third way shows it; if not, where he stands or sits, still as it is (nothing of him goes on there but the blinks); where he walks, a still piece with the turned head alone, laid over his own, so that he keeps the step he
  was in and the legs under it go on when the system lets them. That wants a cut along the scarf that fits every step, and a film for Roger before any code (his rule of 10 December). It will fit: over all the
  steps of a round his head travels 1.0 pt across and 1.0 pt up and down at the most (the child 1.0 and 0.9, the grown-up 0.6 and 1.0, the older man 1.0 and 1.0, measured on the drawn frames in `tools/widget-bake/drawn-actions/<age>-face-walk`, where one and the same head stands on every step), so a head held in
  the middle is never more than half a point off.
- **Two taps at once are two touches:** he answered the second of them, and the app stayed away.
- With the look back, or given up, the five kinds go, the test that tries them and the button that still lies under the toggle with the same intent (it took none of the nine touches of that check).
- **What shows nothing is not empty** (`SceneTouchArea`): half a hundredth of white, one step of the 255 a screen has, which nobody sees. A control of which nothing at all is drawn lets the finger through, and `contentShape` changes nothing there
  ([a widget framework's own notes](https://docs.awaitwidget.com/guides/widget-button) say both). `WidgetPictureGuardTests` keeps `Color.clear` out of the widget.

## For testers

In the Internal build's Settings: "Widget clip (beta)" steps through his day as it is, each posture of each age, each scene of each age (every three minutes), and his day without the scenes, the blinks, the coast, the strokes or the look at a tap; "No look at a tap while he walks" keeps it where he stands or sits.
"Widget start times (beta)" shows each start and the latest touch in milliseconds. The gallery there has a second widget, "Longroad — touch test (MVP)": the same widget over a made-up morning, to touch before there is a night's data; he walks in it at every hour. Its medium size has the kinds of look at a finger to pick from ("The touch").
`LONGROAD_STILL_WIDGET` and "Moving widget" keep working: he then stands in the same picture.

## Decisions

(What the plan does not say, or says otherwise, and why.)

- **On the small widget the day moves him along 27 of the 170 pt** (0.247 to 0.405 of the width; since 28 December 24 on Care and 20 on Recover, where the bend that keeps his face straight draws the seated child wider behind his foot and he begins further along the same road, `SceneLayoutMetrics.livingBehind`). Further left the seated child's back leaves the picture, further right the stretch and the run meet the sky's piece, which would then change sides
  over him. The medium one keeps 0.115 to 0.78. Every clip in the installed table is held against the picture's edge and the sky's final pieces at every place of every road (`SceneLivingLayoutTests`), so a new action that does not fit is a red test.
- **An answer finishes the clip that runs, not the whole scene** (the plan: "a scene that runs is finished first"). A scene lasts up to ten seconds; he would seem not to have felt the finger.
- **The second touch sits him down and the third gets him up** (the grown-up and the older man) until the start and the trick are drawn. Seated or standing, **the child answers with a yawn**, also on a fine day: it is the only thing drawn that he can
  do there. Both go with the new actions.
- **The strokes cannot be kept to 0.7 s:** nothing of ours runs in a widget; they stand until the system brings the new timeline.
- **The toggle, not a button:** a button's answer comes only with the new timeline. (One lies under it all the same since 28 December, for a touch the toggle does not take: "The touch".)
- **He looks with a closed smile,** not with the open laugh he has when he glances at us of his own accord: a mouth that stands open while he looks reads as talking, and his trick and his enough begin on the closed one.
- **Every entry has the look,** the minutes for a system that comes late too; since 29 December it is not drawn, so it costs nothing. With it back in the toggle a timeline is a quarter to a third heavier: then `DrawnFigureLife.Room` has to be asked again.
- **A pause shorter than a second has no look:** his head would turn to us and away again in the blink of an eye.
- **A laugh is four pictures that come again,** standing and seated: with every tenth of it drawn for itself the fonts were 312 KB over the 30 million bytes, and the number stays. They are 35 KB under it now: **the next new drawing needs room first.**
- **His day goes on for 24 hours without the system, not only until the app's pictures end:** the first look in the morning is the likeliest one at a widget whose system is late, and he would lie asleep in the dark until it comes.
- **The sky's piece keeps clear of the grass with the real room of the new sky's pieces** (`SceneLayoutMetrics.LivingSky.rooms`, the numbers of the sky lane).
- **Every tenth of a second is a real drawing.** The transitions of 16 December kept every second of their thirty pictures a second; the ones a tenth of a second needs between them (137) lie in the
  same commits of our history (`drawn-ages/ages.json` names them) and are in the folder `odd/` of each transition now, byte for byte those commits'; the odd ones of sitting down and getting up were laid beside their neighbours.
- **The child's lids are painted, not generated** (`child_lids.py`): only the eye changes. A new drawing all the same: Roger sees it first.
- **The old bake is gone:** `drawn_bake.py` keeps what the bakes share, `bake.sh --drawn` is `bake.sh --life`, and `timed_check.py`, which judged the relay loops' order of actions on the simulator's film, has nothing left to judge.

## Checks

26 December 2026, on Linux; the tests, the types and the picture's checks again after that merge:

| check | result |
| --- | --- |
| `tools/linux-check/run.sh --filter 'SceneRenderingTests\|Guard\|DrawnFigure\|Widget...\|...'`, on a clean copy of the branch | 417 tests in 60 suites passed |
| `app-typecheck`: App and Widget in Debug, Release, Internal and Beta | 0 errors, 0 warnings |
| `app-typecheck/build-tests.sh`: the Mac-only test targets and package bodies | 0 errors, 0 warnings |
| `app-typecheck/typecheck.sh uitests` | the known gaps of the stubs and nothing else |
| `app-typecheck/needles.sh`: the release harness's words in each build's object code | 0 findings |
| `tools/widget-bake/bake.sh --life` run again | the same 154 fonts, table and Info.plists, byte for byte |
| `tools/widget-bake/tests`: `test_life`, `test_clip_bake`, `test_ground_bake`, `test_widget_bake` (the bake's environment) | 20, 19, 13 and 28 tests OK (6 of the last skipped: they need the rig's poses) |
| `tools/linux-check/python-tests.sh` | all pass but `test_this_checkout_is_clean`, which misses 186 pictures this clone does not have |
| `render_living_widget.py check` (`tools/watercolor-art`) | the lighthouse whole, the sea along at least half of the width, 1.5 pt of sky over the grass (the clouds, on the steepest road), the dashes 3.82 : 1 |
| `render_living_widget.py layout` against the app's own numbers (`tools/figure-rig/app-probe`) | 7,056 pictures alike |
| the colours `SceneCoastTests` holds the widget to on the Mac, against the same tool | 27 places in three pictures, each within 2 of 255 (the test allows 12) |
| `python3 tools/strings.py check` | clean |

What the Swift tests of the engine hold, on the installed table: every tenth of every minute laid, with each timer on time or up to 100 ms late, each on its own; a hundred minutes put together at random; every age and state through days of the
year with the clocks' changes, every part within 300 texts and 50 MB (40 where it stays for longer than a minute) and every change of part unseen; six touches in a row at every age, none answered before the phone can have drawn it; a day on which nobody asks again; a scene for which the
system comes too late. And of the look (`DrawnFigureLooksTests`): a finger at every tenth of a minute, at every age and in every posture, the timeline made 0.3 to 4 s later (one tenth in 31 in the quick suite, every one with `DV_SLOW_TESTS=1`): what the finger brought
and what the new timeline shows is the same picture at every tenth until he answers, or until a clip that would begin only after the new timeline is seen; before and after it every change is a join of the table; wherever the piece covers him he is seen on it, and nowhere else. The review's simulation of weeks on a Home Screen (not in the repository) says the same of about 9,000 timelines; its numbers are in the review. **Not proved:** the same at 1 ms steps on the baked fonts (`lanes.py` does it for the older plans; the bake
reads every font back and compares its sixty values with the table).

**The look at a finger**, and the greeting that changes, checked on 26 December until noon on Linux (`claude/instant-answer`; its drawings: [living-actions.md](living-actions.md), "Checks"):

| check | result |
| --- | --- |
| `tools/linux-check/run.sh`, the whole of it | 4,016 tests, all passed (in five parts side by side); the Python tools' tests too, but for `test_this_checkout_is_clean`, which misses 186 pictures this clone does not have |
| a finger at every tenth of a minute, every age and posture, eight delays (`DV_SLOW_TESTS=1`, `inOneBreathAtEveryTenth`) | 94,256 touches, 83,800 of them while he looks when the timeline is made: at every tenth until he answers the picture the finger brought, and that also where he was about to begin a clip (4,528 touches: he finishes it first; none is left at which he does not begin it). All of the 83,800 get the answer the table has for them; where he comes out of a clip and only then looks at us, 3,324 of 3,952, and the others the last answer before it that the phone still draws |
| `app-typecheck`, all of it: App and Widget in four builds, the Mac-only tests, the packages' bodies, the release harness's words | 0 errors, 0 warnings |
| the review's simulation of a Home Screen on this code | 6,280 minutes in both states without a fault. Over 156 days on which a timeline is seen the moment it is made, no jump at any of 4,167 touches; over thirty on which it is seen 0.5 to 1.5 s after it, none of 828 (44 of 825 before he finished the clips he is about to begin; what is left, once in the run before this one, is a third touch before the second one's timeline had been seen). Nobody touching him, no jump but where he grows older; the app's own changes and a late entry jump less often than before |

**With his face straight on a hill** (28 December 2026, D-UI-33 merged in): the whole suite again, 4,022 tests, all passed, and the type check of every target, 0 errors, 0 warnings. The piece of the backdrop that covers him while he looks at
you is measured with the same bend as he is; `SceneTouchPlaceTests` holds it to every drawing, on every road, with his face straight and with the slant a tester can bring back.

## For the Mac round and the phone

- **The Mac:** the four builds without a warning; the package tests of SceneRendering, WidgetCore and AppCore; the release harness (every shipping build: the table and its fonts, registered; Release and Beta: no touch test); then `tools/widget-sim-check.sh`: it places the touch test
  and the Hillside Walker, films a minute of them, touches him twice and beside him once, taps him twice at once (for information), and then touches him in each of the kinds in the touch test's medium size. Both must move, at any hour of the Mac's clock (the simulator's Hillside Walker has no day: he is out walking, and asleep at night), and the touch test say "answers touch 1", "answers touch 2" in its label. The memory's highest reading stays under 58 MB.
- **The phone, before all else: he moves** ("What the phone said"; where he does not, "Share diagnostics" in Settings says why). Then: the picture is there after a minute, an hour and a night, and never black: iOS ends a widget's process at about 30 MB, and what this one holds has only been read on a simulator.
- **The phone, first:** (1) he moves smoothly and nothing flickers, goes black or shows as a box, walking and when he stops and sets off, on a level road and on a steep one, where his face has to be straight and his soles on the road; (2) touch him: the strokes at once, and how long until he answers (Settings, "Widget start times (beta)"): **this
  first test sets `touch.margin`**, which has to be a little longer than the phone takes from making the timeline to showing it. If he jumps into the middle of his answer it is too short, if he goes on for long under the strokes it is too long; touch
  him four times in a row; (3) touch the hill: the app opens; (4) sitting in the hour before he sleeps and asleep at night, and up again in the morning, also on a phone that nobody
  uses from the afternoon on; (5) small and medium at the same time, with memory's worst case, a minute with two scenes; (6) a tinted and a
  clear Home Screen; (7) after some days: never black; (8) how long an ordinary timeline takes to come up (the lever: `DrawnFigureLife.Room`), and whether 24 to 38 a day and the touches
  stay within the system's budget.
- **The phone, the look at a finger** (for the build that has it again: it is out since 29 December, "The touch"; what only a phone can say): (1) **does the drawn other state count its timers?** Touch him as he walks: he looks at you and his legs go on. If they stand still, or he vanishes, pick "No look at a tap while he walks"
  and touch again; if that is right, `DrawnFigureLife.Choice.looks` is `.still` for everybody, one word; (2) how soon the look is there, the first time after the widget was drawn too; (3) whether the change to the new timeline shows: it should not; (4) a
  quick second touch before the new timeline probably brings the first state back, he looks away and with the timeline looks again (the suspicion (a) below); (5) the edge of the piece: none may be seen, by day, at dusk and at night, on a tinted and
  on a clear Home Screen too, where the simulator and our pictures say nothing; (6) whether a timeline is later on the screen than before. If it is later
  than a second and a half, he can jump where a clip begins or his answer does: then `touch.margin` is too short.
- **The Mac, the look at a finger:** the archive's size with the backdrop drawn again in every piece (at most 45 pieces in a timeline, 5 in an entry): only the system says what they cost.
- **The phone, two suspicions:** (a) a quick second touch before the new timeline is there may turn the toggle's drawn state off again: the strokes then vanish, though the touch counts (`DrawnFigureTouch.swift`); (b) two widgets of one kind and one size
  that ask at the same moment after a touch share one record, so one of them may jump at its next timeline (134 of 900 simulated cases).
- **To tune on the phone:** `touch.margin` (1.5 s), `touch.soonest` (0.6 s), `touch.wait` (4 s) and the scenes' weights, all in `life.json`.
- **To stop it on one phone:** "Moving widget" in Settings. For a build: `LONGROAD_STILL_WIDGET`.

## Left for later

- **The moving ground** (plan 4.6; the proof is in [coast-widget.md](coast-widget.md), "The ground that moves"). Missing: (a) a layer in `DrawnFigureMinute` that is not his: the strip is as wide as the widget, has shutters of its own width and lies
  under his; (b) pauses that last a whole number of the strip's six seconds: `DrawnFigureProgramme.settled` brings a clip into step with the loop's round today and would have to take the ground's; (c) his walk baked with the sway that keeps the shoe
  on its stone, and every clip that joins the walk (stop, set off, the waves) with the same place at the join; (d) the budget: with the ground a minute in which the grown-up stops is 300 texts and 61 MB on the small widget, 81 on the medium one,
  over the 60 this lane holds, so a phone has to say first what it bears.
- **Films** (`film.py`, the minute's layers as JSON): not made. `clip_bake.py pictures --out DIR` writes every clip's drawn pictures with canvas, ground point and road, which the sample page plays.
- **A look at the simulator's film** that says which picture was due: `tools/widget-sim-check/analyze.py` asks whether he moves and never whether it is the right picture.

## For the papers

(The lead's files, and what in them is no longer so.)

- `CLAUDE.md`, "Read first", 9, and `docs/README.md`: the way in to the moving widget is this page; `widget-animation.md` is history but for its lessons.
- `docs/specs/ui-design-decisions.md`: D-UI-31 as built (this page, "Decisions"); the widget's words of D-UI-25 and D-UI-28 are gone.
- `docs/field-validation.md`: rows about the widget's words, "Tap for more" and the motion test; the phone's list above.
- `docs/release/pilot-tester-guide.md` ("What the picture says"), `docs/release/launch-shot-list.md` (the shot with "Tap for more"), `docs/release/public-test.md`: the widget has no words now; touch him, and he answers.
- `CHANGELOG.md` and `docs/progress.md`: `SceneRendering` 3.46.0; the fonts 20.13 MB to 10.51.
- `longroad://scene?answer=...`, which only the widget's words sent, went after this lane's hand-over: the link is the plain `longroad://scene` again.

## Notes on the second check

(28 December 2026, 22:20, Seattle; from the outside session, for whoever mends the widget. Read out of `docs/ui-screenshots/widget-sim-20261228-215709-d9ee4dd32/` and the code; nothing here has been tried on a Mac.)

(Answered the same night by the main line. The memory is what the first note says, mended where the corners are kept rather than by baking the pool: "What the process holds" above. The table of controls is in the touch test, the six ways named here among its
twenty: "The touch". The folder was read and is out of the tree again; it is in the report's commit, `d0dcdd6d`.)

- **The memory is mostly the old rig's skins, loaded for his shadow.** `memory-regions.txt`: 24.72 MB in 50 arrays of `FigureSkin.Binding` and 4.02 MB of `Vec2`, nearly all of the 29.6 MB in MALLOC_LARGE. Nothing in the living picture is drawn with
  them: `SceneDrawnLightView.shadow` asks `FigurePoseSources.source(for: body)` for one still pose to lay the pool under, that makes a `RigPoseSource` with a `StripLayout` of the whole body, and the source is kept for good (`bodySources`). Once for
  every age drawn: the check places two widgets of two ages, a phone with one widget has about half. The pool itself is a few numbers for an age, a slope and a posture. Baked into the clips' table, or worked out once and kept without its source,
  it would leave the process some 30 MB lighter here, and lighter on a phone, where the limit is much closer.
- **The touch: the control was there and the finger was on it.** The label said "60 more at a touch", the test touches (43, 98) of 164 pt, the column is x 21 to 69, y 43 to 147. So the picture's place is not the fault, and a thousandth of white was
  not the whole cause. Left: the style that draws only a face (`DrawnFigureTouchStyle` holds no control; Apple's page on widgets says a style of one's own need only look at `isOn`, but nothing here has ever proven it), `accessibilityHidden(true)`, and a
  fill too faint to count.
- **Every guess costs a run of twelve minutes; one run can answer them all.** In the Internal build's touch test, medium size, put six controls side by side, each with an intent that says which it was, and let the test touch each: the toggle as it
  is; the same without `accessibilityHidden`; its face inside `Button { configuration.isOn.toggle() }` in the style; the toggle in the system's own `.button` style; a `Button(intent:)` over the same faint fill; a `Button(intent:)` over a fill that can be seen.
  The table says which cause it was, and whether the plain button (he answers half a second later, without the look at once) would do for this Beta; Roger said yes to the look at once, so Roger is to be told if it is left out.

## Notes on the third check

(28 December 2026, 23:30, Seattle; from the outside session, read out of report `ebae24d6` and the code; nothing here has been tried on a Mac.)

(Answered the same night by the main line: the picture is taken apart in one run, the eight ways named here among its twenty-four: "The touch". `TouchHimIntent`, the labels and the transition of the last paragraph are on a white page there too, in the kind called
`white`. The folder was read and is out of the tree again; it is in the report's commit, `ebae24d6`.)

- **The memory holds** (39.8 MB at its highest, 35.5 steady), and the table has cleared every kind of control: all twenty took the finger, the one that was on him at the second check and the toggle over the button too. So the fault is not in the control but in the
  picture it lies on, for the plain button under the toggle was passed over as well.
- **What the page of controls does not have and he has:** (1) live timers under the control in the same widget, some sixty of them changing at different tenths of a second (in the table they stood only in a toggle's other state); (2) the small size; (3) the masks, the
  bend (`projectionEffect`) and the pictures. The first is the likeliest: a press is a finger down and a finger up, and if the system lays the widget out anew at every tick, no press lives from the one to the other. While other widgets ran beside it, the page
  took every touch, so it is not the load of the machine.
- **Between a picture that fails and a page that works the cause can be halved, all of it in one run.** Let the touch test read a mode from the App Group, which the UI test sets by launching the app with an argument (a launch reloads the timelines anyway), and touch him once in
  each: as he is; his lanes left out; one timer in their place; sixty timers without masks; the lanes without the bend; `allowsHitTesting(false)` on the whole scene under the control; the lanes in `containerBackground` and the control alone in front of them; and the small
  size with one button on white. The first that answers names the cause, and two of the eight are themselves ways out.
- If it is the timers and neither way out holds, a finger can only be answered while he stands still: worth knowing before more is built on it, and a thing for Roger to hear plainly.

**Left out of the list above, and cheaper than any of it** (28 December, 23:35): his controls differ from the page's in three things of their own. The intent is another one (`TouchHimIntent` with its three parameters; every cell of the page has `TouchKindIntent`), so
that he fails with a button *and* a toggle does not yet clear it: both carry the same one. Both controls have an `accessibilityLabel`, no cell has. And the toggle's style ends in `contentTransition(.identity)`, no cell's does. Three more cells answer all three: a button with
`TouchHimIntent`, one with a label, a toggle with the transition. The other way round, one `TouchKindIntent` button on him would say at once whether it is the picture. The system's log in the evidence holds the widget's own process alone; the lines of SpringBoard, `chronod` and
`WidgetRenderer` from the second of the touch would say what was found under the finger, or that nothing was.

## Notes on the fourth check

(29 December 2026, 00:24, Seattle; from the outside session, read out of report `1dad5f5a` and the code. The notes on the third check guessed wrong: it is neither the timers under the control nor his intent.)

(Answered the same hour by the main line, which had read it the same way: the look is out of the toggle, the cells and the three ways out are among the touch test's twelve kinds, and the system's log is no longer asked. The folder was read and is out of the tree again; it is in
the report's commit, `1dad5f5a`.)

- **What parts the nine that answered from the fifteen that did not is what the control itself holds.** Every kind with the look in the toggle's other state let the finger through, whatever lay under it, the still backdrop too (`backdrop`); so did the two whose button has his picture for a label (`label`, `him-label`). Every kind without
  the look took it: `no-look` and `button-alone` over his whole moving picture, with its lanes, masks, bend, accent and voice; `still`, which has no look either (`DrawnFigurePicture.looking` is nil there). So the picture under the control is innocent and need not change, and a button under such a toggle does not help.
- **For the Beta, now: leave the look out of the toggle**, as `no-look` has it, and nothing else. A finger then brings the three strokes at once, and he turns to us with the next timeline, about two seconds after the touch (1.9 s there), which begins with him looking at us as it does today, and answers. The archive loses what makes it 8.46 MB in place
  of 3.45. Roger has waited for this build since the evening; that he turns two seconds later than in the film is told to Roger in one sentence (the outside session does it). The look at once can follow in the next build, and the search for it need not hold this one.
- **What in it is to blame is not known.** Sixty bare timers in a toggle's other state did no harm (`toggle-live-look`, third check). `him-label` holds his figure alone, no backdrop, and fails; the bend is cleared by `level`, the accent by `no-accent`. Left: in `SceneDrawnLightView` the `GeometryReader` and the accessibility element of its own; in the lanes the
  timers as masks, the picture fonts, `drawnFigureBox` (its transaction, its transition, the clip). Cells, each in the other state of the toggle over the whole picture: a `GeometryReader` with nothing in it; an empty view that is an accessibility element; an empty `drawnFigureBox`; one lane without masks; one with; his lanes without `SceneDrawnLightView`; the
  backdrop alone.
- **Ways out to try in the same run:** `.contentShape(.interaction, .rect)` round all that the toggle's style draws; `.allowsHitTesting(false)` on what it shows; and the look outside of every control: a view marked `.invalidatableContent()` that draws it only while `redactionReasons` holds `.invalidated`, with `.unredacted()` on the look. Apple's page says that a view so
  marked is invalidated "from the moment the user interacts with a control on the widget to the moment when a new timeline update has been presented" (<https://developer.apple.com/documentation/swiftui/view/invalidatablecontent(_:)>): the very time the look is for. Only its standard styling is in question, so look at the picture, not at the count alone.
- **`touch-system.txt` holds the test's own questions and nothing of the system's:** 200 lines a kind go to `com.apple.defaults` and `com.apple.dt.xctest`. Leave those two subsystems out of the predicate before the cut.

## Notes on the green check

(29 December 2026, 01:29, Seattle; from the outside session, read out of report `b2ca4ad2` and its pictures. Nothing here holds up the Beta.)

- **What kept the finger out is what counts in the control on tenths of a second of its own, and nothing else of him.** `timers` has plain letters, no font of his, no shutter, no view of the scene, and the app opened; the same sixty on one second (`timers-in-step`) were answered, and so was all of him standing still (`look-still`).
  The likely reason, a guess: the system lays the control out anew whenever something in it changes, ten times a second with his lanes, and a press begun on the old one ends with it. Then timers in step would lose a finger now and then too, the one that is down as the second turns. So: nothing that counts goes into a control, a still picture may.
- **`waiting` took the finger and showed nothing, and the touch test itself may be why.** Its root says `.unredacted()` (`TouchTestWidget.swift`, over `TouchTestView`), and that "removes any reason to apply a redaction to this view hierarchy" (<https://developer.apple.com/documentation/swiftui/view/unredacted()>): `.invalidated` is
  such a reason, so the view that waits for it could never see it. The real widget says it for the gallery's sample alone (`unredactedSample`), so there it may come through. To ask at the next check: the same kind with `.unredacted()` off the root (on the picture and on the control, not on the view that waits), and beside it a plain colour that waits,
  to see whether the system shows anything so at all.
- **If it does, the look comes back whole**, live lanes and all, because it stands in no control: nothing new to draw, to bake or to show to Roger, who has said yes to exactly that. If it does not: the still look where he stands or sits (`look-still` is that, seen 0.8 s after the finger), and the head alone for the walk, as the main line has it above.

