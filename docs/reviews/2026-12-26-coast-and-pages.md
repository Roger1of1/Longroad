# The coast and the pages: what two independent readers found, and what was done

Two readers who had built none of it went through `claude/coast-and-pages` on the evening of 25 December 2026 (Seattle; 26 December UTC, the date in this file's name): one the moving coast (`9afa4513` against `5d9c5b53`), one the pages, their
words and what a touch on Home does (`51223a3b` against `5d9c5b53`). Neither changed anything. The first replayed 900 random days of the figure's clips (8.1 million ticks) and measured the words on every light; the second ran the pages' own Swift
over 31,850 combinations of state and hour. The lead checked every finding against the code before it was mended. No simulator and no phone has been part of this.

## The pages

| | What was wrong | What it does now |
| --- | --- | --- |
| 1 | After a bad night in a good week Home said "You may feel old today" while Recovery said "A good day for a hard workout" and Energy "Do the hardest thing now". The person looks old on about 28 % of mornings, half of them for the heart | One call for the day (`DayCall`): on a day he looks old for the night, every page asks for an easy one |
| 2 | An easy day turned into "A good day for a hard workout" at 8 PM, because Home's advice line ends then | The day's action counts too, not only the line; in the evening a good day's box is about going to bed on time |
| 3 | "Not feeling well" reached the pages a day late, and stayed the day after "I feel better" | The pages ask for the mark itself (`CheckInPort`), read again when the check-in closes; the mark ends the day before it is taken back |
| 4 | Details showed one card, or none, while a focus session ran | Every card, whatever the session does (`HomeLayout.Layout.cards`) |
| 5 | On a morning without a night no touch on the blank sky opened Energy, the one state in which that page asks how the person feels. With body age off a touch on the person did nothing, and Recovery's road drew a child where Home drew a grown-up | The place the sky's piece would have answers (`SceneGeometry.skyPlace`); without a page of his own the road under him answers (`SceneTouchMap.hasPerson`); the pages draw whom Home draws (`HomeReadouts.drawnPerson`) |
| 6 | Having just answered "Very low" the person read "High energy now. Do the hardest thing now" | While the answer counts, the page's sentence and box come from it, and the line says the sky is a guess |
| 7 | At 12:30 AM Steps counted on to the next evening: "About 10,000 by bedtime" | The scene day's own bedtime, as in the picture (`SceneInputsBuilder.habitualBedtimeOfSceneDay`) |
| 8 | "Be in bed by 10:45 PM tonight" at 11:30 PM; "Take an easy walk today" at 11 PM | "It's past 10:45 PM. Go to bed now."; from 8 PM the walk is tomorrow's |
| 9 | The estimate of the day's steps stopped at the road's end: 9,500 at noon, "About 10,000 by bedtime" | Where the count is over the estimate or at the road's end, the page speaks of the goal alone |
| 10 | "Your body is rested as usual" over a bare "Take it easy today" | An easy day under a good or normal answer always says what for |
| 11 | "About 8,600 by bedtime. Your goal is 8,000" over "Take a 25-min walk and you'll reach your goal"; two labels on the steps' bar with one identity | The walk is promised as the way to the goal only where the day is not heading there; the labels are told apart by place |
| 12 | Two cards in Details said it otherwise than their page | The card takes the page's own headline; no "About as usual" where nothing usual is known yet |

## The coast

| | What was wrong | What it does now |
| --- | --- | --- |
| 1 | The old painted hill came back for up to a minute at dusk or dawn with the Energy page open: a picture found in the store was dropped by a preload before it was drawn | One look: what was found and what was decoded are handed over together (`SceneCoastStore`), with tests that ask for pictures by turns |
| 2 | The focus session's line on the road was chalk by day, 2.0:1 on the pale sand | Ink by day, chalk from the evening on |
| 3 | At large text sizes, where the words scroll, they fell to 1.99:1 at dusk and dawn | A third set of turns for a column that scrolls |
| 4 | In twilight the Energy page decoded its skies again every minute | Only Home's picture is prepared ahead, a few minutes before the light changes, and there is room for both lights while both show |
| 5 | The first pictures were decoded on the main thread while the screen was being laid out | Home's light is decoded while the app starts |
| 6 | In rain the date fell to 3.97:1 as its ink turned | More of the sky's own veil there |
| 7 | A drawn change of posture cut into whatever came after it: 267 hard cuts in 900 random days, the worst from sitting to running in one frame | It cuts only into the clip it ends on, or the next change; anything else dissolves in (`SceneFramePlayhead.Reel.joins`) |
| 8 | A page asked for from the widget could open hours later, when some other sheet closed | The link is forgotten when the app leaves the screen (and since 26 December it opens Home and no page) |
| 9 | Decoded pictures stayed for the life of the app | In the background and on a memory warning all but the last ones asked for are dropped |
| 10 | Checks that stayed green with the thing broken: how far a foot may slip in a stop or a start, the focus line, the words low in the column | Limits for each clip in `tools/drawn-home/pack.py`, and those words and lines in `tools/coast/ink.py` |
| 11 | The widget's link was heard by screens that do not exist yet when it starts the app | The root hears it and keeps it for the screen that comes (`OpenedLinks`). To be tried on the phone: close the app, touch the widget beside the person |

Sound, by the same readers: the road does not slide or jump, no edge shows bare on any phone from 320 to 440 pt, the public build carries nothing of the coast; the catalogue is complete in both languages, no measured unit stands before "See the
numbers", one finger opens one page, and a session changes nothing on the picture.
