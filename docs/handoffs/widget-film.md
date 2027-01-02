# The widget's film: score, preview, checks

The film lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md): what the person on the Home Screen does, tenth by tenth, with the ground under the
feet, and the film that shows it before anything is built. Branch `claude/widget-film`, folder `tools/widget-film/`. Dates are Seattle time.

## State

**2 January 2027, from 01:30 on: the next film, thirty pictures a second, made of whole takes only** (Roger, 00:50: the acts looked stiff and uncanny; the coordinator's order of the same night). It is made beside the old one, in `tools/widget-film/thirty/`; the old score,
its tools and its films are what the widget in hand is made of and stay as they are until the new film has its yes. Nothing of it is in the fonts or in Swift.

- **Done: a half minute of each**: the child's (walk, dash, walk, sit, rise, a finger: jump; a finger: wave; 40 s), with Roger since 04:20 on 2 January; the grown-up's (walk, jog, walk, sit, rise, stretch, a finger: dance; a finger: wave; 39 s); the older man's (walk, sit, rise, a hand at his back, a finger: bow; a finger: wave; 42 s). **The film of all three**
  (`film30.py three`, 105 s, each with three Chinese captions that follow one another while he goes on) is made of the same. Then come the pages.
- **The clock** (`score30.py`): the table stays in tenths, and every tenth has three pictures of him and three places of the ground. Rests and parts begin and end on a whole tenth; a clip may leave the walk, or come back to it, between two, and the walk's own pictures fill the tenth up (`PADS`: after a setting-off or a run
  some whole rounds of them, which share what the ground has to go more than his shoes say). `HELD`: pictures left out of a clip where he holds still for too long.
- **The walks** (`walks.py`, into `takes30/<age>.walk`): the loops' own torn pictures are made whole, two of the child's, eleven of the grown-up's, eleven of the older man's: legs of another round of the same take, slits closed, the cane laid straight; and the jump of the grown-up's scarf where the round begins anew is taken back.
- **The ways** (`raws.py`, `cut.py`): stop, setting-off, sitting down and getting up of all three ages, cut out of the raw takes. One raw picture is one thirtieth, so nothing is made up between them; where a clip meets the walk or a rest the small way from one drawing to the other is given to the first or the last pictures.
  Led apart from him, because a flow cannot find them: the older man's cane (`cane.py`), which also keeps its length now while he gets up (`grip.py`; in the take it grew to half as much again and its crook melted before his face), and the two ends of the grown-up's scarf (`scarf.py`).
  `patch.py` mends single pictures of finished clips, in place, from a copy it keeps beside them (`before/`), so it may run again: a part of him that is his neighbour's picture's; a shoe of the child's that the take itself smears where it passes the other leg (`PASSES`); the grown-up's scarf without two hops as he sets off (`SWUNG`); the end of the older man's scarf,
  which hung as a straight band when he had got up and was a leaf in the next picture, and now goes over in fifteen (`SETTLED`, `tail.py`); and the last six to ten pictures before every rest, which take on step by step what the rest's drawing has and they have not (`EASED`), where all lines had changed at once.
- **The acts** are clips of the lane TAKES (`takes30/`, in the scratch folder; the format is that of `cut.py`).
- **The ground** (`ground30.py`, `settle.py`, `ground.json`): the planted shoe is followed from picture to picture, and the ground goes with it, one place a picture for all four roads at once. Its whole pixels are chosen so that no single slip is large (`settle.stepped`). Slip of the planted shoe in px a picture (three px are a point), on average and at most, on the worst of the four roads:

| | child | grown-up | older man |
| --- | --- | --- | --- |
| walk | 0.45, 1.87 | 0.42, 1.49 | 0.38, 1.53 |
| stop | 0.44, 1.42 | 0.40, 1.14 | 0.22, 1.12 |
| setting off | 0.45, 1.56 | 0.69, 1.64 | 0.45, 1.12 |
| sitting down | ground and seat stand still | 0.07, 0.61 | 0.02, 0.27 |
| getting up | the same backwards | 0.14, 0.75 | 0.05, 0.25 |
| dash, jog | 0.45, 1.40 | 0.47, 1.49 | none |
| wave while walking | 0.41, 1.19 | 0.45, 1.18 | 0.34, 0.88 |

