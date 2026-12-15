# Architecture

This document explains how the code is layered, how data flows, and which constraints must not be broken. For details, section 11
of the [specification](specs/2026-09-12-dual-wearable-health-app-design.md) governs; for numbers and definitions, the parameter
table in section 15 of the specification governs. This document only helps you find your way; where it conflicts with the
specification, the specification wins.

This document was in Chinese until 14 December 2026; its section numbers did not change, so a citation of "architecture
section 7" still finds its section.

## 1. Overview

- **On the device only**: no server, no account, no third-party SDK (guarded by `ThirdPartyDependencyGuardTests`). Data is read
  from the WHOOP API v2 and HealthKit into the local SwiftData store, the engines run in the main app process, and the widgets read
  only one snapshot table.
- **Two kinds of users, one set of engines**: an Apple Watch is enough; WHOOP is optional. The night source is one of the two
  (`NightSource`). In Ingestion an Apple night is assembled into cycle / sleep / recovery records of the same shape as WHOOP's
  (`AppleNightAssembler`, `AppleNightlyReader`); from then on settlement, engines and reports do not tell the sources apart.
  **Public release: Apple Watch only** ([public release scope](plans/2026-10-22-public-release-apple-watch-only.md), Roger,
  22–23 October 2026). The App Store build has one kind of user: Apple Watch is the only night source and WHOOP is neither visible
  nor reachable. WHOOP stays in the code, its tests and the Internal build (section 2, build variants).
- **Determinism**: the computation packages have pure value semantics: they do not read the clock, do not use the system random
  source, and do not depend on SwiftData / HealthKit / os. The same observations replayed up to the same day give bit-identical
  output; this is what detector calibration, after-the-fact experiment analysis, the rebuild after an import and the replay lab
  rest on.
- **Auditable rules**: no LLM, no black-box model. Every threshold has its source in section 15 of the specification; any parameter
  that can trigger a push or a notification is preregistered and replayed on a synthetic population before it changes
  ([phase 7 plan](plans/2026-09-25-phase7-algorithms-and-data.md), section 6.2).

## 2. Build products

