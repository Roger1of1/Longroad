# Map: the current UI code that the Field Notebook replaces

> Read-only inventory of branch `claude/gifted-ride-wodtmy` @ `6e8b368` (2026-10-09). Scope: everything under `App/`, `Widget/`, `Shared/`,
> `Sources/AppPresentation/`, `UITests/`, plus the AppCore pieces the gesture removal touches (`GestureArbiter`, `TapKind`, `SceneScreenFrame`,
> `FocusToggle`, `FocusIntentExecution`, `FocusSessionService.start(kind:)`) and the source-guard tests that scan `App/`.
> Inputs: `docs/plans/2026-10-09-ui-notebook-handoff.md`, `docs/specs/ui-design-decisions.md` (D-UI-8, D-UI-9), owner answers in
> `scratchpad/notebook/decisions.md` (they override the mocks). Sibling maps for mock texts: `map-mock-home.md`, `map-mock-focus.md`,
> `map-mock-onboarding.md`, `map-mock-unlock-settings.md`. Component names below (`NotebookPage`, `ReadoutEntry`, `IndexRow`, …) follow
> those maps, so the plan can use one vocabulary.

Verdict legend used in every table:

- **R**: replaced by a Notebook view. The listed file is deleted in the same commit that lands its replacement (handoff §2 "替换，不并存").
- **K**: kept as is (adapters, ports, intents, debug harness, composition root).
- **K\***: kept, but edited (rewired, restyled, or one member removed). The edit is named.
- **D**: deleted with nothing in its place (its job disappears).

---

## 0. Size of the job

| Folder | Swift files | Lines | Fate |
|---|---:|---:|---|
| `App/Chrome` | 9 | 300 | 8 × R/D, `AccessibilityID.swift` K (may move) |
| `App/Screens` | 9 | 761 | all R or D |
| `App/Focus` | 4 | 287 | all R |
| `App/Onboarding` | 17 | 842 | 15 R, 2 K\* (`OnboardingScreen`, `WhoopConnectOutcome+Copy`) |
| `App/Paywall` | 10 | 558 | 7 R, 3 K (`+Copy` key maps, `PaywallSheet`/`PurchaseSection` wrappers K\*) |
| `App/Settings` | 32 | 1 725 | ~24 R, ~8 K (`SettingsRoute`, `PassphraseRequest`, `FileImportKind`, `+Copy`/`*Text` key maps) |
| `App/Methods` | 5 | 294 | 4 R, `MethodsScreen` K\* |
| `App/Root` | 1 | 149 | K\* (startup-failed page restyled, `.sceneTint()` question) |
| `App/Intents` | 6 | 209 | K |
| `App/Debug` | 21 | 854 | K\* (new `DebugLaunchScreen` cases, new fixtures) |
| `App/Adapters` | 17 | 760 | K |
| `App/Ports` | 12 | 295 | K\* (port additions only) |
| `App/AppEnvironment*.swift` + 4 root files | 10 | ~1 600 | K |
| `Widget` | 29 | 909 | K; only `LiveActivity/*` restyled in the last step |
| `Shared` | 4 (+ 6 773-line catalog) | 121 | K; catalog edited throughout |
| `Sources/AppPresentation` | 59 | 3 262 | K\* (see §13: gesture removal is a **model** change) |
| `UITests` | 11 | 921 | K\* (2 tests rewritten, tour + audit extended) |

Roughly 4 800 lines of view code are replaced; ~85 files are touched.

---

## 1. Shared chrome — `App/Chrome/` (all superseded by `App/Notebook/`)

| File | What it is | Used by (files) | Verdict → replacement |
|---|---|---|---|
| `AccessibilityID.swift` (149) | All XCUITest identifiers, pure constants, **also compiled into `LongroadUITests`** (`project.yml` → `LongroadUITests.sources: - path: App/Chrome/AccessibilityID.swift`; `docs/architecture.md` line 23 names the path) | 60 view files, all UITests | **K** (values never change). If moved to `App/Notebook/AccessibilityID.swift`, change `project.yml` and `docs/architecture.md` in the same commit. Append new IDs only. |
| `ChromeColors.swift` (19) | `ChromeColors.secondaryText` = #5C5C63 light / #ABABB1 dark (≥ 4.5:1 on white, grouped, paper) | 25 files (all forms, onboarding, paywall, methods, `AppRootView`, `SessionEndSheet`) | **R** → Notebook tokens (`ink-2`/`ink-3`, light + dark). Contrast must stay ≥ 4.5:1 for body text on the cool paper (audit has no new exemptions). |
| `ChromeMetrics.swift` (20) | `minimumHitTarget 44`, `screenPadding 20`, `sectionSpacing 20`, `itemSpacing 12`, `cornerRadius 16`, `sceneChromeDynamicTypeLimit .accessibility2`, `subtitleLineLimit 2`, `subtitleMinimumScaleFactor 0.85` | 46 files | **R** → Notebook metrics (margin column 60 pt, grid 15 pt, 44 pt hit areas). The two Dynamic-Type caps are tied to `DynamicTypeSourceGuardTests` allowances (§16). |
| `FloatingGlassControl.swift` (22) | `.floatingGlassControl(in:)`: Liquid Glass, R-P6-5, only two users | `SettingsButton`, `SessionPanel` (+ `GlassEffectContainer` in `SceneScreenContent`) | **D**. Handoff: R-P6-5 glass budget is void; system sheets keep their own material. |
| `FootnoteText.swift` (27) | Footnote + optional "Learn More" (`common.learnMore`) | 17 files | **R** → `MarginNote` / footnote style. `UIStringCatalogTests.localizedInitializers` lists `"FootnoteText("` — remove it there when the type dies and add every new Notebook view that takes a `LocalizedStringKey` (e.g. `MarginNote(`, `IndexRow(`, `ReadoutEntry(`) or the "semantic key" check goes blind for them. |
| `PointLabel.swift` (23) | SF Symbol + wrapping text | `HealthRationaleList`, `NightDataStep`, `NotificationsStep` | **R** → margin-icon row (`MarginNote` with Notebook icon). |
| `ActionButtonLabel.swift` (17) | Button title + spinner, 44 pt | `DeveloperCredentialsForm`, `OnboardingContent`, `TrialStep`, `PaywallContent` | **R** → `NotebookButtonStyle.primary/secondary` with a working state. |
| `QualitativeProgressValue.swift` (14) | `ProgressBucket` → `focus.progress.justStarted/midway/almostDone` | `SessionPanel` | **R/K\***: the three words become **visible** text (decision 2: "progress only in words"), not just the VoiceOver value. Move the switch into the Notebook focus view; keys stay. |
| `SectionCaption.swift` (9) | `.sectionCaption()` = `foregroundStyle(ChromeColors.secondaryText)` on Form headers/footers | 20 files | **D** (no system grouped lists in Notebook: D-UI-9 "设置 = 页边图标加横线行，不用系统灰色分组列表"). |

Implicit chrome that is not in `App/Chrome` but has to go too (grep targets for the "删光旧件" check):

