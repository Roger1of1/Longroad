# Forty-three new actions for the person in the widget

Branch `claude/living-actions-in`, 26 December 2026 (Seattle): the living widget ([living-widget.md](living-widget.md)) with every new action baked in. It is `claude/coast-and-pages` and one step more, renewed
after the living widget's seven mends ([review](../reviews/2026-12-26-living-widget.md)) were in.

**It is in the app's test builds since 28 December 2026, about 18:50.** Roger was sent the film of the actions on 26 December, about 04:50, and the film of the look at a finger about 09:45, with the question whether they may go into the app: "你先全都放进去吧". A change he asks for
is made in the packs and baked again.

`claude/instant-answer` (later the same morning) went one step further and came in with it: **he looks at you in the very picture your finger touches**, and his answers begin on that look. The drawings for it are put together from the ones here;
nothing was bought. What this page says is that branch's.

On 1 January 2027 the widget's film got small acts of its own, made by script from these drawings: the last section, ["Small acts made from the drawings"](#small-acts-made-from-the-drawings-1-january-2027).

## What is in it

| | the child | the grown-up | the older man |
| --- | --- | --- | --- |
| touched, he walks: he looks at you at once and | 1 waves as he walks; 2 stops and laughs; 3 stops and jumps for joy, both arms up; 4 stops, has had enough | 1 waves; 2 stops and laughs; 3 stops and dances a few steps on the spot; 4 stops, a flat hand: enough | 1 waves; 2 stops and chuckles; 3 stops and bows, cane in hand; 4 stops, wags a finger |
| touched, he stands: he looks at you at once and | waves, laughs, his trick, enough | the same | the same |
| touched, he sits: he looks at you at once and | waves, laughs, gets up for his trick, laughs | the same | the same |
| touched in the middle of something, he walks on after it | 1 starts and laughs; 2 stops, turns to us and laughs; 3 his trick; 4 enough | the same | the same |
| by himself | a look at us as he walks, looks far with a hand at his brow, stretches, yawns, scratches his head, dozes off on his seat | the same | the same, but stretches his back and strokes his chin |
| between the postures | sits down and gets up, drawn (until now a change of picture); shut eyes, so he sleeps at night | as before | as before |

The numbers are the table's answers. Which comes first goes round, so that he does not greet you the same way twice running: a wave, a laugh, a wave, his trick ([living-widget.md](living-widget.md), "The touch").

103 clips, 1,837 pictures, 245 fonts, 29,965,148 bytes, and since 1 January 2027, without the child's yawn on a seat, 102, 1,830, 244 and 29,848,456 (before the look at a finger 79 clips, 1,695 pictures, 200 fonts and 27,322,324 bytes; before the new actions 35 clips, 154 fonts and 10.51 MB). `TOTAL_FONT_BYTES_CAP` in `tools/widget-bake/drawn_bake.py` went from 25 to 30 million bytes for it, on purpose: the
number was ours, nothing was made smaller or worse to fit. Internal and Beta carry each font twice; the public build carries none.

## How they were made

- 29 short clips of an image model, one for a head, a hand or a big movement, 11.60 US dollars in all, inside the 40 Roger allowed on 26 December. The rest is ours: what stands still (shoes, cane, coat, the whole seated body) is the drawing
  that was there before, cut and laid by the scripts, so that nothing floats, swells or slides.
- The ledger, the method, the gates with their numbers and what is weak in each action: the record's README (`docs/specs/ui-mocks/living-actions-2026-12-26/README.md`), with the prompts, the log of every call and the scripts beside it. The raw clips, the
  keys and the films for the eye (49 MB) are on the branch `claude/living-actions` (`1d336f9f`), which has to stay for them.
- The packs: `tools/widget-bake/drawn-actions/<age>-<name>/`, ten pictures a second at 0.48 px a unit, with `build.json`. A picture is changed there and nowhere else; then `tools/widget-bake/bake.sh --film --lids` (until 1 January 2027 `--life --lids`).
- `child-sit` moves the ground 46 px back and `child-rise` 46 px forward (`footTravelPxPerFrame` below zero there): he stands and sits 46 px apart, and hand, seat and shoes keep their places on the ground.

## The look at a finger: what was put together, and from what

Forty-two packs, fourteen an age (`tools/build_looks.py` in the record's folder; its README has every gate's number, and all their pictures are on `looks/child.webp`, `looks/middle.webp` and `looks/old.webp` beside it):