| Xcode target (`project.yml`; xcodegen generates the project) | Sources | Linked packages |
|---|---|---|
| `Longroad` (iOS app) | `App/`, `Shared/` | Every library except WidgetCore and the tool packages |
| `LongroadWidget` (WidgetKit + Live Activity) | `Widget/`, `Shared/` | Only Storage, SceneEngine, FocusSession, SceneRendering, VitalsCore, WidgetCore: it runs no engine and does not call WHOOP. FigureRig (the figure's pose, pure values) comes in with SceneRendering since 28 October 2026. Release registers the painted `SceneWidget` and the focus Live Activity only; the Internal and Beta builds (`LONGROAD_FREE`) also compile and register the drawn-figure widgets of `Widget/DrawnFigure/` (`DrawnFigureWidget`, `MotionTestWidget`; `Widget/LongroadWidgetBundle.swift`) |
| `LongroadUITests` (XCUITest) | `UITests/`, `App/Chrome/AccessibilityID.swift` | — |

**Build variants** (compile-time, never a runtime or remote switch; guideline 2.5.19). `SWIFT_ACTIVE_COMPILATION_CONDITIONS` in
`project.yml` reaches only the App and Widget targets. The App reads `LONGROAD_WHOOP` and `LONGROAD_FREE` once (`App/BuildVariant.swift`)
and passes plain `Bool`s into the composition root (`AppEnvironment.production(whoopAvailable:purchasesAvailable:)`), which hands them to
the models (`OnboardingModel`, `MethodsModel`, `SettingsSection`), to the pure night-source rule (`Ingestion.NightSourceResolution`) and
to the entitlement service (`EntitlementService.purchaseFree` when there is no purchase). The widget reads `LONGROAD_FREE` itself
(`Widget/WidgetStoreAccess.swift`, `WidgetCore.EntitlementAccess.current`), so it never depends on the App Group's access cache in a
purchase-free build. Package code never reads the flags.

| Configuration | Conditions | WHOOP | Purchase (trial, unlock) | Build number | What it is |
|---|---|---|---|---|---|
| Debug | `DEBUG LONGROAD_WHOOP` | yes | yes | `<commits>` | Development, UI tests. DEBUG launch arguments compose the other variants for UI tests and the screenshot tour: `-DVPublicBuild YES` (no WHOOP), `-DVFreeBuild YES` (no purchase), both together (Beta) |
| Release | (none) | no | yes | `<commits>` | **Public**, the App Store build (scheme `Longroad`, archive), the only one App Review sees. Night source fixed to Apple Watch; the WHOOP reader, authorizer, keychain credential store, traffic governor and revoke transport are not constructed (`WhoopUnavailable` placeholders); no WHOOP screen, row or wording |
| Beta | `LONGROAD_FREE` | no | no | `<commits>.2` | The public experience without any purchase, for TestFlight (scheme `Longroad Beta`; decision of 27 October 2026). Unlocked for good: no trial page, lock card, paywall, "Longroad Unlock" section, price or restore; the StoreKit purchase store is not constructed and `Transaction.updates` is not observed. Never added to an App Store version |
| Internal | `LONGROAD_WHOOP LONGROAD_FREE` | yes | no | `<commits>.1` | Release + WHOOP, without the purchase: Roger's own build (scheme `Longroad Internal`; Xcode install or TestFlight internal only). Never submitted for App Store review |

Swift package `LongroadKit` (`Package.swift`): 16 library products, 3 executables (`lr-inspect`, `EngineReplayCLI`, `CalibrationTrialCLI`) and 21 test targets, plus the test-only `TestSupport`, the `FigureRig` target that SceneRendering brings in, and the tool targets `InspectCore`, `EngineReplayLab`, `CalibrationTrial` and `ForecastScoring` (no products of their own).

## 3. Package layers

```mermaid
flowchart TB
  subgraph targets["Xcode targets"]
    App["App"]
    Widget["Widget"]
  end
  subgraph presentation["Presentation"]
    AppPresentation
    SceneRendering
    WidgetCore
  end
  subgraph services["App services"]
    AppCore
  end
  subgraph orchestration["Orchestration"]
    Ingestion
  end
  subgraph engines["Compute engines (pure values, deterministic, build on Linux)"]
    ModelEngine
    AgeEngine
    SceneEngine
    ActionEngine
    Experiment
    FocusSession
    Insights
  end
  subgraph io["Data sources and storage"]
    WhoopClient
    HealthKitSource
    Storage
  end
  VitalsCore["VitalsCore (domain model, calendar, bilingual catalog)"]
  subgraph tools["Mac tools (not in the app)"]
    InspectCore["InspectCore / lr-inspect"]
    EngineReplayLab["EngineReplayLab / EngineReplayCLI"]
    CalibrationTrial["CalibrationTrial / CalibrationTrialCLI (LP6 trial analysis)"]
    ForecastScoring["ForecastScoring (EV-3 proper scores)"]
  end

  App --> AppPresentation --> AppCore
  App --> SceneRendering
  Widget --> WidgetCore --> Storage
  WidgetCore --> SceneRendering --> SceneEngine
  AppCore --> Ingestion
  AppCore --> ActionEngine & Experiment & Insights & FocusSession
  Ingestion --> WhoopClient & HealthKitSource & Storage
  Ingestion --> ModelEngine & AgeEngine & SceneEngine & Insights
  HealthKitSource --> ModelEngine & SceneEngine
  AgeEngine --> ModelEngine
  ActionEngine --> ModelEngine & AgeEngine & FocusSession
  Experiment --> FocusSession
  Insights --> ModelEngine & AgeEngine
  InspectCore --> Ingestion & Insights & Experiment & CalibrationTrial & ForecastScoring
  CalibrationTrial --> SceneEngine & Insights
  ForecastScoring --> ModelEngine
  EngineReplayLab --> Ingestion & ActionEngine & Insights
  engines --> VitalsCore
  io --> VitalsCore
```

(The diagram leaves out transitive dependencies and the arrows to VitalsCore. The exact dependency table is in `Package.swift`,
where every dependency has a note beside it saying why it is there.)

| Layer | Package | Responsibility | Must not |
|---|---|---|---|
| Foundation | **VitalsCore** | Domain model and DTOs (`CycleRecord`, `AppleDailyRecord`, `UserStateTag`…), calendar and cycle utilities, the holiday table, the bilingual catalog of backend sentences `LocalizedCopy`; the figure's age level `FigureAgeLevel` (child / middle / old, encoded by name; here because the widget does not link Insights) | Depend on any other package |
| Data sources | **WhoopClient** | OAuth (PKCE), the token actor, v2 endpoints, paging, 429 and backoff | Write to the store |
| | **HealthKitSource** | The list of read items and their audiences, source filtering and deduplication, background delivery, Apple night read items, intraday 5-minute buckets | Write to HealthKit |
| Storage | **Storage** | SwiftData `VersionedSchema`, the single writer actor `VitalsStore`, the App Group container, encrypted export / import, erasure | Be written by the widget (the widget only reads, through `ReadOnlyVitalsStore`) |
| Compute engines | **ModelEngine** | Discounted DLM, lag-robust baseline, acute-layer CUSUM, confirmation layer, SWC band and slope tiers, long-term trend tests, context labels; RD-1's band uncertainty (`SWCBandUncertainty`, shadow only: P(below / within / above) of the band position, outside every output and fingerprint); CY-1's temperature-anchored ovulation detector and cycle RHR amplitude (`TemperatureOvulationShadow`, shadow only, read by lr-inspect section 15); RD-2's changepoint shadow (`LevelShiftShadow` on `OnlineChangepoint`, shadow only: Bayesian online changepoint alarms for unlabelled level shifts in sleeping RHR and nightly HRV, read only by the replay lab's section 41 and lr-inspect section 16); the Apple acute-gap candidates' parts (`AcuteTuning.apple`, `AppleAcuteParts`; Stage A of [their preregistration](plans/2026-11-02-apple-acute-gap-preregistration.md): lab tunings read only on Apple Watch profiles and off in production, run by the replay lab's section 42) | Read the clock, a random source, SwiftData, HealthKit, os |
| | **AgeEngine** | Baseline age, Δ_base, interval propagation, microlives, life tables | Same as above |
| | **SceneEngine** | Slope / position / spirit / two-process forecast / posture → `SceneParameters`; activity recognition, body-shape smoothing, the sketch state | Same as above |
| | **FocusSession** | The focus session's state machine, focus cost, self-rating | Depend on ActivityKit |
| | **Experiment** | Personal randomized experiments: drawing an arm per reading segment, centered regression + Newey–West, confidence sequences, validity gates | Use the system random source (only the counter-based SplitMix64) |
| | **ActionEngine** | The daily action's triggering, selection, stickiness and safe downgrade, the adoption judgement, the weekly action W | Push (the daily action is never pushed) |
| | **Insights** | Data products: one `DailyReport` a day (the only source for the picture and the detail pages), confidence and haze, chart series, weekly report v2, behavior associations, feeling check-in statistics; since 10 November 2026 the figure's daily age (`DailyFigureAge`, rule A of [the design note](plans/2026-11-10-figure-daily-age-design.md), its own rules version; the settlement records it once per cycle, `FigureAgeShadow`; since phase 2, 11 November 2026, the picture draws the recorded level and Home's Notes say it, never a recomputation) | Depend on Experiment / ActionEngine / SceneEngine (AppCore maps their state into neutral inputs) |
| Orchestration | **Ingestion** | Fetching and backfill, settlement idempotent per cycle (`SettlementCoordinator`), building feature rows, the engine service (resuming from checkpoints and full replay), the age service, Apple night assembly, cross-source checks, the WHOOP request budget | Draw, schedule notifications |
| App services | **AppCore** | The trigger hub `TriggerHub` (foreground, background refresh, HealthKit observers, label changes → one and the same pipeline), the scene / action / experiment / insights / entitlement / notification / diagnostics / data-rights services | import ActivityKit, WidgetKit, BackgroundTasks, UserNotifications (those live in the app target's adapters) |
| Presentation | **AppPresentation** | `@Observable @MainActor` view models and pure decision functions; reads and writes the composition root through the 12 port protocols in `Ports/` | import SwiftUI, UIKit, HealthKit, StoreKit |
| | **SceneRendering** | Reads only `SceneParameters` and draws the hillside and the figure (SwiftUI); the art seam (R-P6-6). Since 24 October 2026 (D-UI-13) the watercolor renderer (the illustrator's figure, watercolor sky and hill from the package's resources, `Resources/watercolor-*.png`), the placeholder as its fallback. Since 28 October 2026 the figure is the PSD's 20 parts (`Resources/figure-part-*.png`) in a `FigurePose` from a pose source (FigureRig), drawn strip by strip. Since 9 November 2026 (D-UI-17) a painted picture is lit by the local time of day the caller passes (`SceneRenderContext.daylight`, `SceneDaylight`), not by the appearance. Since 3.27.0 (21 November 2026) the full-screen composition of the scene Home also takes the screen's bottom safe-area inset (`SceneRenderContext.screenBottomInset`, `appFullScreen(screenBottomInset:)`): the ground's low end, at 0.75 of the height, keeps 112 pt over the foot's top, which follows from the inset and fixed metrics (`SceneLayoutMetrics.FullScreen.footTop`), never from a measure, so the picture never waits for the overlay; the picture and the host's `SceneGeometry` must be given the same inset. The Notebook's handle on the scene Home is a pure rule beside it (`SceneNotebookHandle`, Foundation only, tested on Linux): the host measures the caption and the foot and asks where the handle stands and how much of it shows (full, the grabber alone, nothing). Since 1 December 2026 (D-UI-23) the scene Home's figure is drawn from the illustrator's drawn frames, not the rig: `SceneFigureFrames` reads the packed frames and draws, for the day's state and age, the clip `SceneFrameReels` chooses. Only the scene Home sets it (`sceneFigureFrames`); the classic Home, the onboarding example and the widgets keep the rig's figure ([handoffs/drawn-home.md](handoffs/drawn-home.md)) | Read the store; read the clock (the caller gives the time) |
| | **FigureRig** | The walking figure (D-UI-13; the parts lab ported, `tools/figure-rig/README.md`): animation time and `WalkParameters` → `FigurePose`, the PSD's 20 parts as strips (a source rect and an affine map each) in figure space, which SceneRendering draws. Since 10 November 2026 per body (`FigureBody`: the reference by default; another age or build from its `figure-body-<id>.json`, measured, its clips retargeted, drawn in its own slots); `FigureBodyCatalog` is where the choice of body plugs in. Fixed 240 Hz steps, deterministic, Foundation only, built and tested on Linux | Read a clock or a random source; import SwiftUI or CoreGraphics |
| | **WidgetCore** | The widget process's pure logic: snapshot → timeline entries, placeholder decisions, button state. Since 17 November 2026 (D-UI-21) also the logic of the drawn-figure widgets of the Internal and Beta builds: the table of baked loops (`DrawnFigureLoops`, read from `Widget/DrawnFigure/drawn-loops.json`), the drawn packs by age and the state that plays each (`DrawnFigureAges`, `DrawnFigurePlays`), the idle states' cycles (`DrawnFigureCycle`), the timelines' renewal and cold-start frame (`DrawnFigureTimeline`, `DrawnFigureStartFrame`) and the prototype's still (`DrawnFigurePrototype`). The loops play as timer fonts baked by `tools/widget-bake/bake.sh --drawn` ([handoffs/widget-animation.md](handoffs/widget-animation.md)) | Link AppCore |
| Tools | **InspectCore / lr-inspect** | Copies the phone's store to a Mac, replays the real history and writes a check report (sections 0–17; section 14 is DQ-1's shadow, which replays the engine a second time with the shadow's values; section 15 is CY-1's, which replays it with the temperature-anchored LUTEAL labels; section 16 is RD-2's changepoint shadow over section 3's rows and the engine's labels, with what production did beside each alarm, and no second replay; section 17 is the figure's daily age over section 3's replay, the last 90 days as a strip with each day's parts, beside the phone's own shadow records) | Enter the app's link set |
| | **EngineReplayLab / EngineReplayCLI** | False-alarm and detection replays on synthetic populations, the only basis for preregistered parameter selection; writes `docs/replay-results.md` | Same as above |
| | **CalibrationTrial / CalibrationTrialCLI** | The LP6 personal-calibration trial analysis ([how to run it](plans/2026-10-31-lp6-trial-analysis.md)): matching, baselines, λ selection, the final metrics with bootstrap intervals, the promotion and stability reports, on neutral types with one adapter file for the stored records and check-ins. Pure, Foundation only, Linux-tested; `lr-inspect lp6` runs it on copied stores and encrypted exports | Read a clock or the system random source; enter the app's link set |
| | **ForecastScoring** | EV-3's scoring harness ([research report](research/2026-11-01-backend-and-prediction-research.md)): the RPS and its skill scores (classical, and Weigel et al.'s debiased one for small ensembles), CORP reliability with the MCB/DSC/UNC decomposition for binary events, the Student-t and normal CRPS and log score, the PIT and counters for interval coverage and the PIT histogram. Pure, deterministic, Linux-tested, golden values from `tools/forecast_scoring_reference.py`; uses ModelEngine's Student-t CDF. Since 2 November 2026 (1.1.0) `IssuedTierEvaluation` scores RD-1's tier probabilities against tomorrow's issued tier, which lr-inspect section 12 shows as an operations view under the draft EV-4 targets ([plans/2026-11-02-rd1-slope-tier-validation-targets.md](plans/2026-11-02-rd1-slope-tier-validation-targets.md)); other probabilistic metrics wait for a preregistration (LP3 §6, LP6 §8.2, EV-4) | Enter the app's link set; change an engine's output |

