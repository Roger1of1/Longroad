# Clarity pass, lane B: AgeEngine 3.8.0

Dated 25 December 2026 in UTC (the evening of 24 December in Seattle). Branch `claude/clear-age-engine`, cut from
`claude/clear-first-minute` at `5f2d97c1`. The specification is the
[plan](../plans/2026-12-24-clear-first-minute.md), section 4 and 6.2 (D-UI-25).

## What this lane builds

The body-age formula of AgeEngine 3.8.0, all of it or none of it:

1. One discount per signal instead of two judgements and an age factor; the FRIEND treadmill medians instead of the HUNT means;
   the last cardio fitness reading holds for 90 days.
2. One rule for when there is a number, and the first number on the day the rule is met.
3. The change reaches the shown whole number at the first settlement after the update, once.
4. What reads the number: the weekly chart, the replay lab, Methods, the specification, the sample person.

It does not build the page: that is lane A (`claude/clear-body-age`). It adds two states without a number to it, after lane A's
work is on `claude/clear-first-minute`.

## State

- **Done and pushed:** the [preregistration](../plans/2026-12-25-age-engine-3-8-preregistration.md), before any code, and its amendment
  (section 10); **AgeEngine 3.7.1**, the rule for when there is a number, on the old arithmetic; **AgeEngine 3.8.0**, the four changes, the
  floor at 18, the one-time change of the number shown; the weekly chart and the export without the older formula's weeks; the
  before-and-after table in `lr-inspect` section 5; the replay lab pinned to the factor of its versions; Methods, the specification,
  `docs/architecture.md`; the page's two states without a number and "From this formula on".
- **Next:** nothing in this lane. The full Linux tests and the whole type-check are the lead's, on the joined tree.
- **Decided:** Roger said yes on 25 December 2026, about 11:14 Seattle ("三件事都按建议"). Section 5 of the inspect report, his own week through both formulas, comes with the Mac round, for
  him to look at. "If Roger says no" below stays as the way back.
- **Open, for others:** lane D's sample person needs one more argument (see "What other lanes must know").
- **Answered by the lead, 25 December, about 05:20 Seattle:** the sentence is now one that is true for everyone, "Body age needs a recent cardio
  fitness reading. Your Apple Watch makes one from brisk outdoor walks, runs and hikes." The question was: the sentence "Take a few brisk outdoor walks with your watch" also meets people
  who use a wheelchair. Apple names only outdoor walks, runs and hikes as the workouts a cardio fitness reading comes from, so they may never
  get one; until 3.7.0 they had a number from the other signals. The app reads wheelchair use from Health (`HealthProfileFacts.usesWheelchair`),
  so the page could say to them "Body age needs a cardio fitness reading. Apple Watch makes one from outdoor walks, runs and hikes." and ask
  for nothing. Not built here.

## Decisions

1. **The simulation shows both formulas on the same people.** The rows named `OLD` in `tools/age-sim/watch_error.py` are the old discounts
   with the new reference, not today's formula, and no row said how many read 5 or more years younger. A last block prints today's
   formula with its own reference beside 3.8.0. The lines that were there print the same figures as before.
2. **Two versions, two steps.** 3.7.1 is the rule for when there is a number (plan 4.3) on 3.7.0's arithmetic; 3.8.0 is the four changes
   of 4.1. If Roger says no to the formula, 3.7.1's rule and arithmetic ship with the new page ("If Roger says no" below): the plan's 4.8
   wants the state "no cardio fitness reading" in that case too.
3. **The first weeks' sleeping heart rate is the nights' mean** (preregistration, section 10). Without it the first number would have
   come after 15 nights instead of 7, and never for someone who wears the watch three nights a week. For twenty simulated people the step
   from the mean to the trend, in the fourth week, was 0.13 years at most.
4. **Someone without a number is asked for at every written settlement**, not once per cycle: the day's first settlement can be provisional,
   and the second one brings the scored night. The event log gets a row only when the answer changes, because `ageWeekly` events are never
   deleted and the page reads the latest.
