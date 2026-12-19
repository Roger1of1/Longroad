# UI plan, first day lane, part 1 (U-2, U-10; 21 November 2026)

The lane for change 2 (the first day, U-2) and U-10 of change 6 (the tour's picture page) of the UI plan
(`docs/plans/2026-11-21-ui-plan.md`), on `claude/ui-plan-first-day`, cut from `claude/ui-plan` at `521e1e52`. A first attempt
was lost with a reclaimed machine on 21 November 2026 before anything was pushed; this is the rebuild, started on 23 November
2026. The analysis, the design and the words below were decided in the first attempt and reviewed by the lead; they are not
reopened here. Every commit of this lane is pushed as it is made, and the "State" section at the end says where the work
stands: if this lane is interrupted, continue from it.

Nothing here has run on a Mac or a phone. AppCore, AppPresentation's models, the App and the UI tests do not run on Linux; what
was checked, and how, is in "Checks". Nothing here claims how a screen looks on a phone.

## Roger's decisions, quoted

- U-2, the onboarding's last page tells everyone "see you tomorrow morning" and "the first weeks are a sketch": "按建议" (as
  suggested): the page has two forms, by whether history was found; reading starts when Health access is granted; the same words
  change on Home's first-run line and page.
- U-10, the tour's picture page: "按你建议" (as you suggest): one page still, with two rows (the slope and the sky); focus is
  taught where it is first used; the page fits without scrolling; its example is drawn as the scene Home is.
- Taste that governs the words: "用户要确定性" (users want certainty): say what will happen, plainly; never promise what the
  data may not give.

## What is true in the code (verified against `521e1e52`)

- **The first launch's history.** `BackfillService` (Ingestion) reads back `BackfillPlanner.windowDays` (90) days in three
  phases, `.whoop` (the night history; for the Apple Watch night source the nights are read from HealthKit through
  `AppleNightlyReader`), `.health` (the daytime aggregates) and `.replay`. At the replay, when the history changed and there is
  a closed cycle, it needs an engine: without one it stops with the issue `.engineUnavailable` and the progress stays at
  `.replay` (`finish(_:engine:started:)`); with one it replays in full (`forceReplay`) and completes. When the history did not
  change (no nights), it completes without the engine. `run(engine:)` merges concurrent calls into the run in flight: a second
  caller gets the first caller's result, run with the first caller's engine.
- **The settlement after it.** `TriggerHub.continueBackfill()` runs the backfill with the engine through the pipeline gate and,
  when the run completed and changed the history (`requiresResettlement`), settles once as `.backfill` and refreshes the scene
  (`runBackfill`). `SettlementTrigger.backfill` is not merged into a settlement in flight; it waits and rewrites today.
- **The band's gate.** `EngineRunner` (step 1) feeds `ColdStartGate.activeLayers(scoredNights:daysSinceFirstScored:)` the gate
  feature's scored nights **before** day `t` (`scoredNightCount` of `Runner.gateFeatureKey` up to `t − 1`); the SWC band's layer
  is active from 28 (`EngineParameters.SWC.establishmentWindowCycles`). More than 60 days in a row without a scored night reset
  the count (`ColdStartGate.resetKind`, `coldStartResetMissingDays`). The band itself (`SWCBand.step`) also needs `t ≥ 28`, 14
  valid nights in `rows[t − 28 ..< t]` and enough valid nights in the last seven (5 before day 56, then 3); an unscored day has no
  tier.
- **The last onboarding page** (`App/Onboarding/FinaleStep.swift`) is the same for everyone: "The first weeks are a sketch",
  four stops (tomorrow morning with tomorrow's date and "See you then"; the first few weeks; after about a month, "After 28
  nights"; the months after). For a person whose Apple Watch already holds months of nights this is false: their first picture
  can come the day they install, with the slope already following their own normal.
- **Nothing reads the Apple Watch history while onboarding is on screen.** `AppEnvironment.appBecameActive()` returns before any
  pipeline until `preferences.onboardingCompleted`. Only `connectWhoop()` starts the backfill early (`startBackfill()`; the WHOOP
  page comes before the Health page, so normally there is no hub yet and it takes the no-hub branch
  `pipelineGate.perform { backfill.run(engine: nil) }`).
- **Onboarding is not free of side effects today.** The Health page's "Allow access" runs `ensureHealthReady()`, whose
  `prepareHealth()` builds the engine and the hub (`apply`) and starts the HealthKit observers (`startObserversIfNeeded`). An
  observer's delivery then reaches `observerDelivered(_:)`, which skips the readiness step before onboarding is completed but
  still calls `healthObserverFired` → `hub?.healthObserverFired(identifier:)`: a sleep delivery can settle, and a step or heart
  rate delivery refresh the scene and reload the widgets, while onboarding is on screen.
- **A trial admission can settle before "Get started"** (`entitlementChanged`, admitted with `from != nil`: the unlock trigger
  and `startBackfill()` through the hub, with the engine). Not changed by this lane (below, "Left open").
- **Home's first run** (`SceneChrome.firstRun`): without a settled snapshot, `.fetchingHistory` ("Getting your history", with
  the backfill's rule, `BackfillFill`) while the backfill is at `.whoop`, `.health` or `.replay`, else `.waitingForFirstScore`
  ("Your first hillside arrives after tomorrow morning's data"). Its page (`FirstRunDetailPage`) says the same as the old last
  page ("Your first hillside arrives after tomorrow morning's data", "What comes when": tomorrow, the first weeks, a month, the
  months after).

## What was decided (not reopened)

1. **The hold, for the observers only.** Before onboarding is completed an observer's delivery is counted
   (`ObserverDeliveryCounts`, not while a deletion is pending) and answered, and drives nothing
   (`OnboardingPipelineHold.deliveryDrivesHub`). "Get started" settles anyway. `entitlementChanged` is not changed.
2. **The history is read early, without the engine.** After the Health request during onboarding, and again on arriving at the
   last page, `readHistoryDuringOnboarding()` reads it through the pipeline gate with `backfill.run(engine: nil)`: it stops at
   the replay (`.engineUnavailable`). No settlement, no replay, no scene refresh, no widget reload, no notification. Apple Watch
   night source only (WHOOP reads early by itself), not while a deletion is pending
   (`OnboardingPipelineHold.readsHistoryEarly`). Where the gate does not admit pipelines (a locked entitlement), nothing is read,
   as before.
3. **The reorder at "Get started".** With a hub and the backfill at `.replay`: `continueBackfill()` first (the full replay and
   its one `.backfill` settlement), then `appBecameActive()`; otherwise today's order (`OnboardingPipelineHold.completion`). A hub
   run that joined the early read in flight and came back paused at the replay for want of the engine runs once more, with the
   engine (`runsAgainAfterJoining`).
4. **A read-only probe** (`probeNightHistory()`, cached ten minutes) reads the Apple Watch's nights in the backfill's window and
   counts them with the pure `AppleNightHistory.summary(of:)` (Ingestion): the gate's scored nights before the latest night's day,
   with the cold-start reset, and whether every condition of a drawn band holds that the nights alone can show. **Under-promise,
   never over-promise**: where the nights cannot show a condition (the labels that take nights out of the band), the band is
   not promised. Nothing is written.
5. **One pure model drives the words**, `FirstPictureOutlook` (AppPresentation, tested on Linux): `checking`, `noHistory`,
   `history(scoredNights, reading: inProgress(fill) | done, second: ownNormal | nightsToGo(n) | whenEnough, hasLastNight)`.
   `nightsToGo = max(1, 28 − scoredNightsBeforeLatest − (latestScored ? 1 : 0) + 1)`: the band is first drawn on the morning
   after the night that makes 28 before it (19 nights so far gives 10 more). It drives the last page, Home's first-run page and
   Home's first-run line.
6. **The last page's forms** (keys under `onboarding.finale.history.*`; numbers through placeholders only):
   - `noHistory`: the page as it is today.
   - `checking`: today's page, the first stop's sentence "Looking for earlier nights." / "正在找之前的记录。"
   - `history`, last night on record: title "Your first picture arrives today" / "第一张画，今天就到"; lead "Your watch already
     has a record of your nights. Longroad starts from there." / "你的手表里已经有夜里的记录，Longroad 就从这些记录画起。"
     Three stops: (1) the pen dot, "Today" / "今天" with today's date; reading: "Reading your last 90 days." /
     "正在读最近 90 天的记录。", note "In a moment" / "一会儿见", and the backfill's rule under the sentence; read: "Your last
     90 days are read." / "最近 90 天读完了。", note "All set" / "好了", no rule. (2) By `second`: `ownNormal`: "From today" /
     "从今天起", stamp "%lld nights on record" / "已有 %lld 晚记录", "The slope follows your own normal." / "坡度按你自己的常态
     画。"; `nightsToGo(n)`: "After %lld more nights" (plural forms; "After 1 more night") / "再戴 %lld 晚", stamp "%lld nights so
     far" / "已有 %lld 晚", "The slope starts to follow your own normal. Until then it's drawn dashed." / "坡度开始按你自己的
     常态画。在那之前，坡画成虚线。"; `whenEnough`: "Once there is enough on record" / "等记录够了", stamp "%lld nights so far"
     / "已有 %lld 晚", "When the nights on record are enough, the slope follows your own normal. Until then it's drawn dashed." /
     "夜里的记录够了，坡度就按你自己的常态画。在那之前，坡画成虚线。" (3) The page's existing last stop (the months after, body
     age).
   - `history`, no night from last night: title "Your first picture arrives tomorrow" / "第一张画，明早就到"; lead "Your watch
     has a record of your nights, but none from last night. Wear it tonight." / "你的手表里有夜里的记录，只是昨晚没有。今晚戴着
     睡吧。"; first stop "Tomorrow morning" with tomorrow's date, "The first picture, drawn from tonight and the nights before it."
     / "第一张画，从今晚和之前的夜画起。", the note of today's page ("See you then" / "明早见"); the second stop's label "From
     the first picture" / "从第一张画起", with the same stamps and sentences.
   - The page keeps its header label, its two cards and "Get started".