| Pattern | Where | Notebook replacement |
|---|---|---|
| `.buttonStyle(.glassProminent)` | `SessionPanel`, `SessionEndSheet` (OK), `DeveloperCredentialsForm`, `HealthAccessView`, `OnboardingContent`, `OneTapConnectButton`, `TrialStep`, `WhoopConnectView`, `LockedOverlay`, `PaywallContent` | `NotebookButtonStyle.primary` (ink fill; dark = outline, decision 12) |
| `.buttonStyle(.glass)` | `OnboardingContent` (switch source), `LockedOverlay` (×3), `PaywallContent` (unlock as 2nd option) | `.secondary` / `.link` |
| `GlassEffectContainer`, `.glassEffect` | `SceneScreenContent`, `FloatingGlassControl` | none |
| `.regularMaterial` | `AgeLineOverlay`, `NotificationLandingCard`, `TourPageView` ("Example" capsule) | paper/sheet tokens, `IndexCard`, tape |
| `Form {}` / `List {}` + `Section(header:footer:)` | `CheckInSheet`, all of `App/Settings`, `MethodsPage`, `ExperimentStatusSection`, `PrivacyPolicyPage`, `PurchaseSectionContent`, `DeleteAllConfirmationSheet`, `PassphraseSheet` | `NotebookPage` + `IndexSection` + `IndexRow` |
| `Color(uiColor: .secondarySystemBackground)` tiles | `RatingFaces`, `CheckInSheet.ScalePicker` | `RatingFigureStrip` |
| `.tint(.red)` + `.borderedProminent` | `DeleteAllConfirmationSheet` | rust `#9A3A2A` token, only here (decision 5; dark value to define) |
| `.foregroundStyle(.red)` | `PassphraseSheet` failure footer | rust is reserved for delete-all → use ink + icon, or ask |
| `.foregroundStyle(.orange)` warning triangles | `CrossSourceNoticeRow`, `WhoopStepWriteNotice`, `HealthSettingsSection` | Notebook `warn`/`info` margin icon in ink (no orange token exists) |
| `Image(systemName:)` | 20 files (list in §2–§9) | Notebook icon assets (`tools/notebook-icons/` → asset catalog, template rendering) |
| `.sceneTint()` (from `Sources/SceneRendering/SceneTint.swift`, ink #3F4756) | `AppRootView` (app root), `SceneWidget`, `FocusLiveActivity` | App: replace with Notebook pen-blue tint at the root (or drop and style every control). **Do not edit `SceneTint.swift`** (SceneRendering is off-limits; widget keeps it). |

---

## 2. Root — `App/Root/AppRootView.swift` (149) — **K\***

- Holds `AppEnvironment` (`@State`), routes with `RootRouteResolver.route(environmentReady:startupFailed:onboardingCompleted:)` →
  `.launching` (`ProgressView`, `AccessibilityID.Root.launching`), `.startupFailed` (headline `root.startupFailed`, monospaced diagnosis,
  `common.retry`; IDs `Root.startupFailed`, `Root.startupRetry`; uses `ChromeColors`, `ChromeMetrics`), `.onboarding` → `OnboardingScreen()`,
  `.main` → `SceneScreen()`.
- Injects `.environment(environment)`, `\.copyLanguage`, `\.locale` (R-P6-3), `.sceneTint()`, `.preferredColorScheme(DebugLaunchScreen.colorScheme)`,
  alert `root.erasureIncomplete.title/.message` + `common.ok`.
- DEBUG overrides (`screen(for:environment:)`): `.onboarding` → `OnboardingScreen`; `.methods/.experiment` → `NavigationStack { MethodsScreen() }`;
  `.debug` → `DebugScreen`; `.paywall` → `PaywallSheet(entryPoint: .settings)` as root; `.locked` → `SceneScreen().overlay { LockedOverlay(reason: .trialEnded, …) }`;
  `.landing` → `SceneScreen().overlay(alignment: .top) { NotificationLandingCard(DebugLaunchScreen.sampleLanding) }`;
  `.segmentRating` → `SceneScreen().overlay(alignment: .bottom) { SegmentRatingStrip(onRate:) }`; all others → `SceneScreen()`.
- Notebook work: restyle launching/startup-failed (paper background, `NotebookPage`); swap `.sceneTint()` for the Notebook tint; replace the
  three DEBUG overlays with the new view names (`IndexCard` landing, Notebook segment-rating entry, Notebook locked card); register fonts?
  No — fonts are registered by `Info.plist` `UIAppFonts` (absent today; `UILaunchScreen` is an empty dict → white launch, consider a paper
  `UIColorName` launch color).

---

## 3. Home/scene screen — `App/Screens/` (all **R** or **D**)

Composition today (`SceneScreenContent.body`, 250 lines): `ZStack { sceneLayer.ignoresSafeArea(); LockedOverlay if locked; chrome }` +
sheets: `PaywallSheet(entryPoint: model.paywallEntryPoint)` (`$model.paywallRequested`), restore-failure alert (`model.restoreFailure`,
`PaywallFailure+Copy`), `SessionEndSheet` (`$model.endSheet`, `onDismiss: model.endSheetDismissed()`), `SettingsScreen(route: settingsRoute)`
(`$showsSettings`), `CheckInSheet(port: environment)` (`$showsCheckIn`). Tasks: `model.load()` → DEBUG `runDebugLaunch()` → `model.keepFresh()`;
`onChange(environment.sceneRevision)` → `reloadIfSceneChanged()`; `onChange(pendingLanding)`, `onChange(entitlement)` → `load()`;
`onOpenURL` → `AppLink.parse` (`.scene` closes settings).

| File | Screen / component | Reads | Chrome used | IDs set | Verdict → replacement |
|---|---|---|---|---|---|
| `SceneScreen.swift` (11) | Top-level, takes `AppEnvironment` from env | — | — | — | **K\*** or rename to `HomeScreen` (keep the "parameterless top-level screen" pattern, Task 1). |
| `SceneScreenContent.swift` (250) | Full-bleed scene + overlays | `SceneScreenModel` (ports: scene, focus, entitlement, whoop, health, settings) | `GlassEffectContainer`, `ChromeMetrics`, `.dynamicTypeSize(...accessibility2)` | `Scene.canvas` (on `sceneLayer`) | **R** → Notebook Home: header (settings icon), taped painting (`SceneView` in a `TapeStrip` frame, **same `TimelineView(SceneSchedule(snapshot:))` + `SceneView(parameters:context: .appScreen(focusTimer:))` seam, R-P6-6**), today line, four `ReadoutEntry` rows, actions (Start/End focus + "How do you feel?"), detail sheets. Gesture code removed (§6). |
| `FigureHitArea.swift` (35) | Tap target over the figure: single → age line, double → exercise; VoiceOver element `scene.figure` with action `scene.action.showAge` | closures from `SceneScreenContent` | — | — (overlay hosts `Scene.ageLine`) | **D** (decision 1 + 4). |
| `AgeLineOverlay.swift` (36) | 3-second capsule with `AgeLine.text` ("Your age −3 yrs (35–39)" / "Calibrating"), `privacySensitive`, VoiceOver via `AgeLineSpeech.announcement` | `model.ageLineText` | `.regularMaterial` | `Scene.ageLine` | **D**. The body age moves to the Body-age `ReadoutEntry` (hidden by default, "Tap to show", decision 4). Re-home `Scene.ageLine` onto that entry's value. |
| `SceneChromeLine.swift` (85) | One overlay line chosen by `SceneChrome.resolve`: pendingStart / notice / setup capsule / trialEndingSoon / firstRun / subtitle | `model.chrome: SceneChromeState` | `ChromeMetrics` (line limit 2, min scale 0.85 — **allowance in `DynamicTypeSourceGuardTests`**), `.buttonStyle(.bordered)` capsule | `Scene.chromeLine`, `Scene.setupPrompt`, `Scene.trialEndingSoon` | **R** → Notebook "today line"/status line + `MarginNote` for setup prompts. The state machine stays (`SceneChrome`, AppPresentation). Keys: `scene.pendingStart`, `scene.notice.*`, `scene.setup.*`, `scene.setup.hint`, `scene.trialEndingSoon(.hint)`, `scene.firstRun.*`. Decision 11: first-run "fetching history" gains a thin fill line (see §13.4). |
| `BottomLinks.swift` (52) | "How I Feel" button + Open WHOOP (only if `model.showsWhoopLink`) + Open Health (`AppCoreConstants.Links`) | `model.showsBottomLinks`, `showsWhoopLink` | `ChromeMetrics`, `ViewThatFits` | `Scene.bottomLinks`, `Scene.checkInLink` | **R** → Home actions row ("How do you feel?" secondary button) + source links move into detail pages ("Data by WHOOP", decision 7) or settings. Keep `Scene.checkInLink` on the new check-in button (CheckInTests taps it). |
| `SettingsButton.swift` (19) | Top-left gear, glass circle | — | `floatingGlassControl` | `Scene.settingsButton` (`common.settings` label) | **R** → header icon button (`NotebookButtonStyle.icon`); keep ID (SmokeTests, PaywallRestoreTests, DeleteAllDataTests). Must stay reachable while locked (R-P6-9). |
| `NotificationLandingCard.swift` (75) | Landing card after tapping an acute/weekly notification: title, body (`NotificationCopy` re-rendered), `landing.question`, Useful/Not Relevant, close (`xmark`) | `model.landing: NotificationLanding` | `.regularMaterial`, `.bordered` | `Scene.landingCard`, `Scene.landingDismiss`, `Scene.landingUseful`, `Scene.landingNotRelevant` | **R** → `IndexCard` + `NotebookPillButton` (map-mock-focus §2). Same model calls `landingFeedback(useful:)`, `dismissLanding()`. |
| `CheckInSheet.swift` (198) | "How I Feel": feel 1–5 (`ScalePicker`, `SceneSymbols.selfRating` SF Symbols + `SceneVocabulary.selfRatingWord`), energy 1–5 optional, Save, latest-today line, unwell begin/better/remove | `CheckInModel(port: CheckInPort)` | `Form`, `.sectionCaption()`, `ChromeMetrics`, `secondarySystemBackground` tiles | `CheckIn.sheet/close/save/latest/feel(.1–.5)/energy(.1–.5)/unwellBegin/unwellBetter/unwellRemove` | **R** → `NotebookSheet` + `RatingFigureStrip` (the five figures, decision 3) + `TickBoxScale` (energy) + `CheckboxRow` (unwell). Private `ScalePicker` duplicates `RatingFaces` — both die. |

---

## 4. Focus — `App/Focus/` (all **R**)

| File | Component | Reads | Chrome | IDs | Verdict → replacement |
|---|---|---|---|---|---|
| `SessionPanel.swift` (73) | In-session panel: label (stage title from `SessionProgress.title`, SF `book`/`figure.walk`/`figure.run`), **End** (`focus.end`), `ProgressView(timerInterval:)` linear (hidden from VO), VO value `focus.progress.value %@ %@` = remaining/elapsed + bucket word; walk stretch adds `SegmentRatingStrip` | `FocusPanelState` from `model.panel(at:)` every second (`TimelineView(.periodic(by: 1))`) | `floatingGlassControl`, `.glassProminent`, `QualitativeProgressValue` | `Focus.panel`, `Focus.endButton` | **R** → `SessionEntry` on a clean grid page: reading line filling a page over time, walk stretch moves the "Today's road" marker, progress **word visible** (decision 2, no digits, no Reddit Mono timer). "End focus" is the Start button flipped in place (decision 1) — decide whether `Focus.endButton` stays on the in-place button (FocusSessionTests taps it). |
| `SegmentRatingStrip.swift` (28) | `focus.segmentRating.prompt` + `RatingFaces` | `onRate` | `ChromeMetrics` | `Focus.segmentRatingStrip` | **R** → segment entry with `RatingFigureStrip` + `NotedRow`. |
| `RatingFaces.swift` (88) | Five buttons: SF `SceneSymbols.selfRating(1…5)` (`figure.cooldown/stand/walk/run/arms.open`) + word; stacked at AX sizes | `FocusConstants.ratingRange`, `SceneVocabulary.selfRatingWord` | `secondarySystemBackground`, `ChromeMetrics` | `Focus.ratingFace(1…5)` = `focus.ratingFace.N` | **R** → `RatingFigureStrip` using the five mock-script figures (decision 3; swap assets later). Keep IDs `focus.ratingFace.N`; CheckIn keeps `checkIn.feelOption.N`. `SceneSymbols` stays for the widget/LA until the LA step. |
| `SessionEndSheet.swift` (98) | Cost sentence (`summary.sentence`, `privacySensitive`) or `focus.endSheet.ended`; if `asksForRating`: `focus.endSheet.question` + `RatingFaces` + Skip (`focus.endSheet.skip`); else OK (`.glassProminent`). Detents `[.medium, .large]`, `.large` at AX or `DebugLaunchScreen.forcesLargeEndSheet`; opaque `systemBackground` | `SessionEndSummary` (AppCore) | `ChromeColors`, `ChromeMetrics` | `Focus.endSheet`, `Focus.skipButton`, `Focus.okButton` | **R** → `NotebookSheet` + `FactsRow` + `RatingFigureStrip`. Keep the two-detent behaviour and `-DVEndSheetLarge` (the audit runs it twice). |

---

## 5. Onboarding — `App/Onboarding/`

Flow: `OnboardingScreen` builds `OnboardingModel(onboarding:whoop:health:notifications:entitlements:settings:start: DebugLaunchScreen.onboardingStep)`
→ `OnboardingContent` (NavigationStack, ScrollView, `OnboardingProgressDots`, step content, bottom `actionBar` hidden on `.trial`, toolbar back).
Steps (`AppCore.OnboardingStep`): `tour` (3 `TourPage`s: slope, weather, focus), `whoop`, `health`, `profile`, `whoopWrites` (conditional),
`notifications`, `trial` (conditional), `finale`.

| File | Component | Reads | Chrome | IDs | Verdict |
|---|---|---|---|---|---|
| `OnboardingScreen.swift` (27) | Builds the model | env | — | — | **K\*** (unchanged unless model init changes) |
| `OnboardingContent.swift` (169) | Container, action bar (`common.continue` / `onboarding.notifications.allow` / `onboarding.finale.getStarted`; secondary `onboarding.night.useAppleWatch` / `useWhoop` / `common.notNow`), back `onboarding.back` | `OnboardingModel.step/tourPage/primaryAction/offersNotNow/canGoBack/isBusy/nightPath` | `ActionButtonLabel`, `.glassProminent`, `.glass`, `.bar` | `Onboarding.screen`, `Onboarding.step(raw)`, `Onboarding.primaryButton`, `Onboarding.backButton`, `Onboarding.notNowButton`, `Onboarding.useAppleWatchButton`, `Onboarding.useWhoopButton` | **R** (Notebook page frame + page number without total, decision 8) |
| `OnboardingProgressDots.swift` (33) | Capsule dots; VO `onboarding.progress %lld %lld` ("Step X of Y") | `model.steps`, `model.step` | — | `Onboarding.progressDots` | **R** → page-number stamp **without total** (decision 8). The key `onboarding.progress %lld %lld` must change shape (one placeholder) → new key; needs `OnboardingModel` page-number pure function (map-mock-onboarding §1). |
| `OnboardingHeader.swift` (27) | Large title + lead | keys | `ChromeColors`, `ChromeMetrics` | — | **R** |
| `TourPageView.swift` (62) | Sample `SceneView(SceneSamples.parameters(...), context: .widget(.systemMedium))` + "Example" capsule + title/body; focus page adds `onboarding.tour.focus.experiment` | `TourPage.sample*` | `.regularMaterial`, `ChromeMetrics` | `Onboarding.tourExample` (audit contrast exemption: placeholder art) | **R**. Copy changes forced by owner answers: `onboarding.tour.slope.title` "The Slope Is Today's Effort" → resistance (decision 9); `onboarding.tour.focus.title` "Tap to Focus, Then Take a Walk" and `onboarding.tour.focus.body` "Tap the hillside to start a reading session…" are **wrong after decision 1** (tap no longer starts focus) → rewrite around the Start focus button. `OnboardingCatalogTests.tourPagesExist` checks these keys exist. |
| `NightDataStep.swift` (41) | `onboarding.night.title/lead` + `WhoopConnectView` or Apple Watch explainer (`onboarding.night.appleWatch.*`, `PointLabel` ×3, footer) | `model.nightPath`, `model.connection` | `PointLabel`, `FootnoteText`, `OnboardingHeader` | `Onboarding.appleWatchExplainer` | **R** |
| `WhoopConnectView.swift` (76) | Connected label / credential form / connect or reconnect button / edit credentials / outcome footnote | `WhoopConnectionModel` | `.glassProminent`, `FootnoteText` | `Onboarding.whoopConnect`, `Onboarding.connectButton`, `Onboarding.editCredentialsButton` | **R**. **Shared with Settings → `WhoopSettingsPage`.** "Sign in with WHOOP" = ink button, no WHOOP logo (decision 7). |
| `DeveloperCredentialsForm.swift` (46) | Client ID / secret fields, connect, cancel, redirect URI note | `WhoopConnectionModel` (`@Bindable`) | `.roundedBorder`, `.glassProminent`, `ActionButtonLabel`, `FootnoteText` | `Onboarding.credentialClientID`, `Onboarding.credentialSecret`, `Onboarding.connectButton` | **R** (shared with Settings via `WhoopConnectView`) |
| `OneTapConnectButton.swift` (25) | Future one-tap (`-DVWhoopConnect oneTap`) | `WhoopConnectionModel` | `.glassProminent` | `Onboarding.oneTapButton` | **R** |
| `WhoopConnectOutcome+Copy.swift` (16) | Outcome → `onboarding.whoop.*` keys | — | — | — | **K** |
| `HealthAccessView.swift` (56) | `HealthRationaleList` + `onboarding.health.onDevice` + Allow button / unsupported / requested labels | `HealthAccessModel`, `environment.nightSource` | `.glassProminent`, `FootnoteText` | `Onboarding.healthAccess`, `Onboarding.healthAllowButton` | **R**. **Shared with Settings → `HealthSettingsSection`.** |
| `HealthRationaleList.swift` (25) | Six `PointLabel`s (`heart`, `figure.walk`, `figure.run`, `bed.double`, `person.text.rectangle`, `applewatch`) | flag | `PointLabel` | — | **R** |
| `OnboardingProfileStep.swift` (35) | `ProfileFactsView` + Open Health link + `RegionPicker` + footer | `ProfileSettingsModel` | `FootnoteText` | — | **R**. Uses **Settings** components `ProfileFactsView`, `RegionPicker`. |
| `WhoopStepWriteNotice.swift` (18) | Orange triangle + `settings.health.whoopStepWrites` | — | `.orange` | — | **R** |
| `NotificationsStep.swift` (18) | Three `PointLabel`s (`bolt.heart`, `calendar`, `figure.stand`) + `onboarding.laterInSettings` | — | `PointLabel`, `FootnoteText` | — | **R** |
| `TrialStep.swift` (134) | Title `onboarding.trial.title`/`paywall.title`, `OfferDetails`, purchase buttons, restore, Not Now, `IncludedFeatureList`, failure alert | `OnboardingModel.paywall: PaywallModel` | `.glassProminent`, `ActionButtonLabel`, `FootnoteText` | `Paywall.trialButton`, `Paywall.unlockButton`, `Paywall.retryButton`, `Paywall.restoreButton`, `Onboarding.notNowButton` | **R**. **Shares `OfferDetails`, `TrialTermsView`, `IncludedFeatureList` with the paywall.** |
| `FinaleStep.swift` (34) | Four milestones (`onboarding.finale.tomorrow/weeks/month/later.title/body`) + `Disclaimer` | — | `ChromeColors`, `OnboardingHeader` | — | **R**. `onboarding.finale.month.body` "The slope is drawn against your own normal." mentions slope (fine). `OnboardingCatalogTests.coldStartWaitsForData` checks `tomorrow` copy. |

---

## 6. Gestures to remove and what replaces them (decisions 1 and 4)

### 6.1 Every place the tap/double-tap/figure-tap behaviour lives

| Layer | Location | What it does | Action |
|---|---|---|---|
| View | `App/Screens/SceneScreenContent.swift` L123–126 | `.onTapGesture(count: 2) { model.tap(.double, onFigure: false) }`, `.onTapGesture { model.tap(.single, onFigure: false) }` on `sceneLayer` | delete |
| View | same file L131–133 | `.accessibilityAction(named: "scene.action.startReading")` → `model.start(.reading)`; `"scene.action.startExercise"` → `.exercise`; `"scene.action.endFocus"` → `endSession()` | delete (the visible Start/End button is the accessible path) |
| View | same file L141–147 + L157 | `.sceneFigureOverlay { FigureHitArea(…) }`, `announceAgeLine()` | delete |
| View | `App/Screens/FigureHitArea.swift`, `App/Screens/AgeLineOverlay.swift` | figure single/double tap, VO "Figure" + "Show Age" action, 3-s age capsule | delete files |
| Model | `Sources/AppPresentation/Scene/SceneScreenModel.swift` | `tap(_:onFigure:)` L273, `handle(_:)` L286, `ageLineVisibleUntil` L42, `ageLineTask` L76, `ageLineText` L179, `showsAgeLine(at:)` L183, `showAgeLineForAccessibility()` L311, `showAgeLine()` L318; pending-start: `pendingStartAt` L53, `pendingStartTask` L74, `beginPendingReadingStart()` L331, `cancelPendingReadingStart()` L343, `commitPendingReadingStart(tappedAt:)` L349 (always commits `.reading`); `chromeInputs` passes `pendingStart:` L120; `parameters(at:)` passes `pendingReadingStart:` L141 | delete the tap/age-line members; pending-start members go or stay depending on §6.3 |
| Pure (AppCore) | `Sources/AppCore/Scene/GestureArbiter.swift` (+ `Tests/AppCoreTests/GestureArbiterTests.swift`, 4 tests) | single/double/figure decision table, 1.5-s cancel window | delete both |
| Pure (AppCore) | `Sources/AppCore/Scene/TapKind.swift` | `single`/`double` | delete |
| Pure (AppCore) | `Sources/AppCore/Scene/SceneScreenFrame.swift` `showsAgeLine(visibleUntil:at:hidden:text:)` (+ test "年龄行：3 秒窗内显示…" in `Tests/AppCoreTests/SceneScreenFrameTests.swift`) | 3-s age-line window | delete; `pendingReadingStart:` params of `parameters(snapshot:at:pendingReadingStart:)` / `noDataParameters(at:session:pendingReadingStart:)` stay only if the fuse stays |
| Presentation | `SceneChromeState.pendingStart` / `SceneChromeInputs.pendingStart` / `SceneChrome.resolve` tier 2 ("Tap again to cancel") + `SceneChromeTests` pairs | cancel-window line | keep if the button fuse keeps "tap again to cancel", else delete + update tests |
| Presentation tests | `SceneScreenModelTests`: L79 "锁定时单击场景 → paywall… 双击、点小人、无障碍的开始都一样", L131 "未判定时单击、双击都是空操作", L271 "隐藏年龄行时点小人不显示年龄行", L320 "单击场景 → 待开始", L339 "等完 1.5 秒真开始读书"; `SceneScreenFocusTests` L136 "…单击场景仍开付费墙、不结束" | | rewrite against the button API |
| Strings | `scene.action.startReading` "Start Reading Focus", `scene.action.startExercise` "Start Exercise Focus", `scene.action.endFocus` "End Focus", `scene.action.showAge` "Show Age", `scene.figure` "Figure", maybe `scene.pendingStart` "Tap again to cancel" | | `tools/strings.py remove …` in the same commit (`UIStringCatalogTests` fails on dead keys) |
| Spec/docs | spec 10.5 "开始" table rows for app single/double tap, 10.6 "手势"; `docs/specs/ui-scene-elements.md` code refs to `GestureArbiter.swift:29`, `FigureHitArea.swift`, `AgeLineOverlay.swift` | | sync when implementing |
| UITests | `FocusSessionTests.testTapSceneStartsReadingThenEndAndRate` taps `Scene.canvas` at (0.5, 0.2); `PaywallRestoreTests.testLockedTapOnSceneOpensPaywall` taps the canvas while locked | | rewrite (§15) |

**Not** to remove (out of scope, confirm with owner): the **widget** figure tap (`Widget/Views/HomeSceneView.swift` → `Button(intent: ShowAgeLineIntent())`,
`Widget/Intents/ShowAgeLineIntent.swift`, `WidgetCore.AgeLineFlag`, `WidgetCopy.figure/showAgeLineHint`). The handoff says the widget is
unchanged; decision 4 says "去掉「点小人看年龄行」手势" without saying "app only".

### 6.2 The logic the Start focus button must reuse (widget button)

- Widget: `Widget/Views/FocusButton.swift` → `Button(intent: ToggleFocusIntent(buttonShowsEnd: focusActive))`, label `WidgetCopy.startFocus` "Start Focus"
  / `WidgetCopy.endFocus` "End Focus", SF `book.fill` / `stop.fill`.
- Intent: `Shared/Intents/ToggleFocusIntent.swift` → (app target, `LONGROAD_APP`) `App/Intents/FocusIntentHandler.toggle(buttonShowsEnd:)`:
  refuses start when `startRefusal()` ≠ nil (`environment.allowsNewFocusSessions()` false → `.locked` if `!entitlementAdmitsPipelines()`
  else `.appUnavailable`), then `FocusIntentExecution.toggle` → `AppCore.FocusToggle.perform(buttonShowsEnd:on:now:)`.
- Decision table (`Sources/AppCore/Focus/FocusToggle.swift`): shows Start + no/ended/timed-out session → `.start`; shows Start + active → `.none`
  (refresh); shows End + unended → `.end(.user)`; shows End + none → `.none`.
- **The kind choice** is not in the button code: `FocusToggle.perform` calls `focus.start(kind: nil, rhythm: nil, route: .widgetButton)`, and
  `FocusSessionService.performStart` (`Sources/AppCore/Focus/FocusSessionService.swift` L99–115) resolves
  `kind ?? (await scene.recognitionState().current == .exercising ? .exercise : .reading)`.
  **Gap vs. the owner's wording** (and spec 10.5 line 876 "当前识别为运动或 HealthKit 有进行中锻炼 → 运动"): nothing checks an in-progress
  HealthKit workout today; only the activity recognizer state. "Same as the widget button" = recognition only. Adding the HealthKit check is an
  AppCore change (not view-only) → owner call; recommended default: reuse the existing behaviour and note the spec gap.
- App path today: `SceneScreenModel.start(_ kind: FocusKind)` (L358): pending-entitlement → no-op; locked → `requestPaywall(from: .sceneTap)`;
  `focusPort.allowsNewFocusSessions()` false → notice `.startFailed`; `focusPort.startFocus(kind)`; `sessionAlreadyActive` → refresh; error → `.startFailed`; then `load()`.
  `FocusPort.startFocus(_ kind: FocusKind)` is **non-optional** (`Sources/AppPresentation/Ports/FocusPort.swift`), adapter
  `App/Ports/AppEnvironment+FocusPort.swift` → `focus.start(kind: kind)` (budgeted route).
- **Minimal change for the button** (port field, not a new algorithm): `FocusPort.startFocus(_ kind: FocusKind?)` (nil = "by current state",
  i.e. `FocusSessionService.start(kind: nil)`), `SceneScreenModel.start(_ kind: FocusKind?)` or a new `startFocusFromButton()`, update
  `FakeFocusPort`. The App Shortcuts keep explicit kinds (`StartReadingFocusIntent`, `StartExerciseFocusIntent`). Button label: model already
  exposes `isSessionActive` → "Start focus" / "End focus" in place (decision 1); End calls `endSession()` (allowed while locked, R-P6-9).
- Locked: the Start button routes to the paywall through `start()` (entry `.sceneTap` — rename to `.startButton`? `PaywallEntryPoint` only
  controls `offersNotNow`). Decision 6 says the locked card's unlock opens the paywall first: already true (`LockedOverlay.onUnlock` →
  `model.requestPaywall(from: .locked)`).