- **The checks** so far: `judge.py` (how much changes from picture to picture, and where it pops or stands still), the coordinator's `torn.py` (crumbs, threads and slits in the outline), and eyes on large sheets of every seam and every picture in which one leg passes the other.
- **Seen on the films themselves** (`filmdiff`, a helper in the scratch folder): no step from one picture to the next is larger than twice those round it, and nothing stands still but he in his rests and for 9 pictures at the lowest place of the older man's bow.
- **Open**: the pages, the runs of the workouts, the count of different pictures.

What follows is the film of ten pictures a second, which the widget in hand is made of.

**2 January 2027, 00:48: Roger's yes ("可以放进小组件", it may go into the widget), to the film (three minutes, six chapters, sent on 1 January at 21:11) and to the clip of what had changed since. Every page is there, and all of them are in the widget ([widget-film-fonts.md](widget-film-fonts.md)).** The unit of what the person does is a scene, with its cause just before it; the livelier pace, B below, is the pace of all pages.
Since the film was drawn a second reader has seen it without words, and the pages have changed after that: no picture stands still for a second where he stands for something, a run's stop is followed by three tenths in which a finger finds him, the hand at the grown-up's waist comes out of the knees and never by itself,
the older man draws a breath of sea air on his good day and leans on his cane on a low one, and all seats in the walk are shorter. What of this is not in the film Roger saw in a clip of five short takes, `chapters.py --clip morning`. The film itself stays as it is until Roger asks for a change; drawn again it would show the new scenes. The fonts' second bake is made from 6e2c14ec, and the older man's fonts once more from the commit that gave him 50 s between two breaths ("no breath within 50 s of the last"): in it only his page `old.walk` is another one.

Done:

- **Where the shoes stand** (`footing.py`, `footing.json`). Every walk, stop and setting-off was followed shoe by shoe through all the drawings there are of it (30 a second, not only the 10 that are shown). Out of that come the ground's speed in whole
  pixels and the pixels by which each picture lies beside his place, the best ones for all four roads at once (on a hill the bend draws the road before him shorter and the road behind him longer). The planted shoe slides 0.2 to 0.9 px a picture on
  average (three pixels are a point), at the most 1.8 on the level and 2.1 on a hill: three pictures of the child's on the steepest road and one of the older man's are above 1.8.
- **The score's words** (`score.py`): a page of text a channel, `5, kneesRest, 4, start, walk 6, blinkWalk, walk 5, dashWalk, walk 2, stop`; out of it the picture, the offset, the ground's place and the parts of every tenth.
- **What he does, how often and why** (`rules.py`): the list of his scenes by channel and age (`ROTA`), the rules every page keeps, and for each page what is in it beside what is wanted. **The composer** (`compose.py`) drafts a page out of that list. For a new scene one word is added to the list.
- **The pages** (`score/<age>.<channel>.txt`): for all three ages the walk (20 minutes), the tired walk (10), `seat`, `seatTired` and `sleep` (10 each); the run (1) of the child and the grown-up; for all three, the answers to a finger (`walkAnswers` 20, 20 and 30, `seatAnswers` 2 and `sleepAnswers` 1 each) and the moments of the day (`moments` 20, 15 and 20); for the child and
  the grown-up the stretch in which they come up from behind (`arrive`, 1).
- **The ground** (`strip.py`): one strip for each age and light that joins itself. All three show the same first 1,160 px.
- **The preview** (`film.py`, `chapters.py`, `sheets.py`): one picture a tenth straight out of the score. `chapters.py --pools <file> --only 1 OUT` makes a chapter and joins `film.mp4` anew out of the files that lie in OUT; the words of the takes that are no stretch of a page are in its table `WORDS`.
- **The change of the person** (`passage.py`), both ways, tenth by tenth. Chapter 5.
- **On a hill** (chapter 3): the grown-up jogs up, the child runs down; the ground goes with the shoes there too.
- **A touch** (chapter 4): the finger, the three strokes from the next tenth on for 1.5 s, and the answer: the child begins to stop 1.8 s after the finger, stands 2.8 s after it, and his feet leave the ground 3.6 s after it; the older man waves 2.0 s after it and walks on. Where the strokes stand follows `SceneTouchPlace.swift`.
  Not shown: the system's own hold of 0.6 to 1 s after a finger.
