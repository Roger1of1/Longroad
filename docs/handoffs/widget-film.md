# The widget's film: score, preview, checks

The film lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md): what the person on the Home Screen does, tenth by tenth, with the ground under the
feet, and the film that shows it before anything is built. Branch `claude/widget-film`, folder `tools/widget-film/`. Dates are Seattle time.

## State

**1 January 2027, 17:45. All six chapters of the film for Roger exist; chapter 2 and the walking pages wait for the new list of what he does. The checks run over everything that is in a film and find three faults, all in the child's dash.**

Done:

- **Where the shoes stand** (`footing.py`, `footing.json`). Every walk, stop and setting-off was followed shoe by shoe through all the drawings there are of it (30 a second, not only the 10 that are shown). Out of that come the ground's speed in whole
  pixels and the pixels by which each picture lies beside his place, the best ones for all four roads at once (on a hill the bend draws the road before him shorter and the road behind him longer). The planted shoe slides 0.2 to 0.9 px a picture on
  average (three pixels are a point), at the most 1.8 on the level and 2.1 on a hill: three pictures of the child's on the steepest road and one of the older man's are above 1.8.
- **The score's words and its rules** (`score.py`): a page of text a channel, `start, walk 3, lookUpWalk, walk 5, stop, 12, lookFar, 10`; out of it the picture, the offset, the ground's place and the parts of every tenth.
- **Six pages** (`score/<age>.walk.txt`, 20 minutes, and `<age>.walkTired.txt`, 10), drafted by `compose.py`, which holds in one table (`ROTA`) what each age does and how often. For a new act one word is added there.
- **The ground** (`strip.py`): one strip for each age and light that joins itself. All three show the same first 1,160 px.
- **The preview** (`film.py`, `chapters.py`, `sheets.py`): one picture a tenth straight out of the score. `chapters.py --pools <file> --only 1 OUT` makes a chapter; the words of the takes that are no stretch of a page are in its table `WORDS`.
- **The change of the person** (`passage.py`), both ways, tenth by tenth. Chapter 5.
- **A touch** (chapter 4): the finger, the three strokes from the next tenth on for 1.5 s, and the answer: the child begins to stop 1.8 s after the finger and then jumps for joy, the older man waves 2.0 s after it and walks on. Where the strokes stand follows `SceneTouchPlace.swift`.
  Not shown: the system's own hold of 0.6 to 1 s after a finger.
- **The medium widget** (chapter 6): the older man stops and sits down; at night he nods off, wakes with a start and falls asleep.
- **The checks** (`check.py`, about three minutes; `tests/test_film.py`, half a minute). See below.
- The child's stop and setting-off in `life.json` named pictures of the sequence as it is played, and the bake took them from the sequence as it was drawn. On the phone the stop ended in the middle of a step and the setting-off began with
  both arms in the air. Found here, mended in the engine in use by the lead.

Numbers the score stands on:

| | child | grown-up | older man |
| --- | --- | --- | --- |
| a round of the walk | 1.0 s, 240 px | 1.0 s, 214 px | 1.5 s, 142 px |
| the strip | 1,440 px, 6 rounds | 1,498 px, 7 rounds | 1,278 px, 9 rounds |
| setting off | 3.2 s | 1.5 s | 2.8 s |
| stopping | 2.3 s | 1.5 s | 2.8 s |
| both together | 4 rounds | 2 rounds | 3 rounds |
| rounds of plain walk between them | 2, 8, 14, 20 | 5, 12, 19 | 6, 15 |
| a stretch of walk | 7.5, 13.5, 19.5, 25.5 s | 8, 15, 22 s | 14.6, 28.1 s |

A round is no whole number of pixels a tenth for the grown-up and the older man: the ground goes back 21 and 22, 9 and 10 in turn, by the rounding of section 5 of the plan. So his round is as long as it is drawn (217 and 146 px) and a stop with a setting-off comes to whole rounds.

**The grown-up's stop** leaves out the drawings of a slow round (7 to 19 of `middle-stop`), because with them a stop and a setting-off make no whole number of rounds. It goes from step 7 over to step 20 through two drawings of the thirty a second, and the ground runs out over the last two steps.

