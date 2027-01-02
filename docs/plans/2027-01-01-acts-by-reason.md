# What the person on the widget does, and why (acts by reason)

1 January 2027, Seattle. **A proposal for Roger.** Nothing of it is in the app and nothing was paid for; it is being drawn into the film Roger sees on 2 January, and goes into the app only after Roger's yes to that film.
It replaces [the list of 24 acts](2027-01-01-new-acts-proposal.md), which Roger threw out the same day ("凭空捏造": made up, without regard to the widget, to what the app is for, or to evidence). It belongs to
[the film plan](2027-01-01-widget-film.md): that one says how the widget moves without a seam, this one what there is to see.

## 1. The idea

The person lives the owner's day. What the person does follows from what the app last learned about the owner's body, and every small scene carries its own cause: sat for a while, so gets up and stretches; ran, so bends and gets the breath back. Between the scenes there is the walk.

So the unit is no longer the gesture ("scratches the head") but the **scene**: cause, act, and on again.

## 2. How it was made

1. Three agents worked side by side: on figures people have lived with for years (Snoopy and the Bitmoji on the watch, The Sims, Wii Fit, Finch, Travel Frog and others), on what a body does and what reads as alive, and on our own drawings, signals and Roger's rulings. They read search extracts, not whole papers or pages: the session's network refuses those sites.
2. A first draft went back to all three, each asked to make it fail from its side. Most of it did.
3. Twelve acts were shown, without a word, to an agent that had been told nothing: what does this person do, why, how sure are you? One reader, a machine, looking at pictures and not at film: a first sieve. Five people see the film before the public version.

| Understood | Not understood |
| --- | --- |
| at night the head sinks, comes up, sinks again (sure) | a jump for joy out of nowhere |
| yawns, sits down (sure) | a dance out of nowhere |
| gets up, stretches, walks off | both hands on the cane at a stop: "so little happens that I'd think the picture had got stuck" |
| runs, stops, sits down | a hand on the lower back at a stop: "backache, I guess" |
| the older man gets up, a hand on his back, head thrown back (sure, but "in pain") | |

**What came out of it: an act is understood when its cause stands just before it in the same scene.** What else the critics changed:

- **A day's event is played once** and leaves a state that fades (more sitting, say). The draft had it repeated for a quarter of an hour.
- **Energy is low for most of an afternoon,** no episode: by our own numbers from 13:50 until bed after a night of seven hours. Those pages have to be as rich as the good day's.
- **A bare stop looks like the stutter** Roger saw ("走着走着会卡顿2下"). Whoever stops does something one can see.
- **The older man's straightening up** (bent over the cane, hand behind him) reads as pain. Roger on 28 November: "不要让用户看得难受". Out.
- **Sitting whenever the owner sits** was proposed by two critics and refused: the app learns of it up to an hour late, and the widget did so until 24 December ("就走一下然后就不动了").
- **Nothing has to be bought.** What the draft wanted to pay for is in our drawings or can be put together from them.

**The film itself, read cold** (1 January, 20:07). Its first whole version was cut into pictures half a second apart, without a word, for a second agent that had been told nothing. How sure it was of what happens and why, from 0 to 3:

| Scene | Sure | What was changed for it |
| --- | --- | --- |
| h, nods off at night | 3 | nothing: "I understand it at whatever moment I look" |
| f, wakes, rises, stretches, sets off | 3 | nothing |
| the older man waves back at a finger | 3 | nothing |
| a, the child runs, hands on the knees | 2 | four seconds of cheerful walking lay between the run and the bend: now straight from the run into the stop. Nobody puffed: two or three breaths at the mouth, and only there |
| the child jumps for joy at a finger | 2 | the jump came five seconds after the finger: no stand between the stop and the act. The smile stays for a moment after it |
| d, the older man sits and gets up | 2 | his cane grew to 1.7 times its length while he got up: to be mended |
| e, yawns, sits down | 2 | nothing |
| b, the grown-up's hand at the waist | 1 | a jog before it |
| g, the grown-up bends over | 1 | the same. Without the run it was the worst of all: "a sudden pain" |
| the child comes from behind, the older man stays | 1 | nothing: a picture without words cannot say that the night was good |
| the child goes ahead, the older man comes | 0 to 1 | for a second and a half the road was empty: "is it broken?" Both are seen at once now |

## 3. Every day: who it is, and how the day is

