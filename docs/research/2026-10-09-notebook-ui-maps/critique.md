# Critique: are the nine Field Notebook maps complete and consistent?

> Completeness critic, 2026-10-09. Read-only on `/home/user/Longroad` @ `6e8b368` (branch `claude/gifted-ride-wodtmy`, clean tree).
> Inputs read in full: `map-mock-home.md`, `map-mock-focus.md`, `map-mock-onboarding.md`, `map-mock-unlock-settings.md`,
> `map-mock-dark-states.md`, `map-code-inventory.md`, `map-ports-coverage.md`, `map-assets-fonts.md`, `map-doc-revisions.md`,
> plus `decisions.md` (owner answers, cited **A1…A12**) and the handoff `docs/plans/2026-10-09-ui-notebook-handoff.md`.
> Every claim marked **[verified]** was checked against the repository in this pass; the command or file:line is given.

---

## 0. Bottom line

The nine maps together are **close to complete**. Every mock surface has a map. Every Swift file under `App/`, `Widget/` and
`Shared/` has a fate. Almost every readout has a source or a gap class. What is missing is mostly **reconciliation**: the
maps propose different names for the same thing (IDs, key prefixes, ports), give conflicting recommendations on
five behaviours, and repeat the same open questions under different numbers. Sections 5 and 8 resolve that into one
canonical list.

The ten things the plan must settle first, most important first:

1. **The hard-rule exception list is unavoidable and longer than any one map says** (§8, first paragraph). At least 14 items reach
   past "port fields + pure functions in AppPresentation". Examples: a new readout loader model, an AppCore accessor for
   steps, deleting `GestureArbiter`/`TapKind`, changing the `SceneChrome.firstRun` predicate, a new `MethodsTopic`,
   `WidgetCopy` lines, and `Package.swift`. Get Roger's one-time approval in step 0, or the "approved" Home mock can't
   ship as drawn (Today's road steps, early estimate, backfill line).
2. **Start focus semantics are underdetermined** (§5 C1, C2). The focus map's "reuse `model.tap(.single…)`" path
   contradicts A1 (it always starts reading) and keeps `GestureArbiter` alive. "Fuse for reading only" can't be built:
   the kind is resolved inside `FocusSessionService.performStart` (`Sources/AppCore/Focus/FocusSessionService.swift:113`
   [verified]) after the fuse would have to start. Decide: fuse for every start, or no fuse.
3. **The locked Home is under-specified, and two maps contradict each other.** The unlock mock's locked Home (`homeLocked`,
   `unlock-settings-methods.html:767–787` [verified]) has **no entries and no Start focus**. Its whole scene is a
   button, "What's included in Longroad", which opens the paywall. So `PaywallRestoreTests.testLockedTapOnSceneOpensPaywall`
   can **stay**, but code-inventory and doc-revisions say to delete it and strike "锁定时单击场景开付费墙" from the spec.
   The mock also drops the in-progress session that R-P6-9 keeps on screen while locked
   (`App/Screens/SceneScreenContent.swift:14–16` [verified]) (§7 G1, G2).
4. **First-run and backfill need two signals, not one** (§5 C7). Since T36, both `firstRun` lines are dead
   (`SceneChrome.swift:78` `guard !inputs.hasSnapshot`; `SceneScreenModel.swift:199–203` reads the backfill only when
   `snapshot == nil` [verified]). The dark map's "unsettled snapshot" flag and the ports map's `backfillProgress()` each
   fix only half.
5. **Every Notebook view and most new logic compile only on the Mac.** That includes the ~20 proposed pure functions,
   because AppPresentation is Mac-only (`docs/architecture.md:177` [verified]). Each step therefore needs a ~40-minute
   owner round. CLAUDE.md allows Mac rounds only before a merge, so **make every step a merge unit** (§6).
6. **Step order 2 → 3 → 4 → 5 collides with shared components** (§6.2). Home hosts the focus panel, end sheet, check-in,
   landing card, lock card and the settings and paywall sheets. Onboarding (step 4) shares nine views with
   Settings/Paywall/Methods (step 5). A reordering is proposed.
7. **Fixtures**: `UITestFixtures.seed` writes only a snapshot and one notification record (`App/Debug/UITest/UITestFixtures.swift:33–68`
   [verified]). Without a DEBUG data source, every new screenshot and audit shows "not yet", and the side-by-side review
   with the mocks (handoff step 7) is meaningless. Decide this in step 1.
8. **The accessibility audit will likely reject the mock's single-line ellipsis entries** (§7 G3). The pseudo-language
   pass checks `.textClipped` and exempts only `UILabel` issues (`UITests/AccessibilityAuditTests.swift:91–92, 112`
   [verified]). SwiftUI `Text` truncated with `.lineLimit(1)` is not a `UILabel`.