**The older man's stop** goes from the walk straight into the last two steps of its clip (`trans-old-stop` from drawing 66 on). The step before them had a cut in it (drawings 35 and 36, source pictures 17 and 28): the cane fell back from before him to his side and the far hand came out of nothing. Nobody saw it in the sum of the
picture, because the legs move so much; by parts (head, arms, hands and cane, feet) it is seven times the next largest step. He joins the walk half a round earlier after setting off (drawing 109, then the walk's 21), so that both together come to three rounds.

**Why the person changes.** The age is set once a morning, from the night and the day before (the coordinator's word of 1 January 2027, following Roger's remark that an older man was suddenly a child). So the person changes once a day at the most, in the
morning: after a good night the younger one comes up from behind and the older one stays back; after a bad one the younger one goes ahead and the older one follows. How much energy he has in the course of the day changes how he walks (fresh, tired), never who walks.

**How the picture takes up the next one.** If the ground ran at once when he comes to his place, he would stand still on the screen from one tenth to the next. So it gathers speed under him while he still comes forward: 1, 4, 6, 8, 11, 13, 16, 18, 21 px a tenth, then 24, for the child. He comes level
in a picture of his round at which the ground lies just where his day has it:

| | child | grown-up | older man |
| --- | --- | --- | --- |
| level in the walk's picture (of 10, 10, 15, from 0) | 9 | 1 | 8 |
| the ground's place then | 98 px | 97 px | 37 px |
| the ground gathers speed over | 9 tenths | 9 | 8 |

This differs from section 5 of the plan as it stands, which begins the next one's walk at picture 0 with the ground at 0: `place` and `first` take these numbers, the ground moves in the last tenths of `nobody`, and the one left behind needs a list of steps (`behind`) in place of one.

**Sitting down and getting up.** The ground rests meanwhile, and the drawings slid on it: the older man's shoes 3 points at the end of getting up, the grown-up's 3 all through it. Now the picture goes the other way by as much (`SITS`). In the child's own drawings of getting up the shoes go 9 points and jump 6 at the end; the
child gets up through the pictures of sitting down, backwards (`BACKWARDS`), and the shoes stand to a pixel. The grown-up's getting up began with a leg that came 10 points nearer in a tenth, because the picture between is a double exposure; now he draws the leg in through five pictures of the sitting down (`LEADS_IN`).

**What the checks measure.** Besides the shoes and the pace of the ground: how much of him is new from one tenth to the next, for his head, his arms, his hands with the cane and his legs each for itself, against the steps beside it. Where two or three drawings in a row were left out as a test (216 places in nine
clips) it finds 166; the other 50 lie where he hardly moves. The older man's former stop, whose cut nobody had seen, is found at once. 62 steps in the clips of the film stood out at first; each was looked at in large pictures, and what is right is written down with its reason (`LOOKED`). Left are the child's dash: the arms
jump where the walk goes over into the run and back.

**What happens, and why.** This list is about to change: looking up, looking down, nodding and scratching go, he stretches only after getting up, and nobody turns to us by himself any more (`glance` has gone already). Every act has a reason one can see (`REASONS` in `score.py`), and what belongs to an age comes first (Roger, 14 November 2026 and 1 January 2027): the child is lively and runs a few steps every minute and a half, the grown-up stands a
moment and stretches, the older man sits down every two or three minutes and holds his back after a rest. Nobody nods or scratches the head out of nothing, and the older man looks neither at the ground nor at us. In ten minutes, on a fine day:

| | child | grown-up | older man |
| --- | --- | --- | --- |
| at a stop | looks far 7, stretches 6, looks up 3, just stands 10 | looks far 6, stretches 6, looks up 2, just stands 12 | sits down 4, holds his back 6, looks far 6, looks up 1, just stands 9 |
| in the walk | runs a few steps 7, looks up 6, looks down 4 | looks up 5, looks down 4 | looks up 6 |

Something happens every 15 s at the latest (the older man 18), where a stop, a setting-off and a sitting down count too; no act comes twice within a minute, never two at one stop, and there are two rounds of plain walk at least before and after an act. Every third stop at the latest has a
rest of 3 s. With so few acts three of them follow each other in the same order again sooner than section 4 of the plan asks; held is four in a row (the older man five) within three minutes.

**The child's run in the walk** (`dashWalk`, made in the acts lane) has a pace of its own: 24 px a tenth, one of 33, 45, one of 33: five rounds of ground in three rounds of time. His shoe slides 1.2 px at the most on the level, 2.3 on the steepest road. At both ends only the arms change in one
tenth (hanging, bent); legs, head and ground go on.

**The ground sharpens as it slows.** Evenly soft until the stand, it snapped into focus in the first picture in which nothing moves any more: blades of grass came out of nothing. Now it is half as soft below 11 px a tenth and sharp at 3 px and less, so the
change lies inside the last step. For the fonts that is one more strip a light.

**A slower walk for a tired day** (asked by the lead). The ground and the checks take a second length of round as it is: the strip stays, 20, 17.8 and 7.9 px a tenth use the soft strips there are, and `footing.py` measures any number of pictures a round. What it needs is drawings at every half step (six new ones a round
for the child and the grown-up, nine for the older man): shown two and three drawings on in turn, the ground would go 16 and 24 px in turn, or he would tremble by 1.3 points. The setting-off and the stop need slower versions, the acts of that walk their own pictures, and `round` belongs to the channel then, not to the age.

Open: the new list, with the pages and chapter 2 written anew; the in-between pictures of the dash, or the dash leaves the day; the pages for the seat, the tired days, sleep, the run and the answers; the pale dashes in the strips; then the fonts when the lead says so. Nobody in this lane can see the film run: it was looked at picture by picture
and measured.