Who it is comes from the night, once a morning, as now. The ground is Roger's sentence of 14 November: "老头走着要坐下来，然后中年人走着走着可能要扶一下腰，或者是休息一下，然后小孩走的话可以活泼一点".

| | A good day | Energy low |
| --- | --- | --- |
| **Child** | runs a few steps, and now and then stops after it, **hands on the knees**, gets the breath back, goes on; sits down a moment, gets up, stretches, goes on | yawns, sits down, goes on; runs seldom, and has to get the breath back each time |
| **Grown-up** | jogs a few steps, stops, **a hand at the waist**, goes on; sits down a moment, gets up, stretches, goes on | yawns, sits down longer; gets up, a hand at the waist, goes on |
| **Older man** | stops, **both hands on the cane**, sits down by the road, gets up with the cane, finds the balance, goes on | the same, and sits longer; a yawn before it |

In ten minutes (the table `ROTA` in `tools/widget-film/rules.py` holds it):

| | runs or jogs | and then gets the breath back | sits (for) | yawns | stands resting |
| --- | --- | --- | --- | --- | --- |
| Child, good day | 16 | 4 of them | 4 (10 to 18 s) | | |
| Child, low | 3 | all | 6 (16 to 28 s) | 5, three of them before a seat | |
| Grown-up, good day | 11 | 5 of them | 5 (10 to 18 s) | | |
| Grown-up, low | | | 6 (16 to 28 s) | 5, three of them before a seat | 3, and 3 on getting up |
| Older man, good day | | | 6 (12 to 22 s) | | 3 |
| Older man, low | | | 7 (18 to 30 s) | 2 before a seat | 2 |