- **The medium widget** (chapter 6): the child runs, gets his breath back, and goes on.
- **The dashes of a road not known** are in the pale strips: 36 px of every 60 (the lead's yes of 1 January 2027; 12 points and a gap of 8). With the 18 of every 30 the widget draws today they would seem to creep forward with him, because the ground goes 24 or 21 px a tenth and the eye takes the
  nearest dash for the same one. In the child's dash and in a run, where the ground goes more than 30 px a tenth, they are one faint line.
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
| stopping to do something at once (`stopShort`) | 0.9 s | 1.0 s | 2.2 s |
| setting off and stopping together | 4 rounds; 3 with the short stop | 2 rounds | 3 rounds |
| rounds of plain walk between them | 2, 8, 14, 20; 3, 9, 15, 21 | 5, 12, 19 | 6, 15 |
| a stretch of walk | 7.5, 13.5, 19.5, 25.5 s | 8, 15, 22 s | 14.6, 28.1 s |

A round is no whole number of pixels a tenth for the grown-up and the older man: the ground goes back 21 and 22, 9 and 10 in turn, by the rounding of section 5 of the plan. So his round is as long as it is drawn (217 and 146 px) and a stop with a setting-off comes to whole rounds.

**The grown-up's stop** leaves out the drawings of a slow round (7 to 19 of `middle-stop`), because with them a stop and a setting-off make no whole number of rounds. It goes from step 7 over to step 20 through two drawings of the thirty a second, and the ground runs out over the last two steps.

**The older man's stop** goes from the walk straight into the last two steps of its clip (`trans-old-stop` from drawing 66 on). The step before them had a cut in it (drawings 35 and 36, source pictures 17 and 28): the cane fell back from before him to his side and the far hand came out of nothing. Nobody saw it in the sum of the
picture, because the legs move so much; by parts (head, arms, hands and cane, feet) it is seven times the next largest step. He joins the walk half a round earlier after setting off (drawing 109, then the walk's 21), so that both together come to three rounds.

**Why the person changes.** The age is set once a morning, from the night and the day before (the coordinator's word of 1 January 2027, following Roger's remark that an older man was suddenly a child). So the person changes once a day at the most, in the
morning: after a good night the younger one comes up from behind and the older one stays back; after a bad one the younger one goes ahead and the older one follows. How much energy he has in the course of the day changes how he walks (fresh, tired), never who walks.

**How the picture takes up the next one.** If the ground ran at once when he comes to his place, he would stand still on the screen from one tenth to the next. So it gathers speed under him while he still comes forward: 1, 4, 6, 8, 11, 13, 16, 18, 21 px a tenth, then 24, for the child. He comes level
in a picture of his round at which the ground lies just where his day has it:

| | child | grown-up |
| --- | --- | --- |
| level in the walk's picture (of 10, from 0) | 9 | 1 |
| the ground's place then | 98 px | 97 px |
| the ground gathers speed over | 9 tenths | 9 |

**Sitting down and getting up.** The ground rests meanwhile, and the drawings slid on it: the older man's shoes 3 points at the end of getting up, the grown-up's 3 all through it. Now the picture goes the other way by as much (`SITS`). In the child's own drawings of getting up the shoes go 9 points and jump 6 at the end; the
child gets up through the pictures of sitting down, backwards (`BACKWARDS`), and the shoes stand to a pixel. The grown-up's getting up began with a leg that came 10 points nearer in a tenth, because the picture between is a double exposure; now he draws the leg in through five pictures of the sitting down (`LEADS_IN`).

**What the checks measure.** Besides the shoes and the pace of the ground: how much of him is new from one tenth to the next, for his head, his arms, his hands with the cane and his legs each for itself, against the steps beside it. Where two or three drawings in a row were left out as a test (216 places in nine
clips) it finds 166; the other 50 lie where he hardly moves. The older man's former stop, whose cut nobody had seen, is found at once. What stands out in the clips of the film was looked at in large pictures, step by step, and is written down with its reason (`LOOKED`): lids, a hand that lets go of the cane, a quick last
step.

**What happens, and why.** Three critics and a blind reader found on 1 January 2027: an act is understood when its cause stands just before it in the same scene, and a stop at which nothing happens looks like the stutter Roger saw. So the looks, the nods, the scratching and the bare stops are gone for good,
whoever stops does something at once (0.3 to 0.5 s later), and nobody turns to us by himself. What each age does, and how often against the rest, is the table `ROTA` in `rules.py`; `rules.py` prints beside it what is in the pages.

**At once.** From a run he goes straight into the stop, without a round of plain walk, and bends down or sits down three tenths after he stands; a finger that stops him has its answer without any rest. Why exactly three tenths (the lead, this evening): out of a rest that short the widget can just take him up for an answer, and in a run there is no such place. Without it a finger at the run's first step had to wait 7.3 to 10.2 s for the next one (the grown-up 7.6 to 10.9), now it is 3.9 to 6.0 and 4.0 to 6.0. What it takes was taken out of the seats; the scenes and their times are the same. For both there is a shorter stop, `stopShort`, without the last pictures of the whole stop,
which look like the one of the stand (`SHORT`).
An answer out of a rest begins with the first picture in which one sees it. The waves, the dance, the bow and "enough" of the grown-up and the older man, and everybody's seated wave, began with one to four pictures like the rest, and the older man, woken in the night, did not stir for 1.4 s.
After the two seconds the system takes, that looks like a widget that has not noticed. Now something shows after 0.1 to 0.5 s (`LEAVES_OUT`, `WAKES`), and check.py refuses more (`late`).

**Nobody stands like a post.** A third reader without words, told nothing, said of the grown-up after his run: "standing straight as a post first and only then folding. Nobody out of breath does that." It was 0.7 s: two pictures at the end of the short stop, the three tenths, and two at the beginning of the bend, all seven the same to the eye.
Now the child and the grown-up are on both feet with their last step, the first pictures of the bend are left out (`LEAVES_OUT`), and what is left is 0.4 s, the three tenths and one. The older man's stop has lost one still picture and his leaning, his sitting down and his yawn the first two; with the three tenths it is 0.4 to 0.5 s for him, too. check.py counts the pictures that look like the stand after every short stop and refuses more than five (`posted`).

**The child brakes hard.** His whole stop has one more round of plain walk in it before he slows down, so after a run he went on walking for a second and a half, and the run was forgotten again. His short stop begins where his legs are the same one round later, and has places and a ground of its own (`BRAKES`): 23, 22, 20, 17, 14, 11, 7, 3, 1 px
a tenth, after the run's 45, 45, 33. One sees him bend 1.4 s after the last picture of the run (about 4.5 s in the first version), and a finger has its jump 1.1 s sooner than before. His shoes slide 1.5 px at the most on the level and 1.7 on a hill, out of the walk and out of every run (`check.braking`). It takes exactly one round less than
the whole stop, so a stretch that ends in it needs one round of walk more. The grown-up's stop has no such round. His short one has places and a ground of its own, too: 21, 20, 20, 19, 17, 14, 11, 8, 5, 3 px, the same way as the whole stop in five tenths less; his shoes slide 0.8 px at the most on the level, 1.7 on a hill. One sees him bend 1.5 s after the run.

**No pulse.** The first livelier page had one: the same dash in four scenes of five, and half of all scenes 15 to 17 s after the last. Now the child's run has three lengths, out of the drawings there are (`dashWalk` 3.0 s, `dashLongWalk` 5.1 s, and two dashes with a round or two of walk between), none like the last one, and each may end in the walk, in the hand on
his knee, or on the seat. The grown-up's jog has the same three (3.0 s, 5.0 s, twice). The plain walk between two scenes is thrown freely between 6 and 14 s, and no three of them running are alike, nor three times from scene to scene.

**Nothing stands still for a second.** The second reader without words named it twice beside the older man: "nothing moves for about a second", just before he leans on his cane and just after it, and took the grown-up with a hand at the waist for a picture that had stuck. Measured on the pictures (fewer than 25 cells of him new in a tenth, and the
ground at rest), that was up to 1.1 s at the grown-up's stops and 0.9 at the child's: the still pictures at the end of a stop, the rest, and the still ones at the beginning of an act. Now it is 0.8 at the most on every page, and check.py refuses more (`hushed`). It counts for how long he looks as he did, and not only what is new in a tenth: the older man breathes in so slowly that no tenth of it shows, and his head has gone back by four points after a second of it. The rests between two things are 3 to 5 tenths (`QUICK`), not 3 to 7; the child's two pages
keep their scenes and their times to 0.4 s. The older man's whole stop ends in half a second in which nothing moves, so he always stops short; three tenths after he stands he does what he has stopped for, and three tenths after that he sets off (`comes`, `rests`). Without the first three a finger had to wait up to 9.2 s on his pages (the engine's review), with them 6.9 at the most.

**The hand at the waist** comes only out of the knees, without a rest: he straightens up, the hand is there for 0.9 s (the acts lane made it 2.1 s long, from 3.6), and on he goes; or once he has got up from the seat on a low day. By itself, after a run, nothing had caused it (`JOINED`).

**The older man** stops on his good day and draws a breath of sea air (`deepBreath`, 2.8 s: in with the head back and the lids down, out over his cane, and up), or sits down, or does both: he has sat, gets up, and draws a breath. So there are three scenes, 31 in twenty minutes: 13 seats, 9 breaths, 9 of both. From one breath to the next it is 50 to 98 s (`SELDOM`; with 31 s he got up, drew a breath, walked on and did the very same again), and none of his two lengths of walk comes three times running. Thrown freely that page turned out the same three scenes six times running, twelve minutes long; so its row is set by hand (`ROWS` in `compose.py`). On a low day he leans on his cane to
get his breath back instead (`caneRest`, 3.3 s, the lids down for 0.9 s), sits down, or yawns and sits down. The leaning on a good day is gone: a reader without words, who saw it nine times in ten minutes, took him for frail or unwell. No scene comes twice running on any page.
By the table of 23 November 2026 nobody stands still for more than about 55 % of the time, and that holds for him too. Sitting down and getting up take him eleven seconds and his stretches of walk can only be 9 or 22.5 s long (the strip), so his seats are short: 8 to 12 s on a good day, 15 to 17 on a low one.

The rules (`FINE`, `TIRED`, `SLOW`): plain walk lasts 6 to 14 s on a fine day, 5 to 20 on a tired one, 6 to 28 for the older man; the same act at a stop comes again after 45, 40 and 36 s at the earliest (from the act's own beginning to its next; the older man's is shorter, for two of his three scenes have a seat in them), and a breath of sea air after 50, a run after 14, 20 and 25; never the same two scenes twice running; on a good day the child and the older man sit 8 to 12 s and the grown-up 10 to 15, on a tired one the child
and the grown-up 16 to 28 and the older man 15 to 22. He is stopped for 45 % of a page at the most, for 55 on a tired day and where he is the older man (from the first tenth of the stop to the last of the setting-off). At the stops he goes to and fro between two things no more than seven times, because there are only two or three things to do.
The day finds a seat to change in after 180 s at the latest.

How much one sees, in ten minutes (`pace.py --numbers`; "a look" is ten seconds):

| | scenes | looks with more than plain walk | stopped | nothing but his lids moves for, at the most | plain walk, mean | from scene to scene, and the middle one | a run: short, long, twice, none |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **B: child, a fine day** | 27 | 89 % | 32 % | 12.0 s | 10 s | 11 to 42 s, 19 | 20, 37, 30, 13 % |
| A: the quieter page, only for `pace.py` | 18 | 64 % | 27 % | 11.6 s | 20 s | 16 to 50 s, 32 | 25, 28, 25, 22 % |
| grown-up, a fine day | 26.5 | 90 % | 38 % | 15.0 s | 10 s | 9 to 38 s, 20 | 30, 32, 17, 21 % |
| older man, a fine day | 15.5 | 76 % | 54 % | 11.4 s | 18 s | 17 to 52 s, 37 | no run |
| child, a tired day | 15 | 77 % | 55 % | 24.3 s | 17 s | 26 to 53 s, 44 | 27, 0, 0, 73 % |
| grown-up, a tired day | 17 | 77 % | 51 % | 19.3 s | 16 s | 18 to 51 s, 29 | 29, 0, 0, 71 % |
| older man, a tired day | 15 | 76 % | 55 % | 17.5 s | 18 s | 18 to 58 s, 40 | no run |

**Why B.** One looks at a widget for a moment. With A every third look of ten seconds sees nothing but plain walking, with B every ninth, and he is stopped hardly longer for it. What is left of the pulse: 16 of B's 54 gaps are 14 to 17 s long (the first livelier page had 26 of 53 at 15 to 17 s, and the same dash in 43 of 54 scenes).

**Short seats on a good day** (the lead, this evening). Where he sits nothing moves but his lids, and a picture that stands still for 17 s reads as one that has stopped again, which is what Roger saw on the phone. So the child is up again after 12 s at the latest and the grown-up after 15 (`SEATS`; check.py refuses a longer one, `rules.still` measures it).
On the pictures themselves it is half a second more for the grown-up, because he hardly moves in the last ones of sitting down. On a low day the long rest is what there is to see; so it is on the pages `seat` and `seatTired`, where it lasts up to 30 and 40 s.

What gave way for it: on a tired day one is stopped for more than 45 %, and the same thing at a stop may come again after 40 or 45 s, not 90.

`pace.py` shows a minute of B at the real pace below one of A, a page that is drafted only for that; the two never sit at the same time, because then there is nothing to compare.

**While a workout goes on** (`run`) the child and the grown-up run for three quarters of a minute, stop, hold a knee until they have their breath back, and run again. The long runs are the short ones with two steps of them again and again (`LONGER`). A run has to come to whole rounds of the walk, and the steps do not: what is missing is shared out
among the tenths in which he is in the air (`GIVES`), one to three pixels each, so no planted shoe slides more than in the run as it was drawn. It is one act that walks, no loop a finger could be answered from. The older man has no run.

**Seated by the road.** These two are played only where the day itself has him rest: until he has got over a workout, late in the evening, on a very low morning, and where the trial has ended. Where his energy is not known the widget plays `walk` (`DrawnFilmDay.swift`). `seat`: 18 to 30 s on the seat, then the child and the grown-up get up and stretch, or go a few steps along the road and sit down again; the older man goes his nine seconds of walk. `seatTired` (a low evening): every 20 to 40 s his head sinks and comes up
again, and now and then he gets up and yawns. In both he stands for a second and a half at least every four minutes, so that another person can come.

**Answers and moments** are no film that goes round but stretches, each for itself: `Film.stretches` has the name, the touch of a row it answers, the posture and the ground's place in the lead-in, and the tenths at which it begins (`at`), he answers (`act`) and the day takes over (`calm`). An answer out of the walk stands there once for each
round of the strip (6, 7, 9 times); he then walks as many rounds as he needs to stop with the ground at 0. Every stretch ends on the seat, because nobody stands for three seconds and does nothing, and there in a rest of 15 s (`CALM`). The day takes over after three or four of them, as before; the others are for a phone that is late, on which he went through all his answers again though nobody had touched him (the engine's review). The older man does not turn to us and laugh: he waves, bows, or wags a finger.

Each moment has a row out of the seat, because while he walks the day finds him only there, and one out of the stand, where the seated pages have a door as well. The names are those of section 5 of the plan.

| moment | what one sees |
| --- | --- |
| `up` | the head comes up, he sits with open eyes for 2 s, gets up, stretches, stands for 1.5 s (there the other person comes, if the night has made one), sets off |
| `upShort` | the same with a yawn, and a shorter walk |
| `workoutOver` | the child and the grown-up run for six or seven seconds, stop, hold a knee, and walk on. The older man goes a few steps and sits down |
| `energyDrops` | he yawns and sits down; where he sits, he gets up to go on, yawns, and sits down again. Then the tired day |
| `saidGood` | two and a half minutes of a fine day, with a jump for joy, the grown-up's dance or the older man's bow after about 5, 25 to 30 and 80 to 90 s |
| `saidTired` | two and a half minutes: yawns and sits down at once and again after 85 to 88 s, and on the seat nods off after 30, 60, 116 and 145 s |
| `asleep` | the head sinks and stays down |

The sleeping page has no waking in it any more, so the day comes into it only through `asleep` and out of it only through `up`, `upShort` or a finger.

**The change of the person** (`passage.py`, the plan's 3.5 and the table's `passage`). Somebody younger comes up from behind over the ground that rests, and it gathers speed under them (`passes`). Or the younger one goes ahead: the older one's first tenth in the picture comes seven tenths before the last of the younger one, over the same resting
ground, and he stops at the place, stands for 1.5 s and sits down (`follows`; until this evening the road was empty for a second and a half). `passage.table(age)` has each way as the table wants it (`walkOut`, `comeUp`, `walkIn`, `behind`: pictures, places, and when each is due), from or to beyond the widest widget, and `passage.arrives(age)` the times of the
page `arrive` (the child and the grown-up): nobody for nine seconds, the tenths in which the ground gathers speed (`comes`; the film shows who comes from 28 and 29 px before the place on), the rest of that round, at least eight seconds of plain walk, a stop, and three seconds of stand.

**Asleep his head has sunk.** With the head up and the eyes shut he looked awake all night, because nobody sees lids at a widget's size. He sleeps in a picture of nodding off, held (`SUNK`: the child's 11, the grown-up's 10, the older man's 13); falling asleep is that clip up to it in 2.1 to 2.7 s, waking up the same backwards, and every minute
or two, never in a rhythm, the head comes up by four pictures and sinks again (`stir`). Nothing else moves, no breathing.

**The smile stays.** After the jump, the wave and the laugh the child smiles on, 0.5 s standing and 1 s seated, blinks, and sets off with the smile of his walk (the acts lane's pictures). These clips hold the rest that the pages had behind them, so no number stands there any more.

**What hung.** At the end of both yawns and of the grown-up's getting up he had finished one thing and not begun the next, for half a second to a second. Those pictures are left out (`LEAVES_OUT`).

**The child's run in the walk** (`dashWalk`, made in the acts lane) has a pace of its own: 24 px a tenth, one of 33, 45, one of 33: five rounds of ground in three rounds of time. His shoe slides 1.2 px at the most on the level, 2.3 on the steepest road. At both ends only the arms change in one
tenth (hanging, bent); legs, head and ground go on.

**The ground sharpens as it slows.** Evenly soft until the stand, it snapped into focus in the first picture in which nothing moves any more: blades of grass came out of nothing. Now it is half as soft below 11 px a tenth and sharp at 3 px and less, so the
change lies inside the last step. For the fonts that is one more strip a light.

**A slower walk for a tired day** (asked by the lead). The ground and the checks take a second length of round as it is: the strip stays, 20, 17.8 and 7.9 px a tenth use the soft strips there are, and `footing.py` measures any number of pictures a round. What it needs is drawings at every half step (six new ones a round
for the child and the grown-up, nine for the older man): shown two and three drawings on in turn, the ground would go 16 and 24 px in turn, or he would tremble by 1.3 points. The setting-off and the stop need slower versions, the acts of that walk their own pictures, and `round` belongs to the channel then, not to the age.

Open: whether the film is drawn again is Roger's word; its child still has the blank face after the jump, and its grown-up holds the waist by itself. Later: the yawn of more than four seconds. The fonts are another lane's (`claude/widget-film-fonts`). The older man could answer sooner out of the walk: his wave is drawn from
three pictures of the round on (`waveWalk`, `waveWalkFrom5`, `waveWalkFrom10`), and the pages use the first. Nobody in this lane can see the film run: it was looked at picture by picture and measured.