9. **Dark mode is never screenshotted or audited by default.** The tour is light-only unless `DV_SCREENSHOT_TOUR_FULL=1`
   (`UITests/Support/ScreenshotTour.swift:6–8, 74–80` [verified]); the dark map says the opposite. The audit is light-only.
   Add explicit dark stops and dark audit cases, or the night tokens (and A12's outlined button) ship unverified.
10. **Where the design system lives.** The handoff puts it in `App/Notebook/` with fonts in the app only. The Live Activity
    (A3: same five figures) runs in the widget extension, which compiles only `Widget/` + `Shared/` (`project.yml:119–127`
    [verified]). Three maps recommend a `Shared/` slice. That revises the handoff, so it needs Roger's nod before step 1's
    plumbing.

---

## 1. What I verified, and corrections to the maps

| Claim (map) | Result | Evidence |
|---|---|---|
| `.custom(` forbidden in `App/` with no allowances; live allowances for `SceneChromeLine`, `SceneScreenContent`, `LockedOverlay` (all maps) | **true** | `Tests/VitalsCoreTests/DynamicTypeSourceGuardTests.swift:11–19, 25, 40` |
| No-digit prefixes `scene. focus. landing. widget. onboarding.tour.`; 11 key prefixes; `ui-strings-legacy.txt` must not exist | **true** | `UIStringCatalogTests.swift:25`, `StringCatalogFile.swift:23`, `tools/strings.py:40, 48, 203–204` |
| `CalibrationGate.gatePasses` internal, `isCalibrating` public | **true**. The ports map's "probe through `isCalibrating`" workaround is sound, because `isCalibrating` is a short-circuit AND of the four gates (`CalibrationGate.swift:18–37`). Prefer it over making `gatePasses` public (no engine file touched). | `Sources/AgeEngine/CalibrationGate.swift:18, 41` |
| `hidesAgeLine` default false | **true** | `Sources/AppCore/Settings/AppPreferences.swift:33` |
| `FocusPort.startFocus(_ kind: FocusKind)` non-optional; kind by recognizer only | **true** | `Sources/AppPresentation/Ports/FocusPort.swift:10`; `FocusSessionService.swift:113` |
| `FocusPanelState.fraction` internal | **true** | `Sources/AppPresentation/Focus/FocusPanelState.swift:38` |
| `GestureArbiter`/`TapKind` have no caller except `SceneScreenModel` | **true** (safe to delete with A1) | `grep -rln GestureArbiter Sources` → 3 files |
| AppPresentation can see `AgeWeeklyEvent` | **true** via `Ingestion` (`Package.swift:145`). `AgeEngine` is not an explicit dependency, so `import AgeEngine` for `BaselineAgeEstimate` fields needs the `Package.swift` edit the ports map names. | `Package.swift:141–155`; `Sources/Ingestion/Age/AgeWeeklyEvent.swift:9` |
| `UserProfileBuilder.ageYears` public (actual age) | **true** (Ingestion) | `Sources/Ingestion/Profile/UserProfileBuilder.swift:24` |
| `SeriesPoint.source` = current style source | **true** | `Sources/Insights/Series/MetricSeriesBuilder.swift:32` |
| CheckIn IDs | code-inventory uses constant names (`CheckIn.save`, `feel + ".4"`); focus map uses raw values. **Both right**: `checkIn.saveButton`, `checkIn.feelOption.N`, `checkIn.energyOption.N`. The plan should cite raw values. | `App/Chrome/AccessibilityID.swift:73–85` |
| "ScreenshotTour already loops light and dark" (dark map §12) | **false by default.** Only the full matrix does. `mac-close-out.sh --ui-tests` runs en + zh-Hans × light × default size. | `ScreenshotTour.swift:6–8, 74–80`; `tools/mac-close-out.sh:12` |
| Only one English slope "effort" | **true** (`onboarding.tour.slope.title`, 1 of 377 keys) | catalog scan |
| `MethodsContent` covers all topics; new § 10 needs a topic | **true**: 19 `MethodsTopic` cases, and the test requires `sections.count == allCases.count`. § 10 = a new AppCore enum case + section, in the same commit. | `Sources/AppCore/Settings/MethodsTopic.swift`; `Tests/AppCoreTests/MethodsContentTests.swift:16–28` |
| Forbidden-word risk in mock copy (home map checked a few words) | **Scanned all five mocks** against the three `ForbiddenList` tables. The only displayed hits are "medical" (disclaimer, must stay `MethodsContent.disclaimer`), "microlives" (Methods title) and "all-cause mortality" (Methods § 10 caption). The last two pass **only** under `methods.` keys or in `MethodsContent` (only the wellness list applies there). They fail if they land in a `detail.*`/`scene.*` key (tone and statistics lists). | `UIStringCatalogTests.swift:102–106`; `MethodsContentTests.swift:48`; scratch script `scratchpad/critique/forbid.py` |
| Portrait-only, iPhone-only | **true**. The Home layout need not handle landscape, but must flow on 375 pt wide devices. | `App/Info.plist:51–54`; `project.yml:51` |
| Apple-only unsettled snapshot says "Awaiting WHOOP score" (dark map) | **plausible, derivation confirmed**: `appleNight = AppleNightRecord.isAppleNight(CycleID(context.cycleID))` with `cycleID` = `"unsettled"` before the first settlement | `Sources/AppCore/Scene/SceneService.swift:214, 505` |

Minor map errors that don't change conclusions:
- code-inventory §0 marks `OnboardingHeader`, `OnboardingProgressDots` and `WhoopStepWriteNotice` as R. The onboarding map
  (§8) deletes them (D).
- focus map §7 says "`GestureArbiterTests` stays (arbiter untouched)". Under A1 the arbiter has no caller left, so it
  is deleted (code-inventory §6.1, doc-revisions §7.1 A).
- `docs/architecture.md:102` says AppPresentation imports SwiftUI/UIKit. It doesn't (`grep ^import Sources/AppPresentation`:
  AppCore, Foundation, Observation, VitalsCore, Ingestion, os, FocusSession, …). This is a doc nit, not a plan risk.

---

## 2. Check 1: every mock surface → current code → data source

`✓` = mapped with code target and data source; `△` = mapped, but a design or data gap remains (named); `✗` = not mapped.

