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
  numbers"), `RecoveryRoad` (the one road that gets steeper; the coast's own paint since the lead's `58851fd6`), `NightBarsCard` (the seven nights with the day's person on each), `StepsWay` (the bar towards the goal).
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

Nothing of the lane is left to do. Left the lane on 25 December, 19:16: the key and the answers on Home itself (lane `claude/coast-home`; the plan's section 8). The touch opens the page, and the page's headline is the answer.

## Decisions

Anything chosen here that the plan does not say.

- **Plain words first** (the plan's 4.5, sent to this lane at 19:16 on 25 December): before the fold only hours and minutes of sleep, clock times, steps and years.
- **The words of two reading tests** (three first-time readers of the sample each, 19:35 and 19:37 the same evening) replace the plan's where they differ: the four lines under Recovery's headline, one road that steepens in place of
  the four tiles ("How rested your body is"), no line under Energy's headline ("Until about 11:30 AM" stood three times on the page) but the hours asleep and the time of waking in its sentence, the energy in the header in two words
  ("Medium energy"), "Go to bed earlier tonight.", and bars counted from four hours up.
- **Home's advice wins.** `DayCall` decides once for all pages where the day stands against what a page would say by itself, so that no box asks for the hardest thing on a day Home keeps easy. Its order is in "What the day asks for" below.
- **The person's own word goes first** (the night of 25 December, after a reader walked every combination of the pages). The mark "not feeling well" reaches the pages as it stands (`UnwellMark`, `CheckInPort.unwellMark`), because the look follows it a night late;
  and an answer to "How do you feel?" that says another word than the forecast is the Energy page's answer (`EnergyPage.ownWord`), with the sky called our guess.
- **Taking the mark back** (the box "I'm feeling unwell" touched again) **ends it on the day before**: a night counts by the day it begins on, and tonight is no longer a sick one. Set and taken back on the same day, the mark is removed.
- **No number where the projection was cut** (`SceneTodayDetail.stepCap`, 10,000, and 8,000 from sixty): the page, the card, the bar and the classic entry then give the goal alone (`RoadReadout.byBedtime`); "on track" still goes by the pace.
- **The line says no more than the week bears out** (`RecoveryPage`): the road can be held for some days, or stand very steep because the heart ran fast at night; the line then says that, not "less rested".
- **You today asks for the walk in the same few words as for the earlier night** ("Take an easy walk today."): the reading test took the promise of tomorrow off the second only.
- **Energy on a morning with only the person's own answer** says what is missing in its sentence ("When last night's sleep arrives, the rest of the day shows here too."), because nothing on that page is a forecast then.
- **The words of the third reading** (the lead, 25 December, about 21:30; the plan's 4.6 has the six rules and the table) are in the catalogue and in `Pages/`: each cause of a missing reading has a headline of its own
  (`RecoveryPage.missing`), an easy day beside a good answer says why (`DayCall`), yesterday's steps stand beside the usual ones (`YouPage`, `stepsAgainstUsual`), the walk says what it adds (`StepsPage`), and the heart rate that is
  usual at night is one number on Recovery and You today (`HomeReadoutsModel.heartNights`).
- **No picture where there is nothing to draw.** Energy without a forecast has the plain sheet header, as Body age always has; its box then asks for the answer, with Home's button under it. Recovery without a reading keeps its header, whose road is dashed as on
  Home, and has no card, because nobody stands on the scale. You today keeps the pencil person until the night is here.
- **Body age has no blue box**: it moves over months and asks nothing of today.
- **What stood where the plan is silent:** the box is as wide as the cards and in the page's ink blue; a page with a picture has no grabber (it would lie on the sky); above the text size `.xLarge` the page's name and the close button stand on paper over the
  picture; at the accessibility sizes Energy's stretches are rows under the box, because three columns of words do not fit the sky; "Sample day" stands beside the close button.
- **Behind "See the numbers"** is everything the pages showed before, in the plan's order. The countdown on Energy is a row ("Medium energy", "4h 10m"). Out with the headlines they belonged to: the number that settled into place and the double underline.
- **"Your usual" is said behind the fold only** (rule 1 of the plan's 4.6): the dashed line across the bars is "Normal for you", the week's legend "The dashed lines show what's normal for you."
- **Details' cards** say the page's judgement in a few words, from the same function (`cardLine` beside `answer`), so the two cannot differ. A reading that is not there has its icon in pencil grey, "Not yet" or what it waits for, and what to do about it.
- **VoiceOver:** the page's name, the close button, Energy's stretches (one element each), the headline as the heading, the line, the box, the card. The header pictures and the Steps bar are hidden: the words say the same. A card in Details is one element.

## Every state and its words

English here; the Chinese of every line stands beside it in the catalogue, under the key that the named type gives. A value in braces is the person's own.

### What the day asks for (`DayCall`)

The first row that holds decides every page's box.

| | Recovery, good or normal | Energy | Steps | You today |
| --- | --- | --- | --- | --- |
| the person's mark is on | You said you're not feeling well. Rest today. (on every level, and without a reading) | the same | the same | headline "You said you're not feeling well. Rest today", box "When you feel better, say so in “How do you feel?”." |
| from 8 PM, Home says when to go to bed | Be in bed by {10:45 PM} tonight. / It's past {10:45 PM}. Go to bed now. / Go to bed {40} min earlier tonight. | the same | the same | the same |
| Home keeps the day easy (its advice, or today's action), at every hour | But you rested poorly last night, … / But you had two hard days in a row, … / But a few nights were hard on you, so take it easy today. | Your body still needs rest today. … | Your body needs rest today. A short walk is plenty. | kid: One good night after a hard week. … / But your body still needs rest, … |
| an old look: hard nights, or the heart | the same, by the look's reason | the same | the same | its own |
| the road is low or very low | its own | as an easy day | as an easy day | kid: as an easy day |
| an old look: a short or a late night, all three together; or the mark just taken back | But today may not be your best day, so take it easy. | as an easy day | its own | its own |
| from 8 PM | Go to bed on time tonight to keep it that way. | Do what matters first, then take it easy. (low: Keep to easy tasks, or rest.) | its own | kid: the same; old: Go to bed earlier tonight. / after few steps Take an easy walk tomorrow. |

An old look after few steps asks nothing of the other pages. "Past" is on the clock's circle: at 11 PM a bedtime of 12:30 AM is still to come.

### Recovery (`RecoveryPage`, behind the road)

| state | headline | line | blue box |
| --- | --- | --- | --- |
| Good | Your body is well rested | Better rested than usual over the last 7 nights | A good day for a hard workout or a big task. |
| Normal | Your body is rested as usual | Rested about as usual over the last 7 nights | A normal day. Do what you planned. |
| Low | Your body needs more rest | Less rested than usual over the last 7 nights | Take it easy today. Leave hard exercise for another day. |
| Very low | Your body needs a real rest | Much less rested than usual over the last 7 nights | Rest today, and take it easy tomorrow. |
| Very low because of the heart at night | Your body needs a real rest | Your heart has been beating faster than usual at night. Stress or late meals can do that. | Rest today, and take it easy tomorrow. |
| the road is held; the week's average says something else | as the level | Based on your last 7 nights | as the level |
| last night not here | Waiting for last night's sleep | Until then the road is dashed. | If you wore your watch to bed, just wait. If not, wear it tonight. |
| learning: the first weeks, and before the first night | Still learning what's normal for you | It takes a few weeks of nights. Until then the road is dashed. | Wear your watch to sleep. Every night helps. |
| time zones | You changed time zones | The road is dashed until your body clock catches up. | Nothing to do. It takes a week at most. |
| too few nights in the week | Not enough nights this week | The road is dashed until a few more nights come in. | Wear your watch to sleep tonight. |
| a night the watch hardly caught | Your watch caught too little of last night | The road is dashed until a new night comes in. | Wear your watch to sleep tonight. |
| nothing for 36 hours | No sleep data for over a day | The road is dashed until a new night comes in. | Wear your watch to sleep tonight. |
| no sleep on record, nothing from Health, any other cause | Not enough data yet | The road is dashed until a new night comes in. | Wear your watch to sleep tonight. |

With a reading the card "How rested your body is" stands under the box: the one road, the four words, today's person. Always: "The steeper the road, the more rest your body needs. Short nights, stress and hard exercise make it steeper."

### Energy (`EnergyPage`, behind the sky)

| state | headline | line | blue box |
| --- | --- | --- | --- |
| high, all day | High energy now | | Do the hardest thing now. |
| high, falls later | High energy now | | Do the hardest thing before {2:45 PM}. |
| medium, high later | Medium energy now | | Do the hardest thing after {11:30 AM}. |
| medium, low later | Medium energy now | | Do what matters before {5:00 PM}, then take it easy. |
| medium, all day | Medium energy now | | Do what matters first, then take it easy. |
| low, high later | Low energy now | | Do the hardest thing after {3:00 PM}. |
| low, medium later | Low energy now | | Keep to easy tasks until about {12:15 PM}, or rest. |
| low, all day | Low energy now | | Keep to easy tasks, or rest. |
| an easy day, high or medium | as the hour | | Your body still needs rest today. If something matters, do it now. (or: do it before {5:00 PM}, do it after {11:30 AM}) |
| an easy day, low now and high later | Low energy now | | Your body still needs rest today. If something matters, do it after {3:00 PM}. |
| the person's own answer says another word than the forecast | as answered | From your answer at {9:10 AM}. The sky shows our guess: high. (or medium, low) | as above, without a time |
| the same, where a very low recovery holds the person in the picture back | as answered | as above | Your body still needs rest today. If something matters, do it now. (Behind "See the numbers": Your recovery is very low today, so the person in the picture shows medium energy at most.) |
| from 8 PM, high or medium, and Home says nothing about the night | as the hour | | Do what matters first, then take it easy. |
| no forecast, the person's own answer | as answered | From your answer at {9:10 AM} | as above, without a time |
| no forecast, our estimate | as estimated | Estimated from your sleep and the time of day. | as above, without a time |
| no forecast, the answer too old | We can't tell your energy yet | Your answer from {9:10 AM} is too old, and last night's sleep isn't here yet. | Tap “How do you feel?”, and it shows here. (the button under it) |
| nothing to go by | We can't tell your energy yet | We need last night's sleep, or your own answer. | Tap “How do you feel?”, and it shows here. (the button under it) |

The header writes the energy into the sky: "Now / Medium energy", "From {11:30 AM} / High energy"; a day that stays as it is, "For the rest of the day". Under the box: "This is our best guess for your energy. You slept {7h 30m} and have been awake since {6:40 AM}.", each half only where it is known; with an
answer and no forecast "When last night's sleep arrives, the rest of the day shows here too.", and nothing where the line has called the sky a guess.

### You today (`YouPage`, `FigureAgeAdvice`, behind the person)

| look and reason | headline | line | blue box |
| --- | --- | --- | --- |
| kid, slept longer | You slept longer. You may feel like a kid today | {8h 20m} asleep, usually {7h 36m} | A good day for a hard workout or a big task. |
| kid, a calm heart | You rested well. You may feel like a kid today | Your heart was calmer than usual while you slept | the same |
| kid, more steps | You moved more yesterday. You may feel like a kid today | {11,340} steps yesterday, usually {7,900} | the same |
| kid, all three together | A bit better than usual. You may feel like a kid today | Your heart, sleep and steps taken together | the same |
| kid, on a day Home keeps easy | as the reason | as the reason | One good night after a hard week. Take it easy today. / But your body still needs rest, so take it easy today. / But you had two hard days in a row, so take it easy today. |
| himself, a night like any other | You slept as usual. You're your usual self | {7h 30m} asleep, usually {7h 36m} | Sleep a little longer tonight, and tomorrow you may feel like a kid. |
| himself, another night | You're your usual self today | {6h 54m} asleep, usually {7h 36m} | the same |
| himself, time zones | You changed time zones. You look as usual for now | | Nothing to do. It takes a week at most. |
| old, slept less | You slept less. You may feel old today | {5h 50m} asleep, usually {7h 36m} | Go to bed earlier tonight. |
| old, late to bed | You went to bed late. You may feel old today | In bed at {1:50 AM}, usually {11:20 PM} | Go to bed earlier tonight. |
| old, the heart did not rest | You rested poorly. You may feel old today | Your heart rested less than usual last night. Stress or a late meal can do that. | Take it easy today. Eat early and wind down tonight. |
| old, fewer steps | You moved less yesterday. You may feel old today | {4,210} steps yesterday, usually {7,900} | Take an easy walk today. |
| old, a hard week | A few hard nights. You may feel old today | You can feel a hard night for up to a week | Take it easy today, and go to bed earlier tonight. |
| old, all three together | A bit worse than usual. You may feel old today | Your heart, sleep and steps taken together | Go to bed earlier tonight. |
| not feeling well: the mark is on, or was on last night | You said you're not feeling well. Rest today | | When you feel better, say so in “How do you feel?”. |
| the mark just taken back, and the look still last night's | You feel better. You may still feel old today | | Take it easy today, and go to bed earlier tonight. |
| last night not here, no record | Waiting for last night's sleep | The person shows how you slept, once it's here. | If you wore your watch to bed, just wait. If not, wear it tonight. |

A line that would contradict its headline is left out (the hours), or said in words ("You walked less than usual yesterday"). The card "How long you slept" stands wherever the last seven days have a night or a look; under the bars, and on the sheet where there is
no card: "The person is you: a kid after a good night, old after a bad one." A touched day says itself there: "Thursday: {5h 40m} asleep, less than usual".

### Steps (`StepsPage`)

| state | headline | line | blue box |
| --- | --- | --- | --- |
| Home asks for a walk that reaches the goal | {2,610} steps so far | About {5,800} by bedtime. Your goal is {8,000} | Take a {25}-min walk and you'll reach your goal. |
| a walk that does not | {1,720} steps so far | About {4,900} by bedtime. Your goal is {8,000} | Take a {25}-min walk. That adds about {2,500} steps. |
| an easy day | the same | the same | Your body needs rest today. A short walk is plenty. |
| goal reached | the same | the same | You reached your goal. Nothing more to do today. |
| yesterday's walk is kept up | the same | the same | You walked well yesterday. Do the same today. |
| the pace leads to the goal | the same | the same | You're on track for your goal. Just carry on. |
| the pace does not | the same | the same | A walk would bring you closer to your goal. |
| the same in the evening | the same | the same | It's late, so leave it for today. Tomorrow starts fresh. |
| no birthday, so no goal | the same | About {4,900} by bedtime | Every walk counts today. (evening: It's late, …) |
| no steps, Health not allowed | No steps yet today | They come in from your iPhone or watch as you walk. | Walked already? Open the Health app and let Longroad read your steps. |

One step is "One step so far". Too early for a pace, no more on the way, or a day heading for the end of our projection: "Your goal is {8,000}". A walk "reaches" the goal only on a day that would not by itself. The bar stands where there are steps and a goal.

### Body age (a page without a picture and without a box)

| state | on the card |
| --- | --- |
| a number | By our formula, your body age is / {37} / {3} years younger than your real age, {40} |
| early | the same, "Early" beside the number |
| a number, but no birthday to set it beside | By our formula, your body age differs by / {−3} years |
| the first week of a new formula | under the number: New formula, so your number may have jumped. From here it moves over months. |
| too few nights | Wear your watch to sleep for a week, and your body age appears here. |
| no cardio fitness | Body age needs to know how fit you are now. Walk fast, run or hike outside with your Apple Watch a few times, and it appears here. |
| no birthday or sex | Body age needs your birthday and sex. Add them in the Health app. |
| not read yet | Not yet |

Always: "Being fit, a calm heart at night and regular sleep make it younger. It moves over months, not days."

### The sample's three days (10:30, "Sample day" beside the page's name)

| page | Rested | Usual | Worn out |
| --- | --- | --- | --- |
| Recovery | Your body is well rested / Better rested than usual over the last 7 nights / A good day for a hard workout or a big task. | Your body is rested as usual / Rested about as usual over the last 7 nights / A normal day. Do what you planned. | Your body needs a real rest / Much less rested than usual over the last 7 nights / Rest today, and take it easy tomorrow. |
| Energy | High energy now / Do the hardest thing before 2:45 PM. | Medium energy now / Do the hardest thing after 11:30 AM. | Low energy now / Keep to easy tasks until about 12:15 PM, or rest. |
| You today | You slept longer. You may feel like a kid today / 8h 20m asleep, usually 7h 36m / A good day for a hard workout or a big task. | You slept as usual. You're your usual self / 7h 30m asleep, usually 7h 36m / Sleep a little longer tonight, and tomorrow you may feel like a kid. | You slept less. You may feel old today / 5h 50m asleep, usually 7h 36m / Go to bed earlier tonight. |
| Steps | 3,240 steps so far / About 5,800 by bedtime. Your goal is 8,000 / Take a 25-min walk and you'll reach your goal. | 2,610 steps so far / the same / the same | 1,180 steps so far / About 5,000 by bedtime. Your goal is 8,000 / Your body needs rest today. A short walk is plenty. |

Read from the rules and the sample's own facts (`ExampleDay+Samples`), not from a run: the tests that load a sample day need a Mac.

### Details' cards

| card | states | second line |
| --- | --- | --- |
| Energy, now | High, Medium, Low (the person's own where it says another word than the forecast, with the check-in's icon); "Not known yet" | High, Medium or Low from about {5:00 PM} / For the rest of the day / From your answer at {9:10 AM} / Answer “How do you feel?” to fill this in / Your answer from {9:10 AM} is too old |
| Recovery, last 7 nights | Good, Normal, Low, Very low; "Waiting on sleep data", "Learning what's normal for you", "No reading today" | Better rested than usual / Rested about as usual / Less rested than usual / Much less rested than usual; nothing where the week does not bear the word out; without a reading the page's own headline ("Not enough nights this week"), in the classic entry too |
| Last night | {5h 50m} asleep; without hours, why he looks as he does; "Not yet" | Less than usual, About as usual, More than usual (none under hours without a usual to set them beside) / You rested poorly / You went to bed late / You said you're not feeling well / You said you feel better / … |
| Steps, today | {4,700}; "No steps yet today" | About {4,900} by bedtime, goal {8,000} / Your goal is {8,000} |
| Body age, updated weekly | {37}, with "Early" beside it while it is; "Not yet" | {3} years younger than your real age, {40} / Wear your watch to sleep for a week / Walk fast outside a few times / Add your birthday and sex in Health |

## Checks

Linux, on `048677f4` (this branch with the lead at `b7c2861e`), 25 December, about 23:45. Nothing here has run on the Mac.

| check | result |
| --- | --- |
| `tools/linux-check/run.sh --filter` on every presentation test that builds here, the catalogue suites, the guards, touches | 466 tests in 87 suites pass |
| the reader's walk over the pages, 31,850 combinations, and the same over 1,277,640 with more hours, a second bedtime, the three marks and the person's own answer | no bedtime that is past, no box but the mark's while it is on, the person's own word on the Energy page every time, "A good day for a hard workout" neither in the evening nor under an old look. Left on purpose: an old look after a day of few steps asks nothing of the other pages, and in the evening "Do the hardest thing now." can stand under a sky that shows high energy |
| `typecheck.sh app` debug, release, Internal, Beta | 0 errors, 0 warnings in each |
| `typecheck.sh widget` in the same four | 0 errors, 0 warnings in each |
| `typecheck.sh uitests` | 9 errors, all of them the stub SDK's (`NSPredicate(format:)`, `NSNumber` as an argument, `executionTimeAllowance`), none in a line this lane wrote |
| `build-tests.sh AppPresentationTests`, the tests that need a Mac among them | 0 errors, 0 warnings |
| `python3 tools/strings.py check` | the catalogue and the sources agree |
| `python3 tools/repo-check/repo_check.py` | clean but for 186 links into the folders this checkout leaves out; each target is in the index |

## For the Mac round and the phone

Only type-checked here, so the first run is the Mac's:

- UI tests: `HomeTests.testTheNumbersWaitUntilAskedFor` and `testEntriesOpenTheirDetailPage`, `CheckInTests.testTheEnergyPageAsksWhenItHasNothingToGoBy`, `NotebookFitTests` (each page closed, then with its numbers open), `SampleDayTests`, the audits
  `testHomeDetailNumbers` and `testHomeDetailFigureAge`. `LayoutDefectTests.testHomeNotesStayOnTheirCards` allows today's road 65 pt more than the Recovery card; the number is arithmetic.
- The tests that load a sample day or Home's model: `ExampleSampleDayTests`, `ExampleHomeTests`, `HomeReadoutsModelTests`, `FigureAgeReadoutTests`, `NotebookWeekTests`.
- The mark "not feeling well", by hand, because of the app's side of it (`AppEnvironment.endUnwell`) only the same day is tested (`CheckInTests`): tick "I'm feeling unwell" in "How do you feel?", and every page says "Rest today" once the sheet has closed; touch it again the same day and the mark is gone; touch it
  again a day later and You today says "You feel better. You may still feel old today", and the next morning's look is about the night alone.
- The tour's new stops `detail-slope-numbers`, `detail-slope-steepRain`, `detail-weather-asks`; every `detail-*` picture is new, in both languages.

By eye:

- The five headers in both builds: the coast with the drawn person, and the public build's painted hill with the illustrator's figure. The words on the sky must read at noon, at dusk, at night and in rain.
- "How do you feel?" on the Energy page (a morning without last night's sleep): the sheet opens over the page, and the page changes behind it after the answer.
- The largest text sizes: the header's row on paper, Energy's stretches as rows, the bars in two rows.
- VoiceOver on You today: "5 hours, 50 minutes asleep, usually 7 hours, 36 minutes".