5. **The integer lag and the body shape are stored only by a week with a released number.** Before, a calibrating week saved both rows
   unchanged but with the new engine version on them. The one-time change of 3.8.0 is recognised by that version, so a week without a
   number must not touch the row.
6. **Cardio fitness is named before the nights** when both are missing: the sentence for the nights promises a body age after a week.
7. **The report's haze sentence** said "Body age is still calibrating". It also stands for somebody whose last fitness reading is too old
   now, so it says "Body age is waiting for more readings". Nothing in the app shows this sentence yet; it is stored with a report.
8. **The integer lag keeps the formula's own number; only what is shown stops at 18.** So a birthday moves a young person's number with
   the next week's estimate, without the usual wait. Until that Monday the page adds the stored difference to the new age: someone who stood
   at 18 on the day before turning 21 reads 19 for up to six days, then 18 again. Left as it is; it needs a very fit person under 22. The
   early number has the same floor. Someone who is not 18 yet has their own age for a floor.
9. **What "holds for 90 days" means, reading by reading:** the mean of the last 60 days' estimates; when there are none, the latest one of
   the last 90 days that was not taken in heat, with one reading's spread, and never marked old. The offset of a lab value is taken
   against the same counted reading; the two settings sentences about it follow ("recent estimates", "the last 90 days").
10. **The one-time change is recognised by the version on the stored lag row.** The week never moves back, and the body shape goes on
    smoothing from where it was: the figure does not jump.
11. **The chart starts again, and says so only to those who had another formula.** The plan has "From this formula on" under every chart
    with fewer than 12 weeks. To someone new, whose line starts where their numbers start, the sentence would speak of a formula they never
    had. So the series marks the day the formula in force begins only when older weeks with a number were left out of the window
    (`AnnotationKind.formulaChange`), and the page shows the line for that mark. The week of the update shows its new number; with one
    week there is no chart yet, so the quiet line under the number says it: "New formula, so your number may have jumped. From here it
    moves over months." (`WeeklyAgeLine.isFirstWeekOfNewFormula`).
12. **The replay lab and `lr-inspect` section 8 keep 0.5 for sleep regularity**, the factor of the versions they are about, so the recorded
    section can be reproduced. The plan expected the lab's years column to move; 3.8.0's years are those times 1.6.
13. **The two reference tables differ by 5 to 12 mL/kg/min**, not by 6 to 10 as the preregistration and the research page say. The
    specification has the right figure; the preregistration stays as it was committed.
14. **The golden bit patterns were read on Linux** and are pinned for both platforms. The Mac decides if it disagrees.
15. **Methods.** The shrinkage factor is told with microlives, the only place left that reads it. The sentences on a "middle build" and on
    how a range is shown are gone with what they described. One paragraph says that the formula changed with 3.8.0.
16. **What an estimate stored by 3.7.0 or earlier still needs** (it did not say) is cardio fitness, when it calibrates without a counted
    reading: the page asks for the walks, not for a week of nights, until the next settlement works the week out again.
17. **The picture's body shape has a second reader.** The plan's 4.6 says that only the placeholder figure draws it. The painted figure of
    the classic Home takes its lean and the length of its step from it as well (`RigPoseSource.parameters`); the cane is the placeholder's
    alone, and the drawn figure of the scene Home reads none of it. Nothing had to change: the shape follows the number over months (half of
    the way in four weeks), so somebody whose number goes from 2 to 6 years younger has a figure that stands 2 degrees straighter and steps a
    tenth longer some months after the update. Without a number the figure has the middle shape, as it has while the app calibrates, and its
    own shape again when the number is back.

## For Roger: two tables

Made-up people only: fitness spread as in the American registry the new formula compares with, read by a watch with the error the
validation studies found. `python3 tools/age-sim/everyday.py` prints both. The number is before any lag.

**How often the number falls on the real age**

