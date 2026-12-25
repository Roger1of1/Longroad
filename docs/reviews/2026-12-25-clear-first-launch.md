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
- **Done, not type-checked yet:** UI tests (`SampleDayTests`, 8 tests), the tour's 15 stops and 6 audits, on a launch scenario of their own
  (`homeLookingAround`) and a DEBUG count of what the system was asked for (`-DVRequestMark YES`).
- **Merged:** the integration branch at `3fc36c2d` (lane C's Home, AgeEngine 3.8.0: the sample person now has the 96 nights the formula asks for and reads
  37, "3 years younger than your real age, 40").
- **Next, in order:** the type-check and the filtered tests of the joined tree; the last checks.
- **Open:** nothing yet.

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
- **The consent sits at the doors to Health**, not in the callers (`AppEnvironment.admitsHealth`): the two requests, the preparation (which also
  registers the observers), the profile, the history. A launch, a widget button, a background task and the observers are held alike.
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
  their calls and a DEBUG element tells the test. Three identifiers were missing and are new: `Sample.checkHealth`, `Sample.detailsStamp`, `Root.requests`.
- **A choice lasts for the run of the app.** At the next launch the sample begins on Rested again; nothing about it is stored.
- **A widget's link to an answer does nothing on a sample day**: the answers there are not the person's.
- **"How do you feel?" from the sample is stored with what the person's own Home would have shown** (`checkInExposure` of their own model), never with the
  sample's sky.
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
| the app half | type-check of AppCoreTests and AppPresentationTests, `SceneScreenModelTests`, `AppPreferencesTests` and eleven more suites | running |

## For the Mac round and the phone

Nothing yet.
