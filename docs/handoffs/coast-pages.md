# Hand-over: the pages behind a tap on Home, rebuilt so that they answer first

Lane `claude/coast-pages`, cut from `claude/coast-and-pages` at `3c42faaa` on 25 December 2026 (Seattle). Specification: [the plan](../plans/2026-12-25-coast-and-pages.md), section 4; where the plan is
silent, the sample (`docs/specs/ui-mocks/coast/`).

## What this lane builds

Someone who taps the road, the sky or the person knows at once how they are, compared with what, and what to do today. Every page in one order: the part that was touched, close up and alive; the answer
as a sentence; one short line; what to do with it, in a blue box; at most one card that is a picture; one sentence that says what the reading is. Every number, unit, range and chart stands behind one closed row,
"See the numbers" (the plan's 4.5, D-UI-28).

## State

Done:

- The words and every decision behind them, pure and tested: `Sources/AppPresentation/Pages/` (`RecoveryPage`, `EnergyPage`, `YouPage`, `NightBars`, `StepsPage`, `DayCall`), with the final words of the second reading test (25 December, 19:37).
- The header pictures' compositions, pure and tested (SceneRendering 3.42.0): `SceneComposition.closeRoad`, `closeChild`, `closeMiddle`, `closeOld`, `closeSeated` and `closeSky`, their numbers in `SceneLayoutMetrics.CloseUp`,
  mirrored in `tools/watercolor-art/scene_picture.py`.
- The five pages on them, in every state (`App/Home/Detail/`): `PageFrame` (the sheet, the picture, the name and the close button on it), `PagePicture` and `EnergySky` (the pictures), `PageBlocks` (answer, line, blue box, card, sentence, "See the
  numbers"), `RecoveryRoad` (the one road that gets steeper, a plain drawing until the coast's stands there), `NightBarsCard` (the seven nights with the day's person on each), `StepsWay` (the bar towards the goal).

- What Home said for a touch and no longer says (D-UI-29) is out: `SceneAnswer` keeps the one sentence a day without advice begins with, `SceneDayAdvice` the two sums the Steps page needs.
- Details' cards (`App/Notebook/Hub/NotebookHubCard`, `NotebookHubToday`): the name with the time it covers, the state in words, one plain line, and the piece of the picture before them. What a card says is decided where the page's answer is
  (`cardLine` in `Sources/AppPresentation/Pages/`).

- "How do you feel?" on the Energy page: with neither a forecast nor an answer its box asks for the answer, and Home's own button stands under it and opens Home's own sheet over the page (`EnergyPage.asksForAnswer`, `HomeDetailSheet.checkIn`).
  Until then nothing on the page opened the question; the first two readers looked for it there. Never on a sample day or in the example, whose days have a forecast.

- The UI tests on the new pages: `NotebookFitTests` checks every page as it opens and again with "See the numbers" open, `HomeTests.testTheNumbersWaitUntilAskedFor` holds the row closed, `CheckInTests` the question on the Energy page,
  two audits are new (`testHomeDetailNumbers`, `testHomeDetailFigureAge`), and the tour has `detail-slope-numbers`, `detail-slope-steepRain` and `detail-weather-asks`. The road card's fit test went with its chart.

- The classic Home's Recovery entry, which the public build shows, says its word alone ("Normal"). Until now it also printed the 7-night average ("46 ms") on a range mark with the note "Your usual"; all of that is behind "See the
  numbers" on the page. `RangeMicroMark` and `MicroMarkDomain` went with it. Details' week says "The dashed lines show what's normal for you." in place of "your usual".

- A length of time reads one way in the whole app: "5h 50m", "7h 5m", "7h", "45 min"; 5 小时 50 分, 7 小时 5 分, 7 小时, 45 分钟 (`CatalogLine.duration`, and `.length` in a line). The spaces inside are no-break spaces, in every line of the catalogue
  that counts minutes or hours, so no line ends in the middle of one. VoiceOver says the units in full ("5 hours, 50 minutes"), because it can take "50m" for metres. The classic Weather entry keeps its big figure with small units, the
  widget its own short lines.

Next: the table of every state in this note.

Left the lane on 25 December, 19:16: the key and the answers on Home itself (lane `claude/coast-home`; the plan's section 8). The touch opens the page, and the page's headline is the answer.

## Decisions

Anything chosen here that the plan does not say.

- **Plain words first** (the plan's 4.5, sent to this lane at 19:16 on 25 December): before the fold only hours and minutes of sleep, clock times, steps and years.
- **The words of two reading tests** (three first-time readers of the sample each, 19:35 and 19:37 the same evening) replace the plan's where they differ: the four lines under Recovery's headline, one road that steepens in place of
  the four tiles ("How rested your body is"), no line under Energy's headline ("Until about 11:30 AM" stood three times on the page) but the hours asleep and the time of waking in its sentence, the energy in the header in two words
  ("Medium energy"), "Go to bed earlier tonight.", and bars counted from four hours up.
- **Home's advice wins.** `DayCall` decides once for all pages where the day stands against what a page would say by itself, so that no box asks for the hardest thing on a day Home keeps easy.
- **The line says no more than the week bears out** (`RecoveryPage`): the road can be held for some days, or stand very steep because the heart ran fast at night; the line then says that, not "less rested".
- **You today asks for the walk in the same few words as for the earlier night** ("Take an easy walk today."): the reading test took the promise of tomorrow off the second only.
- **Energy on a morning with only the person's own answer** says what is missing in its sentence ("When last night's sleep arrives, the rest of the day shows here too."), because nothing on that page is a forecast then.
- **The words of the third reading** (the lead, 25 December, about 21:30; the plan's 4.6 has the six rules and the table) are in the catalogue and in `Pages/`: each cause of a missing reading has a headline of its own
  (`RecoveryPage.missing`), an easy day beside a good answer says why (`DayCall`), yesterday's steps stand beside the usual ones (`YouPage`, `stepsAgainstUsual`), the walk says what it adds (`StepsPage`), and the heart rate that is
  usual at night is one number on Recovery and You today (`HomeReadoutsModel.heartNights`).

## Checks

| check | result |
| --- | --- |
| `tools/linux-check/run.sh --filter` on the pages' tests, the scene's answers, the day's advice, the headline's break, the catalogue's words | 70 tests in 10 suites pass |
| the same on the close-ups, every other layout of the picture, the headline's clauses and the even lines | 60 tests in 9 suites pass |

## For the Mac round and the phone

Nothing yet.