### 6.3 Open point: the 1.5-s "walker heads for the rock" fuse

The focus mock keeps it on the button ("Start focus waits 1.5 s … tap again to cancel"). The owner's answer is silent. If kept, the pending
machinery stays in `SceneScreenModel` (only the trigger moves from canvas tap to button), `SceneChrome` tier 2 and `scene.pendingStart` stay,
`SceneScreenFrame` keeps `pendingReadingStart` (walking posture), but the commit must pass `nil` (auto kind) instead of `.reading` — and the
walking-to-the-rock posture assumes reading. If dropped, all pending members, tier 2, the key and 3 tests go. **Ask.**

---

## 7. Paywall and locked — `App/Paywall/`

| File | Component | Reads | Chrome | IDs | Verdict |
|---|---|---|---|---|---|
| `PaywallSheet.swift` (14) | Wrapper: `PaywallContent(port: environment, entryPoint:)` | env | — | — | **K\*** |
| `PaywallContent.swift` (162) | Title `paywall.title`, subtitle `paywall.subtitle.trial/unlock`, `OfferDetails`, phase switch (loading `paywall.loading`, ready/working buttons, unavailable + retry, awaitingApproval, done + `common.done`), restore, Not Now (onboarding only), close toolbar, failure alert | `PaywallModel(port:entryPoint:)` | `.glassProminent`, `.glass`, `ActionButtonLabel`, `FootnoteText`, `ChromeColors` | `Paywall.sheet`, `Paywall.trialButton`, `Paywall.unlockButton`, `Paywall.retryButton`, `Paywall.restoreButton`, `Paywall.notNowButton` | **R** |
| `OfferDetails.swift` (22) | Trial → `TrialTermsView`; else `paywall.unlockOnce %@` | `PaywallOffer?` | `ChromeColors` | `Paywall.price` | **R** (shared with `TrialStep`) |
| `TrialTermsView.swift` (50) | `GroupBox` "paywall.terms.title" + four terms (`calendar` length `paywall.terms.length %lld`, `pause.circle` after trial, `tag` price `paywall.terms.price %@`, `creditcard` no charge) | `PaywallOffer` | `GroupBox`, `ChromeColors` | `Paywall.terms`, `Paywall.price` | **R**. Guideline 3.1.2 layout constraint tested: terms **above** trial button, both on screen (PaywallRestoreTests, OnboardingFlowTests). |
| `IncludedFeatureList.swift` (23) | `paywall.included.title` + 5 labels (`moon.stars`, `sunrise`, `mountain.2`, `bell`, `book`) + data footnote | — | `FootnoteText` | `Paywall.includedList` | **R** (shared with `TrialStep`) |
| `LockedOverlay.swift` (115) | Centered opaque card over the line-art scene: title/message by `LockReason`, primary (`paywall.action.startTrial`/`unlock`) → `onUnlock`, Restore, "What's Included" (opens `PaywallSheet(entryPoint: .locked)`), Settings (opens `SettingsScreen()`), `locked.dataNote`; `ViewThatFits` + scroll; Dynamic Type capped at AX2 | `LockReason`, closures | `.glassProminent`, `.glass` ×3, `FootnoteText`, `ChromeMetrics` (**allowance in `DynamicTypeSourceGuardTests`**) | `Locked.overlay`, `Locked.primaryButton`, `Locked.restoreButton`, `Locked.includedButton`, `Locked.settingsButton` | **R** → locked `IndexCard` over `SceneSketch` (line art only, R-P5-B6 / decision 6). Audit has a special "text contrast measured by pixels" rule because of this card (§15.3). |
| `LockReason+Copy.swift` (29) | `titleKey`, `messageKey`, `primaryActionKey` | — | — | — | **K** |
| `PaywallFailure+Copy.swift` (24) | four failure title/message keys | — | — | — | **K** |
| `PurchaseSection.swift` (12) | Wrapper → `PurchaseSectionContent(port:)` | env | — | — | **K\*** (moves with settings) |
| `PurchaseSectionContent.swift` (107) | Settings "Purchase" section: status row (checking / trial ends `paywall.purchase.trialEnds` date / unlocked `checkmark.seal` / locked title), unlock/trial button → paywall sheet, restore, header/footer | `PaywallModel(entryPoint: .settings)`, `PurchaseStatus(entitlement:)` | `Section`, `.sectionCaption()`, `LabeledContent` | `Paywall.purchaseSection`, `Paywall.unlockButton`, `Paywall.restoreButton` | **R** → `IndexSection` |

---

## 8. Settings — `App/Settings/` (system `Form` everywhere → Notebook index pages)

Navigation: `SettingsScreen(route:)` = `NavigationStack(path:)` over `SettingsSection.sections(for:)` (all 7 always: purchase, connections, you,
sceneFocus, notifications, data, about) + `navigationDestination(for: SettingsRoute)`. Toolbar Done (`common.done`, `Settings.doneButton`).
`.task`: `refreshWhoopState()`, `crossSourceStatus()`.

| File | Component | Reads (model / port) | IDs | Verdict |
|---|---|---|---|---|
| `SettingsScreen.swift` (145) | Root list + destinations; connections section inline (NightSourceRow, CrossSourceNoticeRow, WHOOP link with status) + HealthSettingsSection; "You" link; Data link | env ports, `SettingsSection`, `CrossSourceNotice.shows` | `Settings.screen`, `Settings.doneButton`, `Settings.whoopPage`, `Settings.profilePage`, `Settings.dataPage` | **R** → `NotebookPage` + `PageHeader` + `IndexSection`s with margin icons |
| `SettingsRoute.swift` (30) | `whoop, profile, hardwareChanges, rhythm, alertLayers, data, methods, methodsTopic(MethodsTopic), privacyPolicy, debug`; `initialPath(for: DebugLaunchScreen?)` | — | — | **K** (add routes if Notebook splits pages) |
| `AboutSection.swift` (45) | Methods link, `LanguageRow`, privacy link, version (`AppVersionText.display`), DEBUG "Debug (Development Builds)" | — | `Settings.methodsLink`, `Settings.privacyPolicy`, `Settings.version` | **R** |
| `LanguageRow.swift` (23) | Opens system settings, shows `AppLanguage.current.nativeName` | — | `Settings.languageRow` | **R** |
| `NightSourceRow.swift` (62) | `Picker` WHOOP / Apple Watch + confirmation dialog (`settings.nightData.confirm.*`) | `NightSourceChoiceModel` | `Settings.nightSource` | **R** → `PencilRingChoice` (two words) + system confirmation dialog |
| `CrossSourceNoticeRow.swift` (23) | Orange triangle + `settings.crossSource.title/body` + Learn More → methods topic `.dataSources` | closure | `Settings.crossSourceNotice` | **R** |
| `HealthSettingsSection.swift` (40) | `HealthAccessView` + "Check in Health" link + WHOOP step-writes warning | `HealthAccessModel`, `environment.hasWhoopStepWrites` | `Settings.healthSection` | **R** (shares `HealthAccessView` with onboarding) |
| `WhoopSettingsPage.swift` (86) | Status row, `WhoopConnectView`, footer (+ Apple-Watch note), Disconnect (destructive) + `WhoopDisconnectDialog`, result text; `static statusKey(_:)` used by `SettingsScreen` | `WhoopConnectionModel`, `WhoopDisconnectModel`, env | `Settings.whoopScreen`, `Settings.disconnectButton` | **R** |
| `WhoopDisconnectDialog.swift` (32) | `.confirmationDialog` keep history / delete WHOOP data | — | — | **K** (system dialog stays) |
| `ProfileSettingsPage.swift` (77) | Health facts + reload + Open Health; regularly trained toggle; `RegionPicker`; `VO2CalibrationRow`; `SleepRHRReferenceRow`; hardware-changes link; keyboard Done | `ProfileSettingsModel` | `Settings.profileScreen`, `Settings.hardwareChanges` | **R** |
| `ProfileFactsView.swift` (58) | Sex / birth year / cycle via `ProfileFactsDisplay` | `HealthProfileFacts?` | `Settings.profileFacts` | **R** (shared with onboarding profile step) |
| `RegionPicker.swift` (51) | Menu picker over `LifeTable.bundledRegions` + "Match device (X)" | binding | `Settings.regionPicker` | **R** (mock: half-height region sheet; shared with onboarding) |
| `VO2CalibrationRow.swift` (57) | TextField + "mL/kg/min" + save + offset + message | `ProfileSettingsModel` | — | **R** (Reddit Mono for the number) |
| `SleepRHRReferenceRow.swift` (59) | TextField + "bpm" + save + message (`settings.rhr.default %lld`) | `ProfileSettingsModel` | — | **R** |
| `HardwareChangesPage.swift` (49) | DatePicker + add + list with swipe-delete | `ProfileSettingsModel` | `Settings.hardwareChangesScreen` | **R** (`RuledList`) |
| `SceneFocusSection.swift` (47) | Body age toggle (`showsBodyAge` ↔ `!bodyAgeOptOut`), hide age line (`hidesAgeLine`, only if body age on), self-rating, rhythm link, experiment toggle + Learn More | `SceneFocusSettingsModel` | `Settings.bodyAgeToggle`, `Settings.sceneFocus` (on the **self-rating** toggle), `Settings.rhythmTable` (on the rhythm link), `Settings.experimentToggle` | **R** → `TickBox` rows. Decision 4: both toggles keep their meaning; "hide age line" now means "Home shows / hides the body-age row" — re-key copy (`settings.sceneFocus.hideAgeLine` "…age line…" no longer describes a tap line). |
| `RhythmSettingsScreen.swift` (66) | Per tier (`go/steady/care/recover`, header = `SceneVocabulary.slopeWord`) two `Stepper`s with `settings.rhythm.minutes %lld`, reset | `RhythmTableModel` | `Settings.rhythmScreen` | **R** → `NotebookStepper` + `CycleMark` + `TierGlyph` |
| `NotificationSettingsSection.swift` (37) | `NotificationPermissionRow` + strain alerts toggle + Alert Layers link + footer (+ WHOOP note) | `NotificationSettingsModel` | `Settings.strainAlertsToggle`, `Settings.alertLayers` | **R** |
| `NotificationPermissionRow.swift` (16) / `NotificationPermissionControls.swift` (56) | Permission status + Allow / Open Settings; reload on `.active` | `NotificationSettingsModel` | `Settings.notificationPermission` | **R** |
| `AlertLayersPage.swift` (69) | Three toggles (acute/longTerm/behavior) + footer | `NotificationSettingsModel` | `Settings.alertLayersScreen` | **R** |
| `DataPage.swift` (176) | Backup (export → `PassphraseSheet`, ShareLink, import), journal import, diagnostics (sheet), `DeleteAllSection`; `.fileImporter`; DEBUG opens diagnostics after 0.8 s for `-DVScreen diagnostics` | `BackupModel`, `JournalImportModel`, `DiagnosticsModel`, `DeleteAllModel` | `Settings.dataScreen`, `exportButton`, `exportShare`, `importBackupButton`, `importJournalButton`, `diagnosticsButton` | **R** → `ActionEntryRow`s; keep the DEBUG delay hook |
| `DeleteAllSection.swift` (25) | Destructive button + incomplete label | `DeleteAllModel` | `Settings.deleteAllButton` | **R** (rust, decision 5) |
| `DeleteAllConfirmationSheet.swift` (76) | Removes/keeps lists (8 SF icons), confirm bar `.borderedProminent .tint(.red)`, cancel | `DeleteAllModel` | `Settings.deleteAllCancel`, `Settings.deleteAllConfirm` | **R** → `NotebookSheet` + `VerdictList`; rust only here |
| `PassphraseSheet.swift` (87) | SecureFields, footer (failure in red / mismatch / hint), submit | `BackupModel`, `PassphraseRequest` | — | **R** |
| `PassphraseRequest.swift` (34) | export / importBackup(URL) + titles | — | — | **K** |
| `DiagnosticsSheet.swift` (51) | Preface + monospaced report + Share | `DiagnosticsModel` | `Settings.diagnosticsClose`, `diagnosticsShare`, `diagnosticsPreview` | **R** |
| `ImportReportText.swift` (23), `JournalImportOutcomeText.swift` (45), `BackupFailure+Copy.swift` (28) | Result/ failure text and key maps | — | — | **K\*** (restyle only) |
| `FileImportKind.swift` (14) | UTTypes | — | — | **K** |
| `PrivacyPolicyPage.swift` (38) | `PrivacyPolicyContent` sections (backend `LocalizedCopy`), `Disclaimer`, web link | — | `Settings.privacyPolicyScreen` | **R** |

---

## 9. Methods — `App/Methods/`

| File | Component | Reads | IDs | Verdict |
|---|---|---|---|---|
| `MethodsScreen.swift` (18) | Builds `MethodsModel(port: ExperimentStatusPort, language:)`, `jumpTo` | env | — | **K\*** |
| `MethodsPage.swift` (148) | `List`: epigraph, `methods.intro`, contents (jump), sections (`MethodsContent` paragraphs), `ExperimentStatusSection`, forecast scorecard lines, `Disclaimer`; DEBUG scrolls to experiment | `MethodsModel.items/epigraph/title(of:)/paragraphs(of:)/experiment/forecastLines` | `Methods.screen`, `Methods.disclaimer` | **R** |
| `ExperimentStatusSection.swift` (99) | `ExperimentCopy.summary/factorName/status/notes`, analyzed/settled/back-to-table dates | `ExperimentDisplay` | `Methods.experimentStatus` | **R** (`VerdictList`/`TallyGates`) |
| `MethodsSectionHeader.swift` (18) | Header text in `ChromeColors.secondaryText` | — | — | **D** |
| `Disclaimer.swift` (11) | `MethodsContent.disclaimer` + `info.circle` | — | — | **R** (used by `FinaleStep`, `PrivacyPolicyPage`, `MethodsPage`) |

---

## 10. Intents, App Shortcuts, Shared — all **K**

| File | Role | Note for Notebook |
|---|---|---|
| `App/Intents/FocusIntentHandler.swift` (120) | app-process entry for widget/LA buttons and shortcuts (`toggle`, `rate`, `rateSegment`, `start`, `end`, `startRefusal`, `execution`) | Not used by the app's own Start button (the app goes through `FocusPort`); keep. |
| `App/Intents/StartReadingFocusIntent.swift`, `StartExerciseFocusIntent.swift`, `EndFocusIntent.swift`, `FocusIntentError.swift`, `LongroadShortcuts.swift` | three App Shortcuts (phrases in `App/AppShortcuts.xcstrings`), tile color `.grayBlue` (matches SceneTint ink) | Unchanged. Their English sentence keys live in `Shared/Localizable.xcstrings` (appendix A). |
| `Shared/FocusActivityAttributes.swift` | `ActivityAttributes`, `ContentState = LiveActivityContent` | Unchanged (ActivityKit matching by type name). |
| `Shared/Intents/ToggleFocusIntent.swift`, `RateFocusIntent.swift`, `RateSegmentIntent.swift` | widget/LA buttons, compiled into both targets | Unchanged. |
| `Shared/Localizable.xcstrings` | one catalog for app + widget, 377 keys (settings 179, onboarding 67, paywall 37, scene 33, sentence keys 19, focus 11, common 9, locked 8, methods 8, landing 3, root 3) | Edited via `tools/strings.py` only. Full key → en → file table in appendix A. |

