# Clear first minute, lane D: the first launch

Lane D of [the plan](../plans/2026-12-24-clear-first-minute.md) (D-UI-25), on branch `claude/clear-first-launch`, cut from `claude/clear-first-minute` at
`42d8f9a7`. Begun just after midnight on 25 December 2026 in Seattle. Every check here ran on Linux; how anything looks, feels or sounds on a phone waits
for the Mac round and is listed at the end.

## What this lane builds

- Plan 3.1 with 3.10 (f) and 3.11: in the builds that draw the scene Home, a fresh install opens on a painted sample day with three choices (Rested, Usual,
  Worn out) in place of the six-page tour. Health is asked only after "Use my data"; "Look around first" asks for nothing, that day and at every later launch.
- Plan 3.2: until the person's own first picture exists, the sample day stands where the blank grid page stood, with one honest line about where the
  person's own day is.
- Plan 3.9, first row: "How it works" in Settings opens the same page again, with "Close".
- The three sample days as data (`Sources/AppPresentation/Example/`), and the pure mapping of the status line (`SampleStatus`).
- The public (Release) build and a Debug build on the classic Home keep their present first run.

## State

- **Done:** the three sample days as data, one story each, with a test for each thing a touch can read, their share of usual and their steps held to the
  rules every surface prints them with; what the page shows in each mode (`SampleHomePlan`), what it says about the person's own day (`SampleStatus`),
  when it stands on Home and how one page gives way to the next (`SceneHomePageKind`); what was said about Health (`HealthChoice`) and the one way to begin
  with it (`startUsingHealth()`); the first run that begins on the sample, as a flow and a model (`OnboardingFlow`, `OnboardingModel`, `startsOnSample`);
  Home's model follows a first picture that is on its way (`followFirstPicture()`).
- **Done, the app half:** the sample page on lane C's key row and page (`SampleHomeScreen`, `SampleDays`), the page before Apple's sheet (`UseMyDataPage`),
  "What do I need?" (`FirstRunNeedsPage`), the row in Settings, and the switch on Home (`SceneScreenContent.turnPage`).
- **Done:** UI tests (`SampleDayTests`, 10 tests), the tour's 15 stops and 6 audits, on a launch scenario of their own (`homeLookingAround`) and a DEBUG count
  of what the system was asked for (`-DVRequestMark YES`). They are type-checked here and run only on a Mac.
- **Done, last:** the advice in a sample day's report, the status that goes on following the history, and the old first run's words, links and rule taken out
  of the scene Home (see "Decisions").
- **Merged:** the integration branch at `10d065ca`, with all eight lanes in it (the sample person has the 96 nights AgeEngine 3.8.0 asks for and reads 37,
  "3 years younger than your real age, 40").
- **After the merge (from 9:00 on 25 December):** the hole of the late permission is closed (finding 3 of the review of this lane; see
  "Health allowed late" below), and so are the review's six other findings on this lane, one commit each ("The review's findings"). The integration
  branch holds all of it (`3ff41db5`).
- **Next:** the Mac round and the phone, at the end of this note.
- **Open:** see "Left as it is" below.

### Files outside this lane's list

Changed here because a line of the plan ends in them; each change is small and additive unless it says otherwise.

- **Lane C:** `Scene/SceneScreenModel.swift` (`hasReadPicture`, `followFirstPicture()`), `Scene/SceneChrome.swift` and `SceneChromeInputs.swift` (`hasReadPicture`).
  Once that lane was done, in a commit of its own that only takes away: `Scene/SceneHomeSketch.swift`, `App/Home/Scene/SceneHomeOverlay.swift`, and the
  comments that named the old first run in `HomeScenePage.swift`, `HomeStyle.swift` and `Sources/SceneRendering/SceneTextColumn.swift`.
- **Lane F's pages:** `App/Home/Detail/HomeDetailSheet.swift`, `App/Notebook/DetailSheetFrame.swift`, `NotebookCard.swift`, `HealthAccessPanel.swift`,
  `Hub/NotebookHubSheet.swift` (the stamp "Sample day", the page "What do I need?", "Use my data" where Health was put off).