7. **U-10.** One page, two rows (the slope's four tiers; the sky's three states). The focus row and its fine print leave the
   tour. The example is drawn as the scene Home is: `SceneSamples` and `SceneView` in the medium composition (SceneRendering not
   touched), in a soft rounded piece instead of the torn `WashFrame`, with two notes in the scene Home's note style (a quiet name
   and its value, a thin leader with a dot): "Sky · Next few hours" / "天空 · 接下来几小时" at the sun, "Slope · Steep today" /
   "坡度 · 今天是陡坡" at the slope. The page fits 402 x 874 and 375 x 667 without scrolling.
8. **Focus is taught at its first use.** In the session card, until the first walk segment has begun once (`focusIntroduced`, a
   new additive preference): "When the page fills, stand up and walk, then come back to the book." / "这一页写满了，就起身走走，
   再回来接着读。" and the fine line "The lengths change a little each time, so Longroad learns which rhythm suits you. You can
   turn this off in Settings." / "每次读与走的时长会略有变化，Longroad 借此学出哪种节奏适合你。可以在设置里关掉。" Also on the
   classic Home's session entry (`SessionEntry.swift`), since Release has only that Home. Keys `focus.firstUse.body`,
   `focus.firstUse.fine`.

The engine, its outputs, purchases, the trial and `entitlementChanged` are not touched. Storage and preferences changes are
additive.

## Brief against the code

- The last page's header label is "First weeks" in English (`onboarding.finale.label`), not "The first weeks"; Chinese is
  "最初几周". The key is kept as it is.
- The existing last stop is "The months after" / "之后的几个月" (`onboarding.finale.later.*`), not "In the months after". Kept.
- The recovered `part2-brief.md` is a fragment of the recovery script, not the part 2 brief. Part 2 is not this lane's work.

## The mock

`docs/specs/ui-mocks/first-day/index.html` is the design source for the three screens (query: `screen=finale|tour|focus`,
`case=none|checking|reading|done|stale|incomplete` for the last page or `first|after` for focus, `n` the scored nights so far, `second` to
force the second stop, `fill`, `lang=en|zh`). The overview sheets beside it (`finale-*.jpg`, `tour-*.jpg`, `focus-*.jpg`) are its
renders at 402 x 874 (and 375 x 667 for the tour and focus), made with Chromium; they are a mock's, not the app's. Decisions made
on the renders:

- **The last page.** The history forms are the same page: the same label, cards, rules and dots; only the words and the number
  of stops change (three instead of four). The reading rule is the stop's width under its sentence, in the pen on the rule
  colour, as Home's backfill rule.
- **From checking to a form.** The probe starts when Health access is requested, pages before the last one, and its answer is
  kept ten minutes, so the page usually knows its form before it appears; "checking" is what it shows when it does not. When
  the answer arrives on screen, the card's content cross-fades and the card's height follows in the same animation (none
  with Reduce Motion); the first stop keeps its place, its pen dot and its date, so the eye is not moved. A form, once shown,
  is not taken back for "checking" on a later read.
- **The tour.** The example is a soft rounded piece the width of the page less 8 pt either side, its height 204/386 of its
  width but at most a quarter of the screen's height (so the 375 x 667 phone keeps both rows and Continue on screen); the
  notes are the scene Home's (a quiet name, the separator, the value in the main ink, 15 pt; a 16 pt leader at half the ink
  with a 2.2 pt dot): the sky's note left of the sun, the slope's under the slope's middle. "Example" stays top left.
- **Focus's first use.** The sentence sits under the entry's title, in body text; the fine line closes the entry, under the
  progress line. Both go once a walk has begun.

## Steps

0. This note.
1. The mock, `docs/specs/ui-mocks/first-day/index.html` (`screen=finale|tour|focus`, `case=none|checking|reading|done|stale`,
   `n`, `fill`, `lang=en|zh`), rendered at 402 x 874 and 375 x 667, with an overview JPEG per screen and language.