Large packages are split into subdirectories by feature (SwiftPM compiles them recursively; the subdirectories are only for
navigation, not module boundaries): AppCore into `Pipeline` (the trigger hub, the generation gate, background refresh), `Scene`,
`Actions`, `Focus`, `Experiment`, `Insights`, `Notifications`, `WeeklyJobs`, `Entitlement`, `DataRights`, `Diagnostics`,
`Settings`, `Constants`; Ingestion into `Settlement`, `Engine`, `Backfill`, `Whoop`, `AppleNight`, `Age`, `CrossSource`, `Reports`,
`Profile`, `Maintenance`; ModelEngine into `Inputs`, `Filter`, `Baseline`, `Acute`, `LongTerm`, `Menstrual`, `Runner`,
`Parameters`; Insights into `Report`, `Readiness`, `OffSignal`, `Series`, `Digest`, `Associations`, `CheckIn`, `Export`,
`IssuedForecast`, `FigureAge`, `Constants`. A new file goes into the matching subdirectory; the package root keeps only the entry
point (the version constant) and small types shared across subdirectories.

The app target itself holds only the composition root and the adapters to system frameworks: `App/AppEnvironment*.swift` (the
composition root; it conforms to every port, in `App/Ports/`), `App/Adapters/` (HealthKit authorization, notifications,
background tasks, StoreKit, Live Activity…), each area's views (`App/Home` (Home and its detail pages), `App/Focus`, `App/Screens`
(Home's host, the check-in, the notification landing card), `App/Onboarding`, `App/Paywall`, `App/Settings`, `App/Methods`,
`App/Example` ("See an example", below)), and the UI-test harness compiled in only under DEBUG (`App/Debug/`; release builds are
checked by `tools/check-release-harness.sh`). `App/Chrome/` holds only `AccessibilityID.swift` (the UI test target compiles it by
path).

Home has two forms (`App/Home/Scene/HomeStyle.swift`). Release, the App Store build, always draws the classic Home (`HomePage`),
whose figure is FigureRig's rig. The Internal and Beta builds (`LONGROAD_FREE`) draw the scene Home (`App/Home/Scene/`), whose
figure plays the illustrator's drawn frames: `App/Home/Scene/DrawnHome.swift` reads the frames that `tools/drawn-home/pack.py`
packs into `App/DrawnHome/`, and Release's bundle leaves them out (`project.yml`). Handoff: [handoffs/drawn-home.md](handoffs/drawn-home.md);
decisions D-UI-21 and D-UI-23 in [UI decisions](specs/ui-design-decisions.md).

**The Field Notebook design system** (D-UI-9, D-UI-10, since 10 October 2026; the one set of styles for the app's frame; the
picture itself belongs to the illustrator and SceneRendering):

| Location | Contents | Compiled into |
|---|---|---|
| `Shared/Notebook/` | Color tokens `NotebookColor`, the font `NotebookFont` (the one place that calls `Font.custom(_:size:relativeTo:)`) and the text styles `NotebookTextStyle` (`.notebookText(_:)`), layout metrics `NotebookMetrics`, the marks `NotebookMark` / `MarkImage`, the five rating figures `RatingFigureStrip`, the paper's grid and double margin lines (`NotebookPaperShapes`) | The app and the widget (the Live Activity uses the same set); imports only SwiftUI |
| `Shared/Notebook.xcassets`, `Shared/Fonts/` | The generated marks and colors (light and dark colorsets, `AccentColor` = pen blue); the TTFs of four font families with their OFL licenses, registered in both targets' Info.plist | Same as above |
| `App/Notebook/` | Components only the app uses: the paper and the margin bar, readout entries, the detail page frame, the hatched mask, the pencil circle, buttons (filled, outlined, pen link, rust red), ruled rows, index cards, the page footer, tape, the index page and a few pieces shared across screens (trial terms, WHOOP connection, Health authorization, profile facts, region picker…), each with light and dark `#Preview`s | The app |
| `tools/notebook-icons/` | One pen-pressure model generates every mark; `tokens.json` is the only source of the colors; `build.py --check` checks the generated files byte for byte (`linux-check` runs it first) | — |

The data of the readouts and the detail pages comes from `HomeReadoutsModel` (AppPresentation, `@Observable @MainActor`, reading
the Insights / Scene / Experiment / HealthAccess / Settings ports). Its decisions are all pure functions in
`Sources/AppPresentation/Readouts/` (today's report, the slope and weather readouts, the body age's number and early estimate, the
calibration gate checklist, the backfill's thin line, projected values' fit (`ProjectionLabelFit`), the data source rows, Home's
layout…). These files import only pure packages (exception E10: Foundation, VitalsCore, Insights, AgeEngine, SceneEngine,
FocusSession), so although AppPresentation as a whole builds only on a Mac, they can be compiled and tested in a separately set-up
probe package in the cloud. The views only lay out: number formatting, the choice of words and whether to mask all come from the
models and the pure functions.

**See an example** (Roger, 31 October 2026; App Review guideline 2.1, and 2.5.19 against hidden features): a visible pen link on the
onboarding night-data page (Apple Watch path, in the footer) and on Home until the first settled picture (on the verdict card, or
under the lock card when the trial was skipped; `ExampleEntry`) opens Home on sample data, full screen, in every build. `Sources/AppPresentation/Example/` holds the sample day
(`ExampleDay`: deterministic, plausible, a calm day and a steep, rainy one, each at one moment of today) and `ExampleHome`, which
answers every port Home's two models read from it, holds no store, HealthKit, notification, widget, Live Activity or App Store
service, and refuses every write. `App/Example/` draws it with Home's own views (`HomePage` with the example's header and footer,
`HomeDetailSheet` with an "Example" stamp). The DEBUG harness's Home scenarios read the same `ExampleDay` scripts; only their
mapping from launch scenarios (`App/Debug/UITest/UITestReadouts.swift`) stays in DEBUG, so the release harness check still finds
none of its names in Release.