---

## 11. Adapters, ports, composition root — **K** (ports **K\***)

- `App/Adapters/*` (17 files: ActivityKit, BGTask, HealthKit authorizer/observer, MetricKit, notification response (uses `SceneVocabulary.selfRatingWord`
  for the five walk-reminder actions), StoreKit, WHOOP web auth, widget reloader, signposts) — no view code; keep.
- `App/AppEnvironment.swift` (1 220, `@Observable @MainActor`) and `+Data`, `+DataRights`, `+Diagnostics`, `+Entitlement`, `AppEnvironmentError`,
  `AppLanguage`, `LongroadApp`, `ReproductiveStatusWiring`, `UserStateTagChangeRelay` — keep. Observable members the screens watch:
  `sceneRevision`, `pendingLanding`, `entitlement`, `whoopState`, `nightSource`, `hasWhoopStepWrites`, `healthFacts`, `needsProfile`,
  `erasureIncomplete`, `onboardingCompleted` (via port). A Notebook home model reading `InsightsPort` must re-read on `sceneRevision` the
  same way `SceneScreenContent` does.
- `App/Ports/AppEnvironment+*Port.swift` (12): thin conformances. Expected additions (each = port field + adapter line + fake + pure function
  with tests, per handoff):
  - `FocusPort.startFocus(_ kind: FocusKind?)` (§6.2).
  - Body age during calibration (decision 10): `DailyReport.bodyAge` (`BodyAgeSummary`) is **nil while calibrating** ("关闭或校准中报告里没有它");
    the central `delta` + `interval` exist only on `AgeEngine.BaselineAgeEstimate` (`displayedDelta == nil`, `isCalibrating == true`), and the four
    gates live in `Sources/AgeEngine/CalibrationGate.swift` / `Sources/Ingestion/Engine/CalibrationGateInputs.swift`. No port exposes either →
    new port field(s) (e.g. `InsightsPort.bodyAgeEstimate()` + gate status) and an adapter reading the age service. This is the largest
    "missing readout".
  - Backfill fill line (decision 11): `ScenePort.backfillPhase()` returns only `BackfillProgress.Phase`; `BackfillProgress` has no fraction
    (`phase`, `windowStart/End`, per-resource progress, `replayedUpTo`, …). Needs `ScenePort.backfillProgress()` + a pure mapping to 0…1 in
    AppPresentation — that mapping is a **new rule**; get it approved (or keep the line indeterminate).
  - Home readouts/detail pages: `InsightsPort` has `report(for:)`, `reports(days:)`, `series(_:days:)`, `weeklyDigest`, `behaviorAssociations`,
    `feelAgreement`, `wellnessExport`, `exportWellness`, but **no AppPresentation view model consumes `InsightsPort` today** and there is **no
    `FakeInsightsPort`** in `Tests/AppPresentationTests/Fakes/` (14 files there: 11 port fakes + clock, defaults, error; no Insights fake). Notebook Home needs a new model + fake.
    Forecast accuracy for the weather page: `ExperimentStatusPort.forecastScorecard()` (today only on the methods page).

---

## 12. Debug harness — `App/Debug/` — **K\*** (extend, keep the pattern)

### 12.1 `DebugLaunchScreen` (`-DVScreen <case>`, Release → nil)

| Case | What it does today | Used by | Notebook change |
|---|---|---|---|
| `onboarding` | forces `OnboardingScreen`; with `-DVStep <OnboardingStep>` starts at a step | tour stops ×8, `AccessibilityAuditTests.testOnboarding` | keep; maybe add `-DVTourPage` for pages 2–3 |
| `scene` | `SceneScreen()` | — | keep (= Home) |
| `settings` | Home + settings sheet (`opensSettings`) | `settings` stop and 6 tap-through stops, audit `testSettings` | keep |
| `methods` | `NavigationStack { MethodsScreen() }` as root | `methods` stop, audit `testMethods` | keep |
| `focus` | Home; `runDebugLaunch` → `model.start(.reading)` | `focus` stop, audit `testFocus` | keep, explicit `.reading` (deterministic) |
| `sessionEnd` | start + `endSession()` | `sessionEnd` stop, audits `testSessionEnd`/`Medium` | keep |
| `debug` | `DebugScreen` (Chinese, DEBUG only, exempt from CJK rule) | — | keep, no restyle needed |
| `paywall` | `PaywallSheet(entryPoint: .settings)` as root | `paywall` stop, audit `testPaywall`, `PaywallRestoreTests.testPaywallShowsTermsAboveTrialButton` | keep |
| `locked` | Home + `LockedOverlay(reason: .trialEnded)` overlay (debug overlay, not real lock) | — (the `locked` stop uses scenario `lockedExpired`) | replace overlay type |
| `landing` | Home + `NotificationLandingCard(sampleLanding)` top overlay ("Weekly summary" / "Sample landing") | `landing` stop | replace overlay type |
| `segmentRating` | Home + `SegmentRatingStrip` bottom overlay (no real walk stretch) | `segmentRating` stop | replace with Notebook segment entry |
| `hardwareChanges` | settings path `[.profile, .hardwareChanges]` | stop | keep |
| `alertLayers` | settings path `[.alertLayers]` | stop | keep |
| `experiment` | methods scrolled to experiment | stop | keep |
| `diagnostics` | settings path `[.data]` + opens diagnostics after 0.8 s | stop | keep |
| `purchase` | settings root (anchor `Paywall.purchaseSection`) | stop | keep |
| `checkIn` | Home + check-in sheet | stop, audit `testCheckIn` | keep |

Other DEBUG flags: `-DVStep`, `-DVWhoopConnect oneTap`, `-DVColorScheme light|dark`, `-DVEndSheetLarge YES`, `-DVEntitlement storekit`
(`DebugEntitlementOverride`), `-DVUITest <scenario>`.

**New cases the Notebook needs** (none exist): the four detail pages (`detailSlope`, `detailWeather`, `detailBodyAge`, `detailRoad`), body age
revealed vs hidden, rhythm page and data page direct (today only via taps), region sheet, delete-all confirmation, WHOOP page direct. Home
states from the night/home-states mock (first run, age calibrating, steep + rain, Apple-Watch-only) need **scenarios**, not screens (§12.2).

### 12.2 `UITestScenario` + fixtures

- Scenarios: `fresh` (onboarding not done, `trialAvailable`, WHOOP not connected, profile male 1990), `lockedExpired` (snapshot, trial expired,
  restore unlocks), `unlocked` (no snapshot → first-run line), `unlockedWithHistory` (snapshot + one sent weekly notification).
  Mirrored as raw values in `UITests/Support/LaunchScenario.swift` (`LaunchScenario.Scenario`).
- `UITestFixtures.seed` writes **only** a `SceneSnapshot` (`SceneSamples.parameters(slope: .gentle, position: 0.45, projectedPosition: 0.7,
  weather: .clear, posture: .walking)`) and one weekly `NotificationRecord`. It writes **no `DailyReport`, no series, no age estimate, no
  check-ins** → every Notebook readout would render its empty state in every screenshot and audit. Fixtures must append report events
  (`DailyReportLog`, AppCore) and whatever feeds `series`/age, deterministically.
- Missing scenarios for the home-state mocks: Apple-Watch-only (`nightSource = .appleWatch`), age calibrating, steep + rain, backfill in
  progress. Add enum cases in both `App/Debug/UITest/UITestScenario.swift` and `UITests/Support/LaunchScenario.swift`.
- `UITestComposition.swift` (stubs: `StubHealthQuerying` all empty, `StubWhoopReader` empty, `NoopLiveActivityPresenter`, …) — keep.

---

## 13. `Sources/AppPresentation` — models per area (view-model contract the Notebook views bind to)

Dependency rule (`AppPresentation.swift`): no SwiftUI/UIKit; models emit enums, views map to catalog keys; backend sentences rendered with
injected `CopyLanguage`. Mac-only (cannot be compiled by `tools/linux-check`).

| Area | Types | Consumed by (today) | Notebook impact |
|---|---|---|---|
| Root | `RootRoute`, `RootRouteResolver` | `AppRootView` | none |
| Scene | `SceneScreenModel` (`snapshot`, `session`, `endSheet`, `paywallRequested`, `paywallEntryPoint`, `chrome`, `drawnSnapshot`, `parameters(at:)`, `panel(at:)`, `landing`, `showsWhoopLink`, `showsBottomLinks`, `isSessionActive`, `ageLineText`, `showsAgeLine(at:)`, `load()`, `reloadIfSceneChanged()`, `keepFresh()`, `endSheetDismissed()`, `tap`, `requestPaywall(from:)`, `showAgeLineForAccessibility()`, `start(_:)`, `endSession()`, `rate(_:)`, `rateSegment(_:rating:)`, `restoreFailure`, `isShowingRestoreFailure`, `restorePurchases()`, `landingFeedback(useful:)`, `dismissLanding()`; `noticeDuration 3`, `reloadInterval 60`), `SceneChrome` (+`trialEndingSoonWindow 86 400`), `SceneChromeInputs`, `SceneChromeState`, `SceneNotice`, `SetupPrompt`, `FirstRunStatus` | `SceneScreenContent`, `SceneChromeLine` | **Model change** (§6): remove tap/age-line, optional kind, maybe pending fuse. Everything else reused. `showsBottomLinks` → rename/reuse for "actions visible". |
| Focus | `FocusPanelState` (`progress: SessionProgress`, `bucket: ProgressBucket`, `segmentRating: SegmentRatingPrompt?`, `make(session:at:)`, `withoutSegmentRating`), `SegmentRatingPrompt` | `SessionPanel` | none; the "fills a page" line can use `FocusPanelState.fraction(of:at:)` (internal `static`, make public or recompute in view from `progress.interval` — drawing only, no digits). |
| Common | `ProgressBucket` (`justStarted <1/3`, `midway <2/3`, `almostDone`) | `QualitativeProgressValue` | none |
| CheckIn | `CheckInModel` (`feel`, `energy`, `latestToday`, `unwell`, `isWorking`, `failure`, `load`, `canRecord`, `record`, `markUnwell`, `markBetter`, `removeUnwellMark`), `CheckInFailure` | `CheckInSheet` | none |
| Connect | `HealthAccessModel`, `WhoopConnectionModel` (`clientID`, `clientSecret`, `isWorking`, `outcome`, `state`, `method`, `isConnected`, `showsCredentialForm`, `canSubmitCredentials`, `offersConnect`, `offersCredentialEditing`, `canCancelEditing`, `refresh/submit/saveAndConnect/connect/editCredentials/cancelEditing`), `WhoopConnectOutcome` | `HealthAccessView`, `WhoopConnectView`, `DeveloperCredentialsForm`, `OneTapConnectButton` | none |
| Data | `BackupModel`, `BackupFailure`, `DeleteAllModel` (`idle/confirming/deleting/done/incomplete`), `DiagnosticsModel`, `ImportReport`, `JournalImportModel` | `DataPage` & sheets | none |
| Methods | `MethodsModel` (`items: [.section, .experiment, .forecastScorecard]`, `epigraph`, `title(of:)`, `paragraphs(of:)`, `experiment`, `forecastLines`) | `MethodsPage` | none |
| Onboarding | `OnboardingModel` (`step`, `tourPage`, `nightPath`, `connection`, `healthAccess`, `paywall`, `steps`, `primaryAction`, `offersNotNow`, `canGoBack`, `isBusy`, `advance/back/performPrimary/notNow/chooseAppleWatch/chooseWhoop/…/finish`), `TourPage` (`sampleSlope/Weather/Posture/Position`) | `OnboardingContent` & steps | add page-number pure function (decision 8) |
| Paywall | `PaywallModel` (`phase`, `offer`, `isWorking`, `offersNotNow`, `failure`, `isShowingFailure`, `load/startTrial/unlock/restore`), `PaywallOffer` (`trialDays`), `PaywallEntryPoint` (`onboarding/locked/settings/sceneTap`), `PaywallFailure`, `PurchaseStatus`, `LockPresentation`, `LockReason` | paywall, trial step, purchase section, locked card | `sceneTap` naming only |
| Settings | `SceneFocusSettingsModel` (`hidesAgeLine`, `showsBodyAge`, `selfRatingEnabled`, `experimentEnabled`), `SettingsSection`, `NotificationSettingsModel`, `NightSourceChoiceModel`, `ProfileSettingsModel`, `ProfileFactsDisplay`, `RhythmTableModel` (`tiers [.go,.steady,.care,.recover]`), `AlertLayerToggles`, `AppVersionText`, `CrossSourceNotice`, `HardwareChangeList`, `VO2CalibrationMessage`, `SleepRHRReferenceMessage`, `WhoopDisconnectModel` | settings pages | none (decision 4 keeps both toggles) |
| Ports | 12 protocols (`CheckIn`, `DataRights`, `Entitlement`, `ExperimentStatus`, `Focus`, `HealthAccess`, `Insights`, `NotificationPermission`, `Onboarding`, `Scene`, `Settings`, `WhoopConnection`) | — | additions in §11 |

### 13.1 Hard-rule conflict to settle before the plan

The handoff allows only "port fields + pure functions" in AppPresentation. Decisions 1 and 4 cannot be implemented that way: they **delete
behaviour** from `SceneScreenModel` and AppCore (`GestureArbiter`, `TapKind`, `SceneScreenFrame.showsAgeLine`) and change
`FocusPort.startFocus`'s signature. Decision 10 needs a new adapter reaching the age service; decision 11 needs a new progress mapping; the
Home readouts need a brand-new view model over `InsightsPort`. The plan should state this as an explicit, owner-approved exception list.

---

## 14. Widget — `Widget/` (组件画面不改; Live Activity restyled last)

| Path | Role | Verdict |
|---|---|---|
| `LongroadWidgetBundle.swift`, `SceneWidget.swift`, `SceneEntry.swift`, `SceneTimelineProvider.swift`, `WidgetStoreAccess.swift`, `WidgetLanguage.swift`, `View+WidgetLanguage.swift` | bundle, config (5 families), provider, store gate, language | **K** |
| `Views/HomeSceneView.swift`, `LayeredSceneView.swift`, `SceneCaptionView.swift`, `SceneContainerBackground.swift`, `SceneEntryView.swift`, `AccessoryCircularView.swift`, `AccessoryInlineView.swift`, `AccessoryRectangularView.swift`, `FocusButton.swift`, `FocusButtonLabelStyle.swift` | widget faces; `FocusButton` = the logic reference for decision 1 | **K** |
| `Intents/ShowAgeLineIntent.swift` | widget figure tap → `AgeLineFlag` | **K** (unless the owner extends decision 4 to the widget) |
| `LiveActivity/FocusLiveActivity.swift` | lock screen + Dynamic Island (expanded leading figure / trailing weather / center caption / bottom detail; compact; minimal); `.sceneTint()` | **K\*** restyle in step 6 |
| `LiveActivity/FocusActivityLockScreenView.swift`, `FocusActivityDetail.swift`, `FocusCompactTrailing.swift`, `FocusFigureGlyph.swift`, `FocusTimerBar.swift` (`ProgressView(timerInterval:)`, labels `WidgetCopy.readingProgress/walkProgress`), `RatingButtonsView.swift` (`RateFocusIntent`, SF `SceneSymbols.selfRating`), `SegmentRatingButtonsView.swift` (`RateSegmentIntent`), `UpcomingWeatherLabel.swift` | LA pieces | **K\*** restyle; ratings → the five figures (decision 3) |
| `Previews/FocusActivityPreviews.swift`, `SceneWidgetPreviews.swift` | previews | **K\*** update with LA |

Constraints for the LA step: LA views run in the **widget extension**. They cannot see `App/Notebook/` (sources are per target in `project.yml`)
nor fonts registered only in the app (handoff: "只注册在 app target"). Decision 3 puts the five figures in the LA → the icon assets (and any
Notebook token/font used there) must be compiled into **both** targets (e.g. a `Shared/Notebook/` slice listed under both targets, or a second
asset catalog in `Widget/`). LA copy comes from `WidgetCopy` (backend `LocalizedCopy` in `Sources/WidgetCore`, not the String Catalog); any LA
wording change (progress words, "End focus") edits `Sources/WidgetCore` — a Sources package the handoff does not list as editable.

---

## 15. UITests — what each relies on, and what must change

### 15.1 Functional tests