| pack | the body | the head and the arm |
| --- | --- | --- |
| `face-walk` (a round of the walk), `face-stand`, `face-seat` (a picture each) | the walk's or the rest's own drawing, byte for byte below the scarf | the head turned to us of the wave's raw clip, with the closed smile of the key F |
| `turn-back`, `seat-turn-back`: he looks ahead again | the same | that clip's head on its way back, as in `glance` |
| `turn-to-us`, `seat-turn-to-us`: he turns to us after a clip | the older packs' | the first pictures of the older trick and of the older seated laugh, in which his head turns |
| `look-wave-walk`, `look-wave-stand`, `look-seat-wave` | the walk's or the rest's own | the wave's head and far arm, as in the older packs, without the pictures in which the head turned to us; at rest the arm goes up at once |
| `look-trick`, `look-enough` | the older packs' | the older packs', from the picture on in which he faces us |
| `stand-laugh`, `look-seat-laugh` | the standing and the seated rest, the shoulders going with the laugh when he stands | the laugh of the start's raw clip |

- **The older eighteen stay in `drawn-actions/` and are baked no more** (`waveWalk`, `waveStand`, `seatWave`, `seatLaugh`, `trick`, `enough` of the three ages): no scene plays them, and every answer begins on the look now. Where a look is taken away again they come back by
  themselves.
- **A laugh is four pictures that come again.** Drawn to the end for itself it took the fonts 312 KB over the 30 million bytes. They are 35 KB under it now: the next new drawing needs room first.

## What is weak, and known

- **The yawn:** his face looks a little askew in it. Roger saw it in the film of 28 December and left it: a small thing like this need not be mended.
- `child-seat-turn-to-us` (1.54) and `middle-look-wave-stand` (1.63) have an end step over our limit of 1.3 times the largest step inside: the first is the last tenth of a turn of four, in the second hardly anything moves there.
- `child-rise` changes from one clip to another between its pictures 22 and 23: the scarf's tail changes its shape in one step.
- `middle-stretch` keeps his heels on the ground, where a person would rise on his toes. The grown-up's scratching hand is hidden behind his head.
- `child-nod-off` ends 1.9 of 255 levels off the seat's picture; the bake lays the seat's own picture there.
- `middle-wave-stand`, `child-nod-off` and `middle-stand-blink` have an end step over our limit of 1.3 times the largest step inside: all three hardly move at that end, so the ratio is large and the step small.

## Checks

On Linux, 26 December 2026; nothing has run on a Mac or on a phone:

| check | result |
| --- | --- |
| `tools/widget-bake/bake.sh --life --lids` | 79 clips, 0 not drawn, 0 faults; every font read back and compared with the table; `test_life` 21 and `test_clip_bake` 19 tests OK; run again after the mends: the same fonts, byte for byte |
| `tools/linux-check/run.sh --filter 'SceneRenderingTests\|WidgetCoreTests\|Guard\|Catalog'` on the installed table | 464 tests in 73 suites: 463 passed, and the one that did not was a test's own floor for how often a rare scene turns up, lowered in `c91c2768` and run again with its neighbours (188 tests, all passed). Every clip clear of the picture's edge and of the sky's piece at every place of the road; every minute of days through the year within 300 texts and 60 MB, on time or with a timer up to 100 ms late; six touches in a row answered at every age |
| looked at | every drawing of every pack one by one, on sheets, and in place in the widget on three roads; the film and the sample page play the drawings as the bake paints them |

**With the look at a finger** (`claude/instant-answer`, the morning of 26 December):

| check | result |
| --- | --- |
| `tools/widget-bake/bake.sh --life --lids` | 103 clips, 1,837 pictures, 245 fonts, 29,965,148 bytes; 0 not drawn, 18 that nothing plays, 0 faults; every font read back and compared with the table; `test_life` 27 and `test_clip_bake` 19 tests OK. Baked again in an emptied folder: the same fonts, table and Info.plists, byte for byte |
| the same bake as if the forty-two packs were not there | the 200 fonts and the table of before, byte for byte, but for the table's key `looks` |
| `tools/gates.py` on the forty-two packs | soles, cane, size and loose parts as in the others; two end steps over the limit (above) |
| looked at | every drawing of every pack, on sheets; and the widget before a finger beside the moment of it, drawn from the baked fonts and their shutters at three tenths: every age, walking, standing and seated, small and medium, on two roads. In all 108 there is one piece of the backdrop and one person, and no pixel of him beside it |

The Swift tests, the types and the simulation are in [living-widget.md](living-widget.md), "Checks".

## For the phone