| Mock / surface | Map | Current code | Data source | Status |
|---|---|---|---|---|
| **field-notebook**: Home header, date | home §2.1 | `SettingsButton`, none | clock | ✓ |
| Home scene card + tape | home §2.2 | `SceneScreenContent.sceneLayer` | `ScenePort` → `SceneScreenModel.parameters(at:)` | △ `.appScreen` is "app 满屏：唯一有肢体动画…" (`SceneCanvas.swift:16–17`), tuned for 402×874. In a 358×270 card it is a visual risk SceneRendering can't fix (off-limits) |
| Home today line | home §2.3, dark §7.1 | `SceneChromeLine` | `SceneChromeState` | △ `now`/`today` label (§5 C19), backfill line (§5 C7) |
| Four entries | home §2.4, ports §4 | none (new) | Insights/Scene/Experiment ports | △ road steps M; body-age early estimate P; weather after last transition U |
| Actions row | home §2.5, focus §2.1 | `BottomLinks`, `SessionPanel` End | `isSessionActive` | △ §5 C1–C3 |
| Four detail sheets | home §3, ports §5 | none (new) | as above | △ U items listed in ports §10 |
| **focus-and-feeling** p1 pending fuse | focus §2.1 | canvas gestures, `SceneChromeLine.pendingStart` | `SceneChromeState.pendingStart` | △ fuse decision |
| p2 reading / p3 walk / p4 exercise entries | focus §2.2–2.4 | `SessionPanel`, `SegmentRatingStrip`, `RatingFaces` | `FocusPanelState` | △ `nextWalkMinutes`, exercise trail rule |
| p5 end sheet | focus §2.5 | `SessionEndSheet` | `SessionEndSummary` + `model.session.cost` | △ `SessionEndFacts` |
| p6 check-in | focus §2.6 | `CheckInSheet` | `CheckInModel` (+ Insights for agreement) | △ stays open after Save vs `CheckInTests:26` "记下即收起" [verified] |
| p7/p8 landing cards | focus §2.7 | `NotificationLandingCard` | `NotificationLanding` | △ stamp (AppCore type) |
| p9 Live Activity, p10 island | focus §2.8–2.9 | `Widget/LiveActivity/*` (9 files) | `LiveActivityContent`, `WidgetCopy` | △ asset/font location; "Noted: Good" impossible |
| **first-launch** pages 1–10 + region sheet | onboarding §2–4 | `App/Onboarding/*` | `OnboardingModel`, `ProfileSettingsModel`, `PaywallModel` | △ credentials form unmocked; tour copy (A1) |
| **unlock-settings-methods** `p-pay` | unlock §4 | `App/Paywall/*` | `PaywallModel` | △ terms-above-button (R1), done state vs auto-dismiss |
| `p-lock` | unlock §5 | `LockedOverlay` | `LockPresentation` | △ see §7 G1–G2 |
| `p-set`, Night-data half sheet | unlock §6.0–6.7 | `App/Settings/*` | settings models | △ push vs sheet; "You" flattened |
| `p-rhy` | unlock §6.5 | `RhythmSettingsScreen` | `RhythmTableModel` | △ "default N", today tier |
| `p-data`, `p-del` | unlock §6.8–6.9 | `DataPage`, `DeleteAllConfirmationSheet` | data models | ✓ (rust dark value open) |
| `p-meth`, `p-meth2` (§ 9, § 10), `p-meth3` (§ 22) | unlock §7 | `App/Methods/*` | `MethodsModel`, `ExperimentStatusPort` | △ new § 10 topic (AppCore), stale SRI row |
| **night-and-home-states** p1–p3 dark Home/slope/weather | dark §5 | as Home | as Home | ✓ tokens; dark body/road sheets undrawn (token-derived) |
| p4 first run | dark §6.1 | `SceneChromeLine.firstRun` | `ScenePort` | △ unreachable today (§5 C7) |
| p5 calibrating | dark §6.2 | none | `ageWeekly` event (P) | △ port P3 |
| p6 steep + rain | dark §6.3 | as Home | as Home | ✓ |
| p7 Apple-only before/after sync | dark §6.4 | as Home | as Home | △ AppCore subtitle bug |

**Current surfaces with no mock that the plan must design from the system (consolidated from five maps):**
root launching and startup-failed page; setup prompts and the trial-ending line in the today slot; WHOOP
developer-credentials form (the **shipping** connect path, `connectMethod = .developerCredentials`); onboarding loading,
unsupported Health, and the unlock path in the trial step; paywall loading, unavailable, Ask to Buy, working and failures;
locked `refunded` and `pendingEntitlement`; Settings WHOOP page, Apple Health page, cross-source notice, alert layers,
hardware changes, VO₂ and RHR pages, privacy policy, passphrase sheet, diagnostics sheet, delete-incomplete, import and
journal results, WHOOP disconnect dialog; end sheet with rating off, empty sentence, user-ended exercise; check-in
failures and `latestToday`; landing `acuteEscalation` / revised; Home body-age opt-out; Home during the ≤ 5 s
pending-entitlement window; locked Home with a session running (§7 G2); a warning mark (today
`exclamationmark.triangle` in three files; no Notebook icon exists).

---

## 3. Check 2: every current view file accounted for