| Test | Relies on | Change |
|---|---|---|
| `SmokeTests.testFreshLaunchShowsTour` | `Onboarding.screen`, `Onboarding.step("tour")`, absence of `Scene.canvas` | none if IDs kept |
| `SmokeTests.testUnlockedLaunchShowsScene` | `Scene.canvas`, `Scene.settingsButton` exists, no `Locked.overlay`, no `Onboarding.screen` | keep both IDs on Home |
| `SmokeTests.testLockedLaunchShowsLockedOverlay` | `Locked.overlay`, `Scene.settingsButton` reachable while locked | keep |
| `FocusSessionTests.testTapSceneStartsReadingThenEndAndRate` | **tap on `Scene.canvas` at (0.5, 0.2)** → 1.5 s → `Focus.panel`; no `Focus.segmentRatingStrip`; `Focus.endButton` tap → `Focus.endSheet`; `Focus.skipButton` present, `Focus.okButton` absent; `Focus.ratingFace(4)` tap → sheet gone, panel gone | **rewrite**: tap a new Start-focus ID (e.g. `Focus.startButton` / `Scene.startFocusButton`, append-only), assert it flips to End in place; rename test. With stubs the recognizer is not `.exercising` → reading session, so the assertions hold. |
| `CheckInTests.testRecordFeelThenMarkUnwellAndBetter` | `Scene.checkInLink` → `CheckIn.sheet`; `CheckIn.save` disabled until `CheckIn.feel + ".4"`; `CheckIn.latest` after reopen; `reveal(CheckIn.unwellBegin)` (swipe up), `CheckIn.unwellBetter`, `CheckIn.unwellRemove` | keep IDs on the new controls; `save.isEnabled` semantics must survive (Notebook buttons must use `.disabled`, not just a color) |
| `PaywallRestoreTests.testLockedUserRestoresPurchase` | `Locked.overlay` → `Locked.restoreButton` → overlay gone; `Scene.canvas`, `Scene.settingsButton` | keep |
| `PaywallRestoreTests.testLockedTapOnSceneOpensPaywall` | **tap on `Scene.canvas` (0.5, 0.2) while locked** → `Paywall.sheet`, `Paywall.restoreButton` | **rewrite or delete**: no canvas tap any more → tap `Locked.primaryButton` (decision 6) or the Start button while locked |
| `PaywallRestoreTests.testPaywallShowsTermsAboveTrialButton` | `-DVScreen paywall`; `Paywall.trialButton`, `Paywall.terms`, `Paywall.price`; terms.maxY ≤ trialButton.minY; both inside the window, hittable | Notebook paywall must keep terms above the trial button on one screen (3.1.2) |
| `OnboardingFlowTests.testFreshInstallReachesSceneWithTrial` | step containers; `Onboarding.tourExample`; 3 × `primaryButton` through the tour; whoop step without `notNowButton`; `credentialClientID` typeText, `connectButton`; health `healthAllowButton`; profile primary; notifications `notNowButton`; trial terms above `trialButton`; finale primary → `Scene.canvas`, no `Locked.overlay` | keep IDs; primary button must be `isHittable && isEnabled` |
| `OnboardingFlowTests.testAppleWatchPathReachesScene` | `useAppleWatchButton` → `appleWatchExplainer` in the same step, no `whoopConnect`, `useWhoopButton` present | keep |
| `OnboardingFlowTests.testOnboardingTrialTermsAboveTrialButton` | `-DVStep trial`; terms above trial button; `notNowButton` present | keep |
| `DeleteAllDataTests.testDeleteAllReturnsToOnboarding` | `Scene.settingsButton` → `Settings.screen` → `reveal(Settings.dataPage)` (swipe up ≤ 6) → `Settings.exportButton` (page loaded) → `reveal(deleteAllButton)` → `deleteAllCancel`/`deleteAllConfirm` → back to `Onboarding.step("tour")`; `Scene.canvas` and `Settings.screen` disappear | keep IDs; Notebook settings must still scroll so `swipeUp` reveals rows |
| `DeleteAllDataTests.testLockedUserCanReachDataRights` | `Locked.settingsButton` → data page; five buttons exist and `isEnabled`; `diagnosticsButton` → `diagnosticsPreview` → `diagnosticsClose`; delete → cancel | keep |

### 15.2 Screenshot tour — `UITests/Support/ScreenshotTour.swift` (29 stops; default en + zh-Hans × light × default size; `DV_SCREENSHOT_TOUR_FULL=1` adds pseudo, dark, AX3; `DV_SCREENSHOT_TOUR_ONLY=a,b`)

| Stop | Scenario | `-DVScreen` / `-DVStep` / taps | Anchor ID |
|---|---|---|---|
| `scene` | unlockedWithHistory | — | `Scene.canvas` |
| `sceneFirstRun` | unlocked | — | `Scene.canvas` |
| `locked` | lockedExpired | — | `Locked.overlay` |
| `focus` | unlockedWithHistory | `focus` | `Focus.panel` |
| `segmentRating` | unlockedWithHistory | `segmentRating` | `Focus.segmentRatingStrip` |
| `sessionEnd` | unlockedWithHistory | `sessionEnd` | `Focus.endSheet` |
| `landing` | unlockedWithHistory | `landing` | `Scene.landingCard` |
| `checkIn` | unlockedWithHistory | `checkIn` | `CheckIn.sheet` |
| `onboarding-tour/whoop/health/profile/whoopWrites/notifications/trial/finale` (8) | fresh | `onboarding` + step | `Onboarding.step(<step>)` |
| `paywall` | fresh | `paywall` | `Paywall.sheet` |
| `settings` | unlockedWithHistory | `settings` | `Settings.screen` |
| `settings-purchase` | fresh | `purchase` | `Paywall.purchaseSection` |
| `settings-whoop` | unlockedWithHistory | `settings`, tap `Settings.whoopPage` | `Settings.whoopScreen` |
| `settings-profile` | unlockedWithHistory | `settings`, tap `Settings.profilePage` | `Settings.profileScreen` |
| `settings-hardwareChanges` | unlockedWithHistory | `hardwareChanges` | `Settings.hardwareChangesScreen` |
| `settings-rhythm` | unlockedWithHistory | `settings`, tap `Settings.rhythmTable` | `Settings.rhythmScreen` |
| `settings-alertLayers` | unlockedWithHistory | `alertLayers` | `Settings.alertLayersScreen` |
| `settings-data` | unlockedWithHistory | `settings`, tap `Settings.dataPage` | `Settings.dataScreen` |
| `settings-diagnostics` | unlockedWithHistory | `diagnostics` | `Settings.diagnosticsPreview` |
| `settings-privacyPolicy` | unlockedWithHistory | `settings`, tap `Settings.privacyPolicy` | `Settings.privacyPolicyScreen` |
| `methods` | unlockedWithHistory | `methods` | `Methods.screen` |
| `experiment` | unlockedWithHistory | `experiment` | `Methods.experimentStatus` |

Missing for the Notebook: four detail pages, body age revealed, tour pages 2–3 (the `tour` stop shows only page 1), Home states (calibrating,
Apple-Watch-only, steep + rain, backfilling), dark Home (mock has a night page; only the full matrix runs dark), region sheet, delete-all
confirmation, Live Activity (not reachable from XCUITest — keep it to `#Preview`s). Screenshots land in `docs/ui-screenshots/` via
`tools/mac-close-out.sh --ui-tests` (`tools/name-screenshots.py` names them `<stop>_<lang>_<appearance>_<size>.png`); the handoff wants new
screenshots side by side with the mocks.

### 15.3 Accessibility audit — `UITests/AccessibilityAuditTests.swift` (10 cases)

Cases: `testOnboarding` (fresh, onboarding/tour), `testScene` (unlockedWithHistory, `Scene.canvas`), `testLocked` (lockedExpired), `testFocus`
(`focus`), `testSessionEnd` (`sessionEnd` + `-DVEndSheetLarge YES`), `testSessionEndMedium` (no clipping check), `testPaywall`, `testSettings`,
`testMethods`, `testCheckIn`. Each runs English (all types minus Dynamic Type) + pseudo-language (`-NSDoubleLocalizedStrings YES`, clipping only).

Exemptions (the handoff forbids adding any): contrast on `Scene.canvas` and `Onboarding.tourExample` (placeholder art), elements without an
element, elements outside `measurable` (bottom 120 pt), disabled controls; text contrast re-measured by pixels (≥ 4.5:1 → note, not failure);
clipping inside `UILabel` (system nav titles, menu pickers).

Notebook risks against this: Reenie Beanie handwriting and pencil marks that are `Text` get audited (make decorative ones `accessibilityHidden`,
never carry required info — D-UI-9); `ink-3`/apricot text on cool paper; hatched veil "Tap to show" over the body-age value; Reddit Mono
light weights at small sizes; dark tokens (night mock) are never audited (audit runs default appearance only) — consider an audit pass in dark.
No audit case exists for detail pages, rhythm, data, WHOOP pages, delete-all sheet → add (anchors already exist for most).

---

## 16. Source guards, tooling, and docs that the replacement trips

| Guard / file | Rule today | Notebook consequence |
|---|---|---|
| `Tests/VitalsCoreTests/DynamicTypeSourceGuardTests.swift` | In `App/` (not `App/Debug/`): `.system(size:` and **`.custom(`** forbidden with **no** allowances; `minimumScaleFactor(` only in `App/Screens/SceneChromeLine.swift`; `dynamicTypeSize(...` only in `App/Screens/SceneScreenContent.swift` and `App/Paywall/LockedOverlay.swift`; `allowancesAreLive` fails if a listed file no longer uses the pattern | **Every Notebook font call `Font.custom(_:size:relativeTo:)` fails this test.** Add one allowance for the font file (e.g. `App/Notebook/NotebookFont.swift`, reason "custom faces, scaled with `relativeTo:`") and route all fonts through it. Delete the three existing allowances in the commits that delete those files (else `allowancesAreLive` fails). Runs on Linux. |
| `Tests/VitalsCoreTests/UIStringCatalogTests.swift` | semantic keys complete in en + zh-Hans; no dead keys (scans `App`, `Shared`, `Widget`, `Sources/AppPresentation`); placeholders paired; forbidden words; **no digits outside specifiers for `scene.`, `focus.`, `landing.`, `widget.`, `onboarding.tour.`**; no CJK literals in `App`, `Widget`, `Sources/AppPresentation` (except `App/Debug/`, comments, `#Preview`, Logger); initializer list includes `"FootnoteText("`; `legacyListRemoved` forbids `tools/ui-strings-legacy.txt` | D-UI-8 numbers come only from formatted values (placeholders) — fine; but fixed copy like "updates Mondays" or mock unit labels must avoid literal digits under those prefixes. New key prefixes (e.g. `home.`, `detail.`, `notebook.`) must be added to `tools/strings.py` `PREFIXES` **and** `Tests/VitalsCoreTests/StringCatalogFile.swift` `prefixes` (line 23, same list of 11). Note: some AccessibilityID values equal catalog keys (`root.startupFailed`, `scene.trialEndingSoon`), so the dead-key scan counts the ID file as a use — deleting the `Text` alone will not surface those as dead. Runs on Linux. |
| `Tests/VitalsCoreTests/OnboardingCatalogTests.swift` | tour keys exist; onboarding copy outside the night step never says "WHOOP"/"dualvitals"; finale copy says "data", never "score"/"打分" | keep when rewriting tour copy (decisions 1, 9) |
| `Tests/VitalsCoreTests/PaywallCatalogTests.swift` | paywall values: digits only in placeholders; `paywall.price` one `%@`; trial terms keys exist (`paywall.terms.length` `%lld`); no "WHOOP" | keep |
| `tools/strings.py` | `PREFIXES`, `NO_DIGIT_PREFIXES`, `add/remove/format/check`; merge driver | the only way to touch the catalog |
| `project.yml` | `LongroadUITests` compiles `App/Chrome/AccessibilityID.swift`; app target = `path: App` (so `App/Notebook/` and an asset catalog there are picked up automatically); widget target = `Widget` + `Shared` | update the path if `AccessibilityID` moves; fonts need `Info.plist` `UIAppFonts` (app) — none today; license files for OFL fonts |
| `Tests/VitalsCoreTests/ThirdPartyDependencyGuardTests.swift` | no `.package(`, no `framework:`/`carthage:`/`bundle:` deps, no `.xcframework/.framework/.a` anywhere under `App`, `Widget`, `Shared`, `Sources`, `Tests`, `UITests`, `tools` | bundled `.ttf/.otf` fonts are fine; the icon generator in `tools/notebook-icons/` must stay pure Python (no vendored binaries) |
| `tools/check-release-harness.sh` | Release binary must not contain `DVUITest` | new DEBUG flags follow the same `#if DEBUG` pattern |
| `docs/architecture.md` L23, L115 | names `App/Chrome/AccessibilityID.swift`, `App/Screens` | update |
| `docs/specs/ui-scene-elements.md` | ~15 code references into `App/Screens/*`, `App/Chrome/QualitativeProgressValue.swift`, `GestureArbiter.swift` | update when files move |
| `App/Info.plist` | `UILaunchScreen` empty dict; no `UIAppFonts` | add fonts; consider launch background color |
| Linux check | AppCore, AppPresentation, SceneRendering, WidgetCore, App, Widget, UITests are **Mac-only**; VitalsCore tests (catalog + source guards) run on Linux | every Notebook commit can only be pre-checked for strings/guards on Linux; views, models and UI tests need a Mac round (~40 min each) |

---

## 17. Cross-area coupling that breaks "one screen per step, no half-new screens"

The handoff orders: 1 foundation → 2 Home → 3 focus & feeling → 4 onboarding → 5 paywall/locked/settings/methods → 6 polish. These views are
shared across steps:

| Shared view | Hosts | Steps it straddles |
|---|---|---|
| `SessionPanel`, `SessionEndSheet`, `SegmentRatingStrip`, `NotificationLandingCard`, `CheckInSheet`, `LockedOverlay`, `SettingsButton`, `BottomLinks`, `SceneChromeLine` | all hosted inside `SceneScreenContent` | Home (2) vs focus/feeling (3) vs locked (5): redoing Home in step 2 leaves old focus panel/end sheet/check-in/landing/locked card inside the new Home. Merge 2 + 3 (and the locked card) or accept a staged Home. |
| `WhoopConnectView`, `DeveloperCredentialsForm`, `OneTapConnectButton` | onboarding night step, Settings → WHOOP | 4 vs 5 |
| `HealthAccessView`, `HealthRationaleList` | onboarding health step, Settings → Connections | 4 vs 5 |
| `ProfileFactsView`, `RegionPicker` | onboarding profile step, Settings → You | 4 vs 5 |
| `OfferDetails`, `TrialTermsView`, `IncludedFeatureList` | onboarding trial step, paywall sheet | 4 vs 5 |
| `Disclaimer` | onboarding finale, privacy policy, methods | 4 vs 5 |
| `RatingFaces` | end sheet, segment strip (and `ScalePicker` duplicate in check-in) | 3 |
| `PaywallSheet` | Home (locked, trial-ending line, Start while locked), locked card, settings purchase row, DEBUG root | 2/3 vs 5 |

---

## 18. AccessibilityID inventory (values must not change; append only)

`app` = number of App files that set it; tests = UITests that query it. Proposed new host = where the ID lives after the Notebook.