| The number shown is | Today (3.7) | 3.8.0 |
|---|---|---|
| exactly the real age | 12% | 14% |
| 1 year off | 25% | 26% |
| 2 to 4 years off | 53% | 49% |
| 5 years off or more | 9% | 12% |
| of these, older | 9% | 7% |
| of these, younger | 0% | 5% |

**What everyday people read** (today → **3.8.0**). "Not fit": a fifth of people the same age and sex are less fit. "Fit": a fifth are fitter. In
brackets what the watch reads.

| | not fit | in the middle | fit |
|---|---|---|---|
| man of 30 | 34 → **33** (VO₂ max 34, 58 bpm) | 33 → **31** (VO₂ max 40, 56 bpm) | 31 → **29** (VO₂ max 46, 54 bpm) |
| woman of 30 | 33 → **32** (VO₂ max 28, 61 bpm) | 32 → **30** (VO₂ max 33, 59 bpm) | 30 → **28** (VO₂ max 38, 57 bpm) |
| man of 45 | 49 → **47** (VO₂ max 30, 58 bpm) | 47 → **45** (VO₂ max 35, 56 bpm) | 46 → **44** (VO₂ max 41, 54 bpm) |
| woman of 45 | 48 → **46** (VO₂ max 24, 61 bpm) | 47 → **44** (VO₂ max 28, 59 bpm) | 46 → **43** (VO₂ max 32, 57 bpm) |
| man of 60 | 63 → **62** (VO₂ max 26, 58 bpm) | 62 → **60** (VO₂ max 30, 56 bpm) | 61 → **58** (VO₂ max 35, 54 bpm) |
| woman of 60 | 62 → **60** (VO₂ max 22, 61 bpm) | 61 → **59** (VO₂ max 25, 59 bpm) | 61 → **57** (VO₂ max 28, 57 bpm) |

In plain words: today a typical person reads one to three years older than they are, and even a fit man of 30 reads 31. With 3.8.0 a typical
person reads within a year of their real age, and a fit one reads younger. The number falls on the real age or next to it about as often as
today (37% now, 40% then). It is not a sharper measurement than before: the watch's fitness reading is as uncertain as it was.

## If Roger says no

The launch then ships the new page on 3.7.1's arithmetic: the two waits stay, the four changes and the floor at 18 go. Tried out on
25 December and undone again:

1. `git revert` of `39df1b43` (Methods, the specification, the settings sentences): one conflict, in `MethodsContent.swift`, the paragraph on
   "The formula changed with age engine 3.8.0". It goes. Three passages come back **without** a conflict, in both languages, and are not
   true any more, because the new page stays: that Home "keeps your body age hidden until you choose to show it" and the page "adds the
   likely range"; "The likely range on the Body age page (for example 35–39)"; and that the figure is "drawn slightly faded" when the range
   is wide (its opacity is 1 since the new page). Take them out again.
2. `git revert` of `1b2d6856` (the engine): one small conflict each in `BaselineAgeEstimate.swift` (keep `stillNeeds`; the early number has no floor any
   more, so `EarlyBodyAgeEstimate` reads `earlyDelta` without the age), `SeriesInputsAssembler.swift`, `MicrolifeConverterTests.swift`,
   `WeeklyAgeUpdaterTests.swift`, `AgeIntervalPropagatorTests.swift` and `docs/architecture.md`; and three files to delete,
   `BodyAgeWeeks.swift` with its tests and `BodyAgeComparisonTests.swift`. The mark `AnnotationKind.formulaChange`, the line under the
   chart and the quiet line of the first week lose their source and go too.
3. If a build with 3.8.0 has been on a phone, call the result 3.9.0, not 3.7.1, so that the store never goes back to a version it has seen.
   On such a phone the number needs up to two weeks to come back. And there `BodyAgeWeeks.swift` has to stay, with the version turned
   round, so that the chart leaves out the weeks of 3.8.0: without it both formulas' weeks stand in one line and nothing says so.

## What other lanes must know