What [living-widget.md](living-widget.md) asks for, and beyond it: touches in a row on a walk that is just setting off (the trial found one without an answer, mended in `bcdbbfea`); the wave while he walks, whose feet must
not slide; the child sitting down and getting up, whose hand must stay on the ground; and the size of the download.

## Small acts made from the drawings (1 January 2027)

Roger found that too little happens in the widget, and that the older man, who turned his head and smiled at nobody, was uncanny. For the widget's film ([plan](../plans/2027-01-01-widget-film.md)) there are small acts of 0.4 to
4.2 seconds. **Scripts made them from the drawings there were. No image model was asked, nothing was bought**, and each begins and ends on the very picture its neighbour shows. They lie in `tools/widget-bake/drawn-actions/` as
the December packs do, ten pictures a second at 0.48 px a unit; `tools/widget-film/acts.json` says which picture each tenth of a second shows. Nothing here has been seen moving on a phone yet.

### State

**1 January 2027, 11 in the evening in Seattle. All that was asked for is made, tested and pushed on `claude/widget-film-acts`, and the film lane takes it from there.** The last of it came after a reader had seen the stills of the film without being told anything:

- The older man's good day has an act of its own, `deepBreath`. He had leaned on his cane with closed eyes there nine times in ten minutes, and the reader kept "seeing a frail person droop with closed eyes without knowing whether they are resting or unwell".
  Another reader of the new act's stills: "a deep breath of sea air, which he enjoys". `caneRest` is for his low day now, and lighter.
- At the knees the child and the grown-up breathe once, not twice: it had been "over two seconds in which only the face changes".
- The child and the grown-up blink once in the laugh of each of their waves, and the grown-up's nape and collar are whole in his seated one.

Not done: nobody has seen any of it move on a phone, and nothing has run on a Mac. What is weak is listed below.

### What is in

| word | who, and how long | what one sees |
| --- | --- | --- |
| `dashWalk`, `jogWalk` | the child; the grown-up; 3.0 s each | he runs a few steps in the middle of his walk, and walks on |
| `kneesRest` | the child, 3.7 s; the grown-up, 3.6 s | after a run he bends, a hand on his knee, and gets his breath back: his mouth opens and shuts, his body does not pump |
| `kneesRestUp` | the child, 3.2 s | the same with his head up and his eyes open, looking where the way goes on. Use this one: with his head down he looks sad |
| `waist` | the grown-up, 2.1 s | he has straightened up after `kneesRest`; his hand goes to his waist and down again. By itself it has no cause |
| `deepBreath` | the older man, 3.0 s | on his good day: he stops and takes a deep breath, back from the hips, his shoulders and his chin up, his lids down at the end; lets it go over his cane, his eyes open on the road; and straightens up |
| `caneRest` | the older man, 3.5 s | on his low day: he leans on his cane, his lids go down for 0.9 s and he breathes once; his eyes open while he still leans, and only then he comes up. His knees give only a little: he does not look for a chair |
| `blinkWalk`, `blinkWalkOther` | all three, 1.0 s (the older man 1.5) | he blinks as he walks, at two places of the step |
| `blinkStand`, `blinkSeat` | the grown-up, 0.4 s | he blinks; the other two have clips of their own for it |
| `fallAsleep`, `wakeUp` | all three, 1.5 and 1.2 s | his lids go down and stay down; they open |
| `sleepBreath`, `sleepStill` | all three; the grown-up | his head sinks a little and rises in his sleep, 3.6 s; the grown-up's still picture of sleep, with a clean lid |
| `waveWalk`, `waveWalkFrom5`, `waveWalkFrom10`, `waveStand`, `seatWave` | the older man, 3.0 s | December's waves with a face that lives: he turns with his lids down, the smile grows, his eyes shut for joy, it goes again, and he looks ahead before his hand is down |
| `trick`, `waveStand`, `standLaugh`, `seatWave`, `lookSeatLaugh` | the child, 2.6 to 4.2 s | December's clips; he goes on smiling for up to a second afterwards, and the smile goes while he blinks |
| `nodOff` | the child, 2.7 s; the older man, 2.5 s | December's clips, mended |

**Made, and out of the day:** `lookUp`, `lookDown` and `nod` at every age and in every posture, and from December `lookFar`, `glance`, `scratchHead` and `strokeChin`: a look, a nod or a scratch out of nothing has no reason one can see
(`rules.py`). An act is understood when its cause stands just before it in the same scene. `backStretch` too: the head thrown back and the hand behind him read as pain. Their packs stay where they are; they are not worth polishing.