| ID (value) | Set in today | UITests | Notebook host |
|---|---|---|---|
| `Root.launching` `root.launching` | AppRootView | — | same |
| `Root.startupFailed` / `Root.startupRetry` | AppRootView | — | same |
| `Onboarding.screen` `onboarding.screen` | OnboardingContent | Smoke, OnboardingFlow, DeleteAll | Notebook onboarding frame |
| `Onboarding.step(raw)` `onboarding.step.<raw>` | OnboardingContent | Smoke, Tour, OnboardingFlow, DeleteAll, Audit | each page container |
| `Onboarding.primaryButton` / `backButton` / `notNowButton` / `useAppleWatchButton` / `useWhoopButton` | OnboardingContent (+ TrialStep for notNow) | OnboardingFlow (all but back) | Notebook action row |
| `Onboarding.progressDots` | OnboardingProgressDots | — | page-number stamp |
| `Onboarding.tourExample` | TourPageView | OnboardingFlow, Audit (exempt) | taped sample painting |
| `Onboarding.whoopConnect` / `connectButton` / `credentialClientID` / `credentialSecret` / `editCredentialsButton` / `oneTapButton` | WhoopConnectView, DeveloperCredentialsForm, OneTapConnectButton | OnboardingFlow (whoopConnect, connectButton, credentialClientID) | same controls |
| `Onboarding.appleWatchExplainer` | NightDataStep | OnboardingFlow | Apple Watch block |
| `Onboarding.healthAccess` / `healthAllowButton` | HealthAccessView | OnboardingFlow (allow) | same |
| `Paywall.sheet` | PaywallContent | PaywallRestore, Tour, Audit | Notebook paywall page |
| `Paywall.trialButton` / `unlockButton` / `restoreButton` / `retryButton` / `notNowButton` | PaywallContent, TrialStep, PurchaseSectionContent | PaywallRestore, OnboardingFlow | same buttons |
| `Paywall.terms` / `Paywall.price` | TrialTermsView, OfferDetails | PaywallRestore, OnboardingFlow | terms block / price figure |
| `Paywall.includedList` | IncludedFeatureList | — | included list |
| `Paywall.purchaseSection` | PurchaseSectionContent | Tour | settings purchase section |
| `Locked.overlay` / `primaryButton` / `restoreButton` / `includedButton` / `settingsButton` | LockedOverlay | Smoke, PaywallRestore, Tour, OnboardingFlow, DeleteAll, Audit | locked `IndexCard` |
| `Scene.canvas` `scene.canvas` | SceneScreenContent (sceneLayer) | Smoke, PaywallRestore, Tour, Focus, OnboardingFlow, DeleteAll, Audit (exempt) | taped painting on Home (inert) |
| `Scene.settingsButton` | SettingsButton | Smoke, PaywallRestore, DeleteAll | Home header icon |
| `Scene.checkInLink` | BottomLinks | CheckIn | "How do you feel?" button |
| `Scene.bottomLinks` | BottomLinks | — | actions row container (or retire) |
| `Scene.chromeLine` / `setupPrompt` / `trialEndingSoon` | SceneChromeLine | — | today/status line, setup note, trial line |
| `Scene.ageLine` | AgeLineOverlay | — | Body-age readout value (decision 4) |
| `Scene.landingCard` / `landingDismiss` / `landingUseful` / `landingNotRelevant` | NotificationLandingCard | Tour (card) | `IndexCard` |
| `CheckIn.sheet` / `close` / `save` / `latest` / `feel` (`.1–.5`) / `energy` (`.1–.5`) / `unwellBegin` / `unwellBetter` / `unwellRemove` | CheckInSheet | CheckIn, Tour, Audit | Notebook check-in sheet |
| `Focus.panel` / `endButton` | SessionPanel | Tour, Focus, Audit | `SessionEntry` / in-place End button |
| `Focus.segmentRatingStrip` | SegmentRatingStrip | Tour, Focus | segment entry |
| `Focus.endSheet` / `skipButton` / `okButton` | SessionEndSheet | Tour, Focus, Audit | end sheet |
| `Focus.ratingFace(n)` `focus.ratingFace.n` | RatingFaces | Focus | `RatingFigureStrip` |
| **new** Start button (e.g. `focus.startButton`) | — | Focus (rewritten) | Home primary button |
| **new** detail pages / readout entries (e.g. `scene.readout.slope`, `detail.slope`…) | — | tour + audit | Home + sheets |
| `Settings.*` (41 values: `screen`, `doneButton`, `whoopPage`, `whoopScreen`, `disconnectButton`, `profilePage`, `profileScreen`, `profileFacts`, `regionPicker`, `hardwareChanges`, `hardwareChangesScreen`, `nightSource`, `crossSourceNotice`, `healthSection`, `bodyAgeToggle`, `sceneFocus`, `rhythmTable`, `rhythmScreen`, `experimentToggle`, `notificationPermission`, `strainAlertsToggle`, `alertLayers`, `alertLayersScreen`, `dataPage`, `dataScreen`, `exportButton`, `exportShare`, `importBackupButton`, `importJournalButton`, `diagnosticsButton`, `diagnosticsClose`, `diagnosticsPreview`, `diagnosticsShare`, `deleteAllButton`, `deleteAllCancel`, `deleteAllConfirm`, `methodsLink`, `privacyPolicy`, `privacyPolicyScreen`, `languageRow`, `version`) | the settings files in §8 | Tour, DeleteAll, Audit (screen) | same rows on Notebook pages |
| `Methods.screen` / `experimentStatus` / `disclaimer` | MethodsPage, ExperimentStatusSection | Tour, Audit | Notebook methods page |

IDs never queried by any test (safe to re-home freely, but keep values): `Root.*`, `Onboarding.backButton`, `progressDots`, `credentialSecret`,
`editCredentialsButton`, `oneTapButton`, `healthAccess`, `Paywall.includedList`, `notNowButton`, `retryButton`, `unlockButton`,
`Locked.primaryButton`, `includedButton`, `Scene.ageLine`, `bottomLinks`, `chromeLine`, `landingDismiss/Useful/NotRelevant`, `setupPrompt`,
`trialEndingSoon`, `CheckIn.close`, `energy`, 17 `Settings.*` (`bodyAgeToggle`, `crossSourceNotice`, `diagnosticsShare`, `disconnectButton`, `doneButton`, `experimentToggle`, `exportShare`, `healthSection`, `languageRow`, `methodsLink`, `nightSource`, `notificationPermission`, `profileFacts`, `regionPicker`, `sceneFocus`, `strainAlertsToggle`, `version`), `Methods.disclaimer`.

---

## 19. Key changes the owner's answers force in existing copy