2. The pure rules and their tests (Linux): `OnboardingPipelineHold`, `AppleNightHistory` and `NightHistorySummary`,
   `FirstPictureOutlook` and its map from the summary and the backfill's progress, the parity test against the real engine, the
   entries in `tools/linux-check/Package.swift.linux`.
3. The pipeline: `AppEnvironment` (the hold, the reorder, the re-run after joining), `AppEnvironment+FirstDay.swift` (the early
   read, the probe), the ports and their fakes, the models reading the outlook, DEBUG `-DVFirstPicture <case>`.
4. The screens: `FinaleStep` by the outlook, `FirstRunDetailPage` and Home's first-run line, the tour page, focus's first use,
   strings, identifiers.
5. The UI tests and the screenshot tour (Mac-only).
6. Docs (`docs/architecture.md`, the specification where a sentence is now wrong) and this note's final form.

## The pipeline, thought through

- **What runs before Get started.** Health access requested → the probe and the early read start (`requestHealthAccess()`); the
  last page starts the early read again on arriving (`followFirstPicture()` → `readHistoryEarly()`). The early read is
  `pipelineGate.perform { backfill.run(engine: nil) }`: the night history and the daytime aggregates are stored, and the run stops
  at the replay with `.engineUnavailable`; nothing settles, replays, refreshes the scene, reloads widgets or notifies. A history
  without any change (no nights) completes without the engine, as it always could. Observer deliveries are counted and answered
  only. `connectWhoop()` and `entitlementChanged` are as before.
- **Get started, with the history read** (hub present, progress at `.replay`): `firstDayReplay` runs `continueBackfill()` through
  the hub: the source lists are refreshed, the backfill replays the whole history with the engine, completes, and the hub settles
  once as `.backfill` and refreshes the scene (one first picture, against the whole history); then `appBecameActive()` settles as
  `.foreground` (normally `alreadySettled`, or the day's first settlement when the backfill's one did not happen), schedules the
  deferred startup work and starts `startBackfill()`, which finds the backfill completed.
- **Home while the replay runs.** The root route follows `onboardingCompleted`, set before the replay, so Home is on screen at once:
  no settled snapshot, the progress at `.replay`, so the first-run line says "Getting your history" with the rule at 0.95
  (`BackfillFill`), and the first-run page the same; when the settlement's scene revision arrives (`continueBackfill()` bumps
  `sceneRevision` when the run required a resettlement), Home reloads and draws the first picture.
- **A scene-phase foreground trigger during the replay** (the person leaves and comes back): `appBecameActive()` runs its
  entitlement refresh and time-zone check, then waits for `firstDayReplay` before any Health or pipeline step, so the foreground
  settlement never runs before or beside the replay. `firstDayReplay` is set in the same main-actor turn as the flag (no suspension
  between them), so no trigger can slip between. The replay's own pipeline passes and the later foreground pass are of one hub's
  generation, as before.
- **A hub run that joins the early read.** `BackfillService.run` merges a concurrent call into the run in flight, which runs with
  the first caller's engine (nil): the hub's caller gets `.inProgress` at `.replay` with `.engineUnavailable` and runs once more
  (`runsAgainAfterJoining`), now with the engine. The early read that joins a hub run gets that run's result.
- **Without a hub** (no sex or date of birth in Health) or without the history read: today's order, unchanged.
- **Not tested on Linux**: `AppEnvironment` is App code. The decisions it asks are the pure `OnboardingPipelineHold`'s (tested);
  the ordering above is written down here and in the code's comments, and the next Mac round must show it (below).

## After the lead's review (23 November 2026)