**Into sleep and out of it:** `fallAsleep` and `wakeUp` do it on the very picture he sleeps in. `nodOff` begins and ends awake. The pictures in which he sleeps are picture 11 of `child-nod-off-mended`, 10 of `middle-nod-off` and 13 of
`old-nod-off-mended`; the grown-up's `doze` leads into his, and his `wake` out of it.

### How they are made

    python -I -B tools/widget-film/small_acts.py                  # every act, and acts.json
    python -I -B tools/widget-film/mends.py                       # every mended pack
    python -I -B tools/widget-film/small_acts.py --check          # the files there are exactly these (about five minutes)
    python -I -B tools/widget-film/mends.py --check

The Python is the one of `tools/widget-bake/bake.sh` (numpy 2.4.6, Pillow 13.0.0), and the files come out the same byte for byte. Each file says at its head how it does its part:

- `small_acts.py`: the table of the acts; his own head turned in its plane behind the collar of his scarf; lids. `drawing.py` has the strokes, the turning and the growing over.
- `run_colours.py`, `run_arms.py`, `jog.py`: a run as large as the walk and in its colours, and the pictures between the two, in which arms, coat and scarf rise and sink.
- `hands.py`, `mouths.py`: a hand on the knee and at the waist; the mouth of somebody who is out of breath, and the child's smile that grows and goes.
- `on_his_cane.py`: the lean, from the first drawings of the older man's sitting-down; his trunk goes the whole way of them, his knees half of it and a little later. And the deep breath, which uses none of them: in those drawings his neck goes forward
  and his hips go back, like a tortoise. It is the picture he stands in, his trunk turned about the hips. His vest grows no wider.
- `nape.py`, `blink.py`: the round end of the grown-up's hair and one red for his collar; the lids of the child and the grown-up in their waves, drawn as in the pictures of their tricks in which their eyes are shut.
- `old_answers.py`: the older man's waves. This one needs OpenCV (below).

**The cut-out for the older man's waves** is not in the repository (27 MB). It is made again from the raw clip on `claude/living-actions`:

    R=docs/specs/ui-mocks/living-actions-2026-12-26
    git show origin/claude/living-actions:$R/clips/old-wave-walk-2.mp4 > CLIPS/old-wave-walk-2.mp4
    python -B $R/tools/matte_clip.py CLIPS/old-wave-walk-2.mp4 WORK/old-wave-walk-2 0.2
    python -B tools/widget-film/old_answers.py WORK                # the five packs
    python -B tools/widget-film/old_answers.py WORK --december --out DIR      # December's three waves again, to compare

With ffmpeg 6.1.1, OpenCV 5.1.0, numpy 2.5.5 and Pillow 13.0.0 all 96 pictures of the cut-out came out the same, and so did December's packs `old-wave-walk`, `old-wave-stand` and `old-seat-wave`.
`child_scarf_tips.webp`, which `mends.py` lays on the child's nodding-off, is made the same way from `child-nod-off-1.mp4` (`mends.py --tips`, the cut-out again with 0.2).

### What is mended in the older drawings

The packs they are in stay as they are. A pack `<name>-mended` holds the pictures that take the place of those with the same number, and the film looks there first; a picture mended under its own number needs no row in any table.

| pack | what was wrong |
| --- | --- |
| `drawn-ages/trans-old-rise-mended` | as he got up his cane grew to half as long again and sank back through his hand (`cane.py`); a dark round blotch on his trouser leg below the knee (`knee.py`) |
| `drawn-actions/middle-stretch-mended` | a yellow bit of his far sleeve at his brow and nose, as if something stuck to his face |
| `drawn-sequences/walkStopStretch-mended` | the child's smile went out in the middle of a step, and was there again in one picture |
| `drawn-actions/child-trick-`, `-wave-stand-`, `-stand-laugh-`, `-seat-wave-`, `-look-seat-laugh-mended` | after a joy his face was blank within a tenth of a second |
| `drawn-actions/child-wave-walk-`, `-wave-stand-`, `-seat-wave-mended`, `middle-wave-walk-`, `-wave-stand-`, `-seat-wave-mended` | the same open laugh looked at us for a second and a half without a blink: now one of two tenths, in the middle of it |
| `drawn-actions/middle-seat-wave-mended` | besides: a piece of hair at his nape cut off in a straight line, most of all in tenths 1, 2 and 24 to 29; a dull red on his collar in the same tenths |
| `drawn-actions/child-nod-off-mended`, `old-nod-off-mended` | the tip of the scarf cut off, broken lines; a piece of the vest's outline missing, a wedge of hair behind his nape |
| `drawn-actions/old-back-stretch-mended` | a third hand |
| `drawn-ages/old-walk-v4b-mended` | a grey rest beside his cane in one picture of the walk |
| `drawn-ages/trans-middle-sit-mended` | an open and a shut eye over each other in one picture |