| Key | Current en | Why it changes |
|---|---|---|
| `onboarding.tour.slope.title` | "The Slope Is Today's Effort" | decision 9 → "resistance" (only "effort" meaning slope in the catalog; the HealthKit "effort level / physical effort" in `InfoPlist.xcstrings` and `PrivacyPolicyContent` is Apple's data type, leave it) |
| `onboarding.tour.focus.title` | "Tap to Focus, Then Take a Walk" | decision 1 (tap no longer starts focus) |
| `onboarding.tour.focus.body` | "Tap the hillside to start a reading session. When a stretch is done, Longroad reminds you to stand up and walk for a bit." | decision 1 |
| `scene.action.startReading/startExercise/endFocus/showAge`, `scene.figure` | "Start Reading Focus", "Start Exercise Focus", "End Focus", "Show Age", "Figure" | removed with the gestures |
| `scene.pendingStart` | "Tap again to cancel" | removed or kept with the fuse (§6.3) |
| `settings.sceneFocus.hideAgeLine` | "Hide Age Line" | decision 4: now "show / hide the body-age row on Home" |
| `settings.sceneFocus.footer` | "With the age line hidden, tapping the figure no longer shows your age. Rating your focus sessions is how …" | decision 4 removes the figure tap; first sentence is wrong after the change |
| `onboarding.progress %lld %lld` | "Step %1$lld of %2$lld" | decision 8: no total → new single-placeholder key |
| `focus.progress.justStarted/midway/almostDone` | "Just started" / "Halfway through" / "Almost done" | become visible text (decision 2); values already match the owner's words |
| `scene.firstRun.fetchingHistory` | "Getting your history" | decision 11 adds the fill line (copy can stay) |
| `scene.link.whoop` / `scene.link.health` | "Open WHOOP" / "Open Health" | Home bottom links go away in the mock; decision 7 adds "Data by WHOOP" on detail pages |

---

## Appendix A — every catalog key, its en value, and the files that reference it

Generated from `Shared/Localizable.xcstrings` (377 keys) by matching `"<key stem>"` / `"<key stem> \(` in `App/`, `Shared/`, `Widget/`
Swift sources. Every key has at least one reference today. Use it to find what dies with each deleted view (run `tools/strings.py remove`
for each key whose last reference goes).

| Key | en value (truncated at 110 chars) | Referenced from (leading `App/` dropped) |
|---|---|---|
| `common.cancel` | Cancel | Onboarding/DeveloperCredentialsForm, Settings/WhoopDisconnectDialog, Settings/NightSourceRow, Settings/PassphraseSheet, Settings/DeleteAllConfirmationSheet |
| `common.close` | Close | Settings/DiagnosticsSheet, Paywall/PaywallContent, Screens/NotificationLandingCard, Screens/CheckInSheet |
| `common.continue` | Continue | Onboarding/OnboardingContent |
| `common.done` | Done | Settings/SettingsScreen, Settings/ProfileSettingsPage, Paywall/PaywallContent |
| `common.learnMore` | Learn More | Chrome/FootnoteText |
| `common.notNow` | Not Now | Onboarding/TrialStep, Onboarding/OnboardingContent, Paywall/PaywallContent |
| `common.ok` | OK | Onboarding/TrialStep, Paywall/PurchaseSectionContent, Paywall/PaywallContent, Screens/SceneScreenContent, Root/AppRootView, Focus/SessionEndSheet |
| `common.retry` | Try Again | Onboarding/TrialStep, Paywall/PaywallContent, Root/AppRootView |
| `common.settings` | Settings | Settings/SettingsScreen, Paywall/LockedOverlay, Screens/SettingsButton |
| `focus.end` | End | Focus/SessionPanel |
| `focus.endSheet.ended` | Focus ended | Focus/SessionEndSheet |
| `focus.endSheet.question` | How did this session feel? | Focus/SessionEndSheet |
| `focus.endSheet.skip` | Skip | Focus/SessionEndSheet |
| `focus.progress.almostDone` | Almost done | Chrome/QualitativeProgressValue |
| `focus.progress.elapsed` | Time so far in this stretch | Focus/SessionPanel |
| `focus.progress.justStarted` | Just started | Chrome/QualitativeProgressValue |
| `focus.progress.midway` | Halfway through | Chrome/QualitativeProgressValue |
| `focus.progress.remaining` | Time left in this stretch | Focus/SessionPanel |
| `focus.progress.value %@ %@` | %1$@: %2$@ | Focus/SessionPanel |
| `focus.segmentRating.prompt` | How did that reading stretch feel? | Focus/SegmentRatingStrip |
| `landing.notRelevant` | Not Relevant | Screens/NotificationLandingCard |
| `landing.question` | Was this useful? | Screens/NotificationLandingCard |
| `landing.useful` | Useful | Screens/NotificationLandingCard |
| `locked.dataNote` | Your data stays on this iPhone. Export and delete are always available in Settings. | Paywall/LockedOverlay |
| `locked.included` | What's Included | Paywall/LockedOverlay |
| `locked.message.refunded` | The App Store reports this purchase was refunded, so nightly data sync and hillside updates are paused. | Paywall/LockReason+Copy |
| `locked.message.trialAvailable` | Your hillside, alerts, and focus sessions begin once you start the free trial. | Paywall/LockReason+Copy |
| `locked.message.trialEnded` | Nightly data sync and hillside updates are paused. Unlock once to pick up where you left off. | Paywall/LockReason+Copy |
| `locked.title.refunded` | Purchase Refunded, Access Paused | Paywall/LockReason+Copy |
| `locked.title.trialAvailable` | Start Your Free Trial | Paywall/LockReason+Copy |
| `locked.title.trialEnded` | Your Free Trial Has Ended | Paywall/LockReason+Copy |
| `methods.contents` | Contents | Methods/MethodsPage |
| `methods.experiment.analyzedAt` | Latest Weekly Look | Methods/ExperimentStatusSection |
| `methods.experiment.backToTableOn` | Returned to Rhythm Table | Methods/ExperimentStatusSection |
| `methods.experiment.settledOn` | Settled | Methods/ExperimentStatusSection |
| `methods.experiment.title` | Your Experiment | Methods/MethodsPage, Methods/ExperimentStatusSection |
| `methods.forecastScorecard.title` | How Your Forecast Has Done | Methods/MethodsPage |
| `methods.intro` | How the app reads your data, where each number comes from, and what it can't tell you. | Methods/MethodsPage |
| `methods.title` | Methods & Disclaimer | Methods/MethodsPage |
| `onboarding.back` | Back | Onboarding/OnboardingContent |
| `onboarding.finale.getStarted` | Get Started | Onboarding/OnboardingContent |
| `onboarding.finale.later.body` | Once there's enough data, tapping the figure shows its age line. Slower changes come into view after that. | Onboarding/FinaleStep |
| `onboarding.finale.later.title` | Over the Following Months | Onboarding/FinaleStep |
| `onboarding.finale.lead` | Longroad needs a few weeks to learn your normal. Until then, the figure is an unfinished sketch. That's an … | Onboarding/FinaleStep |
| `onboarding.finale.month.body` | The slope is drawn against your own normal. | Onboarding/FinaleStep |
| `onboarding.finale.month.title` | After About a Month | Onboarding/FinaleStep |
| `onboarding.finale.title` | The First Weeks Are a Sketch | Onboarding/FinaleStep |
| `onboarding.finale.tomorrow.body` | Your first hillside arrives after tomorrow morning's data. | Onboarding/FinaleStep |
| `onboarding.finale.tomorrow.title` | Tomorrow Morning | Onboarding/FinaleStep |
| `onboarding.finale.weeks.body` | The figure stays a sketch while Longroad calibrates. Its place on the path follows your steps from day one. | Onboarding/FinaleStep |
| `onboarding.finale.weeks.title` | The First Few Weeks | Onboarding/FinaleStep |
| `onboarding.health.allow` | Allow Access | Onboarding/HealthAccessView |
| `onboarding.health.lead` | Longroad reads a few kinds of data from the Health app to draw your hillside. | Onboarding/OnboardingContent |
| `onboarding.health.onDevice` | Everything is worked out on this iPhone, and your data stays here. | Onboarding/HealthAccessView |
| `onboarding.health.reason.appleWatchNights` | Overnight heart rate variability, breathing rate, blood oxygen, wrist temperature, and active energy from A… | Onboarding/HealthRationaleList |
| `onboarding.health.reason.heart` | Heart rate, resting heart rate, and blood pressure | Onboarding/HealthRationaleList |
| `onboarding.health.reason.movement` | Steps, walking speed, and time standing | Onboarding/HealthRationaleList |
| `onboarding.health.reason.profile` | Birth date and sex, plus wheelchair use and cycle tracking if you've added them | Onboarding/HealthRationaleList |
| `onboarding.health.reason.sleep` | Sleep | Onboarding/HealthRationaleList |
| `onboarding.health.reason.workouts` | Workouts and cardio fitness | Onboarding/HealthRationaleList |
| `onboarding.health.reasons.title` | What Longroad Reads | Onboarding/HealthRationaleList |
| `onboarding.health.requested` | Access Requested | Onboarding/HealthAccessView |
| `onboarding.health.title` | Read from Apple Health | Onboarding/OnboardingContent |
| `onboarding.health.unsupported` | Health data isn't available on this device. | Onboarding/HealthAccessView |
| `onboarding.laterInSettings` | You can change this anytime in Settings. | Onboarding/NotificationsStep, Onboarding/OnboardingContent |
| `onboarding.night.appleWatch.footer` | You can switch to WHOOP later in Settings. | Onboarding/NightDataStep |
| `onboarding.night.appleWatch.missing` | A night without the watch counts as missing, just as it would with any device. Daytime parts, like your act… | Onboarding/NightDataStep |
| `onboarding.night.appleWatch.sleepFocus` | Turn on the Sleep Focus at bedtime so your watch can also record wrist temperature. | Onboarding/NightDataStep |
| `onboarding.night.appleWatch.title` | Using Apple Watch at Night | Onboarding/NightDataStep |
| `onboarding.night.appleWatch.wear` | Wear your Apple Watch to sleep. Longroad reads your sleep and overnight readings from it. | Onboarding/NightDataStep |
| `onboarding.night.lead` | Longroad draws each morning's hillside from last night's sleep and overnight readings. Connect WHOOP, or us… | Onboarding/NightDataStep |
| `onboarding.night.title` | Where Your Night Data Comes From | Onboarding/NightDataStep |
| `onboarding.night.useAppleWatch` | Use Apple Watch Instead | Onboarding/OnboardingContent |
| `onboarding.night.useWhoop` | Use WHOOP Instead | Onboarding/OnboardingContent |
| `onboarding.notifications.allow` | Allow Notifications | Onboarding/OnboardingContent |
| `onboarding.notifications.focus` | Reminders to stand up during focus sessions, marked Time Sensitive | Onboarding/NotificationsStep |
| `onboarding.notifications.lead` | Longroad sends only a few kinds of notifications. | Onboarding/NotificationsStep |
| `onboarding.notifications.strain` | Strain alerts, which are rare and can arrive at any time | Onboarding/NotificationsStep |
| `onboarding.notifications.title` | Notifications | Onboarding/NotificationsStep |
| `onboarding.notifications.weekly` | A short summary every Sunday evening | Onboarding/NotificationsStep |
| `onboarding.profile.lead` | Sex and birth year come from the Health app and are only shown here. | Onboarding/OnboardingProfileStep |
| `onboarding.profile.title` | About You | Onboarding/OnboardingProfileStep |
| `onboarding.progress %lld %lld` | Step %1$lld of %2$lld | Onboarding/OnboardingProgressDots |
| `onboarding.tour.example` | Example | Onboarding/TourPageView |
| `onboarding.tour.focus.body` | Tap the hillside to start a reading session. When a stretch is done, Longroad reminds you to stand up and w… | Onboarding/TourPageView |
| `onboarding.tour.focus.experiment` | The length of reading and walking stretches varies from session to session, so Longroad can learn which rhy… | Onboarding/TourPageView |
| `onboarding.tour.focus.title` | Tap to Focus, Then Take a Walk | Onboarding/TourPageView |
| `onboarding.tour.slope.body` | Each morning, Longroad looks at last night and sets the slope. A gentle hill means an easier day, and a ste… | Onboarding/TourPageView |
| `onboarding.tour.slope.title` | The Slope Is Today's Effort | Onboarding/TourPageView |
| `onboarding.tour.weather.body` | Clear skies mean a good window to focus. Clouds mean a dip is on the way, and rain means you're in one, so … | Onboarding/TourPageView |
| `onboarding.tour.weather.title` | The Sky Is the Next Few Hours | Onboarding/TourPageView |
| `onboarding.trial.title` | Try Longroad Free | Onboarding/TrialStep |
| `onboarding.whoop.clientID` | Client ID | Onboarding/DeveloperCredentialsForm |
| `onboarding.whoop.clientSecret` | Client Secret | Onboarding/DeveloperCredentialsForm |
| `onboarding.whoop.connect` | Connect WHOOP | Onboarding/DeveloperCredentialsForm, Onboarding/WhoopConnectView |
| `onboarding.whoop.connected` | Connected to WHOOP | Onboarding/WhoopConnectOutcome+Copy, Onboarding/WhoopConnectView |
| `onboarding.whoop.credentialsHint` | Paste the Client ID and Client Secret of your app in the WHOOP Developer Dashboard. Leave the secret empty … | Onboarding/DeveloperCredentialsForm |
| `onboarding.whoop.editCredentials` | Change Credentials | Onboarding/WhoopConnectView |
| `onboarding.whoop.oneTap` | Sign in with WHOOP | Onboarding/OneTapConnectButton |
| `onboarding.whoop.outcome.cancelled` | Sign-in didn't finish. Try again when you're ready. | Onboarding/WhoopConnectOutcome+Copy |
| `onboarding.whoop.outcome.credentialsNotSaved` | Your credentials weren't saved. Check the Client ID and try again. | Onboarding/WhoopConnectOutcome+Copy |
| `onboarding.whoop.outcome.failed` | Couldn't connect to WHOOP. Check your connection and try again. | Onboarding/WhoopConnectOutcome+Copy |
| `onboarding.whoop.outcome.rejected %lld` | WHOOP didn't accept the sign-in (code %lld). Check the Client ID, Client Secret, and redirect address. | Onboarding/WhoopConnectOutcome+Copy |
| `onboarding.whoop.reconnect` | Reconnect WHOOP | Onboarding/WhoopConnectView |
| `onboarding.whoop.redirect %@` | In the dashboard, add this redirect address: %@ | Onboarding/DeveloperCredentialsForm |
| `onboarding.whoopWrites.title` | Avoid Double-Counted Steps | Onboarding/OnboardingContent |
| `paywall.action.restore` | Restore Purchases | Onboarding/TrialStep, Paywall/PurchaseSectionContent, Paywall/LockedOverlay, Paywall/PaywallContent |
| `paywall.action.startTrial` | Start Free Trial | Onboarding/TrialStep, Paywall/LockReason+Copy, Paywall/PaywallContent |
| `paywall.action.unlock` | Unlock | Paywall/PurchaseSectionContent, Paywall/LockReason+Copy |
| `paywall.action.unlockFor %@` | Unlock for %@ | Onboarding/TrialStep, Paywall/PaywallContent |
| `paywall.awaitingApproval` | Waiting for approval. Access starts as soon as the purchase is approved. | Onboarding/TrialStep, Paywall/PaywallContent |
| `paywall.done` | You're All Set | Onboarding/TrialStep, Paywall/PaywallContent |
| `paywall.failure.purchaseFailed.message` | Try again in a moment. | Paywall/PaywallFailure+Copy |
| `paywall.failure.purchaseFailed.title` | Purchase Didn't Go Through | Paywall/PaywallFailure+Copy |
| `paywall.failure.purchaseUnverified.message` | The App Store couldn't verify this purchase, so nothing changed. Try Restore Purchases, or try again later. | Paywall/PaywallFailure+Copy |
| `paywall.failure.purchaseUnverified.title` | Purchase Not Verified | Paywall/PaywallFailure+Copy |
| `paywall.failure.restoreFoundNothing.message` | This Apple Account has no Longroad trial or unlock to restore. | Paywall/PaywallFailure+Copy |
| `paywall.failure.restoreFoundNothing.title` | No Purchases Found | Paywall/PaywallFailure+Copy |
| `paywall.failure.storeUnavailable.message` | Check your connection and try again. | Paywall/PaywallFailure+Copy |
| `paywall.failure.storeUnavailable.title` | Couldn't Reach the App Store | Paywall/PaywallFailure+Copy |
| `paywall.included.alerts` | Strain alerts and a weekly summary | Paywall/IncludedFeatureList |
| `paywall.included.analysis` | A fresh analysis every morning | Paywall/IncludedFeatureList |
| `paywall.included.data` | Everything is worked out on this iPhone. Your data stays here, and you can export or delete it anytime. | Paywall/IncludedFeatureList |
| `paywall.included.focus` | Focus sessions with walk breaks | Paywall/IncludedFeatureList |
| `paywall.included.scene` | Hillside and widget updates through the day | Paywall/IncludedFeatureList |
| `paywall.included.sync` | Nightly data sync | Paywall/IncludedFeatureList |
| `paywall.included.title` | What's Included | Paywall/IncludedFeatureList |
| `paywall.loading` | Getting prices from the App Store | Onboarding/TrialStep, Paywall/PaywallContent |
| `paywall.purchase.checking` | Checking purchase status | Paywall/PurchaseSectionContent |
| `paywall.purchase.footer` | Export, import, and delete keep working whether or not Longroad is unlocked. | Paywall/PurchaseSectionContent |
| `paywall.purchase.header` | Longroad Unlock | Paywall/PurchaseSectionContent |
| `paywall.purchase.trialEnds` | Free Trial Ends | Paywall/PurchaseSectionContent |
| `paywall.purchase.unlocked` | Unlocked | Paywall/PurchaseSectionContent |
| `paywall.subtitle.trial` | Try every feature free first, then unlock once to keep it going. | Onboarding/TrialStep, Paywall/PaywallContent |
| `paywall.subtitle.unlock` | Unlock once to keep every feature going. | Onboarding/TrialStep, Paywall/PaywallContent |
| `paywall.terms.afterTrial` | When the trial ends, nightly data sync, daily analysis, hillside and widget updates, alerts, and new focus … | Paywall/TrialTermsView |
| `paywall.terms.length %lld` | The trial is free for %lld days, starting when you tap Start Free Trial. | Paywall/TrialTermsView |
| `paywall.terms.noCharge` | Starting the trial needs no payment information, and you won't be charged automatically when it ends. | Paywall/TrialTermsView |
| `paywall.terms.price %@` | To keep them going, unlock once for %@. It's a one-time purchase, not a subscription. | Paywall/TrialTermsView |
| `paywall.terms.title` | Free Trial Terms | Paywall/TrialTermsView |
| `paywall.title` | Unlock Longroad | Onboarding/TrialStep, Paywall/PaywallContent |
| `paywall.unavailable` | Prices from the App Store aren't available right now, so purchasing is paused. Check your connection and tr… | Onboarding/TrialStep, Paywall/PaywallContent |
| `paywall.unlockOnce %@` | One-time purchase of %@. Not a subscription. | Paywall/OfferDetails |
| `root.erasureIncomplete.message` | Some of your data couldn't be deleted yet. Longroad will finish deleting it the next time it opens, and won… | Root/AppRootView |
| `root.erasureIncomplete.title` | Deleting Didn't Finish | Root/AppRootView |
| `root.startupFailed` | Longroad couldn't start | Root/AppRootView, Chrome/AccessibilityID |
| `scene.action.endFocus` | End Focus | Screens/SceneScreenContent |
| `scene.action.showAge` | Show Age | Screens/FigureHitArea |
| `scene.action.startExercise` | Start Exercise Focus | Screens/SceneScreenContent |
| `scene.action.startReading` | Start Reading Focus | Screens/SceneScreenContent |
| `scene.checkIn.energy.question` | Energy (optional) | Screens/CheckInSheet |
| `scene.checkIn.failure.record` | Couldn't save. Try again. | Screens/CheckInSheet |
| `scene.checkIn.failure.tag` | Couldn't update. Try again. | Screens/CheckInSheet |
| `scene.checkIn.feel.question` | How do you feel right now? | Screens/CheckInSheet |
| `scene.checkIn.latest %@` | Earlier today: %@ | Screens/CheckInSheet |
| `scene.checkIn.save` | Save | Screens/CheckInSheet |
| `scene.checkIn.title` | How I Feel | Screens/CheckInSheet |
| `scene.checkIn.unwell.begin` | I'm Feeling Unwell | Screens/CheckInSheet |
| `scene.checkIn.unwell.better` | I'm Feeling Better | Screens/CheckInSheet |
| `scene.checkIn.unwell.footer` | Mark the days you feel unwell. Those nights stay out of your baseline, and strain alerts pause while the ma… | Screens/CheckInSheet |
| `scene.checkIn.unwell.header` | Feeling Unwell | Screens/CheckInSheet |
| `scene.checkIn.unwell.remove` | Remove (Marked by Mistake) | Screens/CheckInSheet |
| `scene.checkIn.unwell.since %@` | Marked since %@ | Screens/CheckInSheet |
| `scene.figure` | Figure | Screens/FigureHitArea |
| `scene.firstRun.fetchingHistory` | Getting your history | Screens/SceneChromeLine |
| `scene.firstRun.waitingForFirstScore` | Your first hillside arrives after tomorrow morning's data | Screens/SceneChromeLine |
| `scene.link.checkIn` | How I Feel | Screens/BottomLinks |
| `scene.link.health` | Open Health | Screens/BottomLinks |
| `scene.link.whoop` | Open WHOOP | Screens/BottomLinks |
| `scene.notice.endFailed` | Couldn't end. Try again in a moment. | Screens/SceneChromeLine |
| `scene.notice.ratingNotSaved` | Your rating wasn't saved | Screens/SceneChromeLine |
| `scene.notice.startFailed` | Couldn't start. Try again in a moment. | Screens/SceneChromeLine |
| `scene.pendingStart` | Tap again to cancel | Screens/SceneChromeLine |
| `scene.setup.completeProfile` | Add Birthday and Sex in Health | Screens/SceneChromeLine |
| `scene.setup.connectWhoop` | Connect WHOOP | Screens/SceneChromeLine |
| `scene.setup.hint` | Opens Settings | Screens/SceneChromeLine |
| `scene.setup.reconnectWhoop` | Reconnect WHOOP | Screens/SceneChromeLine |
| `scene.trialEndingSoon` | Your free trial ends within a day | Screens/SceneChromeLine, Chrome/AccessibilityID |
| `scene.trialEndingSoon.hint` | Shows the unlock options | Screens/SceneChromeLine |
| `settings.about.header` | About | Settings/AboutSection |
| `settings.about.language` | Language | Settings/LanguageRow |
| `settings.about.languageFooter` | Longroad follows your iPhone's language. To choose a different language just for Longroad, tap Language to … | Settings/AboutSection |
| `settings.about.methods` | Methods & Disclaimer | Settings/AboutSection |
| `settings.about.privacyPolicy` | Privacy Policy | Settings/AboutSection |
| `settings.about.version` | Version | Settings/AboutSection |
| `settings.alertLayers.footer` | Each layer looks for a different kind of change in your data. They're all on by default and are here for fi… | Settings/AlertLayersPage |
| `settings.alertLayers.habits` | Habits | Settings/AlertLayersPage |
| `settings.alertLayers.habits.detail` | Changes in your sleep schedule and activity, in the Sunday summary | Settings/AlertLayersPage |
| `settings.alertLayers.longTerm` | Long-Term Trends | Settings/AlertLayersPage |
| `settings.alertLayers.longTerm.detail` | Slow shifts in your readings, in the Sunday summary | Settings/AlertLayersPage |
| `settings.alertLayers.shortTerm` | Short-Term Changes | Settings/AlertLayersPage |
| `settings.alertLayers.shortTerm.detail` | Sudden overnight shifts, sent as strain alerts | Settings/AlertLayersPage |
| `settings.alertLayers.title` | Alert Layers (Advanced) | Settings/NotificationSettingsSection, Settings/AlertLayersPage |
| `settings.alertLayers.whoopResetNote` | These layers were tuned to your WHOOP data, so deleting your WHOOP data turns them all back on. | Settings/AlertLayersPage |
| `settings.connections.header` | Connections | Settings/SettingsScreen |
| `settings.crossSource.body` | For about two weeks, the gap between your Apple Watch and WHOOP resting heart rate has moved away from its … | Settings/CrossSourceNoticeRow |
| `settings.crossSource.title` | Resting Heart Rate Readings Differ | Settings/CrossSourceNoticeRow |
| `settings.data.backup.footer` | Longroad's data isn't included in iCloud Backup. An encrypted backup is the only way to move it to a new iP… | Settings/DataPage |
| `settings.data.backup.header` | Backup | Settings/DataPage |
| `settings.data.deleteAll.button` | Delete All Data | Settings/DeleteAllSection |
| `settings.data.deleteAll.confirm` | Delete Everything | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.deleting` | Deleting… | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.exportFirst` | To keep a copy, cancel and export an encrypted backup first. | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.footer` | Removes everything Longroad stored on this iPhone. You see what's deleted and what isn't before anything is… | Settings/DeleteAllSection |
| `settings.data.deleteAll.incomplete` | Not everything could be deleted. Longroad finishes deleting the next time it opens, or you can try again now. | Settings/DeleteAllSection |
| `settings.data.deleteAll.keeps.header` | Not Affected | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.keeps.health` | Data in Apple Health | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.keeps.purchase` | Your App Store purchase, which you can restore | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.keeps.savedBackups` | Backups you saved to Files or another device | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.keeps.whoop` | Your WHOOP account and its data, if you have one | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.lead` | This removes everything Longroad stored on this iPhone and returns the app to how it was when you first ope… | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.removes.backups` | Backup files still inside Longroad on this iPhone | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.removes.header` | Deleted | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.removes.history` | Your history, scenes, focus sessions and personal experiment records | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.removes.settings` | Your settings and profile choices | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.removes.whoop` | WHOOP credentials, if you connected WHOOP | Settings/DeleteAllConfirmationSheet |
| `settings.data.deleteAll.title` | Delete All Data | Settings/DeleteAllConfirmationSheet |
| `settings.data.diagnostics.button` | Share Diagnostics | Settings/DataPage |
| `settings.data.diagnostics.footer` | You see the full report first. It covers how the app is running (versions, counts and error codes), with no… | Settings/DataPage |
| `settings.data.diagnostics.generating` | Preparing the report… | Settings/DiagnosticsSheet |
| `settings.data.diagnostics.preface` | This is everything in the report. Nothing leaves this iPhone unless you tap Share. | Settings/DiagnosticsSheet |
| `settings.data.diagnostics.share` | Share | Settings/DiagnosticsSheet |
| `settings.data.diagnostics.title` | Diagnostics Report | Settings/DiagnosticsSheet |
| `settings.data.export.button` | Export Encrypted Backup | Settings/DataPage |
| `settings.data.export.failure` | The backup couldn't be created, and no file was saved. Try again. | Settings/BackupFailure+Copy |
| `settings.data.export.ready` | Your encrypted backup is ready. Share it to save it in Files or send it to another device. | Settings/DataPage |
| `settings.data.export.share` | Share Backup File | Settings/DataPage |
| `settings.data.failure.erasurePending` | A data deletion hasn't finished yet, so nothing was imported. Longroad finishes it the next time it opens. … | Settings/JournalImportOutcomeText, Settings/BackupFailure+Copy |
| `settings.data.failure.pipelinesBusy` | Longroad is syncing data right now, so nothing was imported. Try again in a minute. | Settings/JournalImportOutcomeText, Settings/BackupFailure+Copy |
| `settings.data.fileOpenFailed` | That file couldn't be opened. Nothing was imported. | Settings/DataPage |
| `settings.data.import.button` | Import Backup | Settings/DataPage |
| `settings.data.import.failure.corrupted` | This file is damaged or isn't a Longroad backup. Nothing was imported. | Settings/BackupFailure+Copy |
| `settings.data.import.failure.notABackup` | This file is an export made for sharing, not a backup. Only an encrypted backup can be imported. Nothing wa… | Settings/BackupFailure+Copy |
| `settings.data.import.failure.other` | The backup couldn't be imported. Nothing was changed. Try again. | Settings/BackupFailure+Copy |
| `settings.data.import.failure.unsupportedVersion` | This version of Longroad can't open this file. If it's a backup from a newer version, update Longroad and t… | Settings/BackupFailure+Copy |
| `settings.data.import.failure.wrongPassphrase` | The passphrase doesn't match this backup, or the file was changed after it was exported. Nothing was imported. | Settings/BackupFailure+Copy |
| `settings.data.import.oldBackup` | This backup is from an earlier version of Longroad and doesn't include settings or personal parameters. | Settings/ImportReportText |
| `settings.data.import.restoredSettings %lld` | Settings and personal parameters restored: %lld. | Settings/ImportReportText |
| `settings.data.import.summary %lld %lld %lld %lld` | Backup imported. Added: %lld. Updated: %lld. Already here: %lld. Skipped: %lld. | Settings/ImportReportText |
| `settings.data.journal.button` | Import WHOOP Journal | Settings/DataPage |
| `settings.data.journal.failure.empty` | This file is empty. Nothing was imported. | Settings/JournalImportOutcomeText |
| `settings.data.journal.failure.missingColumns %@` | This file is missing columns Longroad needs (%@). Choose journal_entries.csv from a WHOOP data export. Noth… | Settings/JournalImportOutcomeText |
| `settings.data.journal.failure.other` | The journal couldn't be imported. Nothing was changed. Try again. | Settings/JournalImportOutcomeText |
| `settings.data.journal.footer` | If you use WHOOP, choose journal_entries.csv from your WHOOP data export. Longroad imports only a few quest… | Settings/DataPage |
| `settings.data.journal.header` | WHOOP Journal | Settings/DataPage |
| `settings.data.journal.skipped %lld %lld` | Rows skipped: %lld outside the imported questions, %lld unreadable. | Settings/JournalImportOutcomeText |
| `settings.data.journal.summary %lld %lld %lld` | Journal imported. Added: %lld. Updated: %lld. Already here: %lld. | Settings/JournalImportOutcomeText |
| `settings.data.passphrase.confirmField` | Re-enter Passphrase | Settings/PassphraseSheet |
| `settings.data.passphrase.export` | Export | Settings/PassphraseRequest |
| `settings.data.passphrase.exportTitle` | Set a Backup Passphrase | Settings/PassphraseRequest |
| `settings.data.passphrase.field` | Passphrase | Settings/PassphraseSheet |
| `settings.data.passphrase.footer` | If you forget this passphrase, the backup can't be opened, and Longroad can't recover it. | Settings/PassphraseSheet |
| `settings.data.passphrase.import` | Import | Settings/PassphraseRequest |
| `settings.data.passphrase.importTitle` | Enter the Backup Passphrase | Settings/PassphraseRequest |
| `settings.data.passphrase.mismatch` | The two passphrases don't match. | Settings/PassphraseSheet |
| `settings.data.passphrase.working` | Working… | Settings/PassphraseSheet |
| `settings.data.title` | Data | Settings/SettingsScreen, Settings/DataPage |
| `settings.experiment.footer` | While this is on, the lengths of reading blocks and walk breaks in reading focus vary a little, so Longroad… | Settings/SceneFocusSection |
| `settings.experiment.title` | Personal Experiment | Settings/SceneFocusSection |
| `settings.hardwareChanges.add` | Record This Day | Settings/HardwareChangesPage |
| `settings.hardwareChanges.date` | Date | Settings/HardwareChangesPage |
| `settings.hardwareChanges.empty` | No device changes recorded. | Settings/HardwareChangesPage |
| `settings.hardwareChanges.footer` | Record the day you started wearing a new WHOOP. The night you fall asleep that evening counts as the new de… | Settings/HardwareChangesPage |
| `settings.hardwareChanges.linkFooter` | If you started wearing a new WHOOP, record the day so your baselines restart cleanly. | Settings/ProfileSettingsPage |
| `settings.hardwareChanges.recorded` | Recorded Changes | Settings/HardwareChangesPage |
| `settings.hardwareChanges.title` | WHOOP Device Changes | Settings/ProfileSettingsPage, Settings/HardwareChangesPage |
| `settings.health.checkInHealth` | Check Access in Health | Settings/HealthSettingsSection |
| `settings.health.footer` | Health doesn't tell apps whether you turned off read access. Data you turned off reads as empty here. To re… | Settings/HealthSettingsSection |
| `settings.health.header` | Apple Health | Settings/HealthSettingsSection |
| `settings.health.whoopStepWrites` | WHOOP is writing steps to Health. Longroad counts steps only from Apple Watch and iPhone, but the Health ap… | Onboarding/WhoopStepWriteNotice, Settings/HealthSettingsSection |
| `settings.nightData.appleWatch` | Apple Watch | Settings/NightSourceRow |
| `settings.nightData.confirm.messageAppleWatch` | Switching sources is like switching devices. Starting with your next night, Longroad reads your nights from… | Settings/NightSourceRow |
| `settings.nightData.confirm.messageWhoop` | Switching sources is like switching devices. Starting with your next night, Longroad reads your nights from… | Settings/NightSourceRow |
| `settings.nightData.confirm.switchToAppleWatch` | Switch to Apple Watch | Settings/NightSourceRow |
| `settings.nightData.confirm.switchToWhoop` | Switch to WHOOP | Settings/NightSourceRow |
| `settings.nightData.confirm.title` | Switch Night Data Source? | Settings/NightSourceRow |
| `settings.nightData.footer` | Night Data is where your sleep and overnight readings come from. Switching sources starts your baselines over. | Settings/SettingsScreen |
| `settings.nightData.title` | Night Data | Settings/NightSourceRow |
| `settings.nightData.whoop` | WHOOP | Settings/NightSourceRow |
| `settings.notifications.allow` | Allow Notifications | Settings/NotificationPermissionControls |
| `settings.notifications.footer` | Strain alerts let you know when your sleeping resting heart rate has stayed above your usual range for a fe… | Settings/NotificationSettingsSection |
| `settings.notifications.header` | Notifications | Settings/NotificationSettingsSection |
| `settings.notifications.openSettings` | Turn On in Settings | Settings/NotificationPermissionControls |
| `settings.notifications.permission` | Permission | Settings/NotificationPermissionControls |
| `settings.notifications.status.allowed` | Allowed | Settings/NotificationPermissionControls |
| `settings.notifications.status.checking` | Checking… | Settings/NotificationPermissionControls |
| `settings.notifications.status.denied` | Off | Settings/NotificationPermissionControls |
| `settings.notifications.status.notDetermined` | Not Set Up | Settings/NotificationPermissionControls |
| `settings.notifications.strainAlerts` | Strain Alerts | Settings/NotificationSettingsSection |
| `settings.notifications.whoopNote` | WHOOP sends its own alerts too. If you'd rather rely on those, you can turn off Longroad's here. | Settings/NotificationSettingsSection |
| `settings.privacy.openWeb` | Open on the Web | Settings/PrivacyPolicyPage |
| `settings.privacy.title` | Privacy Policy | Settings/PrivacyPolicyPage |
| `settings.profile.birthYear` | Birth Year | Settings/ProfileFactsView |
| `settings.profile.cycle` | Cycle | Settings/ProfileFactsView |
| `settings.profile.cycle.modeled` | Uses your Health records | Settings/ProfileFactsView |
| `settings.profile.cycle.notModeled` | No records, not used | Settings/ProfileFactsView |
| `settings.profile.health.footer` | Sex and birth year come from the Health app and are only shown here. To change them, edit your details in H… | Settings/ProfileSettingsPage |
| `settings.profile.health.header` | From Apple Health | Settings/ProfileSettingsPage |
| `settings.profile.missing` | Not Set in Health | Settings/ProfileFactsView |
| `settings.profile.notRead` | Not Read Yet | Settings/ProfileFactsView |
| `settings.profile.openHealth` | Add Details in Health | Onboarding/OnboardingProfileStep, Settings/ProfileSettingsPage |
| `settings.profile.regularlyTrained` | Regular Training | Settings/ProfileSettingsPage |
| `settings.profile.regularlyTrained.footer` | Turn this on if you train most weeks. Longroad uses it as a starting point until it learns your own baseline. | Settings/ProfileSettingsPage |
| `settings.profile.reload` | Read Again from Health | Settings/ProfileSettingsPage |
| `settings.profile.sex` | Sex | Settings/ProfileFactsView |
| `settings.profile.sex.female` | Female | Settings/ProfileFactsView |
| `settings.profile.sex.male` | Male | Settings/ProfileFactsView |
| `settings.region.footer` | Used for the life table and public holidays. | Onboarding/OnboardingProfileStep, Settings/ProfileSettingsPage |
| `settings.region.matchDevice %@` | Match This iPhone (%@) | Settings/RegionPicker |
| `settings.region.matchDeviceWorld` | Match This iPhone (World Average) | Settings/RegionPicker |
| `settings.region.title` | Region | Settings/RegionPicker |
| `settings.region.world` | World Average | Settings/RegionPicker |
| `settings.rhr.default %lld` | Default %lld | Settings/SleepRHRReferenceRow |
| `settings.rhr.defaultUnknown` | Default | Settings/SleepRHRReferenceRow |
| `settings.rhr.footer` | The resting heart rate during sleep that your body age compares against. Leave it empty to use the default. | Settings/ProfileSettingsPage |
| `settings.rhr.outOfRange %lld %lld` | Outside the range (%lld–%lld bpm). Not saved. | Settings/SleepRHRReferenceRow |
| `settings.rhr.reset` | Back to the default reference. | Settings/SleepRHRReferenceRow |
| `settings.rhr.saved` | Reference saved. | Settings/SleepRHRReferenceRow |
| `settings.rhr.title` | Sleep RHR Reference | Settings/SleepRHRReferenceRow |
| `settings.rhythm.footer` | Each slope has its own rhythm: how long you read before getting up, and how long you walk. The steeper the … | Settings/RhythmSettingsScreen |
| `settings.rhythm.minutes %lld` | %lld min | Settings/RhythmSettingsScreen |
| `settings.rhythm.reading` | Reading | Settings/RhythmSettingsScreen |
| `settings.rhythm.reset` | Restore Default | Settings/RhythmSettingsScreen |
| `settings.rhythm.title` | Walk Rhythm | Settings/SceneFocusSection, Settings/RhythmSettingsScreen |
| `settings.rhythm.walking` | Walk Break | Settings/RhythmSettingsScreen |
| `settings.save` | Save | Settings/VO2CalibrationRow, Settings/SleepRHRReferenceRow |
| `settings.sceneFocus.bodyAge` | Body Age | Settings/SceneFocusSection |
| `settings.sceneFocus.bodyAge.footer` | Turning off Body Age hides the age comparison everywhere: the figure keeps the same build, and daily and we… | Settings/SceneFocusSection |
| `settings.sceneFocus.footer` | With the age line hidden, tapping the figure no longer shows your age. Rating your focus sessions is how th… | Settings/SceneFocusSection |
| `settings.sceneFocus.header` | Scene & Focus | Settings/SceneFocusSection |
| `settings.sceneFocus.hideAgeLine` | Hide Age Line | Settings/SceneFocusSection |
| `settings.sceneFocus.selfRating` | Rate Focus Sessions | Settings/SceneFocusSection |
| `settings.vo2.cleared` | Calibration cleared. | Settings/VO2CalibrationRow |
| `settings.vo2.footer` | Enter a VO2 max from a lab or running test. Longroad compares it with your watch's average estimate from th… | Settings/ProfileSettingsPage |
| `settings.vo2.offset` | Watch Estimate Offset | Settings/VO2CalibrationRow |
| `settings.vo2.outOfRange %lld %lld` | Outside the expected range (%lld–%lld). Not saved. | Settings/VO2CalibrationRow |
| `settings.vo2.placeholder` | Not Calibrated | Settings/VO2CalibrationRow |
| `settings.vo2.saved` | Saved your calibration and offset. | Settings/VO2CalibrationRow |
| `settings.vo2.savedWithoutOffset` | Saved. Your watch has no VO2 max estimates from the last 60 days, so the offset will be added once it has one. | Settings/VO2CalibrationRow |
| `settings.vo2.title` | VO2 Max Calibration | Settings/VO2CalibrationRow |
| `settings.whoop.appleWatchSourceNote` | Your Night Data comes from Apple Watch. Connecting WHOOP doesn't change that. To use WHOOP for your nights,… | Settings/WhoopSettingsPage |
| `settings.whoop.disconnect.button` | Disconnect WHOOP… | Settings/WhoopSettingsPage |
| `settings.whoop.disconnect.deleteData` | Disconnect and Delete WHOOP Data | Settings/WhoopDisconnectDialog |
| `settings.whoop.disconnect.doneDeleteData` | Disconnected. Your WHOOP credentials and WHOOP data were removed from this iPhone. | Settings/WhoopSettingsPage |
| `settings.whoop.disconnect.doneKeepHistory` | Disconnected. Your WHOOP credentials were removed from this iPhone, and your history stays. | Settings/WhoopSettingsPage |
| `settings.whoop.disconnect.footer` | Disconnecting always removes your WHOOP credentials from this iPhone. Deleting WHOOP data also removes what… | Settings/WhoopSettingsPage |
| `settings.whoop.disconnect.incomplete` | Not everything was removed yet. Longroad will finish the next time you open it. | Settings/WhoopSettingsPage |
| `settings.whoop.disconnect.keepHistory` | Disconnect and Keep History | Settings/WhoopDisconnectDialog |
| `settings.whoop.disconnect.message` | Disconnecting removes your WHOOP sign-in and credentials from this iPhone. You can keep the WHOOP history s… | Settings/WhoopDisconnectDialog |
| `settings.whoop.disconnect.title` | Disconnect WHOOP? | Settings/WhoopDisconnectDialog |
| `settings.whoop.footer` | Your WHOOP credentials stay in this iPhone's keychain and never leave it. You can also revoke access from y… | Settings/WhoopSettingsPage |
| `settings.whoop.status.connected` | Connected | Settings/WhoopSettingsPage |
| `settings.whoop.status.credentialsSaved` | Not Connected (Credentials Saved) | Settings/WhoopSettingsPage |
| `settings.whoop.status.label` | Status | Settings/WhoopSettingsPage |
| `settings.whoop.status.needsReauthorization` | Reconnect Needed | Settings/WhoopSettingsPage |
| `settings.whoop.status.notConnected` | Not Connected | Settings/WhoopSettingsPage |
| `settings.whoop.title` | WHOOP | Settings/SettingsScreen, Settings/WhoopSettingsPage |
| `settings.you.title` | You | Settings/SettingsScreen, Settings/ProfileSettingsPage |
| `A one-tap rating during a walk break for the reading stretch that j…` | A one-tap rating during a walk break for the reading stretch that just ended, from dragging to full of energy. | Shared/Intents/RateSegmentIntent |
| `A one-time rating after a session, from dragging to full of energy.` | A one-time rating after a session, from dragging to full of energy. | Shared/Intents/RateFocusIntent |
| `Button Shows End` | Button Shows End | Shared/Intents/ToggleFocusIntent |
| `End Focus` | End Focus | Intents/EndFocusIntent, Intents/LongroadShortcuts |
| `End the current reading or exercise focus.` | End the current reading or exercise focus. | Intents/EndFocusIntent |
| `Longroad can't open right now. Open the app once first.` | Longroad can't open right now. Open the app once first. | Intents/FocusIntentError |
| `Open Longroad to unlock focus sessions.` | Open Longroad to unlock focus sessions. | Intents/FocusIntentError |
| `Rate Focus Session` | Rate Focus Session | Shared/Intents/RateFocusIntent |
| `Rate Reading Stretch` | Rate Reading Stretch | Shared/Intents/RateSegmentIntent |
| `Rating` | Rating | Shared/Intents/RateFocusIntent, Shared/Intents/RateSegmentIntent |
| `Read seated, then get up and walk for a few minutes when it's time.…` | Read seated, then get up and walk for a few minutes when it's time. Repeats until you end it or three hours… | Intents/StartReadingFocusIntent |
| `Reading End` | Reading End | Shared/Intents/RateSegmentIntent |
| `Session` | Session | Shared/Intents/RateSegmentIntent |
| `Show Age Line` | Show Age Line | Widget/Intents/ShowAgeLineIntent |
| `Start Exercise Focus` | Start Exercise Focus | Intents/StartExerciseFocusIntent, Intents/LongroadShortcuts |
| `Start Reading Focus` | Start Reading Focus | Intents/StartReadingFocusIntent, Intents/LongroadShortcuts |
| `Start or End Focus` | Start or End Focus | Shared/Intents/ToggleFocusIntent |
| `Start your workout on your watch or WHOOP as usual. The session wra…` | Start your workout on your watch or WHOOP as usual. The session wraps up on its own when you finish. | Intents/StartExerciseFocusIntent |
| `The focus button on the Home Screen widget: starts a session when n…` | The focus button on the Home Screen widget: starts a session when none is running, and ends it otherwise. | Shared/Intents/ToggleFocusIntent |