## 4. Data flow

```mermaid
flowchart LR
  WHOOP["WHOOP API v2"] --> Ingest
  HK["HealthKit"] --> Ingest
  Ingest["Fetch / backfill<br/>(idempotent, keyed by cycle_id and the like)"] --> Raw[("rawObservation")]
  Raw --> Settle["Settlement<br/>SettlementCoordinator"]
  Settle --> Engine["Engine service<br/>ModelEngine: feature rows → DLM / detectors"]
  Settle --> Age["AgeEngine: age and microlives"]
  Engine --> Report["Insights: DailyReport"]
  Age --> Report
  Report --> DS[("DailySettlement + event log")]
  DS --> Action["ActionEngine: today's action"]
  DS --> Scene["SceneEngine: SceneParameters"]
  Action --> Scene
  Focus["FocusSession"] --> Scene
  Scene --> Snap[("SceneSnapshot")]
  Snap --> Widget["Widgets / Live Activity"]
  Snap --> AppScreen["App screens"]
  DS --> Notify["Notifications (acute red, weekly report)"]
```

- **Triggers**: `TriggerHub` is the only entry point (returning to the foreground, background refresh, HealthKit observers, a
  change of the feeling-unwell label; since 30 October 2026 also the live
  refresh after each 5-minute bucket while the app is in the foreground and a recorded check-in, [update latency](research/2026-10-30-update-latency.md)).
  Only one pipeline runs at a time (the generation gate `PipelinePass`), and during a deletion or an import the whole pipeline
  stops (tombstone + write fence).
- **Settlement**: idempotent per cycle. Before WHOOP has scored a cycle a provisional settlement is made; after the score it is
  recomputed and marked `rescored` / `corrected`. Without a settlement the scene still draws the sketch state (T36).
- **Engine runs**: on an ordinary day only the new days are advanced, resuming from a checkpoint. A change of definitions (engine
  version, profile, device-change date, holiday table, feeling-unwell label) resumes from the affected day or replays the whole
  range. **A day's on-screen verdict is never revised** (R-P7-3); a recomputation only appends records.
- **Event definitions (R-17-2)**: each run writes its day-by-day output as `engineRun` events in the event log (findings
  `finding`, degradations `degraded`). One cycle can have several; every consumer takes the one with the latest recording time. A
  full replay rewrites the `engineRun` of every day; `finding` and `degraded` are written for new days only, deduplicated by key,
  and are not pushed again.
- **Issued records** (scored later, never drawn): the energy forecast each snapshot issues (`issuedForecast`, LP3, one per
  30-minute slot) and, since 1 November 2026, the readiness tier as first drawn (`issuedReadiness`, EV-1): the scene's first
  drawing of a cycle's tier writes the `dailyReportShown` mark and this record in one store call (`IssuedReadinessLog`), one per
  cycle, never rewritten. Both sit behind the erasure write fence and are read only by lr-inspect and the evaluations.
  Since 2 November 2026 (RD-1, shadow only) the readiness record also carries the probability of each tier
  (`tierProbabilities`): the engine service records the settled day's band uncertainty (`bandUncertainty` event, beside the day's
  `engineRun`, from the same run's rows and states), and the record copies the one of the run behind its engine facts, with the
  acute and display rules applied as the report applied them. Never drawn; no engine output, version or fingerprint moved.
- **The figure's daily age, phase 1** (10 November 2026, shadow only; [design note](plans/2026-11-10-figure-daily-age-design.md)):
  after each settlement's row and report, `FigureAgeShadowLog` reads the stored `engineRun` outputs of the 118 days before the
  cycle (the rule's look-back) and the settlement's fresh output, runs `Insights.DailyFigureAge` and appends one
  `figureAgeShadow` event per cycle, from the cycle's first settlement that has a level, in a store call that checks again that
  the cycle has none. Later settlements of the cycle add nothing, so the level never changes after the fact (the stickiness that
  pins the shown slope tier); a failure is logged and never stops the settlement. Read only by lr-inspect section 17; it travels in
  the encrypted backup with the event log and never in the wellness export. No engine output, version or fingerprint moved.
- **The figure's daily age, phase 2** (11 November 2026, the picture; pending the Mac round): AppCore's `SceneService` reads the
  current settlement's cycle's `figureAgeShadow` record (never recomputing the rule) into `SettlementFacts.figureAge`, only while
  the settlement is current; `SceneComposer` turns it into `SceneParameters.figureAge` (body age off: a grown-up's day; the
  no-data sketch: none) and the expansion carries it all day, so the stored snapshot gives the widgets the day's age with the app
  asleep. Home's picture (`App/Home/DrawnFigure.swift`) and the widgets (`WidgetStoreAccess.figureBody`) resolve it, with the
  person's figure family (`AppPreferences.figureFamily`, default `first`, no picker yet; the widget reads it from the same App
  Group JSON, `WidgetCore.FigureFamilyPreference`), to a painted body (`SceneRendering.SceneFigureBody.resolved(family:level:)`
  over FigureRig's `FigureBodyCatalog`) and set it as `sceneFigureBody`; with only the reference painted every age draws the
  reference. Home's Notes say it (`AppPresentation.FigureAgeReadout`, `FigureAgePage`, read through `InsightsPort.figureAgeRecords`),
  and the "Today's age" page's first need records the last seven settled cycles that have none, once (`FigureAgeShadowLog.backfill`,
  marked `backfilled`). The Beta and Internal builds add a drawing-only preview (`LONGROAD_FREE`, `FigureAgeOverride`), never
  recorded and absent from the public Release build.
- **The first day** (UI plan lane 3, 21 November 2026; [lane note](reviews/2026-11-21-ui-plan-first-day.md); pending the Mac
  round): before onboarding is completed nothing settles, refreshes the scene, reloads widgets or notifies from a HealthKit
  observer (`AppPresentation.OnboardingPipelineHold.deliveryDrivesHub`: the delivery is counted and answered). For the Apple Watch
  night source the history is read early, after the Health request and on the last page, through the pipeline gate without the
  engine (`AppEnvironment.readHistoryDuringOnboarding`, `BackfillService.run(engine: nil)`): the nights and daytime aggregates are
  stored and the run stops at the replay. At "Get started" (`completeOnboarding`) a history waiting for its replay is replayed
  first, through the hub, with its one `.backfill` settlement; the foreground trigger follows, and a scene-phase foreground
  trigger meanwhile waits for that replay (`firstDayReplay`). A read-only probe (`probeNightHistory`, cached ten minutes) reads the
  watch's nights in the backfill's window and counts them with `Ingestion.AppleNightHistory` by the engine's own gate and band
  rules (a parity test holds it to `EngineRunner`); `AppPresentation.FirstPictureOutlook` turns that and the backfill's progress
  into the words of the last page, Home's first-run page and its line. No engine output, version or fingerprint moved.
  `entitlementChanged` (a trial admitted during onboarding) is unchanged and can still settle before "Get started".
- **Widgets**: the main app writes one `SceneSnapshot` row at each change of the scene; the widget reads only the latest row
  (memory target < 15 MB).

## 5. Storage

One SwiftData store, in the App Group container (`group.com.longroad.app`), with `cloudKitDatabase: .none` and excluded from iCloud
backup; only the app process can migrate it. The tables come in three layers (specification 11.1): raw observations (WHOOP /
HealthKit fields as received), engine state (snapshots and checkpoints carrying `engineVersion`), and the append-only event log
(superseded rows pruned weekly, below); besides these, `DailySettlement` and `SceneSnapshot`. The only backup is the encrypted
export the person starts by hand (AES-GCM, the key derived with PBKDF2); an import merges by key, then replays the whole range to
rebuild the engine state. WHOOP credentials live only in the Keychain and never go into a backup.

