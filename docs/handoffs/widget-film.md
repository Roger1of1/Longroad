# The widget's film: score, preview, checks

The film lane of [the plan of 1 January 2027](../plans/2027-01-01-widget-film.md): what the person on the Home Screen does, tenth by tenth, with the ground under the
feet, and the film that shows it before anything is built. Branch `claude/widget-film`, folder `tools/widget-film/`. Dates are Seattle time.

## State

**1 January 2027, 20:20. The unit is a scene: what he does, with its cause just before it. Every page is there but the grown-up's walk and run, which wait for a few jogging steps from the acts lane, and the older man's two walking pages, which wait for both hands on the cane. The film for Roger stands with what there is (170 s, 87 of them the day in scenes); the scene after a workout still lacks the run that shows its cause.**

Done:

- **Where the shoes stand** (`footing.py`, `footing.json`). Every walk, stop and setting-off was followed shoe by shoe through all the drawings there are of it (30 a second, not only the 10 that are shown). Out of that come the ground's speed in whole
  pixels and the pixels by which each picture lies beside his place, the best ones for all four roads at once (on a hill the bend draws the road before him shorter and the road behind him longer). The planted shoe slides 0.2 to 0.9 px a picture on
  average (three pixels are a point), at the most 1.8 on the level and 2.1 on a hill: three pictures of the child's on the steepest road and one of the older man's are above 1.8.
- **The score's words** (`score.py`): a page of text a channel, `5, kneesRest, 4, start, walk 6, blinkWalk, walk 5, dashWalk, walk 2, stop`; out of it the picture, the offset, the ground's place and the parts of every tenth.
- **What he does, how often and why** (`rules.py`): the list of his scenes by channel and age (`ROTA`), the rules every page keeps, and for each page what is in it beside what is wanted. **The composer** (`compose.py`) drafts a page out of that list. For a new scene one word is added to the list.
- **The pages** (`score/<age>.<channel>.txt`): the child's walk (20 minutes), tired walk (10) and run (1); the grown-up's tired walk; for all three ages `seat`, `seatTired` and `sleep` (10 each), the answers to a finger (`walkAnswers` 12, 15 and 20, `seatAnswers` and `sleepAnswers` 1 each), the moments of the day (`moments`, 10 and 15) and
  the stretch in which the next person comes (`arrive`, 1).
- **The ground** (`strip.py`): one strip for each age and light that joins itself. All three show the same first 1,160 px.
- **The preview** (`film.py`, `chapters.py`, `sheets.py`): one picture a tenth straight out of the score. `chapters.py --pools <file> --only 1 OUT` makes a chapter and joins `film.mp4` anew out of the files that lie in OUT; the words of the takes that are no stretch of a page are in its table `WORDS`.
- **The change of the person** (`passage.py`), both ways, tenth by tenth. Chapter 5.
- **A touch** (chapter 4): the finger, the three strokes from the next tenth on for 1.5 s, and the answer: the child begins to stop 1.8 s after the finger and then jumps for joy, the older man waves 2.0 s after it and walks on. Where the strokes stand follows `SceneTouchPlace.swift`.
  Not shown: the system's own hold of 0.6 to 1 s after a finger.
- **The medium widget** (chapter 6): the older man stops and sits down.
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
clips) it finds 166; the other 50 lie where he hardly moves. The older man's former stop, whose cut nobody had seen, is found at once. What stands out in the clips of the film was looked at in large pictures, step by step, and is written down with its reason (`LOOKED`): lids, a hand that lets go of the cane, a quick last
step.

**What happens, and why.** Three critics and a blind reader found on 1 January 2027: an act is understood when its cause stands just before it in the same scene, and a stop at which nothing happens looks like the stutter Roger saw. So the looks, the nods, the scratching and the bare stops are gone for good,
whoever stops does something at once (0.3 to 0.8 s later), and nobody turns to us by himself. In ten minutes, as wanted (`ROTA`; "+": in one scene):

| | child | grown-up | older man |
| --- | --- | --- | --- |
| a fine day | dash 12, dash + hand on the knee 4, sit + stretch 3, sit 1 | jog 6, jog + hand at the waist 5, sit + stretch 4, sit 1 | cane, sit, cane (either cane may be missing) 6, cane alone 3 |
| a tired day | yawn + sit 3, sit 3, yawn 2, dash + hand on the knee 3 | yawn + sit 3, sit + hand at the waist 3, hand at the waist 3, yawn 2 | cane (or not) + sit 5, yawn + sit 2, cane alone 2 |

The rules: plain walk lasts 28 s at the most, 60 from stop to stop where he runs in it; the same scene comes again after 90 s at the earliest, a run after 25; never the same two scenes twice running, never three times as long from one to the next (a beat); he sits 10 to 18 s, tired 16 to 28 (the older man 12 to 22, 18 to
30); he is stopped for 45 % of a page at the most (the older man 55).

At the stops he goes to and fro between two things no more than seven times (sits, holds his knee, sits ...), because there are only two or three things to do.

What gives way, in the child's pages and, tried with stand-ins for the clips that are missing, in the others: the child dashes 14.5 times in ten minutes, not 16 (between two dashes lie 25 s, and no more than 60 from stop to stop). The older man leans on his cane alone 5 times, not 3 (2 on a tired day): his stretches of walk can
only be 9 or 22.5 s long, and with fewer stops of the short kind he would be stopped for more than 55 %. On a tired day the child and the grown-up have one or two short stops more for the same reason.