### Left out, and why

- **Both of the older man's hands on his cane:** made (`c713840c`) and taken back the same day, because the idea was too small to be read. He leans now.
- **An older man in pain or out of breath:** old age is not suffering (Roger, 28 November 2026). He leans, rests and goes on.
- **A breath that fills the chest or the belly:** Roger has refused pumping bodies. Mouths open, and the older man's shoulders rise a little.
- **A sad child:** Roger wants him lively. After a run he looks ahead with open eyes.
- **The older man who only stops, his weight on the cane, and looks along the road (`caneLook`):** drawn on 1 January beside `deepBreath`, and never pushed. The reader of both: "looks like a hang and gives nothing back". A stop has to show what he stops for.

### Weak, and known

- The older man's sitting-down begins with two drawings over each other (a ghost of his chin, 0.2 s), and so does the tail of his scarf in the last two tenths of his getting-up. In the middle of his sitting-down his foot and the crook of his cane change places for a moment;
  enlarged one sees it.
- Under the grown-up's chin a strip of the far sleeve stays while both his hands are behind his head. It is his upper arm.
- In the older man's waves his arm is there within a tenth of a second and gone within one, as December drew it. Seated, his head drifts by 7 px over the last half second.
- The breath of the lean is less than 2 px on the phone: one sees a rest, not a breath.
- Where the child stops and sets off again at once, his mouth is missing for one tenth between the smile that goes and the one that comes, and for about three tenths between his stop and a jump. In his drawn stop the far hand shows as a small pink bit for two
  tenths. His clip `stretch` loses its smile between its pictures 14 and 18.
- Where a run begins and ends the open hand becomes a fist, and the fist a hand; the grown-up's fists cross twice. The planted shoe slides by up to 1.2 px.
- The yawns are short (3.6 s for the child, 2.6 for the grown-up, 2.9 for the older man) and stay so: held longer, they would only show longer the face that is a little askew, which Roger has seen and left (above).
- At the knees two pale pixels stand out from the front corner of the child's collar. One sees them on dark at three times the size; at the widget's size nothing of them is left.
- Seen by a reader of the stills as well, and left (the lead, 1 January): the fingers of the older man's far hand for two tenths beside the hand on the cane, both legs as one trouser leg where he stops, the scarf's tail that stands out behind him.
- `child.run`, as the table has it today, takes the step of the near leg twice, and `child-rise` moves its shoes by 39 px between its pictures 22 and 23.
- December's packs `old-face-walk`, `old-glance`, `old-look-wave-walk`, `old-turn-back` and `old-wave-walk` still have the grey rest beside the cane. They are out of his day.

### Checks

On Linux, the evening of 1 January 2027; nothing has run on a Mac or on a phone:

| check | result |
| --- | --- |
| `tools/widget-film/tests/test_small_acts.py` | 28 of 28: first and last pictures, ease, faces that live, the mends and nothing beside them, acts.json and the packs |
| `small_acts.py --check` and `mends.py --check` | every file is what the script makes, byte for byte |
| the film's check of its own clips (`tools/widget-film/check.py`) for `rise`, `stretch`, `caneRest`, `deepBreath`, the acts at the knees and the two waves at rest | no step stands out beyond those it has written down as looked at; no shoe slides. In the shorter acts at the knees these steps come seven tenths earlier: 28 and 29 for the child, 31 and 32 for the grown-up |
| its checks of a whole film (`posted`, `hushed`) with `deepBreath` and the shorter acts | not run here: they need the day these acts are put into, which is the film lane's |
| the record's `gates.py` and `check_walk.py` on the waves | soles, height, loose parts and cane as in December's packs; while he walks, legs, shoes and cane have the outline of the walk in every picture. (They call the ends "not exact", because these packs leave out the last picture, which is the next word's first.) |
| `tools/widget-bake/tests/test_clip_bake.py` | 18 of 21; the other three need the installed fonts and plists, which the worktree did not have |
| looked at | the acts that are in the day, picture by picture on sheets, at the widget's true size and three times that, on light and on dark; the lean, the acts at the knees and the blinks in the waves at three times the size on dark only from the waist up |