Result: **complete.** I diffed every basename under `App/`, `Widget/` and `Shared/` against `map-code-inventory.md`. The
only names it omits are non-view files covered by folder-level "K" verdicts: 17 `App/Adapters/*`, 12 `App/Ports/*`,
4 `App/AppEnvironment+*.swift`, and 12 `App/Debug/UITest/*` stubs, plus `AppEnvironment+Debug` and `DebugReport`. No view
in `App/Debug` uses the old chrome (`grep ChromeColors|ChromeMetrics|… App/Debug` → none [verified]). `DebugScreen`
stays as it is.

Fates the plan still has to make explicit:

| File | Ambiguity |
|---|---|
| `App/Screens/SceneScreen.swift` | keep, or rename `HomeScreen` (no test depends on it) |
| `App/Settings/NightSourceRow.swift` | today `Picker` + `.confirmationDialog`. The mock draws a half **sheet** ("Switch night data source?"). Keep the system dialog or build a `NotebookSheet` |
| `App/Settings/WhoopDisconnectDialog.swift` | inventory K (system dialog). No mock; fine if the plan says so |
| `App/Chrome/QualitativeProgressValue.swift` | inventory R/K\*; the dark map wants it reused for the backfill VoiceOver value. Move into `App/Notebook/` once |
| `App/Methods/Disclaimer.swift` | shared by finale, privacy policy and methods; dies only with the last of the three |
| `App/Chrome/AccessibilityID.swift` | keep, or move to `App/Notebook/` (then `project.yml:159` + `docs/architecture.md:23` in the same commit) |
| `Widget/Views/*` | K. The widget figure tap (`ShowAgeLineIntent`) depends on the open A4-widget question |

**Non-view code the redesign leaves dead.** Every map mentions some of these; none has the full list. Each needs an
explicit delete-or-keep decision, because "no dead code" conflicts with "AppCore / engines / SceneRendering unchanged":

| Symbol | Package | Dead after | Note |
|---|---|---|---|
| `GestureArbiter`, `TapKind` (+ `GestureArbiterTests`, 4) | AppCore | A1 | delete |
| `SceneScreenFrame.showsAgeLine(…)` (+ 1 test) | AppCore | A4 | delete |
| `AgeLineSpeech.announcement` (+ test) | AppCore | A4 | delete, unless the body-age entry reuses `spoken` |
| `SceneScreenFrame.parameters(…pendingReadingStart:)` and `noDataParameters(…pendingReadingStart:)` | AppCore | A1 if no fuse | parameter always false |
| `FocusConstants.sitDownCancelWindow` | **FocusSession (engine package)** | A1 if no fuse | engine-package edit, or a dead constant |
| `SceneSymbols.selfRating` | **SceneRendering (off-limits)** | A3, at the LA step (last users: `RatingFaces`, `CheckInSheet`, `RatingButtonsView`, `SegmentRatingButtonsView` [verified]) | needs an owner exception, or stays dead |
| `FocusActivityPresentation.figureParameters` | WidgetCore | LA uses pose assets | |
| `PaywallEntryPoint.sceneTap` | AppPresentation | only if the locked scene-hit is dropped (§7 G1) | |
| `ScenePort.backfillPhase()` | AppPresentation | replaced by `backfillProgress()` | replace, not add |
| keys `scene.action.*`, `scene.figure`, `scene.pendingStart` (no fuse), `focus.end` or its replacement, `landing.question`, `scene.checkIn.title`, `onboarding.progress %lld %lld`, `onboarding.notifications.strain/weekly/focus`, `scene.link.*` (unless reused) | catalog | per step | the dead-key test forces removal in the same commit; IDs that equal key strings (`scene.trialEndingSoon`, `root.startupFailed`) keep those keys "alive" in the scan |

---

## 4. Check 3: readouts → source; one consolidated gap register

### 4.1 Coverage

Every readout in the five mocks traces to A/D/P/M/U in `map-ports-coverage.md` §4–7, and the focus and unlock maps add
the end-sheet, landing, settings and methods rows. I found **no readout without a classification**. These were
classified in one map but missing from the others; carry them into the plan:

- "Today's report" selection by `wakeDay` (ports finding 2). Every Home/detail readout depends on it. No other map
  mentions it.
- The body-age **series** isn't filtered by opt-out (ports finding 10). It's a privacy bug-in-waiting for the detail chart.
- Readouts must follow `chrome.drawsLastScene` (locked and pending). This now matches the locked mock, which shows no entries.
- Enrichment lag: slope band is nil until `afterSettlement`. Use the series fallback.

### 4.2 Canonical port/function register

Pick these names once. The maps used 2–4 variants each.