How much one sees of it: the child's page has 20.5 scenes in ten minutes, and of all looks of ten seconds 71 % see something else than plain walking for a second at the least (13 and 66 % on a tired day; the grown-up's tired day: 13 and 62 %). `rules.py` prints both for every page. `pace.py` shows a minute of the child's page at the real pace beside
one of a livelier page, drafted only for that, on which plain walk lasts 14 s at the most: 27 scenes in ten minutes, 83 %.

**While a workout goes on** (`run`) the child runs for three quarters of a minute, stops, holds his knee until he has his breath back, and runs again. His long run is the dash with its two steps again and again (`LONGER`): 45 px a tenth and two pixels more in seven tenths, so that it comes to whole rounds of the walk. It is one act that walks, no
loop a finger could be answered from. The older man has no run.

**Seated by the road.** `seat` (after a workout, or where his energy is not shown): 18 to 30 s on the seat, then the child and the grown-up get up and stretch, or go a few steps along the road and sit down again; the older man goes his nine seconds of walk. `seatTired` (a low evening): every 20 to 40 s his head sinks and comes up
again, and now and then he gets up and yawns. In both he stands for a second and a half at least every four minutes, so that another person can come.

**Answers and moments** are no film that goes round but stretches, each for itself: `Film.stretches` has the name, the touch of a row it answers, the posture and the ground's place in the lead-in, and the tenths at which it begins (`at`), he answers (`act`) and the day takes over (`calm`). An answer out of the walk stands there once for each
round of the strip (6, 7, 9 times); he then walks as many rounds as he needs to stop with the ground at 0. Every stretch ends on the seat, because nobody stands for three seconds and does nothing. The older man does not turn to us and laugh: he waves, bows, or wags a finger.

Each moment has a row out of the seat, because while he walks the day finds him only there, and one out of the stand, where the seated pages have a door as well. The names are those of section 5 of the plan.

| moment | what one sees |
| --- | --- |
| `up` | the head comes up, he sits with open eyes for 2 s, gets up, stretches, stands for 1.5 s (there the other person comes, if the night has made one), sets off |
| `upShort` | the same with a yawn, and a shorter walk |
| `workoutOver` | the child runs for some six seconds, stops, holds his knee, and walks on. The older man goes a few steps and sits down. (The grown-up's waits for the jog.) |
| `energyDrops` | he yawns and sits down; where he sits, he gets up to go on, yawns, and sits down again. Then the tired day |
| `saidGood` | two and a half minutes of a fine day, with a jump for joy, the grown-up's dance (waits for the jog) or the older man's bow after 4, 30 and 90 s (the older man's after 4, 23 and 89) |
| `saidTired` | two and a half minutes: yawns and sits down at once and again after 88 s, and on the seat nods off after 30, 60, 117 and 146 s |
| `asleep` | the head sinks and stays down |

The sleeping page has no waking in it any more, so the day comes into it only through `asleep` and out of it only through `up`, `upShort` or a finger.

**The next person comes** (`arrive`): nobody for nine seconds, then the tenths in which the ground gathers speed under the one who walks in (`comes`, out of passage.py, the same pictures, places and speeds), the rest of that round, at least eight seconds of plain walk, and the seat. In the film nobody is seen for a second and a half where
the younger one has gone ahead: there the phone changes the entry.

**Asleep his head has sunk.** With the head up and the eyes shut he looked awake all night, because nobody sees lids at a widget's size. He sleeps in a picture of nodding off, held (`SUNK`: the child's 11, the grown-up's 10, the older man's 13); falling asleep is that clip up to it in 2.1 to 2.7 s, waking up the same backwards, and every minute
or two, never in a rhythm, the head comes up by four pictures and sinks again (`stir`). Nothing else moves, no breathing.

**What hung.** At the end of both yawns and of the grown-up's getting up he had finished one thing and not begun the next, for half a second to a second. Those pictures are left out (`LEAVES_OUT`).

**The child's run in the walk** (`dashWalk`, made in the acts lane) has a pace of its own: 24 px a tenth, one of 33, 45, one of 33: five rounds of ground in three rounds of time. His shoe slides 1.2 px at the most on the level, 2.3 on the steepest road. At both ends only the arms change in one
tenth (hanging, bent); legs, head and ground go on.

**The ground sharpens as it slows.** Evenly soft until the stand, it snapped into focus in the first picture in which nothing moves any more: blades of grass came out of nothing. Now it is half as soft below 11 px a tenth and sharp at 3 px and less, so the
change lies inside the last step. For the fonts that is one more strip a light.

**A slower walk for a tired day** (asked by the lead). The ground and the checks take a second length of round as it is: the strip stays, 20, 17.8 and 7.9 px a tenth use the soft strips there are, and `footing.py` measures any number of pictures a round. What it needs is drawings at every half step (six new ones a round
for the child and the grown-up, nine for the older man): shown two and three drawings on in turn, the ground would go 16 and 24 px in turn, or he would tremble by 1.3 points. The setting-off and the stop need slower versions, the acts of that walk their own pictures, and `round` belongs to the channel then, not to the age.

Open: the grown-up's walk, run, `workoutOver` and `saidGood`, and the scene in which he jogs; the older man's two walking pages, with both hands on the cane; the yawn of more than four seconds. The fonts are another lane's (`claude/widget-film-fonts`). The older man could answer sooner out of the walk: his wave is drawn from
three pictures of the round on (`waveWalk`, `waveWalkFrom5`, `waveWalkFrom10`), and the pages use the first. Nobody in this lane can see the film run: it was looked at picture by picture and measured.