- **A, the stale form over-promised** (and the brief with it): without last night every second stop read "From the first picture",
  so 19 nights said "From the first picture · 19 nights so far · The slope starts to follow…", a band the engine would not draw.
  Now the probe has a second answer, for tonight's day (`NightHistorySummary.scoredNightsBeforeTonight`,
  `bandExpectedAfterTonight`, `AppleNightHistory.summary(of:now:)`): the nights in hand with tonight's night appended, assumed
  worn, scored and carrying the slope's HRV (the assumption the count of nights already makes), on the later of the two days it
  could fall on (a night starting now; today's date), the band only when expected on both. `FirstPictureOutlook.make` judges the
  second stop for the latest night's day when last night is on record and scored, and for tonight's day otherwise; the count
  then is `max(1, 28 − scoredNightsBeforeTonight + 1)`, counting tonight. "From the first picture" is said only for `ownNormal`
  without a scored last night; a count keeps "After n more nights", `whenEnough` its own words. Tests: `AppleNightHistoryTests.
  tonight` and `tonightCandidates`, `FirstPictureOutlookTests.judgedForTonight`, and parity against the engine with tonight's
  night appended (right after; one missed night; three missed before day 56; a gap over 60 days; 27 and 28 nights then tonight's).
- **B, "today" needs a scored last night**: `FirstPictureOutlook.LastNight` is `scored` (today), `incomplete` (inside the window,
  not scored: the tomorrow form with its own lead, "Your watch has a record of your nights, but last night's isn't complete. Wear
  it tonight." / "你的手表里有夜里的记录，只是昨晚的还不完整。今晚戴着睡吧。", key `onboarding.finale.history.lead.incomplete`) or
  `none`. DEBUG `-DVFirstPicture incomplete`; form identifier `onboarding.finaleForm.incomplete`; tests in
  `FirstPictureOutlookTests.lastNightStates`, the UI test and the tour.
- **C, Home's line followed the old words without last night**: `HomeVerdictLine.firstPictureDay` (today or tomorrow, from
  `FirstPictureOutlook.firstPictureDay`) replaces the Bool; with a history the line says the last page's title, "…today" or
  "…tomorrow"; without one, as before.
- **D, Get started while the early read still reads.** What the person saw before this change: `completeOnboarding()` kept today's
  order when the backfill was at `.whoop` or `.health`, so the foreground trigger settled first, on the part of the history read so
  far, and drew a first picture (the gate's count, and so the band, from those nights only); then `startBackfill()` joined the
  read, ran again with the engine, replayed the whole history and settled again as `.backfill`, which rewrites the day: the picture
  could change under the person's eyes minutes after it appeared (a dashed slope turning solid, a tier moving). Now
  `OnboardingPipelineHold.completion(hasHub:backfillUnfinished:)` replays first for `.whoop`, `.health` and `.replay`:
  `continueBackfill()` joins the read, runs once more with the engine (or continues with it), replays and settles once; Home says
  "Getting your history" with the rule meanwhile; then the foreground trigger. A run that stops short (a locked phone) returns and
  the foreground trigger follows as before. Tests in `OnboardingPipelineHoldTests`.
- **E, the mock's proportions**: the last page's `case=none` render now matches `docs/ui-screenshots/onboarding-finale_en` and
  `_zh-Hans` line for line in every stop and in the wellness card (the text column at 72 pt, the cards 16 pt in, the stops' text
  56 pt into the card, body 16.2 pt, the pencil note 19 pt and set a line lower; in Chinese the note in a plain CJK face at 14.5 pt
  and the body at 15.5 pt, as Chromium's CJK fallback is wider than the phone's). "Reading your last 90 days." now stays on one
  line. The forms and the sheets were rendered again, with the stale form's count (review A) and the incomplete form (review B,
  `case=incomplete`). The Swift was not changed for this.
- **F, the motion**: `NotebookMotion` has no curve for a whole page changing, but the motion language has the primitive for words
  that give way to others, Home's verdict's `changesAsPaper` (old words fold in `Paper.fold`, the new settle `Paper.changeTravel`;
  a fade with Reduce Motion; nothing in the still mode). The last page's title block and road now use it, keyed by the form; the
  `.easeInOut(0.25)` literal is gone; `docs/specs/notebook-motion.md` has the page's row.
- **G**: an open copy question, in "Left open".

## Checks

Linux, this machine (Swift 6.2), `LINUX_CHECK_DIR=…/lc-lane3`:

- Step 2: `tools/linux-check/run.sh --filter "Onboarding|FirstPicture|AppleNightHistory"` (the slow type-check guard and the
  Python tools' tests skipped for this quick run): "Test run with 33 tests in 5 suites passed". Re-run in the same tree with
  per-test output, `swift test --skip-build --filter "AppleNightHistory|FirstPictureOutlook|OnboardingPipelineHold"`: 27 tests in
  4 suites passed, among them every parity case (27 to 30 nights; gaps of 61 and 60 days, and 33 nights after a 61-day gap; 20 of
  29 and 20 of 40 nights without HRV; a watch writing only SDNN; the latest night without a sleep RHR or not yet synced; 3 and 5
  valid nights in the last week; a watch change, 10 and 25 nights after it): the probe and the engine agree on the gate's count
  and on the band.

## What the next Mac round and a real phone must show

**The one check nobody has run** (the plan's "Done when" for change 2): a fresh install of the Beta on a phone whose Apple Watch
holds months of nights. Time it: Health access → the last page (does it show "Your first picture arrives today" and "Reading your
last 90 days" with a moving rule, then "All set"?) → Get started → how long until Home draws the first picture (the line says
"Getting your history" meanwhile). The word "today" stands or falls with this: if the replay takes minutes, or the settlement
does not draw that morning's picture, the wording must change before the Beta goes to Roger's professors. Also on a phone
without Apple Watch history: the page as before ("The first weeks are a sketch").

UI tests (new or changed): `OnboardingFlowTests.testTourFitsOneScreen` (standard and `-DVLayoutWidth 375x667`),
`testFinaleFollowsTheFirstPicture`, `testFreshInstallReachesSceneWithTrial` (two rows), `FocusSessionTests` (first-use lines;
`testFirstUseLinesAreNotOnAWalk`). Mac-only unit tests touched: `OnboardingModelTests` (four first-day tests, the tour's two rows),
`SceneScreenModelTests.firstPictureToday`, `SceneScreenFocusTests.firstUseUntilTheFirstWalk`, `AppStateBackupSchemaTests`
(`focusIntroduced` in the full sample), `OnboardingCatalogTests`, `CatalogCountNounTests`.

Screenshots to look at, beside the mock's sheets (`docs/specs/ui-mocks/first-day/*.jpg`):

1. `onboarding-finale` (unchanged words) and `onboarding-finale-checking|reading|done|own|stale`: the same page in every form;
   three stops with a history; the reading rule the stop's width under "Reading your last 90 days."; the pencil notes beside the
   first sentence; nothing clipped in Chinese.
2. `onboarding-tour`, `onboarding-tour-rows`, `onboarding-tour-small`: two rows, the example a rounded piece, "Sky · Next few hours"
   beside the sun and "Slope · Steep today" under the slope, each with its leader and dot touching the thing; on 375 x 667 both
   rows and Continue on screen (the picture smaller, the lead perhaps gone; `TourExampleSize`). The notes' places come from
   `SceneGeometry` and were never seen drawn: check they do not cover the figure or leave the piece.
3. `detail-firstRun-history`: the first-run page with "Your first picture arrives today", Today and "After 10 more nights".
4. `focus` (both Homes): the first-use sentence under "Read till the page is full" and the fine line closing the entry.

- Final, on the merged tree `bc776d37`: the app type-check on stub SDKs (`tools/linux-check/app-typecheck/run-all.sh`, every step):
  0 errors and 0 warnings everywhere but LongroadUITests, which has only its six known Linux-only errors (four
  `NSPredicate(format:)`, one `NSNumber` as `CVarArg`, one `executionTimeAllowance`); "58 logs, no expression over 2000 ms and no
  function body over 6000 ms"; "run-all status=0". Before it, on the screens' commit, the type-check had found three errors and
  four Swift 6 isolation warnings of this lane, all fixed (`d7707206`, `f55e7fe2`).
- Final, `tools/linux-check/run.sh` unfiltered on `bc776d37`: the simulator check's Python tests (49, 2 skipped; the widget bake's
  skipped: no numpy or fontTools), the slow type-check guard ("38 modules … no expression over 2000 ms and no function body over
  6000 ms"), then "Test run with 3265 tests in 474 suites passed after 1293.894 seconds", exit 0. No bitwise fingerprint test
  failed.
- `python3 tools/strings.py check`: "目录与源码一致".
- Not run here (Mac-only): AppCore and AppPresentation model tests, App, Widget, the UI tests, the screenshot tour.

## Left open

- **The count of nights to go assumes the coming nights carry what the band needs.** `nightsToGo(n)` (decided) promises the band
  after n more worn, scored nights; it cannot know whether those nights will carry HRV or whether the last week will have enough
  of them. The probe never promises a band the nights in hand do not show (the parity test holds it to the engine), but the count
  is a forecast of the gate only.
- **The public build before its trial.** Where the gate does not admit pipelines (a build with purchases, the trial not started),
  nothing is read early, the reading shows at 0 ("Reading your last 90 days"), and a person who leaves the trial page without
  starting it reaches the last page with the history form though their app will be locked. For the pricing lane, with the trial
  admission below.
- **Unused tour wash assets.** The tour no longer uses `WashFrame`; `WashMasks.tourExample` and the `tour-wash-*` images stay
  (removing them touches the watercolor asset tools). A cleanup once the new example is approved.
- **Focus's first use is noted from the session Home reads.** A walk begun in a session that ended before Home read it again
  (a widget or Shortcut session, Home not opened within its hold window) is not noted, and the lines show once more.
- **Stale-night wording.** "Last night" is a night that ended within 20 hours (`FirstPictureOutlook.lastNightWindow`, decided
  here); an unscored one is "incomplete" since the review (B). Tonight's day is judged on two candidates (A); a person who sleeps
  after midnight and before noon gets the earlier day's anchor, which the probe also checks.
- **"Hillside" or "picture" (copy question for Roger).** English says "hillside" in the strings that existed ("Your first
  hillside arrives after tomorrow morning's data", Home's first-run line and page) and "picture" in the new ones ("Your first
  picture arrives today"), while Chinese already says 画 on the last page. No existing string was changed here.
- **The trial admission** (`entitlementChanged`): in a build with purchases, a trial started on the trial page settles, starts
  the backfill through the hub (with the engine) and refreshes the scene before "Get started". For the pricing lane; this lane
  does not touch purchases or the trial.

## State

- Step 0 (this note): done.
- Step 1 (the mock and its overview sheets): done.
- Step 2 (the pure rules and their tests): done. `OnboardingPipelineHold` (AppPresentation), `AppleNightHistory` and
  `NightHistorySummary` (Ingestion), `FirstPictureOutlook` and its map from the summary and the backfill's progress
  (`FirstPictureOutlook+Ingestion.swift`); tests `AppleNightHistoryTests` (10), `AppleNightHistoryParityTests` (5, against the
  real engine), `FirstPictureOutlookTests` (7), `OnboardingPipelineHoldTests` (4), all run on Linux (see "Checks").
- Step 3 (the pipeline): done; its first type-check found three errors, fixed in the screens' commit (a test's `Sendable`
  closure, a missing `import VitalsCore`, `nightHistory()` declared twice for the two ports: now one witness in
  `AppEnvironment+FirstDay.swift`). `AppEnvironment.observerDelivered` holds deliveries before Get started; `completeOnboarding()` decides
  and runs the replay first as one task (`firstDayReplay`) that a scene-phase `appBecameActive()` waits for; `continueBackfill()`
  runs once more after joining the early read; `AppEnvironment+FirstDay.swift` has the early read and the probe (ten minutes'
  cache); `OnboardingPort` gains `nightHistory()`, `historyReadingProgress()` and `readHistoryEarly()`, `ScenePort` gains
  `nightHistory()`; `OnboardingModel.firstPicture` / `followFirstPicture()` and `SceneScreenModel.firstPicture` read the outlook;
  `HomeVerdictLine.picturesToday`; DEBUG `-DVFirstPicture none|checking|reading|done|stale|own` (`App/Debug/DebugFirstPicture.swift`,
  whole file in `#if DEBUG`, needle in `tools/check-release-harness.sh`). Model tests added (Mac-only): `OnboardingModelTests`
  (four first-day tests), `SceneScreenModelTests.firstPictureToday`.
- Step 4 (the screens): written. `FinaleStep` by the outlook (`FinaleHistoryStops`, the reading rule, the form's identifier
  `onboarding.finaleForm.<checking|noHistory|today|tomorrow>`, a 0.25 s cross-fade without Reduce Motion, `.task` following the
  outlook); `FirstRunDetailPage` and both Homes' first-run line (`FirstRunStatus.key(picturesToday:)`) from the same keys; the
  tour page with two rows, the example as a rounded piece with the scene Home's notes placed from `SceneGeometry`, sized by
  `TourExampleSize` (pure, Linux-tested) from the page's measured visible height (`onboardingVisibleHeight`, set by
  `OnboardingPage`); focus's first use (`FocusFirstUse`, pure, Linux-tested; `AppPreferences.focusIntroduced`, encoded only when
  true, in the schema and `AppStateBackupSchemaTests`' full sample, kept local on restore; `SceneScreenModel` writes it once a
  walk has begun; `SessionEntry(firstUse:)` on both Homes); 23 strings added (three with English plural forms), the six
  `onboarding.tour.focus.*` removed; catalogue tests updated.
- Step 5 (UI tests and the tour): written, Mac-only. `OnboardingFlowTests.testTourFitsOneScreen` (standard and 375 x 667) and
  `testFinaleFollowsTheFirstPicture` (six canned cases); `FocusSessionTests` asserts the first-use lines on a fresh session and
  `testFirstUseLinesAreNotOnAWalk`; screenshot tour: `onboarding-tour-rows` anchors on the weather row,
  `onboarding-tour-small`, `onboarding-finale-<checking|reading|done|own|stale>`, `detail-firstRun-history`.
- Step 6 (docs): `docs/architecture.md` section 4 ("The first day"), a dated line in the specification's 10.7.
- The lead's review of `96c9c078` (23 November 2026), seven items A to G, worked in "After the lead's review" below.
- Merged `claude/ui-plan` at `f89de07a` (lane 2, the scene Home's composition and the Notebook handle) as `bc776d37`: git merged it
  with no conflict (the files both lanes touched, `tools/check-release-harness.sh`, `tools/linux-check/Package.swift.linux`,
  `App/Home/Scene/HomeScenePage.swift`, `SceneHomeOverlay.swift`, `App/Chrome/AccessibilityID.swift`, `docs/architecture.md`,
  `Shared/Localizable.xcstrings`, merged line by line); checked by hand: both lanes' needles (`DVFirstPicture`;
  `NotebookOpensCount`, `LongroadNotebookOpens`) and comment blocks are in the harness, `firstUse:` and `firstPictureDay:` sit
  beside lane 2's handle and inset, `tools/strings.py check` is clean.
- All steps done on the merged tree; the checks below are its. Part 2 is not started.

# Part 2: the scene Home draws its own first-run and no-data states (U-1, steps 1 and 2)

Brief: the lead's part 2 brief of 23 November 2026. Branch merged with `claude/ui-plan` at `c9fa4162` (lanes 1, 2 and part 1)
as `0bcd3fa1`. Phase A is design only, in the prototype; Phase B is the Swift (step 1) and Phase C removes the Beta's switch
(step 2). The lead's go for B and C came with the Phase A look (23 November 2026).

## Phase A: the page before the paint (prototype)

`docs/specs/ui-mocks/product-v3/index.html` gains `?state=fetching|waiting|nosleep|pending|bloom` (with `day=none|today|tomorrow`
for `waiting`, `fill` for `fetching`, `last=1` for `pending`, `t` for `bloom`, `fig=pencil`); `comp=now` and the default are
unchanged. Renders (Chromium, not the app) are outside the repository, in the session's `uiplan/lane3-shots/part2/`: single PNGs
and per language a sheet at 402 x 874 (the classic first run, then the states, then the painted scene Home), one at 375 x 667 and
one at night.

- **The page.** The notebook's paper (its grid, no margin rule: the scene Home's words start at 22 pt and a rule would run
  through them) over the whole screen; the road as the pencil's dashed line at the scene Home's ground (0.75, lane 2's rule); the
  figure where it stands, at the scene Home's size, in colour once the day has data (spec 10.6, as the classic Home does) and in
  pencil without; the words where the verdict stands, the scene Home's verdict type, in the notebook's ink; the foot strip. No
  sky's piece, no notes, no handle while there is nothing to say. On the renders it reads as the painted scene Home's page before
  its paint: the same header, words, ground, figure and strip in the same places. The middle of the page is empty paper where the
  painted page has its sky's piece; it reads as calm, not unfinished. The classic first run's card under a framed sketch is gone.
- **The paper follows the appearance** (the lead, 23 November 2026; it followed the time of day in the first renders): the sketch
  is the notebook's paper as everywhere else in the app, light in the light appearance and dark in the dark one at any hour, with
  the notebook's inks, pen and card, the header's date and buttons included. A person leaves onboarding's light paper and must
  not land on a dark page because it is 10 pm, and paint laid over paper is what a watercolour is. D-UI-17's light by the hour
  stays a rule for painted pictures. Renders: light and dark (`appearance=dark`).
- **The words.** Part 1's: "Getting your history" with the backfill's rule under it, the words column's width, the pen over a
  quiet rule; "Your first hillside arrives after tomorrow morning's data" (no history), "Your first picture arrives today" / "...
  tomorrow" (a history; `FirstRunStatus.key(firstPictureDay:)`). Both languages.
- **"See an example ›" and "What comes when ›"** under the words (and under the rule), in the pen, with the same chevron, on one
  line 24 pt apart where both fit, one under the other where they do not. The second (the lead's change: through the Notebook was
  two steps nobody would find) opens the first-run page as a sheet, as an entry does; its words are the page's own section title,
  under a key of its own. Only on the first-run states (reading history, waiting for the first picture), not on the no-sleep
  morning.
- **The handle** is not on the first run (the Notebook has nothing to show yet; the header's button stays). On a morning without
  a sleep record it shows as usual.
- **A morning without a sleep record** (a settled snapshot whose picture is a full sketch): the same paper page with its subtitle
  as the verdict ("Waiting on sleep data"), the one note that has something to say ("Day so far · 34%") and the handle.
- **Entitlement pending.** In the Internal and Beta builds (purchase-free) the entitlement starts unlocked and is never pending,
  so the scene Home never meets this state there; it can only occur in a DEBUG run with purchases. Drawn anyway: with
  `drawsLastScene` the last painted picture, the date and the header's buttons, nothing else (notes arrive whole or not at all: no
  leader without its words; no strip); without it (predicted locked) the paper, the road and the figure in pencil, no words and no
  strip, so nothing appears that the lock would take away.
- **From sketch to the first painted picture** (proposal, within `docs/specs/notebook-motion.md`, nothing new): the picture blooms
  over the paper with the opening's bloom (opacity 0 to 1 over 0.7 s from scale 0.985); the words change as paper
  (`changesAsPaper`: "Getting your history" folds, the day's verdict settles 4 pt); the why line, the notes and the handle arrive
  with the opening's verdict-card timing (0.25 s after the bloom starts, 35 ms apart). Once, when the first settled snapshot
  arrives on screen; a cold launch onto the painted page plays the opening as now. `state=bloom&t=0.5` is a still of it.

## Phase B: the Swift (U-1 step 1)

- **Which Home.** `SceneScreenContent.showsSceneHome` is now `SceneHome.isChosen && lockReason == nil`: where the scene Home is
  chosen it draws every unlocked state, the first run, a morning without a sleep record and the pending seconds included. The
  locked Home and the example keep their own pages.
- **What shows** is one pure decision, `SceneHomeSketch.plan` (AppPresentation, tested on Linux), from the chrome and whether
  the picture paints: on paper or not; words; notes (none, only those with a reading, all); handle; strip; "What comes when".
  **The first run is no settled picture** (`model.hasSettledSnapshot` false; the lead's review of `eb281ab2`), whatever the
  verdict's line says: a notice, a setup prompt or the trial's last-day line outrank `.firstRun` on that line and are likeliest
  then (a person who chose "Not now" on Health meets a setup prompt). `.firstRun` on the line always means no settled picture
  (`SceneChrome.firstRun` returns nil once there is one), so the two never disagree the other way. First run: words, the links, the strip; no notes, no handle. Morning without a sleep record: words, the notes that hold a
  reading (`SceneHomeWords.withReadingsOnly`), the handle, the strip. Pending: no words, notes, handle or strip; on the last
  painted scene the picture, the date and the header's buttons, else the paper and the pencil. The strip keeps its place while
  hidden (opacity), so nothing moves when it comes.
- **The picture.** `SceneHomePicture.context` sets `sketchesOnPage` when the picture does not paint: SceneRendering already
  leaves a full sketch's blank sky clear and keeps the appearance's paper and pencil (`WatercolorBackdrop`), so the dashed road
  and the figure are drawn as the framed sketch draws them, at the full-screen composition's ground and size. Under the picture
  is `NotebookPaper(.page, grid at Home's offset, no margin rule)`, always there (a painted picture covers it to every edge);
  since the first paint's bloom it is laid by `HomeScenePage.paintedPicture`, under the picture, so it stays while the picture
  changes.
  **No SceneRendering change, so no version bump**; the painted full-screen picture, the framed picture and the widgets take
  exactly the context they took before (only the scene Home's sketch passes `sketchesOnPage`).
- **The words on paper** take the notebook's inks in the appearance's colours (`NotebookColor.ink` / `ink2`, no veil), never
  `SceneInk` by daylight: the verdict, the why line, the notes, the list, the header's date and buttons, and the handle (its
  chalk in the dark appearance). Contrast on the page's paper (`NotebookColor.paper`, WCAG ratio, computed from the colour sets;
  the grid lines under the words not counted): ink 11.8 light / 12.3 dark, ink-2 6.3 / 7.1, the pen (links and the rule's fill)
  7.2 / 7.2; the rule's track (`NotebookColor.rule`) is 1.2 / 1.6, a quiet line as on the classic Home, its meaning carried by
  the pen's fill and by VoiceOver's three words.
- **First-run words** are part 1's (`FirstRunStatus.key(firstPictureDay:)` through `HomeVerdictLine`), with the backfill's rule
  from `HomeVerdictLine.backfillFill` under them (`BackfillRule`, 2 pt, the column's width), and its value spoken on the verdict
  as the classic Home speaks it (`QualitativeProgressValue`).
- **The two links**: `ExampleLink` while `HomeFrame.offersExample`, and "What comes when" (`scene.firstRun.whenLink`, "What comes
  when" / "什么时候有什么", the same words as `detail.firstRun.when`) in the pen with `LinkChevron`, which calls
  `actions.openDetail(.slope)`: during the first run the detail sheet opens `FirstRunDetailPage`, as an entry does. On one line
  24 pt apart (the links' own 6 pt insets and 12) where both fit, else one under the other (`RowOrColumnLayout`). Identifier
  `scene.firstRunWhenLink`.
- **Sketch to paint: the first paint blooms in session** (the lead, after `63de62c7`: the bloom is the opening's existing
  primitive and is wanted). When the picture goes from not painting to painting while the page is on screen (the first day's
  settlement), the painting blooms in over the paper with the opening's picture bloom (`Opening.bloom`, from
  `Opening.bloomScale`; no literal durations in the view) and the sketch fades out under it: the picture is identified by whether
  it paints (`.id`), the painting's insertion is opacity with the slight growth and the sketch's removal is opacity, on the paper
  that stays under both. The words change as paper (`changesAsPaper`); the why line, notes and handle simply come, no new stagger.
  When it plays is pure and tested (`NotebookMotion.Opening.paintBlooms`, `FirstPaintBloomTests`): only sketch to paint; not a
  page's first picture; not before the cold launch's opening has begun or while it plays (`Opening.sceneLength` from its start);
  not while the app is inactive, nor within `Opening.longestWait` of its becoming active, so what a return from the background
  read is simply there. With Reduce Motion a plain fade (`Reduced.fade`, through `NotebookMotionMode.movement`); in the still
  mode nothing. Painted to sketch: at once. The classic Home is not touched. docs/specs/notebook-motion.md, "The opening",
  says so. For the 0.7 s of the bloom two pictures are drawn (the sketch going, the painting coming).
- **UI tests**: `HomeTests.testSceneFirstRunHasItsWordsAndLinks` (words, both links, no notes, the strip; "What comes when"
  opens the first-run page as a sheet). The handle is hidden from accessibility on every page, so no UI query can see it; its
  absence on the first run is held by `SceneHomeSketchTests` and is to be seen in the `home-scene-firstRun` screenshots. Tour stops `home-scene-firstRun` (light and dark) and `home-scene-firstRun-small`
  (375 x 667). There is no UI-test scenario for a morning without a sleep record or for the pending seconds, so neither has a
  stop; both are left open below.

## Phase C: the switch goes (U-1 step 2)

- Removed: `HomeStyleSetting`, `HomeStyleRow`, `SceneHome.settingsRow` and its call in `SceneFocusSection`, the row's five
  strings (`settings.homeStyle.*`) and its identifier, the user-defaults key `LongroadHomeStyle` (a value an earlier Beta stored
  there is never read again; nothing deletes it), the release harness's two needles and their comment block, and the guard test
  case about them. The guard that only `SceneScreenContent` reads `SceneHome.isChosen` stays, as its own case.
- Under `LONGROAD_FREE` (Beta and Internal) the scene Home is the Home. Release still draws only the classic Home; `HomePage`
  stays, with its tests. The product v3 decision (ui-design-decisions.md, item 8) and the product v3 plan carry a dated line.
- **DEBUG keeps `-DVHome scene|classic`, classic by default.** Why: the UI suite's classic tests and screenshots stand for
  Release, which still draws the classic Home; turning DEBUG's default changes what almost every UI test sees, which needs a Mac
  round to settle. That is U-1 step 3. What step 3 must move: the default in `DebugLaunchScreen.homeStyleIsScene` (and its
  comment), `LaunchScenario.sceneHome()` / `sceneHomeArguments` (become the default; the classic tests then pass
  `-DVHome classic`), the tour's `home-*` and `home-scene*` stops (which pairs stay), `HomeTests` and `AccessibilityAuditTests`
  cases written for the classic Home, `example-homeLink` (taps `Scene.exampleLink`, which both Homes carry), and the
  `LaunchScenario+FreeBuild` runs.

## Checks (part 2)

Linux, this machine (Swift 6.2), `LINUX_CHECK_DIR=…/lc-lane3`:

- `tools/linux-check/run.sh --filter "SceneHomeSketch"` (quick run): 3 tests in 1 suite passed; after the first-run fix
  (`1bce27cf`; the chrome's five Foundation-only types added to the Linux manifest for it), 6 tests in 1 suite passed (the first
  run under eight different lines, painted and not; a settled picture under five; pending first).
- `tools/linux-check/run.sh --filter "BuildVariantGuard"` after Phase C (quick run): 14 tests in 1 suite passed.
- `tools/linux-check/app-typecheck/run-all.sh` after Phase B (`186709b4`'s tree): status 0; every App, Widget, package and
  test target 0 errors and 0 warnings except the UI tests' known Linux-only errors (the stub Foundation's `NSPredicate(format:)`,
  `NSNumber` as `CVarArg`, `executionTimeAllowance`); no expression over 2000 ms, no function body over 6000 ms.
- Final, on `1bce27cf`'s tree (the code as pushed; this note's commit changes only this file):
  `tools/linux-check/app-typecheck/run-all.sh`: status 0, the same picture (every target 0 errors, 0 warnings, except the UI
  tests' six known Linux-only errors: four `NSPredicate(format:)`, one `NSNumber` as `CVarArg`, one `executionTimeAllowance`);
  58 logs, no expression over 2000 ms, no function body over 6000 ms. Then one full `tools/linux-check/run.sh`: exit 0,
  "Test run with 3271 tests in 475 suites passed" (part 1's last full run: 3265 in 474); the Linux package's type-check time
  within its limits; the Python tools' tests that this python3 can run passed (the widget bake's and `build_figure_parts`
  skipped for want of numpy, Pillow and fontTools).

- The first paint's bloom (`f1d722c0`): `run.sh --filter "FirstPaint|NotebookMotion|SceneHomeSketch|MotionMemory"` (quick
  run): 35 tests in 4 suites passed. The first app type-check of it failed in all four configurations on
  `AnyTransition.scale(scale:)`, which the Linux stub SDK lacks; the growth is now `AnyTransition.modifier` with a `scaleEffect`
  (the same look, no stub change). Then on `f1d722c0`'s tree: `app-typecheck/run-all.sh` status 0 with only the six known
  Linux-only UI-test errors, no expression over 2000 ms, no function body over 6000 ms; one full `run.sh` (package code changed):
  exit 0, "Test run with 3275 tests in 476 suites passed".

## What the Mac round and a phone must show (part 2)

Nothing here has run on a Mac or a phone; nothing above says how a screen looks.

- **The first sight of the full-screen sketch**: no one has seen it drawn by the app. The scene Home's first run in a
  `-DVFreeBuild` run (or `-DVHome scene`), light and dark: the sketch on the notebook's paper,
  the road and figure in pencil at the full-screen ground and size, the words, rule and links legible, the two links on one line
  on the standard phone and wrapped where they do not fit (`home-scene-firstRun-small`), the strip at the foot. Whether
  `sketchesOnPage` with the full-screen composition draws as Phase A's renders do is the open question here: the framed sketch
  is the only one ever drawn on a device.
- "What comes when" opens the first-run page as a sheet; "See an example" opens the example.
- **Settings in a `-DVFreeBuild` run has no "Home" row** (Scene and focus section).
- A cold launch onto the first run plays the opening, once, as before.
- **The first paint's bloom.** No scenario produces it: every UI-test and `-DVFirstPicture` state is canned and static, and none
  settles a picture while Home is on screen. Nothing shows it but a real first day: a fresh install of the Beta on a phone whose
  watch holds nights, Get started, and watch Home when "Getting your history" gives way to the first picture (the painting should
  soak in over the paper in about 0.7 s, the sketch fading under it, no flash of an empty page, no second bloom if it lands
  during the opening; and with Reduce Motion a short fade). Also look at the figure's frame log (`-DVFrameLog`) across the bloom:
  two pictures are drawn for those 0.7 s, and the 30 fps cap must hold.

## Left open (part 2)

- **The order of arrival on a real first day.** A first run can paint (see "Follow-up: the first run's links on a painted
  picture" below; its links now take the words' ink). How often a person sees it, and for how long, depends on what arrives
  first after Get started: an observer's position refresh, a check-in, or the `.backfill` settlement. That is the phone check's
  to watch; no trigger was changed here.
- A morning without a sleep record and the pending seconds on the scene Home have no UI-test scenario and so no screenshot;
  they are reasoned from the code only.
- The return-from-background rule is a window: a paint read later than `Opening.longestWait` after the app becomes active
  blooms (the person is then looking at it). Whether reloads on return land inside that window on a phone is unmeasured.
- U-1 step 3 (DEBUG's default and the UI suite), as listed under Phase C.

## State (part 2)

- Phase A: done; the lead's three changes made and rendered again.
- Phase B: done (`e1450e82`, `72ad099b`, `186709b4`; the lead's first-run fix `1bce27cf`; the first paint's bloom
  `f1d722c0`). Phase C: done (`a6e25b77`, `eb281ab2`). The lead's reviews of `eb281ab2` and `63de62c7`: accepted, with the
  first-run fix, the UI test's nit and the bloom, all made.
- Checks: as above. Not merged; nothing has run on a Mac. Next: the lead merges, then a Mac round.
- Follow-up (24 November 2026): the pen's marks on a painted first run (the links, then the backfill's rule after the lead's
  review), done (`e63b6735`, `f32e31ed`, `83749dad`, `cda49e63`, `0833e78e`; see below). Merged into `claude/ui-plan` at
  `9ec56c25` after the lead's look at the renders and the diff; nothing has run on a Mac.

## Follow-up: the first run's links and the backfill's rule on a painted picture (24 November 2026)

The first run can paint while it still stands. `SceneService` writes an unsettled snapshot on any position refresh (T36), and
its sky is painted when this morning's main sleep is in the store (`SceneInputsBuilder.unsettledFacts(hasSleepRecord:)`); the
road stays dashed. `SceneHomeSketch.plan` then gives `onPaper == false` with the first run's words and links. The words took
`SceneInk` by the daylight the painting is lit at, with the veil; the two links stayed pen blue by the appearance: dark blue on a
night sky in the light appearance, light blue on a day sky in the dark one. The backfill's rule under "Getting your history"
(`BackfillRule`) had the same fault: its progress pen blue, its track the printed rule's colour, both by the appearance; and the
painted first run is likeliest exactly while it shows, during the first day's replay.

When it happens (read from the code, `3fa9a929`'s tree):

- During the first day's replay, an observer's step or heart-rate delivery: `AppEnvironment.observerDelivered` asks only
  `OnboardingPipelineHold.deliveryDrivesHub(onboardingCompleted:)` and does not wait for `firstDayReplay`; the hub's
  `healthObserverFired` runs `refreshScene(settlementChanged: false)`, which writes the unsettled snapshot
  (`SceneService.refreshPosition`). The gate does not hold it back: entries of one generation do not wait for each other.
- A check-in in the same window (Home and its strip are on screen during the replay): `TriggerHub.checkInRecorded` refreshes the
  position through the gate. The foreground live refresh, though, does not run in that window: `startLiveRefresh()` is called
  only at the end of `appBecameActive()`, after it has waited for `firstDayReplay`. (In a process relaunched while the backfill
  is unfinished, `appBecameActive()` runs the foreground trigger, then `startBackfill()` without waiting, then the live refresh,
  so there the live refresh can run beside the backfill.)
- All day, for a person whose first night was stored but could not be settled: every position refresh (observers, the live
  refresh, check-ins) writes an unsettled snapshot with the sky painted.

The rule: words on the painting take the painting's ink; pen blue and the printed rule belong to paper.

- `SceneHomeSketch.Plan.penTakesWordsInk` (pure, tested on Linux; first named `linksTakeWordsInk`, renamed when the rule
  joined): true when the page is not on paper; one property for the pen's marks in the words' column, the links and the rule.
  On a settled morning there are neither; the property then only says which ink such a mark would take.
- `NotebookLinkButtonStyle` takes an optional `ink`: nil is the pen, exactly as before (pressed on `pen-wash`); with an ink the
  label and chevron are that ink and the pressed wash is that ink at `inkWashOpacity` (0.08). `.notebookLink(_:showsChevron:ink:)`
  defaults it to nil, so no other call site changed. `ExampleLink` passes an optional ink on.
- `SceneHomeOverlay.firstRunLinks` gives both links `ink.primary` (the verdict block's words, zone `skyTop`, under its veil) when
  the plan says so.
- `BackfillRule` takes optional `progressInk` and `trackInk` (nil: the pen and the printed rule, as before; the classic Home,
  the onboarding's last page and the first-run page are unchanged). Over a painted picture the scene overlay gives it the
  words' ink for the progress and that ink at `SceneHomeOverlay.ruleTrackOpacity` for the track: 0.22, chosen on the renders
  so the progress reads clearly against it by day and at night, and 0.34 under Increase Contrast (as the handle's grabber
  grows stronger there).
- The prototype: `?state=painted` (the sky by `?time=`, the road dashed, no hill wash, notes or handle, the strip in the
  appearance's colours; the waiting words, or with `&words=fetching` "Getting your history" and the rule; `?links=pen` for the
  old pen-blue links and the old rule). Rendered and looked at: the waiting words by day and night in each appearance in
  Chinese, night in the light appearance in English and at 375 x 667; the rule at night in the light appearance in Chinese and
  English and by day in the dark appearance in Chinese; and both as they were before. Kept in the repository: the top of the
  night render in the light appearance, before (left) and after (right),
  [shots/first-run-painted-night-before-after.jpg](../specs/ui-mocks/product-v3/shots/first-run-painted-night-before-after.jpg)
  (`?state=painted&words=fetching&time=night`, with `&links=pen` for the left half).
- A screenshot: a home scenario `homeFirstRunPainted` (the first run's sample with a clear sky painted and the road dashed,
  `UITestReadouts.firstRunPainted`; its backfill is the first run's, half way, so its line is "Getting your history" with the
  rule) and the tour stop `home-scene-firstRunPainted` at 22:00 in the light appearance. It has not run: it needs the Mac
  round, which should show the words, the rule and both links in chalk on the night sky.

Checks, Linux, on `0833e78e`'s tree (the final code; the commit after it changes only documents), one at a time:

- `tools/linux-check/run.sh --filter SceneHomeSketchTests` (quick run): exit 0, "Test run with 7 tests in 1 suite passed".
- `tools/linux-check/app-typecheck/run-all.sh`: status 0; every App, Widget, package and test target 0 errors and 0 warnings
  except the UI tests' six known Linux-only errors (four `NSPredicate(format:)`, one `NSNumber` as `CVarArg`, one
  `executionTimeAllowance`); 58 logs, no expression over 2000 ms, no function body over 6000 ms.
- `python3 tools/strings.py check`: the catalog matches the sources (no string changed).
- Not run: the unfiltered `run.sh` (the lead's, on the merged tree).
