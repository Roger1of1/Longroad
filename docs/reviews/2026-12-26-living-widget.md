# Review of the living widget: seven faults and their mends

Dated 26 December 2026 (Seattle). Branch `claude/widget-mends`, cut from `claude/coast-and-pages` at `132a935b`. The widget as it is now:
[living-widget.md](../handoffs/living-widget.md) (D-UI-31).

An independent review ran weeks of a Home Screen through the widget's real sources and its installed table of clips: timelines, fingers, the
app's reloads, a system that is late. It found no way for the widget to go black, empty or frozen, and seven faults. All seven are mended.
**Nothing of this has been on a Mac or on a phone.**

## The seven findings

| | what was wrong | what a person would have seen | what was done | before and now (simulated) |
| --- | --- | --- | --- | --- |
| 1 | An answer could begin at the moment its timeline was made, before the phone had drawn it | After most touches he jumps into the middle of his answer, or has already given it | The answer begins at least `touch.margin` (1.5 s, `life.json`) after the timeline is made; the strokes cover the wait. That timeline carries four parts of his day in place of eight, so that it is drawn sooner | With 0.5 to 1.5 s from the timeline to the screen, answers under way when they come up: 531 of 814; now none of 816 |
| 2 | After its last part a timeline held nothing but the picture that waits from four in the morning on | If the system asks late he walks on in the afternoon's light, without the rain, at seven, at half past nine and at half past eleven | For 24 hours one quiet minute at each later change of what he does, the light or the picture, at most eight, with the drawn way from one posture to the next | A system that never comes back, looks at the grown-up after the end: another posture than the day's in 673 of 900, now 0 of 888; another light 512, now 0; another sky 285, now 1 |
| 3 | The strokes were laid over the posture he is in longest during the entry | At the third touch in a row they float far over his head while he sits, or lie across his chest while he stands | They are laid over the highest of all postures of the entry, column by column | On him at the grown-up's third touch: 39 of 124; now never, at any touch. High over him while he sits: 32, now 40 |
| 4 | A scene that comes once was played only if the system came in the very tenth of a second at which it begins, and a timeline often ends there | He hardly ever sits down by the road for a while | The record says how far the last timeline laid his day; a scene nobody has laid is played as soon as he is at rest, or at the next turn of the minute, once | Played: the grown-up 52 of 106, now 103; the older man 53 of 100, now 95 (the others fall on the evening's sitting down or on the morning's new picture) |
| 5 | The simulator check's made-up morning followed the Mac's clock | Nobody but us: the check fails in the evening and at night without a fault | The touch test's older man walks at every hour | Failing runs: 23 to 34 % from 20:00, 70 to 84 % from 23:00; now none at any hour |
| 6 | The record did not hold the picture that waits | In the morning the sleeping man on the screen is up and walking at once, stops, and sits down | The record holds every entry the timeline gave the system | The next timeline goes on from what is on the screen: in none of the review's four cases, now in all |
| 7 | A comment said twelve timelines a day | Nobody | Measured, and written into the comment and the handoff | Without a touch: the grown-up 19.0 a day, now 21.3; the older man 19.2, now 20.7; the child 15.3, now 14.8 |

## Found while mending

- **A timeline asked for more than a second after a quarter of an hour began** took its own first moment for a change of the day and left that quarter's scene out. It lost scenes that the record alone would not have brought back.
- **Between a touch and the answer he could blink where the screen had him looking.** With the longer wait it would have shown; until the join the new minute now does exactly what the old one did.
- **A timeline that ended while he sat by the road for a while** left him there for hours when the system was late. He now gets up when the scene is over.

## What it costs

Entries that move and texts of one timeline by day, the middle one of sixty (the most of all: 23 entries; one entry at most 297 texts and 59 MB, within the 300 and 60 that the code holds):

| | an ordinary timeline, before | now | one that answers a touch, before | now |
| --- | --- | --- | --- | --- |
| the child | 12 entries, 1,782 texts | 19, 1,908 | 12, 1,788 | 15, 1,107 |
| the grown-up | 12, 1,678 | 22, 2,447 | 12, 1,646 | 15, 1,279 |
| the older man | 12, 1,580 | 22, 2,222 | 12, 1,519 | 15, 1,168 |

Playing the scenes that come once is what costs the two timelines a day more: such a scene takes four of a timeline's eight parts. Asking half a minute early, the other way to play them, costs as many (22.0 a day for the grown-up).

## What only a phone can say

- How long it takes from the timeline to the screen. The first touch test sets `touch.margin`; 1.5 s is a guess.
- How long an ordinary timeline takes now that it has half as many texts again, and how late the system asks on a phone nobody uses. Whether about 21 timelines a day, those of the touches and the app's stay within the budget.
- Whether a quick second touch, before the new timeline is there, turns the strokes off again (a suspicion; the touch counts all the same).
- Two widgets of one kind and one size that ask at the same moment after a touch share one record. In 134 of 900 simulated cases (106 before) one of them jumps at its next timeline.

## How it was checked

- **The review's simulation**, copied and pointed at this branch (it is not in the repository): about 9,000 timelines of a calm phone, a touched one, a late system, a slow screen and nine time zones. No touch without an answer that had one before. The jumps left are the ones that were there, a change of age, running and the child's sitting down (not drawn), and one that is chosen: in the timeline of an answer he comes to a posture more than two hours later by a change of picture. Only a system that late shows it (a handful in the late and the odd time zones' runs).
- **Swift tests** for each mend in `DrawnFigureLifeTests`, `DrawnFigureProgrammeTests` and `WidgetFactsTests`, on the installed table; `test_life.py` refuses a table without a margin. No font and no picture changed.
- One other test fails with these mends and without them: `ClearWordsCatalogTests`, because a step on the Notebook's widget card says "Touch and hold".
- **Not checked here:** the Widget target against the stub SDKs, the Mac, a phone.