**Export and backup formats** (TS-5, 2 November 2026): [schemas/](schemas/README.md) is the contract for every file a person's data
leaves the phone in: the encrypted container's layout, JSON Schemas (draft 2020-12) for the backup envelope
(`backup-envelope.schema.json`) and the wellness export (`wellness-export.schema.json`), column contracts for the wellness CSV and
WHOOP's journal CSV, and one committed sample per format version. Since 3 November 2026 also two of the payloads nested in the
backup: the observation records per kind (`observation-payloads.schema.json`, dates since 2001) and the App Group values
(`app-group-values.schema.json`). Tests validate the production encoders' output against them
(`StorageTests/Schemas/`, `WellnessExportSchemaTests`, `ExportFormatContractTests`; the envelope's and the wellness export's parts
also on Linux), check that every sample still decodes to its value, and fail on a member renamed, dropped or added without a schema
change. A format change updates the schema in the same commit ([schemas/README.md](schemas/README.md#changing-a-format)).

**Stored names** (6 December 2026, Roger: updates without worries later). An update keeps everything the phone holds and finds
each part again by its name: the App Group's and the standard defaults' keys, the event log's kinds, the engine state's feature
keys and the keys readers look for inside events, the App Group itself, the store's files, the Keychain items, the widgets'
kinds, the notifications' identifier prefixes. A renamed one is not an error: the new version finds nothing and starts over,
and the person's data stays under the old name. `Tests/VitalsCoreTests/StoredNameGuardTests.swift` pins about 120 such names
with every file that keeps a copy (the app and the widget each hold some), and fails on any constant named like a stored name
(…Key, …Kind, …Identifier, …FileName, …Prefix) that its tables lack. To rename one: move the value in a migration first
(`MigrationPlan` for the store; for defaults, read the old key once, write the new one, remove the old), then change the table
in the same commit. Not covered by it: the shapes of the events' own payloads, which docs/schemas describes by name only.

**Import and export in the background** (research BG-2, 1 November 2026). Both keep running when the person leaves the app: the
tap starts a `DataJobRun` (AppCore, `DataRights/`) that holds iOS 26's continued-processing task (the system's progress display,
per stage) with UIKit's background-task assertion as the bridge and the fallback; the system calls are in
`App/Adapters/DataJobBackgroundAdapter.swift`, the decisions in `DataJobCover`. The work is unchanged. When the time runs out,
or the person stops the job in the system's display, the job stops at its next safe point: before the import writes anything,
after its records and settings are in (the replay is then left to the next engine run, with the snapshot dropped, as when no
engine is available), between the export's stages (the file is written atomically). Settings shows the result it already shows
for a failure.

**Data Protection.** (Research PR-1, 1 November 2026.) The store directory and the MetricKit archive are class C (complete until the
first unlock), set explicitly (`VitalsStoreLocation.storeProtection`), because the widget and background work (HealthKit
deliveries, BGAppRefresh, MetricKit's deliveries) read or write them while the phone is locked; export files are class A (`AppCoreConstants.DataRights.exportWritingOptions`),
written for the share sheet when the person asks. Since BG-2 an export can finish in the background; once the phone has been
locked for about 10 seconds a class A file cannot be created, and the export fails as any failed export does (field check 77).
`LockedReadAndFileProtectionGuardTests` keeps class A to the exports.

**Schema versions.** The store is at schema 5.0.0 (`VitalsSchema.V5`, eight tables), and **V4 (4.0.0) is the floor**. V1–V3
(1.0.0–3.0.0), their frozen model classes and their three lightweight migration stages were removed before launch on Roger's ruling
of 28 October 2026: every store the app can open was created at 4.0.0 or later, 4.0.0 predates the App Group move to
`group.com.longroad.app` on 25 September 2026, and backups are imported by the envelope's own `schemaVersion` (1–5 are accepted),
not by SwiftData migration. V4's layout never changes: its two changed classes stay frozen in the `V2` / `V3` namespaces
(`EngineStateRecordV4.swift`, `DailySettlementV4.swift`), exactly the classes that wrote every 4.0.0 store, and `SchemaV4Tests` pins
the layout column by column. Changes stay additive (new tables, new columns with defaults; indexes on the file, below), with the two
deliberate exceptions below (5.0.0's replaced columns and the prune of superseded event rows).

**5.0.0: no array columns** (owner decision 10, option B, research ST-1, 1 November 2026). 4.0.0 declared three Swift array columns
(`DailySettlement.contextLabels`, the legacy `EngineStateRecord.mean` and `.covariance`), which SwiftData maps to a transformable
attribute of its own choosing; iOS 26.1 changed that mapping once and left shipped stores unopenable. 5.0.0 stores them as explicit
`Data` (`contextLabelsPayload`, `meanPayload`, `covariancePayload`) in formats fixed by `ArrayColumnCoding`: the labels as a JSON array
in their stored order, the doubles as little-endian IEEE 754 binary64, an empty array as zero bytes, every value bit for bit. Typed
accessors keep the old names (`contextLabels: [String]`, `mean`, `covariance`), so no caller outside Storage changed; no `#Predicate` or
sort names them, and none may (they are not columns). The schema holds no array and no transformable attribute (`SchemaV5Tests`
pins it); a new array-like value is stored as `Data` from the start. `MigrationPlan` is `V4 → V4_1 → V5`: a lightweight stage adds
the three `Data` columns beside the arrays (4.1.0, a bridge that exists only inside the plan), then a custom stage's `willMigrate`
copies each row's arrays into them in one save and the stage's lightweight part drops the arrays. Every state an interrupted
migration can leave (4.0.0, 4.1.0 before the copy, 4.1.0 after it) is a whole store from which the next open resumes, and the copy
is idempotent (`SchemaMigrationV5Tests` opens each). The 4.0.0 fixture stores committed from Xcode 26.3 and Xcode 27.1
(`Tests/StorageTests/Fixtures/`) migrate with every value intact on every toolchain that runs the tests, and are kept for good. The
widget's read-only container opens only a store whose marker is the current version, so it never migrates; until the app has
migrated a store, the widget shows its "open Longroad" placeholder. The committed 5.0.0 fixture stores are kept for good too. A
later schema migrates on from V5 (`V5 → V6`), keeps the V4 floor tests and fixtures, and freezes V5's classes as V4's are frozen.

**Indexes on the file, not in the model** (the data review's D5; Roger, 9 November 2026: "清理旧记录加索引" (clean up old records, add indexes)). Every read of the
event log names one `kind` and then a recording time or some cycles, and every read of the raw observations one `kind` and then the
source's identifier or a time; without an index each was a scan of the whole table, details included. Four SQLite indexes serve
them: `LR_EVENT_KIND_RECORDEDAT` (ZKIND, ZRECORDEDAT) and `LR_EVENT_KIND_CYCLEID` (ZKIND, ZCYCLEID) on `ZEVENTLOGENTRY`,
`LR_OBSERVATION_KIND_EXTERNALID` (ZKIND, ZEXTERNALID) and `LR_OBSERVATION_KIND_OBSERVEDAT` (ZKIND, ZOBSERVEDAT) on `ZRAWOBSERVATION`
(Core Data's names for the two entities' tables and columns, read from the committed fixture stores). They are made on the store's
file at launch (`VitalsStoreIndexes`), in `VitalsSchema.container(at:)` after the compaction and before the container opens, on a
plain SQLite connection while no Core Data connection of the process has the file open, as the compaction does: `CREATE INDEX IF
NOT EXISTS`, each in its own transaction, within 1 s (a busy timeout and a progress handler), then a `wal_checkpoint(TRUNCATE)`
that a reader in the widget may keep from emptying the log without harm. Once the four exist a launch reads `sqlite_master` and
writes nothing. A store with no file or no tables yet (the first launch) is left alone and indexed at the next launch, when its
tables hold a day's rows at most; a second connection beside Core Data's right after the first open is never opened. A failure
(a lock held past the budget, the budget spent, a column a later schema renamed) is logged, the container opens as before, and the
next launch tries again; nothing here can fail the launch. The widget's read-only path never writes.

They are not a schema change: no model declares them, the schema stays 5.0.0, the version hashes, the metadata and the marker are
unchanged, Core Data neither records nor checks them, and every build, older ones included, opens the file as before
(`StoreIndexesTests`). Additive, with no version change; Roger's approval of the indexes stands. This replaces schema 6.0.0
(`#Index` on new classes nested in a `V6`, with a hash modifier on `kind`; never shipped), which on Roger's Mac (Xcode 26.3,
9 November 2026) hashed exactly like 5.0.0: Core Data's version hash leaves indexes out and the modifier did not reach the model,
so the plan held two versions with one checksum and a 5.0.0 store would never have migrated. A later Core Data migration that
rebuilds one of the two tables (a changed entity is copied into a new table) drops its indexes with it; the next launch makes them
again, and a schema that renames an indexed column updates `VitalsStoreIndexes.all` in the same commit. An index changes no row:
every read returns the same rows, and the ascending reads (by kind and time, by kind and cycles, by one cycle and kinds) return them
in the same order, equal times included (SQLite's sorter keeps the scan's order on ties, and an index orders ties by row id, which is
insertion order; `StoreIndexesSQLiteTests`, `StoreIndexesTests.readersAgree`). Only exact ties in three kinds of read can come out in
another order, and none of their readers depends on it: the unsorted fetches (sets, counts, the import's multiset, dictionaries by a
unique key), the newest-first reads (`latestDegradationReason`, whose holiday caller checks every recorded reason; `latestCycle(before:)`
and the Apple night restamp, where two starts never tie), and `cycleEvents`, which splits its kinds apart. The export sorts the
whole table, which no index orders, so backups are byte for byte as before.

**Superseded rows are pruned** (the data review's D3; Roger, 9 November 2026: "清理旧记录加索引" (clean up old records, add indexes); the one exception to the event
log's append-only rule). Every semantic full replay records every day's `engineRun` again (about 10 KB each) and every engine, Age
or Insights upgrade appends a revised `dailyReport` per cycle, so without a prune a three-year store could hold 40–60k rows. A
weekly job (`SupersededEventPruneJob`, the last of the weekly jobs after a successful settlement: in the pipeline's pass and its
background-task assertion, on the store's actor, after that pass's replay and report rebuild) removes the rows a newer row of the same
cycle replaced for every reader, and nothing else. The rule (`SupersededEvents`, Ingestion, pure and tested on Linux, with the
readers listed in its type doc): a cycle keeps its newest `engineRun` that decodes as its own output and every row recorded at that
moment or later; it keeps its latest report in `DailyReportOrder` (the order `DailyReportLog` reads in), the report its shown mark
points at (`ReportStickiness.anchor`), every report the order cannot tell apart from those, and every row that does not decode; and
nothing recorded in the last week goes. So every reader returns what it did, and a second prune removes nothing. Each batch of
cycles is one store call that reads, decides and deletes with one save (`VitalsStore.removeEvents`); a cancelled or failed run
leaves whole batches and is retried at the next settlement. Each run examines only the cycles with a row recorded since the last
completed run's cutoff (`weeklyJobs.eventPrune.examinedBefore` in the App Group defaults). The file does not shrink (SQLite reuses
the freed pages; the launch compaction, bounded to half a second, is for deletions). The launch compaction is no place for the
prune: it runs on a plain SQLite connection before the container opens, and the decisions need SwiftData and the report decoders.

**Backups carry the store as it is.** The export writes every row the store holds, so a pruned store's backup holds the pruned set
(and whatever the last week still keeps); the import writes what a backup carries and never prunes, so export → import → export of a
pruned store is byte-identical (the envelope but its export time). An older, unpruned backup brings its superseded rows back; the
import then forgets the prune's mark and week (`BackupImport`), and the next settlement's prune removes exactly those rows
(`SupersededEventPrunerTests.prunedStoreRoundTrips`).

**Compaction after a deletion.** Deleted rows keep their bytes in SQLite's free pages and in `default.store-wal` until they are
overwritten. After "Delete All Data" the erasure service leaves a `compact-pending` marker file beside the store
(`VitalsStore.scheduleCompaction()`). The next launch, in `VitalsSchema.container(at:)` before the container opens, runs
`wal_checkpoint(TRUNCATE)`, `VACUUM` and `wal_checkpoint(TRUNCATE)` on a plain SQLite connection (`VitalsStoreCompaction`) within
0.5 s, and clears the marker only when all three succeed. A failure (the widget in the middle of a read, an I/O error) is logged and
leaves the marker for the next launch; a VACUUM that runs out of time on three launches is given up; the container opens as before
in every case. The widget's read-only path never compacts.

## 6. Versions and determinism

| Package | Version | What a bump causes |
|---|---|---|
| ModelEngine | 2.19.0 | A full replay, rewriting every `engineRun` |
| AgeEngine | 3.7.0 | The age ledger is recomputed (the bump expires `_ageWeekly`, so the current week is recomputed at the next settlement, `_ageLag` and `_bodyShape` are kept, and the stored daily reports are rebuilt once with their body age as shown); 3.7.0 (2 November 2026): body age no longer uses blood pressure, neither cuff readings nor Apple Watch's hypertension notifications, and the weekly SRI leaves out, after an unrecorded night, the minutes a sleep running past noon fills (open decision 11); stored estimates and lag states from 3.6.0 and earlier still decode, without the blood pressure entries (`AgeMetric.retiredRawValues`) |
| SceneEngine | 3.14.0 | The definitions of the scene parameters; 3.7.0 (LP2): forecast labels carry an outcome and only energy answers calibrate / score the forecast; 3.8.0 (LP1): the spirit forecast propagates sleep pressure through completed daytime sleep known at issue time (bitwise 3.7.0 without such sleep); 3.9.0 (30 October 2026, update latency): snapshots carry the pose's own changes while the user sits (`basePostureTimeline`: reading after 10 minutes, resting before bed, reading again as E(t) falls), so the widget changes the pose on time (bitwise 3.8.0 expansion without them); 3.10.0 (9 November 2026, Roger's figure-color decision): the figure is sketched only when the picture has none of today's data (no sleep record, no step sample, no score); calibration only locks the body and low watch wear changes nothing in the picture; 3.11.0 (10 November 2026, LP4 Step C): the figure's spirit follows current energy (`SpiritPolicy.currentEnergy` in the composition root: a valid energy answer, else the body's prediction, else unknown; never above steady on an acute yellow or red day), carried as `SceneParameters.spiritReading` and changed on time by the expansion from `SceneSnapshot.currentEnergyInputs`; the `.morningTier` rollback reproduces 3.10.0 apart from `sceneVersion`; 3.12.0 (11 November 2026, the figure's daily age, phase 2): `SettlementFacts.figureAge` (the cycle's recorded level) → `SceneParameters.figureAge` (a grown-up's day when body age is off, none while sketched), carried unchanged by the expansion; optional and not encoded when nil, so a composition without a level is bitwise 3.11.0 apart from `sceneVersion` (`MorningTierGoldenTests`, `FigureAgeSceneTests`); 3.13.0 (14 November 2026, the action pruning, `docs/research/2026-11-14-action-pruning.md` section 10): `SceneParameters.recovering`, true while E(t) of the last workout is above the resting threshold (0.1), whatever the posture, and `SceneSnapshot.recoveringUntil`, when it ends, so the expansion turns it off on time; both written only when set, so a composition at rest is bitwise 3.12.0 apart from `sceneVersion` (`MorningTierGoldenTests`; the recovering grid's own hash in `RecoveringSceneTests`); 3.14.0 (2 December 2026, D-UI-24, Roger's four kinds of slope): `SlopeTier.degrees` is −6° for Go (a downhill), 0° for Steady and a missing tier, 11° for Care and 18° for Recover (Go was 0°, Steady 5°); the tier each morning gets and `SlopeTier`'s raw values are unchanged, so every encoded snapshot is too and compositions and expansions are bitwise 3.13.0 apart from `sceneVersion` (`MorningTierGoldenTests`) |
| ActionEngine | 1.2.0 | New decisions follow the new library; old decisions are re-rendered with their old templates |
| SceneRendering | 3.36.0 | Drawing only: no stored data or engine output depends on it. A bump records a change in what a build draws (the picture, the figure's poses, a new body); each version's note is in `SceneRendering.swift`, the pin in `SceneRenderingPackageTests`, and `tools/figure-rig/app-probe/run.sh check`'s `release-poses` digests say which of Release's poses moved. Lanes that bump it in parallel take the next free number when they merge (3.16.0 to 3.18.0 and 3.19.0, 11 November 2026; product v3's 3.21.0 and 3.22.0, built in parallel with the work branch's own 3.21.0 and 3.22.0, are 3.23.0 and 3.24.0 since its merge into the work branch, 17 November 2026; the idle minute's and the four slopes' 3.30.0, built in parallel on 2 December 2026, are 3.30.0 and 3.31.0 since both met on `claude/drawn-frames-handover`; CHANGELOG) |
| Experiment | 1.2.0 | The definitions of the weekly analysis |
| Insights | 1.4.0 | Past reports are recomputed once; the figure's daily age carries its own rules version, `DailyFigureAge.version` 1.0.0 (10 November 2026: rule A of the design note, moved from the replay lab unchanged), recorded in every `figureAgeShadow` record; a change to its weights, clips, cuts, history or overrides bumps it, and it does not bump the package version while no report or other data product reads it (so no stored report is rebuilt); 1.4.0 (9 November 2026, engines review E1): the rows Insights rebuilds the engine's windows from carry each night's labels as the engine's later days read them (`DailyEngineOutput.persistentLabels(relabel:)`, `Ingestion.InsightsNightRows`), so an R1 night the next night did not confirm is back in the band, the typical ranges, the week's count and the charts from the next day on, as in the engine; 1.3.0: a night whose band position alone is unavailable shows Recover when the acute layer is yellow or red or "something's off" is likely (display only), and bedtimes wrap to 0, not 1440. Chart-only values computed on read (`SeriesPoint.rolling7`) do not bump (LP5 G7 exception, recorded in `Insights.swift`; kept at the 23 October lanes integration, which checked that only the charts read them; Roger may still reject it) |
| FocusSession | 3.2.0 | The focus session's definitions (state machine, cost, self-rating, the Live Activity's content model); each version's note is in `FocusSession.swift`, the pin in `FocusSessionPackageTests`. 3.1.0: `LiveActivityContent.upcomingWeather` became `[UpcomingWeather]` (the Codable shape of the ActivityKit content state changed; the app and the widget, compiled from the same source, change together). 3.2.0 (phase 4 Task 8, specification 9.2, per-pair rhythms): `FocusEvent.start` takes the per-pair rhythms `rhythms` and the experiment tag `experimentTag` (replacing the single `rhythm`); with one rhythm and no tag it is bitwise 3.1.0 |
| AppCore | 3.0.0 | The service layer's version; its doc comment does not say what a bump covers. The diagnostics report it beside the engines' versions (`DiagnosticsCollector`); the pin in `AppCorePackageTests` |
| AppPresentation | 1.0.0 | The presentation layer's version since phase 6 (R-P6-1); its doc comment does not say what a bump covers, and no test pins it |
| CalibrationTrial | `lp6-analysis 1.2.0` | Tool only: printed in every LP6 trial report; bumped with any change to what a report computes (`TrialConstants.version`) |
| ForecastScoring | `forecast-scoring 1.1.0` | Tool only: names the code that computed a report's scores; bumped with any change to what a score computes. No engine output depends on it |

- A commit that changes an engine's output must bump its version and update the bitwise fingerprints in the tests. Since TS-4 (1 November 2026) each bitwise fingerprint carries two values,
  selected by `PlatformFingerprint.expected(macOS:linux:)` (`Tests/TestSupport`), because Darwin's libm and glibc round some
  results differently in the last place (B3). The macOS value is the authority: re-pin it from a Mac run. The glibc value only
  guards the Linux check: recompute it on Linux from the same source. The decisions the fingerprints feed are pinned once for
  both platforms (`CrossPlatformDecisionTests` and `EngineDecisions` in ModelEngineTests; the weather timelines in
  `ForecastVersionParityTests`, SceneEngineTests). Re-pin those only when a decision changes; a decision that differs between the
  platforms fails on both. Swift does not fuse `a*b + c` into an FMA on either platform (checked 1 November 2026: separate
  multiply and add on arm64-apple-macosx and on x86_64 Linux, even for an FMA-capable CPU), so the libm calls are the only known
  source of the difference.
- Encoding and storage contracts (the raw values of `FeatureKey`, key names such as `lnRMSSD`, the JSON shape of event details)
  are append-only and never renamed; old JSON that lacks a key is decoded by the old definition.
  The exceptions are the pre-launch removal of schemas V1–V3 (28 October 2026), the pre-launch move of the three array columns to
  explicit `Data` in 5.0.0 (owner decision 10, 1 November 2026), which migrates every value and changes no engine output (section 5),
  and the weekly prune of superseded `engineRun` and `dailyReport` rows (Roger, 9 November 2026: "清理旧记录加索引" (clean up old records, add indexes); section 5),
  which removes only rows no reader reads any more and changes no output; otherwise schema changes are additive and the event log is
  append-only. The four indexes of 9 November 2026 live on the store file, not in the model (section 5), so they changed no schema
  version and no stored value. The backup envelope's JSON shape did not change with 5.0.0; its `schemaVersion` follows the schema's
  major (5), and backups from 1 to 5 import. The envelope's members, closed sets and samples are pinned by
  [schemas/backup-envelope.schema.json](schemas/backup-envelope.schema.json) and its tests (section 5).
  A retired value keeps decoding: since AgeEngine 3.7.0 (2 November 2026) the age estimate no longer writes a `systolicBP`
  contribution or `interval.hypertensionUpperExtension`, and the lag state no longer a `systolicBP` level; `ageWeekly` events,
  `_ageWeekly` and `_ageLag` rows and backups written before still decode, the readers skipping those entries
  (`AgeMetric.retiredRawValues`, `AgeCodableTests`). Any other unknown metric still fails to decode.
- The replay lab's random stream numbers are append-only (R-P7-43); a seed already used is not reused for a new preregistration.
- macOS debug builds compile ModelEngine and Experiment with `-O` (the reason is in `Package.swift`); this does not change their
  semantics.

## 7. Platform boundaries

| Built and tested on Linux (the cloud self-check, `tools/linux-check/`) | Builds only on macOS |
|---|---|
| VitalsCore, ModelEngine, AgeEngine, SceneEngine, ActionEngine, Experiment, Insights, FocusSession, FigureRig; HealthKitSource (with an `os` stand-in, the HealthKit files skipped); the files of Ingestion that import only pure packages; EngineReplayLab / CLI; CalibrationTrial / CLI and ForecastScoring; and their tests; since TS-5 (2 November 2026) Storage's two Foundation-only envelope files (`ExportEnvelope*.swift`) with the export schema tests in `StorageTests/Schemas/` (all but the Mac-only `BackupContainerSchemaTests`); since D-UI-17 (9 November 2026) SceneRendering's picture light by the time of day (`SceneDaylight.swift` with its constants) and `SceneDaylightTests`; since picture 2 (10 November 2026) its composition, and since 21 November 2026 the Notebook handle's rule (`SceneNotebookHandle.swift`, `SceneNotebookHandleTests`); since 9 November 2026 Storage's index step (`VitalsStoreIndexes.swift`, Foundation and SQLite) with `StoreIndexesSQLiteTests` against the system SQLite, when libsqlite3-dev's header is installed (`tools/linux-check/sqlite3-shim/`); since 27 November 2026 WidgetCore's drawn-figure arithmetic (`DrawnFigureLoops`, `DrawnFigurePrototype`, `DrawnFigureTimeline`, `DrawnFigureStartFrame`: `pureWidgetCore`, with `DrawnFigureLoopsTests` and `DrawnFigureStartFrameTests`; since 28 November 2026 the drawn packs' `DrawnFigureAges` and `DrawnFigurePlays` with `DrawnFigureAgesTests` and `DrawnFigurePrototypeTests`, all but what reads a scene, `DrawnFigurePrototype+Scene.swift` and its tests `DrawnFigureAgesSceneTests` and `DrawnFigurePrototypeSceneTests`) and SceneRendering's `DrawnFigureStopwatch` with its tests. Also buildable in a probe package: AppPresentation's `Readouts/` and other pure functions that import only pure packages (E10), and WidgetCore's Live Activity presentation | Storage (SwiftData, CryptoKit), WhoopClient, AppCore, AppPresentation, SceneRendering, WidgetCore, InspectCore / lr-inspect, the rest of Ingestion's files, App / Widget / UITests |

Official replay numbers and the validation before a merge always run on macOS (the owner's Mac, `tools/mac-close-out.sh`).

Since TS-4 (1 November 2026) the full Linux run (`tools/linux-check/run.sh`) is expected to be fully green. The bitwise
fingerprint tests carry a glibc value beside the macOS one (section 6), so `run.sh` no longer skips tests named with 指纹 or 逐位:
any failed test, a non-zero exit without a named test, or a run without the Swift Testing summary (a crash) fails it. Known
issues (`withKnownIssue`) are not failures. The glibc values were computed with Swift 6.2.4 on Ubuntu 24.04 (glibc 2.39, x86_64
with FMA), the image `setup-swift.sh` installs; another glibc or CPU may round differently again. Linux numbers stay previews:
the macOS values remain the authority.

**Slow type-checks (12 November 2026).** The Mac's type checker is slower than Linux's on long chained expressions: the Mac round
on `78226561` stopped at its compile step on one expression in `HomeLivelyTests` ("unable to type-check this expression in
reasonable time", Xcode 26.3) that Linux had accepted after 10.7 s. `tools/linux-check/typecheck-time.py` compiles with the
frontend's timing warnings (`-Xfrontend -warn-long-expression-type-checking=2000 -Xfrontend -warn-long-function-bodies=6000`,
ms of the frontend's CPU time) and fails on every expression or function body over them, with its file, line and time:
`run.sh` type-checks every module of the Linux package again after its build (SwiftPM's own commands with `-typecheck`, so
every file on every run; about 1.5 minutes on 4 cores; `LINUX_CHECK_TYPECHECK_TIME=0` skips it for a quick filtered run, never
before a Mac round), and `app-typecheck/` adds the flags to its full-body steps (App, Widget, UITests, the Mac-only packages and
test targets) and lists the offenders at the end of `run-all.sh`. The limits were measured on the 4-core cloud container with
Swift 6.2.4: the rejected expression 10.7 s (its function 10.75 s); the slowest the Mac had compiled 2.9–3.8 s for an
expression and 5.2 s for a function (five places in test code, rewritten the same day; the function's time was a `for` loop's
untyped literal, which counts toward its function only); the slowest left 1.2–1.5 s for an expression and 4.7 s for a function
body (EngineReplayLab's `menstrualRecordsGrid`, no expression in it over 0.45 s). A reported line is fixed by breaking it into
explicitly typed steps (`CLAUDE.md`), with no change in behaviour. The guard cannot see what only the Mac's SDK makes slow (its
overloads), and a machine or toolchain change moves every time: measure again with low limits (the script's docstring) before
moving them.

## 8. Tests

- One test target per library (Swift Testing). `swift test --no-parallel` is required: the suites that build a `ModelContainer` are
  stable only when they run serially.
- **Slow tests**: tests whose scale is the point (Monte Carlo, convergence over many seeds, long sequences) run a reduced version by
  default; the full version is tagged `.slowGate` and runs only with `DV_SLOW_TESTS=1`.
- **Source guards** (`Tests/VitalsCoreTests`, `Tests/InsightsTests`): the string catalog's semantic keys with both languages
  complete, no Chinese in UI literals, no hard-coded font sizes, Insights reads no clock and uses no random source, no third-party
  dependencies, the privacy manifest's "no tracking, no collection", the bundled fonts, the mark catalog and the color tokens
  (`NotebookFontTests`, `NotebookMarkCatalogTests`, `NotebookColorTests` checks the token table, the colorsets and the contrast,
  `NotebookTextStyleTests` checks the text styles' scaling; the generated marks and colors are also checked byte for byte by
  `tools/notebook-icons/build.py --check`). Since research BG-1 (1 November 2026)
  `SignpostGuardTests` keeps `os` and signposts out of the pure packages and every `OSSignposter` in its subsystem's one file
  (`AppCoreSignposts`, `IngestionSignposts`, `HealthKitSignposts`, `StorageSignposts`, `WidgetSignposts`: subsystem
  `com.longroad.app`, categories `pipeline`, `healthkit`, `engine`, `store`, `widget`).
- **Golden values**: the expected values of the experiment analysis and of the Joseph update are generated by reference
  implementations in `tools/*.py`; the tests name their source.
- **UI tests** (`UITests/`): the app starts with `-DVUITest <scenario>` into a DEBUG-only composition (a temporary store, stub data
  sources, scripted purchases) and finds elements only by `AccessibilityID`; there is also a screenshot tour and an accessibility
  audit (the audit's rules are in the type comment of `AccessibilityAuditTests`).

## 9. When you extend, follow these steps

- **Add a HealthKit read item**: add a case to `HealthReadItem` (audience, purpose text in both languages) → read and mapping tests
  → specification section 4 → keep the two copies of the privacy policy in sync word for word (`PrivacyPolicyContent` and
  `docs/privacy-policy.md`) → add an item to the on-device checklist.
- **Add an engine feature or change a threshold**: read specification section 15 first; anything that can trigger a push is first
  preregistered in the format of the phase 7 plan's section 6.2, then replayed; append to `FeatureKey` at the end; bump the
  ModelEngine version; update the fingerprints.
- **Add a screen**: the view model goes into AppPresentation and reads and writes through port protocols, which the composition
  root (`App/AppEnvironment.swift`) conforms to in `App/Ports/`; strings use semantic keys through `tools/strings.py add` (English
  sentences start with a capital); the look uses only the Field Notebook's tokens, text styles and components (`Shared/Notebook`,
  `App/Notebook`), with no hard-coded colors or font sizes; give it `AccessibilityID`s, a stop on the tour and audit cases (audit
  dark mode separately).
- **Add a background task or a notification**: scheduling lives only in the app target's adapters; AppCore only makes decisions.
  The daily action is never pushed.
- **Add or rename a name the phone keeps data under** (a defaults key, an event kind, a feature key, a file, a Keychain item, a
  widget kind, a notification prefix): add it to `StoredNameGuardTests` in the same commit; a rename moves the old value in a
  migration first (section 5, "Stored names").
- **Add a package**: write the reason beside the dependency in `Package.swift`; add a pure-logic package to
  `tools/linux-check/Package.swift.linux` too; decide explicitly in `project.yml` whether it enters the widget's link set.
