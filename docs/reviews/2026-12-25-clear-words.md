# Clear first minute, lane F: words, Details, pages, focus

Date: 25 December 2026 (UTC; the night of 24 December in Seattle). Branch `claude/clear-words`, cut from `claude/clear-first-minute` at `9660ae07` (lanes A, G and H in it).
Specification: [the plan](../plans/2026-12-24-clear-first-minute.md), sections 2, 3.6, 3.7 and 6.6, with 3.10 (b), (c), (e), (g), (j), 3.12 (g), (h) and 3.13 (g) winning wherever they differ (D-UI-25).

## What this lane builds

1. **Details:** the sheet's name, its groups by the time they cover, the cards Energy, Steps, "Last night", Recovery, and the week tab.
2. **The pages:** Energy, Recovery, You today and Steps in the plan's names, with the person's number beside their usual where there is one.
3. **One number for steps** on the Steps page: the curve ends on the total.
4. **Focus and "How do you feel?"** in plain words, the five faces where they are used, the filled stop square.
5. **The day's sentences** ("Take a 25-min walk") and the widget's focus lines, which repeat the catalogue.
6. **Retired words** out of the app's English (plan 2.4), "figure" for the person in the picture among them, with a catalogue test that keeps them out.
7. Lane A's two leftovers: the group name over body age, and the report's line about calibrating.
8. After lane C: the focus session on the scene Home (3.10 (j)), and one set of words for `SceneAnswer`, `ReadoutText` and `WidgetFacts`.

## State

- Done: the two step totals of one page are one number: the curve counts the bucket that holds the waking moment, as the total does (`StepsCurve.cumulative`).
- Done: Details' cards and groups (Energy, Steps, Last night, Recovery, Body age), the week tab, and the pages Energy, Steps, Recovery and You today in the plan's names, each with the
  person's number beside their usual where there is one.
- Done: a focus session on the scene Home has no card of its own: the headline says until about when and what comes next, and the foot card's row shows the page filling (`SceneSessionWords`,
  `SceneSessionRow`). "Remind me then" stands beside the first session's walk, on both Homes. The focus words, the Live Activity's lines and the filled stop square.
- Next: "How do you feel?", the day's sentences, "figure" out of the app's English, the test of retired words.
- Open: the compile and the filtered tests of the second and third point were still waiting for a slot on the shared machine when they were pushed; their results stand under "Checks" from the
  next commit on.

## Decisions

- **A page's top** follows the tested preview: the name and the time in the top row, the state as the title on the sheet, one line with the fact under it, and the hero card with nothing
  but the number and its drawing. A page that waits for data has the wait as its title.
- **Recovery** opens with Home's own sentence (`SceneAnswer.hill(_:percent:).fact`): one rule, one string. There is no second key under `detail.`.
- **The calm line** ends with "It isn't a health check." (Chinese: 不是体检结果) where the plan says "medical reading": the word "medical" is on `ForbiddenList`.
- **Energy** says the sky's word. Without a forecast it says the word of the person's own answer and shows a small card that says what it waits for; without either, one line.
- **Steps** shows one number and no sleep or bedtime rows. The advice card is there only on a day whose advice is a walk, with the reason for its length: the usual day beside the goal
  (`TypicalSteps`, `WalkSteps`), only where those two gave it.
- **Last night** says the hours beside the usual when they differ by half an hour or more, "about your usual" under that; another cause keeps its own sentence. Neither "old" nor "kid" stands in the list.
- **You today** puts a number beside its usual only when the record has both (`AgainstUsual`). The typical day of its steps is the walk's own (`TypicalSteps`). The seven heads are buttons: a
  tap says what made that day.
- "Energy now" and "Energy today" on the classic Home stay: they name two different readings there.
- **A focus session on the scene Home.** What is said at the top, in this order: the answer of a part that was touched, a notice (a session that could not be ended), the session's words, the
  day's. A stretch's end is said to five minutes (`ApproximateClock.fiveMinutes`), because a quarter of an hour would be half of a stretch. The row stands at the key row's height; on a walk it
  asks how the last stretch felt, 30 pt more, until a face is tapped, and then shows what was noted. A workout has no end of its own, so its headline says that it ends by itself.
- **"Remind me then"** is offered on a focused stretch with a walk after it, until a walk has begun once or the person has been asked about notifications. It asks the system's question and then
  schedules the walks of the running session again (`FocusPort.remindOfWalks`): what was scheduled at the start, before the permission, the system did not keep.
- **The classic Home** keeps its session card, with the new words. Its line says both things at once: "Until about 10:55 AM, then walk 5 min".
- New accessibility identifier: `AccessibilityID.Focus.headline` ("focus.headline"), the scene Home's words while a session runs.

## Checks

- `python3 tools/strings.py check`: pass.

## For the Mac round and the phone

(What must be looked at there.)