| # | Need | Canonical proposal | Variants seen | Class |
|---|---|---|---|---|
| P1 | Early estimate + gate counts (A10) | `InsightsPort.latestAgeWeekly() async -> AgeWeeklyEvent?` (nil when opted out); `Package.swift` adds `AgeEngine` to AppPresentation and its tests | dark `AgeWeeklyReading` wrapper; code-inv `bodyAgeEstimate()` | P |
| P2 | Gate rows | `CalibrationChecklist.rows(_:)`, probing public `CalibrationGate.isCalibrating` (no engine edit) | dark: make `gatePasses` public, or duplicate | D |
| P3 | Early display | `EarlyBodyAgeEstimate.make(event:actualAge:)` → point/range + `BodyAgePresentation.classify` | dark P4 | D |
| P4 | Backfill fill (A11) | `ScenePort.backfillProgress() -> BackfillProgress?` **replacing** `backfillPhase()`; `BackfillFill.fraction(_:)` with recorded phase weights | dark P2 | P |
| P5 | First-run predicate | **both** P4 **and** `ScenePort` exposing that the latest snapshot is unsettled (adapter compares `cycleID` with `AppCoreConstants.Scene.unsettledCycleID`); `SceneChrome.firstRun` keys on "no settled snapshot" | dark P1 vs ports 8b | P + predicate change |
| P6 | Start focus by state (A1) | `FocusPort.startFocus()` (or `FocusKind?`, nil = auto) + `SceneScreenModel.startFocus()`; delete `tap(_:onFigure:)` | focus: reuse `tap(.single)` | port signature |
| P7 | Steps, chart, by-bedtime, cap, weather end | `ScenePort.todayDetail()` + **new AppCore accessor** `SceneService.todayDetail(at:)` | home "M"; ports #4 | **M** |
| P8 | Readout loader | one `@Observable HomeReadoutsModel` (Insights + Experiment + HealthAccess + Settings + Scene) + `FakeInsightsPort` | ports #6; code-inv §11 | model exception |
| P9 | Today line label | prefer a port or model fact (what `SubtitleComposer.systemState` saw) over string matching | ports `TodayLineLabel` (string match) vs dark P6 | P or U |
| P10 | Landing stamp | `NotificationLanding.deliverAt` (AppCore type), or derive from the id | focus, ports | P (AppCore) |
| P11 | Pure helpers | `TodayReport`, `SlopeRun`, `SlopeReadout`, `WeatherReadout`, `BodyAgeFigures`, `WeekIndexDate`, `SleepWindow`, `MicroMarkDomain`, `ConfidenceTally`, `DataSourceRows`, `TrialDates`, `SessionEndFacts`, `FocusPanelState.nextWalkMinutes`, `LandingMeasure`, `MethodsChapter` | as ports §9 | D |

All of P11 and P2/P3 live in AppPresentation and are **testable only on the Mac** (§6.1).

---

## 5. Check 4: contradictions between maps, and with decisions.md