- **Lane D (the sample person):** `WeeklyAgeUpdater.update` has a new argument after `inputs`, `scoredNights:`. With 3.8.0 the sample man of 40
  (VO₂ max 47, 54 bpm, regularity 84) reads 37, "3 years younger than your real age, 40". His `ExamplePerson.estimate` needs
  `scoredNights: scoredNights` there, the 96 its gate counts; with fewer than 7 he would have no number.
  `CalibrationGate.isCalibrating` has a new first argument, `ageYears:`: walking speed holds the gate from 50 only.
- **Everyone:** without cardio fitness there is no number and no early number (`BaselineAgeEstimate.missing`, `stillNeeds`); ask
  `BodyAgeFigures.state` and nothing else.
- **The lead:** `CHANGELOG.md`, `docs/progress.md` and the decision list are not touched here.

## Checks

| Command | Result |
|---|---|
| `python3 tools/age-sim/golden.py` | the ten people of the plan's 4.5, the sample person and today's two goldens, as the plan has them |
| `python3 tools/age-sim/simulate.py`, `watch_error.py` | the plan's 4.4, and the table of the preregistration's section 5 |
| Linux tests of 3.7.1 (`AgeEngineTests`, `IngestionTests`, `ReportCopyTests`), 25 December, 08:20 UTC | 440 tests in 61 suites passed; the Mac-only packages type-check without an error or a warning |
| Linux tests of 3.8.0 (the same, and `SRITallyTests`, `ActionEngineTests`, `InsightsTests`), 08:44 UTC | 818 tests in 123 suites passed, the plan's table 4.5 among them to 1e-5 |
| `python3 tools/age-sim/everyday.py` | the two tables above |
| Linux tests of the merged tree (`c4de2949`), what this lane touches and every guard (`AgeEngineTests`, `IngestionTests`, `InsightsTests`, `AppPresentationTests`, `SRITallyTests`, `SceneEngineTests`, `VitalsCoreTests`, `ActionEngineTests`, `Guard`), 13:15 UTC | 1,617 tests in 267 suites, one failure, not this lane's: `DynamicTypeSourceGuardTests` on `App/Home/Scene/SceneSampleChrome.swift`, on the lead's list already |
| Type-check against the stub SDKs, 12:49 and 13:16 UTC: `InspectCore`, the Mac-only part of Ingestion, SceneRendering, the app in Debug, and the tests of AppCore, AppPresentation, InspectCore and Ingestion | no error and no warning, after one missing import in `BodyAgeOneNumberTests` |
| `MethodsContentTests` and `BodyAgeComparisonTests`, which the package builds on a Mac only, as copies on Linux, 12:42 UTC | passed |
| `python3 tools/strings.py check`, `python3 tools/repo-check/repo_check.py` | clean; no broken link in a file of this lane |

## For the Mac round and the phone

On the Mac (these compile only there; here they are type-checked):

- `AgeServiceTests`, `SettlementAgeAndCatchUpTests`, `InspectCoreTests`, `MethodsContentTests`, `BodyAgeOneNumberTests`.
- `AgeEnginePackageTests.goldenValues`: three bit patterns read on Linux. If the Mac prints others, the Mac's go in.
- `swift run -c release EngineReplayCLI --preset full --sri-only`, and `--preset holdout --sri-only`: the lab's sections on sleep regularity
  must come out as they are recorded, apart from the version line.
- `lr-inspect` on a copy of the phone's store: section 5 has the table "新旧公式对照", one real week through both formulas. That is the table
  Roger decides on.

On the phone, after the update:

- The number changes once, at the first settlement, and then moves slowly as before. The figure's posture does not jump that day.
- The chart is gone for a week, then comes back with two weeks and "From this formula on" under it.
- Methods, "How body age is figured": the last paragraph says that the formula changed.
- With Health's cardio fitness switched off for the app (or none for 90 days): "Body age needs a recent cardio fitness reading…" in the
  number's place, on the page, the card and the classic Home.