- **The app's shell:** `App/Root/AppRootView.swift`, `App/AppEnvironment+Data.swift`, `App/Adapters/HealthObserverAdapter.swift`, `App/Chrome/AccessibilityID.swift` (four new,
  `Scene.firstRunWhenLink` gone).
- **Shared logic:** `Sources/AppCore/DataRights/AppStateBackup.swift` (documentation), `Settings/HomePreferences.swift`, `Sources/AppPresentation/Ports/HealthAccessPort.swift`,
  `Connect/HealthAccessModel.swift`, `Motion/NotebookMotion.swift`.
- **The backfill, for the late permission:** `Sources/Ingestion/Backfill/BackfillService.swift`, `BackfillPlanner+LateAccess.swift` (new),
  `BackfillResourceProgress.swift` (`scored`, an optional count), `AppleNight/AppleNightHistory.swift` (`scoredNights`).
- **The review's findings:** `Sources/HealthKitSource/HealthKitSource.swift` (`forgetSources()`), `Sources/Storage/VitalsStore.swift` (`settlementCount()`),
  `Sources/AppCore/Scene/FirstDayPicture.swift` (new).
- **Tests and tools:** `Tests/VitalsCoreTests/BuildVariantGuardTests.swift`, `App/Debug/UITest/*`, `UITests/HomeTests.swift`, `UITests/AccessibilityAuditTests.swift`, `UITests/Support/*`, `Package.swift` (one comment),
  `tools/linux-check/Package.swift.linux`, `tools/check-release-harness.sh`, `docs/schemas/app-group-values.schema.json`.

### Left as it is

- **A kind of data without which nights still count is not noticed when it is allowed late.** See the table under "Health allowed late".

### Health allowed late

iOS never says whether reading was allowed: a refusal reads like an empty record. So the first import completed with nothing for whoever refused, and
nothing else ever brought the nights from before the day they allowed it (nothing in iOS or here hands them over: a settlement reads 72 hours,
`AppleNightlyReader.recentWindow`; its catch-up needs a stored cycle to start from, `CatchUpPlanner.cycleFetchStart`; the observers only settle).

**Now** a finished import that found no night that counts looks once more at each run (`BackfillPlanner.looksAgain`). With such a night it starts over in the
same run and goes the way of the first one. "Counts" is scored, and that covers sleep allowed without heart rate too. In a foreground trigger this comes
before the settlement (`OnboardingPipelineHold.foregroundReadsFirst`), so the first picture is drawn once, against the whole history. The sentence turns by
itself: `SampleStatus` goes on asking while there is no night, and nights beside a finished import that had none read as "Drawing your own day now",
never as "Your own day comes today".

What a person who allows only a part gets, once they allow the rest:

| Refused at first | What they see | After allowing it |
|---|---|---|
| everything, or sleep | "No nights found yet" | the whole history, at the next return to the app |
| heart rate, not sleep | the same: no night has a score | the same |
| heart rate variability | their own picture, with a dashed road | the last 72 hours of nights at once, then every new one. The road needs 28 nights with it, so it stays dashed for up to four weeks |
| steps | their own picture, with the person at the foot of the hill | the days settled from then on; the weeks before stay without steps |

The last two are left: noticing them means storing which kinds the finished import had and comparing them at each run, more than a few lines.