| # | Topic | Maps disagree | Recommended resolution |
|---|---|---|---|
| C1 | How the button starts focus | focus §2.1 "zero model change via `model.tap(.single…)`" vs code-inv §6.2, ports 8c, doc-rev §7.1 "delete `tap`, port `startFocus()`" | Delete `tap`. The focus path breaks A1: `commitPendingReadingStart` always commits `.reading`. |
| C2 | 1.5 s fuse | focus: keep for reading only, exercise immediate; doc-rev Q-A, code-inv §6.3: ask | "Reading only" is **not buildable**: the kind is unknown until `performStart` runs, and the recognizer isn't on any port. Two options: fuse for every start, committing with nil kind (posture "walking to the rock" may then be wrong for exercise), or no fuse (drop tier 2, `scene.pendingStart`, 3 tests and `pendingReadingStart`). A1's "保持极简、减少手动操作" points to **no fuse**. |
| C3 | Start button ID | `scene.startFocusButton` (home, doc-rev) / `focus.startButton` (focus, code-inv) / `scene.startFocus` (dark) | One view; identifier `scene.startFocusButton` while idle and **`focus.endButton` while in session**, so `FocusSessionTests` keeps its anchor. |
| C4 | End label key | focus: change `focus.end` value to "End focus"; doc-rev: remove `focus.end`, reuse `scene.action.endFocus` or a new key | Keep `focus.end` (value → "End focus") and add `focus.start` "Start focus"; remove all `scene.action.*`. |
| C5 | Readout/detail key prefix | home: under `scene.` (`scene.entry.*`, `scene.detail.*`); dark: new `home.*` + `detail.*`; assets and doc-rev: a new prefix | **New prefixes `home.` and `detail.`**, outside the no-digit list, and still bind fixed numbers to engine constants. One commit touches `tools/strings.py:40`, `StringCatalogFile.swift:23`, `CONTRIBUTING.md:45` and spec §11.8. Also extend R-P6-36 source neutrality to them (`DataSourceRowsTests` plus a catalog check that `home.`/`detail.` values don't say WHOOP outside `detail.source.*`). |
| C6 | Entry and detail IDs | home `scene.entry.*`, `scene.detail.*`; dark `scene.entry.*`, `detail.*`; code-inv `scene.readout.*`, `detail.slope` | `scene.entry.{slope,weather,bodyAge,road}`, `scene.bodyAgeReveal`, `detail.sheet`, `detail.close`, `detail.{slope,weather,bodyAge,road}` (container per page), `detail.calibrationGate.<key>`. |
| C7 | First-run predicate | dark P1 (unsettled flag) vs ports 8b (backfill record) | Both (P4 + P5). `waitingForFirstScore` after backfill needs "unsettled"; `fetchingHistory` needs the phase. |
| C8 | Locked scene tap | unlock §5.4 keeps it (mock `scene-hit`); code-inv §15.1 and doc-rev §2.4 L993 / §7.2 delete it | Follow the mock: keep a scene-hit "What's included in Longroad" → paywall. Keep the test and `.sceneTap`, and **don't** strike it from the spec. A6 only changes the card's Unlock button. |
| C9 | `hidesAgeLine` semantics | home: "Tap to show / Hide on Home again" write `hidesAgeLine` (flip the default); ports U8: `hidesAgeLine` = permanently veiled; code-inv and doc-rev: `hidesAgeLine` removes the entry | A4 says the setting means "首页显示 / 隐藏年龄行". So: `hidesAgeLine` = **no body-age entry on Home**; the veil is per-visit view state (default veiled); "Hide on Home again" re-veils (view state). The default stays false, so no AppCore change. Flag the widget coupling (`WidgetCore/AgeLinePreference` reads the same key). |
| C10 | Calibrating entry veiled? | dark: veil only when there's a number (first run unveiled); home: veil the early estimate too | Agree with both: veil whenever a number exists, including the early estimate. |
| C11 | Calibrating chart | dark: keep "No age line yet"; doc-rev §6.4: "decide: chart early estimates" | P1 returns the **latest** event only. A line would need all `ageWeekly` events (another port read). Ship "No age line yet". |
| C12 | `check` icon | assets C1 and focus: onboarding/store seed 331; dark §11: take the dark `strokes.py` (seed 181) "as the base" | Seed 331 (store re-ink note). The dark copy is only the base for `pending`/`arrow-low`. |
| C13 | Onboarding page label key | onboarding: `onboarding.page %lld` "page %lld"; doc-rev: `onboarding.progress %lld` "Step %lld" | One key. Keep the ID `onboarding.progressDots`. |
| C14 | Trial terms | onboarding ledger (4 rows) vs paywall facts + verdict list (unlock R1) | One `TrialTerms` component carrying `Paywall.terms` and `Paywall.price`, used by both. |
| C15 | Settings container | unlock §6.0: pushed page (mock); everyone else assumes the sheet | Owner decision. If pushed: change Home navigation, `AppLink.scene`, `Locked.settingsButton`, and drop `Settings.doneButton`. |
| C16 | "You" section | mock flattens it into the root; tour stop `settings-profile` taps `Settings.profilePage` | Keep a profile page for the detail rows (VO₂, RHR, region, hardware changes), or move the IDs and update `ScreenshotTour`. |
| C17 | Design-system location | handoff `App/Notebook/` + app-only fonts; assets Q1, code-inv §14 and focus §2.8 recommend a `Shared/` slice | Owner decision before step 1. If `Shared/`: widen `DynamicTypeSourceGuardTests` to `["App","Shared","Widget"]`. Files in `Shared/` may import **only** what both targets link (no AppPresentation/Insights; `project.yml:119–135`). |
| C18 | Readouts under the session | focus: mock hides slope and body-age during reading, and road during the walk break; other maps silent | Treat it as a Home layout rule in the Home model (pure `HomeLayout.visibleEntries(session:)`), and test it. |
| C19 | `now`/`today` label | ports: pure string-matching function; dark: port field, warns string matching is fragile | A port or model fact, or always `today` (owner). |
| C20 | Locked state while a session runs | focus §2.1: End focus stays visible while locked (R-P6-9); unlock mock: "nothing from before" | R-P6-9 wins (the session is current, not "from before"). Show the session entry + End focus beside the lock card. See §7 G2. |

**Against decisions.md**, beyond what the maps flagged:
- A1's "或 HealthKit 有进行中锻炼". No map can source this. Ports 8c argues another app's live workout isn't observable
  (plausible). The plan must record "recognizer only" as the shipped rule and amend spec 10.5 L876.
- A2 vs the end-sheet facts row and "then walk 5 min". A2 bans timer digits only, and D-UI-8 allows readout numbers.
  Ask Roger once whether "then walk N min" counts as a timer.
- A7 "Sign in with WHOOP". The shipped connect is the credentials form (`OnboardingFlowTests` drives it). A7 applies only
  to the DEBUG one-tap button today, so the form's Notebook design is unmocked and unruled.
- A11 "同专注计时的形状". The reading timer is a page of filling lines; the dark mock draws a 2 pt rule. Treat the line as
  the shared shape (the Live Activity bar) and get a nod.

---

## 6. Check 5: Mac-only and ordering risks

### 6.1 What can be verified where

| Linux (`tools/linux-check/run.sh`), here | Mac only (owner, `tools/mac-close-out.sh`, ~40 min) |
|---|---|
| `VitalsCoreTests`: catalog (dead keys, digits, forbidden lists, prefixes), `DynamicTypeSourceGuardTests`, `OnboardingCatalogTests`, `PaywallCatalogTests`, `XcodeCatalogTests`, `ThirdPartyDependencyGuardTests`; proposed `NotebookMarkCatalogTests` and `NotebookFontTests`; `tools/notebook-icons/build.py --check`; pure packages (Insights, AgeEngine, SceneEngine, FocusSession, ActionEngine) | **all of** `App/`, `Widget/`, `Shared/`, UITests, AppPresentation (models + the ~20 new pure functions + `FakeInsightsPort`), AppCore (`SceneService.todayDetail`, `MethodsContent`, `MethodsTopic`), WidgetCore (`WidgetCopy`), SceneRendering, Storage, fixtures |

Consequences:
- **Nothing in the Notebook UI or its view logic gets a compile signal here.** Per CLAUDE.md, review statically line by
  line (sub-agents), and split long SwiftUI bodies and `Canvas` charts into small, explicitly typed pieces: a type-check
  timeout fails the whole target. Charts (28-night HRV, weekly band, steps, forecast strip) and the five-figure strip
  are the likely offenders.
- **Option to reduce Mac dependence (owner call):** put the readout pure functions (P2, P3, P11) in a Linux-compilable
  module. Most only need Insights / SceneEngine / AgeEngine / FocusSession types. The handoff says "AppPresentation", so
  this is an exception request, but it turns ~20 test suites from Mac-only into cloud-checked.
- **Zero warnings** (`mac-close-out.sh:120` counts every `warning:` line): watch for actool SVG warnings (unknown on
  Xcode 26.3; first Mac round after the asset commit), unused results and variables after deleting gesture code, Swift 6.2
  strict-concurrency warnings on new `@Observable @MainActor` models and on `Sendable` closures in `Canvas`, deprecated
  APIs, and duplicate `OFL.txt` resources (assets §2.3).
- **UI tests stay green at every step.** Anchors that must survive each commit: `scene.canvas`, `scene.settingsButton`,
  `scene.checkInLink`, `focus.panel`/`endButton`/`endSheet`/`skipButton`/`okButton`/`ratingFace.N`/`segmentRatingStrip`,
  `checkIn.*`, `locked.*`, `paywall.sheet`/`terms`/`price`/`trialButton`, all `onboarding.*` in `OnboardingFlowTests`, and
  `settings.*` in `DeleteAllDataTests` and the tour (`profilePage`, `whoopPage`, `rhythmTable`, `dataPage`,
  `privacyPolicy`, and their `…Screen`). `FocusSessionTests` is rewritten in the **same commit** that removes canvas taps.
  `CheckInTests:26` "记下即收起" changes only if the owner keeps the mock's stay-open sheet.
- **Audit.** No new exemptions (handoff). Risks: truncated `Text` in the pseudo pass (§7 G3); ink-3 on `wash-band` 4.24:1;
  `.done` figures at .38 opacity; hatched veil text; Reenie Beanie notes (mark decorative); the bottom 120 pt band hides
  the actions row from contrast checks; dark not audited.
- **Screenshot tour.** Add stops in the step that creates each screen: four detail pages, body age veiled and shown, early
  estimate, first-run backfill, Apple-only, steep + rain, region sheet, delete sheet, tour pages 2–3. Add **explicit dark**
  variants for Home and one sheet (`LaunchScenario.appearance = .dark` per stop), because the default run is light-only.

### 6.2 Ordering (handoff §4 steps 1–6) and a safer sequence

Problems with the handoff order:
1. **Step 2 (Home) hosts step-3 and step-5 surfaces.** `SceneScreenContent` presents `SessionPanel`, `SessionEndSheet`,
   `CheckInSheet`, `NotificationLandingCard`, `LockedOverlay`, `PaywallSheet` and `SettingsScreen`. Removing the gestures
   (A1) forces the Start/End button, which **replaces `SessionPanel`'s End**, so the session entry must land in step 2 too.
2. **The step list puts "锁定" in step 2**, but the lock card's copy, restore and "What's included" belong to the paywall
   (step 5), and its file holds a `DynamicTypeSourceGuardTests` allowance.
3. **Onboarding (4) before Settings/Paywall (5)** splits nine shared views: `WhoopConnectView`, `DeveloperCredentialsForm`,
   `OneTapConnectButton`, `HealthAccessView`, `HealthRationaleList`, `ProfileFactsView`, `RegionPicker`,
   `OfferDetails`/`TrialTermsView`/`IncludedFeatureList`, and `Disclaimer`.
4. **Dark is scheduled last (6)**, but every component is built from tokens in step 1. Dark-specific values (rust, `--edge`,
   outlined primary) need owner picks before the screens that use them, not after.
5. **The Live Activity is last (6)**, but whether assets and fonts go in `Shared/` is a step-1 plumbing decision.
6. **The fixtures or DEBUG data source** must exist before step 2's screenshots mean anything.

Proposed sequence (each row = one merge to `main` after one Mac round, which satisfies CLAUDE.md's "Mac only before
merge" and the handoff's "每步可编译、可运行、不留半新半旧的屏"):

| # | Scope | Why here |
|---|---|---|
| 0 | Plan + D-UI-10 (12 answers) + the owner exception list (§8, first paragraph) + canonical names (§5) | doc-only, no Mac |
| 1a | `tools/notebook-icons`, asset catalog, fonts, `NotebookFont`, guard allowance, Linux tests | Linux-verifiable; first Mac round checks actool and font registration |
| 1b | Tokens (light **and** dark, rust/edge picked), components + previews, `AppRootView` tint | no screen yet; previews only |
| 1c | Ports P1/P4/P5/P6/P7/P10, `FakeInsightsPort`, readout loader, pure functions, **DEBUG data source / fixtures + new scenarios** | model layer; screens unchanged |
| 2 | Home + detail sheets + session entry + Start/End button + gesture deletion + locked Home (card restyled with existing copy) | one coherent Home; delete `SceneChromeLine`, `BottomLinks`, `FigureHitArea`, `AgeLineOverlay`, `SettingsButton`, `SessionPanel`, `SegmentRatingStrip` (+ allowances) |
| 3 | End sheet, check-in, landing card, rating figures | separate surfaces over Home |
| 4 | Paywall + trial terms component + Settings + Methods (shared components born here) | creates WHOOP/Health/Profile/Region/Terms/Disclaimer components |
| 5 | Onboarding (reuses step 4's components) | no split components |
| 6 | Live Activity / island, last chrome deletions, dark audit and tour passes, catalog-wide case pass if not done earlier | |

The sentence-case decision (C-case, doc-rev §6.5) should be taken in step 0 and applied to each key in the step that
first redraws it. Shared keys (`common.notNow`, `paywall.action.*`) change on old screens too, which is acceptable.

---

## 7. Gaps I filled (not in any map, with evidence)

- **G1. Locked Home = sketch + scene-hit + card, no entries, no actions.** `homeLocked` (`unlock-settings-methods.html:767–787`):
  header, `sceneFig(true)` (the sketch), a full-scene `button.scene-hit` labelled "What's included in Longroad" →
  paywall, the card, and the `phone` margin note. This settles the dark map's open questions 13 and 14 for the locked
  case and contradicts doc-rev's spec edit (C8).
- **G2. Locked + active session isn't drawn anywhere.** Today the session panel stays visible while locked (R-P6-9,
  `SceneScreenContent.swift:14–16`). The Notebook locked Home must keep the session entry + End focus. Also define the
  `pendingEntitlement` seconds (entries as pending, no stamps; R-P6-23 taps are no-ops).
- **G3. The pseudo-language audit vs single-line entries.** `textClipped` is exempt only when the description contains
  "UILabel" (`AccessibilityAuditTests.swift:91–92`), and the pseudo pass checks only clipping (`:111–112`). The mock's
  `.ttl`/`.ctx` "nowrap + ellipsis" and the one-line italic today sentence will be flagged with doubled strings. Entries
  and today line must wrap (multi-line) at all sizes, or the audit fails. The home map raised truncation only as an AX-size
  layout concern.
- **G4. Dark coverage.** See §1 (tour) and §6.1. The close-out default is light-only.
- **G5. Forbidden lists.** The scan result is in §1. Keep "all-cause mortality" and "microlives" in `methods.` /
  `MethodsContent`, and the disclaimer in `MethodsContent.disclaimer` (first-run sheet, finale, Methods).
- **G6. Dead code in off-limits packages** (`SceneSymbols.selfRating` in SceneRendering, `FocusConstants.sitDownCancelWindow`
  in FocusSession). See §3. These need an explicit owner line, or the "no dead code" close-out check fails.
- **G7. `Shared/` compile constraint.** Anything in a `Shared/Notebook/` slice is compiled into the widget, which links only
  Storage, SceneEngine, FocusSession, SceneRendering, VitalsCore and WidgetCore (`project.yml:119–135`). Tokens, fonts,
  the mark enum and the figure strip must stay free of AppPresentation and Insights types.
- **G8. Load cost.** `InsightsService` is an actor (`Sources/AppCore/Insights/InsightsService.swift:30`), and `series` may
  span up to 400 days. Home reloads on `sceneRevision` and every 60 s (`reloadInterval`). Load only today's report,
  `scorecard` and the snapshot for Home; fetch series per detail sheet on open. MetricKit signposts exist
  (`WorkSignpost`). Measure once on device.
- **G9. Methods § 10 = new `MethodsTopic` case.** `MethodsContentTests` requires a 1:1 section/topic mapping, and the
  same numbers in en and zh. Also, the mock's SRI row ("per +10 points, HR 0.87") is stale against AgeEngine 3.4.0
  (unlock map R3). Writing § 10 means touching `MethodsContent.coefficients` too.
- **G10. `scene.ageLine` and `scene.bottomLinks` IDs.** The home map "retires" them; the handoff says keep the IDs.
  Re-home `scene.ageLine` on the body-age entry's value, and drop `bottomLinks` only with an owner nod. No test queries
  either (code-inv §18).

---

## 8. One deduplicated owner-question list (for step 0)

The maps raise about 70 questions with heavy overlap. Merged and grouped, with recommended defaults:

**Exceptions to the hard rules (one approval)**: readout loader model; `SceneService.todayDetail` (AppCore); `FocusPort`
signature; deleting `GestureArbiter`/`TapKind`/`showsAgeLine`/`AgeLineSpeech.announcement`; the `SceneChrome.firstRun`
predicate; `ScenePort` backfill/unsettled fields; `Package.swift` AgeEngine dependency; `MethodsContent` copy (4
paragraphs + new § 10 topic); `WidgetCopy` LA lines; `NotificationLanding.deliverAt` (optional); dead symbols in
SceneRendering/FocusSession; optionally, pure helpers in a Linux module. Separate backend fix: the Apple-only
"Awaiting WHOOP score" in unsettled snapshots.

**Behaviour**: fuse or no fuse (default no fuse); widget figure tap kept (default keep); "Tap to show" lifetime (default
per visit); `hidesAgeLine` = remove the entry (default); locked scene-hit kept (default keep, per the mock); session
shown while locked (default yes); check-in stays open after Save (default: keep closing, tests unchanged); "Remove
(marked by mistake)" surface (default small pen link); paywall done state vs auto-dismiss (default auto-dismiss); trial
"started" page (default drop); Settings sheet vs push; "You" page kept.

**Data definitions (U items)**: confidence only for slope and early estimate (default omit others); weather "less sure"
(omit); weather cloudy/rain titles and the end-of-timeline case; "neutral" in What moves it (drop the word); metric
values in What moves it (effect words only); opt-out Home (omit the entry); unknown birth date (Δ-only wording); backfill
phase weights; micro-mark domain rule; per-night vs constant HRV band; body-age chart hatching meaning; "then walk N min"
under A2.

**Design and copy**: sentence case for all 119 Title Case values (default yes, recorded in D-UI-10); key prefixes
`home.`/`detail.`; Start button ID; `check`/`walk`/`run` canonical drawings; dark rust (A or B) and `--edge`; dark
primaries other than Start focus (default filled); tour page 3 copy and sample parameters (default keep `TourPage`); sky
title digits (default "few hours"); finale stamps and row 4; zh-Hans font fallback; Bold Text faces; font credits row;
design-system location (`Shared/` slice); Live Activity fonts.

**Process**: one merge per step with one Mac round each (§6.2); dark stops in the default tour; dark audit cases; a
DEBUG data source vs heavy fixtures (default: a DEBUG canned Insights source behind `InsightsPort`, Release-stripped
like `DVUITest`, checked by `tools/check-release-harness.sh`).