**How often.** Plain walk never lasts longer than 28 seconds, about 20 on average; then comes a scene of several movements joined together. Today's widget has one single act every 30 seconds, over a road that stands still. "Something every 5 to 12 seconds" (D-UI-35, our wording, not Roger's) is given up: with the
acts that have a cause it could only be kept by repeating them like a tic. The same scene does not come back within a minute and a half, nobody sits longer than half a minute, and nobody is stopped for more than 45 % of the time (the older man 55 %, the ceiling of
[November's matrix](2026-11-24-action-packs-matrix.md)). The numbers are judgement, to be counted on the finished pages and judged by Roger on the film. Tried out in the evening of 1 January with stand-ins for the clips still being made: the child runs 13 to 15 times in ten minutes, not 16 (25 seconds lie between two runs), and the older man leans on his cane alone five times, not three,
because his stretches of walk can only be 9 or 22.5 seconds long.

## 4. The day's moments: once, when it happens

| Moment | What the app knows, and how late | What one sees | Afterwards |
| --- | --- | --- | --- |
| **The owner is up** | the night's record, minutes after the first unlock | asleep until then; opens the eyes, gets up. Slept as usual or better: a stretch, sets off. Slept less: a yawn, sets off | after a short night the low day's page |
| **A hard or long workout is over** | its end (`recoveringUntil`), when the phone is unlocked | runs, stops, **bends, hands on the knees**, walks on. The older man stops and sits down | the low day's page for the hour the body takes |
| **Energy drops** | forecast, to the minute | a yawn, sits down, while the sky changes | the low day's page |
| **The owner says how they feel** | at once | good: the child jumps, the grown-up dances a few steps, the older man bows. Tired: a yawn, sits down. Two or three times within five minutes, since it is said in the app and seen on the Home Screen | the page that goes with the answer |
| **Bedtime is near** | the usual bedtime | the hour before: sits, the head sinks and comes up again. Then asleep: **the head sunk**, a still picture, and every minute or two, never in a rhythm, the head comes up a little and sinks | |
| **Another age** | the night's record | the change of the person: one comes along the road, the other stays behind or goes ahead | |

And at any time **a finger**: wave, laugh, trick, enough, as Roger likes it. Joy lives here and in "the owner says how they feel", because there its cause is the owner.

**Asleep means the head sunk** (settled in the evening of 1 January, on the first film of it): with the head up and the lids closed the person looked awake all night, because nobody sees lids at a widget's size. The sleeping picture is one of the nodding off, held; no breathing (Roger, 15 December: "A rest is a still picture").

Nothing new has to be stored or handed over for this. Two rules change in the widget: in the morning the person sleeps until the new day's record is there (and gets up alone two hours after the last known waking time if it does not come), instead of walking from 6:00 on; and a change of band counts as a drop only between two forecast bands, not when the owner's answer runs out.

## 5. Out

Every look, glance and smile at us unasked; the hand over the eyes; looks up and down, nods; the stroked chin; the scratched head; the older man's straightening up; stretches except on getting up; jump, dance and bow except for the owner; a nap in broad daylight; stops without a pose.

Left out after a critic's look: the goal of the usual steps (nobody knows their own usual number, so nobody would know why there is a jump); "sat for an hour" (not known in time); "energy comes back" (by our own numbers it does not, after a normal night).

## 6. Drawings: all from those we have

| Act | Out of | Where it stands |
| --- | --- | --- |
| Child's run with its joins to the walk | the run's own pictures, arms turned at shoulder and elbow | done (`claude/widget-film-acts`, `e88289b1`) |
| Grown-up, a hand at the waist | the run's near arm on the standing coat, six pictures on the way | looked at as stills; to be animated. At the waist it reads as a breather, on the lower back as an ache |
| Child and grown-up, hands on the knees | the first half of sitting down, a hold, the last part of getting up | looked at as stills; two or three pictures at the join |
| Grown-up, a short jog | the run, joined to the walk as the child's | to be tried; without it the grown-up stops at the waist a little more often |
| Older man, both hands on the cane | `old-back-stretch`, pictures 0 to 3 and 25 to 28 | drawn; mostly the way into the seat and out of it |
| The yawn | as it is, its widest pictures held: 4 to 4.5 s instead of 2.9 | no human yawn measured is as short as ours |

**Later, and only if Roger wants it:** a slower step for the low day (it can be made for nothing; nobody sees a fifth less without the faster walk beside it). And the one drawing a critic would pay for: the older man stretching both arms high while still seated, on a good morning, so that he too has a happy getting up; about $1 for two takes.

## 7. What it stands on

| For | Read (extracts) |
| --- | --- |
| Acts that fit the hour, the weather, the workout | Snoopy on the Apple Watch: [Apple](https://support.apple.com/guide/watch/faces-and-features-apde9218b440/watchos), [9to5Mac](https://9to5mac.com/2023/09/19/snoopy-decision-engine-watchos-10/) |
| A wave in the morning, confetti at the goal | the Bitmoji on the [Fitbit](https://www.businesswire.com/news/home/20190404005592/en/Fitbit-Snap-Launch-First-Ever-Bitmoji-Clock-Face) |
| Idles without a cause are taken out again by players | small mods for The Sims, among them ["bask, deep breath, shade eyes"](https://modthesims.info/d/673394/more-balanced-idle-animations-fix-1.html) and [elders' backache](https://modthesims.info/d/646215/elder-idle-overhaul.html) |
| Without a thought behind them, acts are "just a series of unrelated motions" | [Lasseter, Pixar](https://courses.cs.washington.edu/courses/cse456/14su/resources/lasseter.pdf) |
| Never a sad or shaming figure | [Wii Fit](https://www.mtv.com/news/2456935/trainer_tests_wii_fit/) |
| Children run in bursts, 3 s in the median, at random | [fifteen children at free play](https://www.bisp-surf.de/Record/PU199512104548); they change activity [83 to 89 times an hour](https://escholarship.org/uc/item/40w65658) |
| Stretches bunch in the hour after waking, yawns then and before sleep | [a week of students' diaries](https://www.baillement.com/provine6.html) |
| After hard intervals the pulse falls faster with the hands on the knees than on the head | [a student's thesis](https://cedar.wwu.edu/wwuet/330) |
| Three in four everyday walks are shorter than 40 steps | [a day's walking, measured](https://webarchive.library.unt.edu/web/20090114033155/http:/www.research.va.gov/programs/JRRD/45_7/orendurff.pdf) |
| Pain is read from posture alone; a hand on the sore place is a typical sign | [study](https://eprints.glos.ac.uk/11028/), [IASP](https://www.iasp-pain.org/publications/relief-news/article/pain-communication-body-posture/) |

Nobody has tested whether one look at a figure of this size tells tired from fresh, and no Home Screen widget with a figure that lives its owner's day was found.

## 8. For Roger

1. The scenes and how often they come, on the film of 2 January.
2. The change of the person differs from what was told on 1 January: see the film plan, 3.5.