**What the look costs** a person without a watch: `HealthKitSource.appleNightRead` asks which sources wrote sleep, one `HKSourceQuery`, and returns when none is
an Apple Watch. For a source it has not told apart yet (`com.apple.health.<UUID>`, an iPhone's own sleep schedule) it reads one sample, once per run of
the app. A person with a watch and no sleep recorded pays two queries more. Only nights without heart rate cost more, six or seven queries a night, and
for those the look goes back 72 hours, not 90 days. The runs: each return to the app, an unlock while the app is alive, a background refresh, a change of the
entitlement. The observers do not run it.

**Known and left:** where an unlock or an observer settles before the person comes back to the app, the first picture comes from at most three nights and is drawn
once more after the history is read.

### The review's findings

An independent review read this lane to its end on 25 December. Each finding was checked against the code first; each has its own commit.

- **Refusing everything led to "Add your birthday and sex in Health"** (true). HealthKit gives a refused birthday as one that is not set, and that sentence came
  before every other, so "No nights found yet" and "What do I need?" were never reached. Now it is asked for only beside nights (`SampleStatus.make`), and
  while the probe still looks the line says "Drawing your own day now". Settings, You: where a detail is missing, the footnote says that access may be
  turned off. What App Review's phone sees is again what [public-test.md](../release/public-test.md) promises: the sample, and what it needs.
- **After "Delete all data" an unlock on the first screen read and stored 90 days of Health** (true: iOS still allowed it, and the handler asked nobody). The
  consent has two questions now: may Health be asked for (`HealthConsent.admitsHealth`), and may it be read (`admitsReading`), which nobody has allowed
  before the first screen is answered. Every door that reads asks the second one, and so does the only way into the trigger hub (`AppEnvironment.hub`):
  the foreground, the live refresh, an observer, an unlock, a check-in. "Look around first" said after an earlier "Use my data" forgets what was built and
  read, as "Delete all data" does (`forgetHealth()`), and the sample stands also beside a picture that was settled before. The source lists go too:
  a focus session begun from the widget read the day through them. `HealthConsentGuardTests` holds all of it at the source. Left: a history read that is
  already running when "Look around first" is tapped (possible only when the app was closed between "Use my data" and Home) runs to its end, and the
  widget keeps a picture settled before.
- **On the first day an old night was drawn as last night** (true, however old the night: the settlement after the import takes the newest one on record).
  Installed on Friday with the watch last worn from Monday to Tuesday, a person read "Your own day comes tomorrow", and then their own page took the
  sample's place with "Last night: slept less". Now the sample and its sentence stay while the only settled picture is of a night that had been over for
  more than 20 hours when the history was read (`FirstDayPicture`; the span is `AppCoreConstants.Scene.maximumAwakeSpan`, the same as the sentence's). It
  is judged at the reading and not now: a person who had their own picture on the first day and leaves the watch off the night after keeps it. The scene
  Home alone: the classic one has no sample, so there the old picture is the better page. Ordinary days and the widget are lane E's half.
- **A sheet that went away without an answer left "Drawing your own day now" standing until the next launch** (true by the code: the run kept its one request,
  and every button waited for it. How iOS ends a request whose sheet is swiped away, or under which the phone is locked, is for the phone to show). Once the
  sheet has gone iOS is asked whether it would still ask (`learnHealthAnswer()`; where it cannot say, the next return to the app asks it again). If so the
  request is forgotten and the sample stands as after "Look around first", with "Use my data"; that button and "Allow access" in Settings ask again
  (`askForHealthAgain()`). A return to the app does not, because the sheet's going away is one; the next launch does, as before. Reading is not held back
  by it: iOS says the same of a person with a year of days when one new kind of data is not decided yet.
- **Sleep allowed, heart rate not** (true: a night counts with a score, and that needs heart rate). "What do I need?" has a fourth row: "Allow both sleep and
  heart rate in Health. With only one, no night counts."
- **Settings, You, while looking around** (true: three times "Not read yet", and "Read again from Health" did nothing). "Use my data" stands in its place, with
  the page of the sample's button behind it, and after an unanswered sheet too, unless a detail is on record.

## Decisions

Chosen here because the plan does not say.

- **One person, one body age.** The five example days (three samples, two of the classic example) are the same person's (`ExamplePerson`), and the body age
  on each is worked out by the real formula from their measurements. A typed-in number would contradict the formula at its next change.
- **Worn out has one cause a night can show.** Woken at 5:30 after 5 h 50 min asleep, the second short night; the hill is steep because all seven nights are
  under the usual, which the test holds.
- **The day's sentence is the action engine's own** (`ActionCopy`), so the samples follow any later change of its words.
- **The status promises nothing it cannot know** (`SampleStatus.make`): "No nights found yet" and "Wear your watch tonight" come before "Drawing your own
  day now", because the reading goes on for minutes with steps alone and a rule that fills up would promise a picture today.
- **Two closed sets of days** (`ExampleHome.ClassicDay`, `SampleDay`) in place of one list: neither screen can be asked for a day it does not have.
- **Rested ends at about 8,300 steps, not 9,100.** The fact under a walk ("That brings today to about 8,300 steps") is the typical day plus 100 steps a
  minute, and it has to equal the "of about" under the steps (3.13 g). A person whose walk is 25 minutes long has a typical day of 5,800 (goal 8,000), so
  both days with a walk come to 8,300.
- **The share of usual comes from the nights themselves**, through `ReadinessSummary.percentOffUsual()`: 9, 0 and -21. Nothing is typed in.
- **The consent sits at the doors to Health**, not in the callers (`AppEnvironment.admitsHealth`, `admitsHealthReading`): the two requests, the preparation
  (which also registers the observers), the profile, the history, the trigger hub. A launch, a widget button, a background task and the observers are held alike.
- **"Use my data" registers the first day's order in the same turn as the choice is stored** (`firstDayReplay`), so that coming back to the app from
  Apple's sheet waits for the history instead of settling a first picture without it. A person who left the app meanwhile gets the foreground work on
  coming back; before, the end of a long replay marked the app as in the foreground.
- **An imported backup ends "Look around first"**: Home then shows a history of one's own, and Health is asked for as at any launch.
- **While Health is put off it reads as not requested**, also where iOS kept an answer from before "Delete all data": the button that asks has to stand.
- **Connecting WHOOP while Health is put off reads nothing** (Internal builds only); "Use my data" starts both.
- **The first own picture waits for a calm moment**: 0.6 s after nothing covers Home any more, because a sheet that has just been closed is still on its way
  down. Between a person's own page and the locked one nothing is turned; they change at once, as they did.
- **The probe is silent while nobody knows**: with Health put off, and while Apple's sheet stands unanswered, it says nothing at all, never "No nights found
  yet". An answer without a night is kept for 30 seconds instead of ten minutes: whoever reads it may be in the Health app just now, allowing it.
- **The public build installed over a beta forgets "Look around first"**: it has no sample day and so no "Use my data"; it asks as at any launch.
- **While waiting the header keeps Details and Settings** (plan 3.2 and the preview's sixth screen; the table over `SceneSampleChrome` says Details is
  missing there). Details opens over the sample, stamped "Sample day" on every page.
- **The sample is there from the first frame** wherever it is known to be needed: `AppRootView` builds the first day before the app shows anything on a
  first launch and after "Look around first". Only a launch while the person's own day is on its way shows the notebook's paper for a moment, because
  whether a picture exists is known only once the store has been read; the sample then comes in over 0.2 s.
- **A focus session always has the person's own page**, also before their first picture: the session's words and its end button belong there. The sample
  comes back when the session ends.
- **The first run ends on the sample without an empty page in between** (`SceneHomePageKind`, `comesFromSample`): someone who has just come from it cannot
  have a picture, so nothing has to be read first.
- **UI tests count what the system is asked for.** A sheet that does not come cannot be seen by a test, so the stubs for Health and notifications count
  their calls and a DEBUG element tells the test. `-DVHealthSheet dismissed` lets the first sheet end without an answer. Four identifiers were missing and are new: `Sample.checkHealth`, `Sample.detailsStamp`, `Root.requests`, `Settings.useMyData`.
- **A choice lasts for the run of the app.** At the next launch the sample begins on Rested again; nothing about it is stored.
- **A widget's link to an answer does nothing on a sample day**: the answers there are not the person's.
- **"How do you feel?" from the sample is stored with what the person's own Home would have shown** (`checkInExposure` of their own model), never with the
  sample's sky.
- **Before the store has been read once, Home says nothing about a first picture** (`SceneChromeInputs.hasReadPicture`), on both Homes. Without it a cold launch
  could say for an instant that the first picture is on its way, also to someone who has pictures; under Reduce Motion it stood there before the sample came.
- **The guard over `SceneHome.isChosen` holds a closed list now** (`BuildVariantGuardTests`): six files ask which Home a build draws, because the sample day,
  its first launch and "How it works" belong to the scene Home alone. Which Home is drawn is still chosen in one file.
- **The scene Home says nothing of a first run any more.** A sample day stands there until the first own picture and says where it is, so the two links ("See
  an example", "What to expect"), the history's thin rule from Home's own line and the sentence "Your first picture arrives ..." are gone from the scene page.
  Two instants could still show them: a launch before the store has been read, and the fade in which the page gives way to the sample (also when a focus
  session ends before the first picture). The classic Home of the public build keeps its first run.
- **A sample day's report carries its advice, with what asked for it** (`ExampleDay.ActionStep.source`). Without it a touch on the sample's sentence opened
  Details instead of answering ("That brings today to about 8,300 steps"), and the Steps page had no reason for the walk. On the classic example the Steps
  page now shows the day's walk too, as it does with a real report.
- **A Debug build that sells and draws the scene Home** (`-DVHome scene`) keeps the trial page after the Health page; no build that ships has both.

## Checks

| Commit | Command | Result |
|---|---|---|
| the sample days | package built for real on Linux (scratch), `ExampleHomeTests`, `ExampleSampleDayTests` | 19 tests passed |
| the sample days | type-check: AppPresentation, AppPresentationTests, app debug | 0 errors, 0 warnings |
| the status and the plan | `SampleStatusTests`, `SampleHomePlanTests` (scratch package of the pure files) | 12 tests passed |
| page kind, consent, flow | `SceneHomePageKindTests`, `HealthConsentTests`, `OnboardingFlowTests` and the two above (scratch package) | 33 tests passed |
| page kind, consent, flow | type-check: AppCore, AppPresentation, SceneRendering with its tests | 0 errors, 0 warnings |
| the app half | type-check: app debug | 0 errors, 0 warnings |
| the app half | type-check: AppCoreTests, AppPresentationTests, SceneRenderingTests | 0 errors, 0 warnings |
| the app half | 16 suites of AppCore and AppPresentation run for real (scratch package; the two tests that need a real store are left out) | 160 tests passed |
| the joined tree | VitalsCoreTests whole, with the source guards and the catalogue's tests (scratch package) | 297 tests passed; one guard was changed, below |
| the words over the picture | arithmetic with the app's fonts and the picture's own geometry, both languages (scratch) | every text of the first screen, the status and the answers stands above the person without scrolling from 375 x 667 up; on 320 x 568 five English ones scroll |
| the last tree, `26cb834c` | type-check: app in Debug, Beta, Internal and Release, widget in Debug, AppCoreTests, AppPresentationTests | 0 errors, 0 warnings |
| the last tree, `26cb834c` | AppPresentationTests but for the two suites that need a real store, and six suites of AppCore, run for real (scratch package) | 612 tests in 100 suites passed |
| the last tree, `26cb834c` | VitalsCoreTests whole but for the third-party guard and the holidays, with the source guards and the catalogue's tests (scratch package) | 312 tests in 60 suites passed |
| the last tree, with the stub's `accuracy:` | type-check: UI tests | 8 errors, all of the three kinds only Linux has (`run-all.sh` names them), 0 warnings |
| the last tree | `strings.py check`; `repo_check.py` | consistent; 183 link findings, every one into a folder this checkout leaves out, nothing else |
| Health allowed late (`5121a4b3`) | 22 suites of Ingestion, AppCore and AppPresentation run for real, the store included (scratch package) | 230 tests passed |
| Health allowed late | type-check: app in the four configurations, AppPresentationTests, IngestionTests | 0 errors, 0 warnings |
| a refusal, "Delete all data" (`4d054545`, `09fafa0c`) | type-check: app in the four configurations, AppCoreTests, AppPresentationTests | 0 errors, 0 warnings |
| the other four findings, before the merge | type-check: app in the four configurations; UI tests | 0 errors, 0 warnings; the same 8 errors as above |
| the merged tree, `3ff41db5` | the Linux check, filtered to the suites of the findings | 58 tests in 10 suites passed |
| the merged tree, `3ff41db5` | VitalsCoreTests as above, with the source guards | 322 of 323 tests passed; the one that failed named a comment of another lane (`FigureAgeAdvice.swift`), mended on the integration branch in `ec704ce3` |
| the merged tree, `3ff41db5` | the suites of the findings in Ingestion, AppCore and AppPresentation run for real, `FirstDayPictureTests` among them (scratch package) | 175 tests in 27 suites passed |

Not run here: a type-check of the merged tree, the full Linux tests and `run-all.sh` (the lead runs them on the joined tree), and everything that needs
a Mac.

## For the Mac round and the phone

On a phone with the Beta build, a fresh install (delete the app first; "Delete all data" is the second way):

1. **The first frame is the painted Rested day, and the person walks.** No blank paper before it, no veil, no sheet. The opening sentence stands clear of the
   status bar, "Rested" is marked, and nothing written touches the person. Look at how long it takes from the tap on the icon.
2. **Rested, Usual, Worn out:** the picture turns within about a third of a second; hill, sky and person change together, without a flash of paper between two.
3. **"Look around first":** no system sheet that day, at the next launch, after a restart of the phone, after "How do you feel?" and after "Start focus". Touch
   the road, the sky, the person and the three cells; open Details, every page in it says "Sample day".
4. **"Use my data", "Continue":** Apple's Health sheet once, then the sample again with one line about one's own day, no blank page in between. Leave the app
   while the sheet stands and come back. Refuse everything: "No nights found yet", then "What do I need?" and its button into the Health app.
5. **The first own picture** comes in over 0.6 s on its own when it is ready, never under an open sheet, and the sample does not come back after it. With a watch
   that has nights in Health this takes minutes; note how many.
6. **A tester who already has pictures** updates and sees no change, and "How it works" in Settings opens the same page with "Close" alone.
7. Reduce Motion (days change at once), VoiceOver (order: sentence, choices, buttons; the marked choice is said as selected), the largest text sizes, dark
   appearance (the card under the picture), an iPhone SE.
8. **No old words in between:** start the app again while your own day is on its way, and end a focus session begun before the first picture. The page that
   gives way to the sample shows no "Your first picture arrives ..." and no "What to expect", also with Reduce Motion.
9. **Health allowed late:** refuse everything in Apple's sheet, wait until "No nights found yet" stands, then turn everything on in the Health app (Sharing,
   Apps, Longroad) and come back. The line turns to "Drawing your own day now" and the own picture comes in the same run of the app, with the weeks behind it
   in Details. The same with sleep alone allowed at first, and heart rate afterwards.
10. **"Delete all data", then leave the first screen alone:** lock the phone, unlock it, wait a minute, tap "Look around first". The sample stands, no picture of
    one's own takes its place, and Settings, Apple Health offers "Allow access".
11. **Installed without last night on record** (the watch off for two nights, then a fresh install): the sample stands all day with "Your own day comes
    tomorrow", and one's own picture comes the morning after a night with the watch.
12. **Apple's sheet swiped away**, and once more with the phone locked while it stands: the sample stands with "Use my data" and no sentence about one's own
    day, the sheet does not come back by itself, and the button brings it back. If "Drawing your own day now" stands instead, iOS did not end the request.

On the Mac: `SampleDayTests` (10 tests), `HomeTests.testSceneFirstRunIsTheSampleDay`, the six new audits (`testSampleFirstScreen`, `...Dark`, `testSampleLookingAround`,
`testSampleWhileWaiting`, `testUseMyData`, `testFirstRunNeeds`), the tour's 15 `sample-...` stops, `tools/check-release-harness.sh` on
the Release build (three new DEBUG arguments), and the full suites of AppCore and AppPresentation, which run only there.
