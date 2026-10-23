# LP5: Quality and Freshness, End-to-End Audit

Date: 22 October 2026. Base: `77d408c` (Field Notebook branch with the 14 October research handoff).
Scope: handoff item [LP5](../plans/2026-10-14-state-energy-research-handoff.md#lp5-verify-quality-and-freshness-end-to-end).

This is an integration verification. Longroad already has explicit data-quality and degradation rules; this audit traces
each scenario through the real code path and records evidence. A cell says **gap** only where the code shows a concrete
path by which an unavailable or old value can be presented as fresh, or a valid axis is erased by an unrelated one.
Line numbers are against `77d408c`.

## Verdict legend

- **handled**: the rule exists on this stage and is covered by a test (named) or by a direct code path quoted.
- **gap Gn**: see the gap list below for the evidence and the minimal proposed fix.
- **n/a**: the scenario does not reach this stage.
- **needs device**: correct by construction in code, but the behaviour depends on HealthKit / WHOOP / WidgetKit timing that
  only a device round can confirm.

## Pipeline stages

| Stage | Main code |
|---|---|
| S1 Ingestion | `Sources/Ingestion/Settlement/SettlementCoordinator.swift`, `Sources/Ingestion/AppleNight/AppleNightAssembler.swift`, `Sources/Ingestion/Engine/HardwareChanges.swift`, `Sources/VitalsCore/NightSourceTimeline.swift`, `Sources/HealthKitSource/` |
| S2 Engines | `Sources/ModelEngine` (`Runner/Degradation.swift`, `Baseline/SWCBand.swift`), `Sources/AgeEngine`, `Sources/Insights` (`Readiness/HazeResolver.swift`, `Report/ReportStickiness.swift`), `Sources/SceneEngine/SceneComposer.swift` |
| S3 Snapshot | `Sources/AppCore/Scene/SceneInputsBuilder.swift` (freshness rewrite), `Sources/AppCore/Scene/SceneService.swift` (`writeSnapshot`), `Sources/SceneEngine/SceneSnapshot.swift` |
| S4a App render | `Sources/AppPresentation/Scene/SceneScreenModel.swift`, `Sources/AppCore/Scene/SceneScreenFrame.swift`, `Sources/AppPresentation/Home/HomeReadoutsModel.swift`, `Sources/AppPresentation/Readouts/*`, `App/Home/*` |
| S4b Widget / Live Activity | `Sources/WidgetCore/SceneWidgetLoader.swift`, `Sources/WidgetCore/SceneWidgetPlanner.swift`, `Sources/AppCore/Focus/FocusSessionService.swift` (`upcomingWeather`), `Widget/` |

## Scenario x stage table

| Scenario | S1 Ingestion | S2 Engines | S3 Snapshot | S4a App (picture + Home readouts) | S4b Widget / Live Activity |
|---|---|---|---|---|---|
| **No watch wear** (Apple Watch not worn yesterday / no watch source) | handled: `watchWornYesterday` = heart buckets >= 120 (`SettlementCoordinator.swift:750`, R-16-1); a locked device writes no settlement instead of recording "not worn" (`SettlementCoordinator.swift:136`, `:732`) | handled: haze `watchWearLow` / `appleDataUnavailable` are *partial* (slope still assessed; `HazeReason.swift`, `HazeMappingTests`); `DataQualityAssessor` marks the day partial | handled: `SceneComposer.swift:53` sketches the figure at u = 0, no projection; slope, sky and body untouched (new `QualityAxisIndependenceTests.lowWearSketchesOnlyFigure`) | picture handled; Home "Today's road" **gap G2** (0 % shown as a reading when steps exist) | handled: widget renders the same `SceneParameters` (`SceneWidgetPlanner.swift:41-80`) |
| **Missing sleep** (no main sleep for last night) | handled: unsettled / `.noData`; settlement requires a paired main sleep (`SettlementCoordinator.swift:720`) | handled: haze `noSleepRecord` (full); the forecast may still run on the first-heart-rate or 06:00 wake fallback (`SceneService.firstHeartRateOrFallback`), but the composer blanks the sky whenever `hasSleepRecord` is false | handled: `SceneComposer.swift:36` dashes slope, blanks sky, sleep term rested; `pendingNewerCycle(hasSleepRecord:)` keeps the sky only when this morning's sleep is in (`SceneInputsBuilder.swift:103-115`) | handled: `WeatherReadout.swift:75` waits on `emptySky`; `SlopeReadout.wait` returns `.lastNight` (`SlopeReadout.swift:89-98`); road context `sleepNotIn` (`RoadReadout.swift`) | handled: same parameters; Live Activity carries no transitions when the sky is blank (`FocusSessionService.swift:451-459`) |
| **Missing sensors** (HRV absent; SDNN-only watch; RR / skin temperature absent) | handled: SDNN only filled when the watch never wrote RMSSD (`FeatureRow.swift:243`, `AppleNightAssembler`) | handled: `swcHRV = lnRMSSD ?? lnSDNN`, SDNN floor 0.20 (`SWCBand.swift:87`, `SDNNSlopeEngineTests`); missing night keys degrade (`Degradation.swift`, `EngineParameters+Runner.swift:41`); regressors marginalized (`regressors.marginalized`); red gate withheld without RR / skin temp (`cusum.secondaryGateUnassessable`) | n/a (snapshot carries tiers, not sensor values) | handled: detail page labels SDNN (`App/Home/Detail/SlopeDetailPage.swift:71`, from `SlopeReadout.latestMeasure`); Home row shows a neutral "ms" value without naming the measure (`App/Home/HomeEntries.swift:174`); greyed age factors shown as "not counted" (`BodyAgeFigures.swift:128`) | n/a (no sensor values on the widget) |
| **Late-arriving records** (WHOOP scores after 14:00, rescoring, late watch sync, imported naps) | handled: provisional settlement then `.corrected` / `rescored` (`SettlementCoordinator.correctionOutcome`); late watch sync re-aggregated in the quiet period without requests | handled: shown daily decision is sticky (R-P7-3, `ReportStickiness.resolve`, `ReportStickinessTests`); engine replays from the checkpoint | handled for the daily axis (snapshot rewritten on each refresh; `.pendingNewerCycle` while a newer cycle awaits a score). **gap G5** for the forecast axis: the weather timeline is recomputed from all sleeps on every refresh, so a nap imported later changes the timeline of an already-issued forecast (owned by LP1 / LP3) | handled: readouts read the same drawn snapshot (`HomeReadoutsModel.swift:123-140`) | handled for display; issued forecast not persisted (G5) |
| **Night-source change** (WHOOP <-> Apple Watch) | handled: `NightSourceTimeline` keeps each segment's own source and adds the switch as a hardware change (`NightSourceTimeline.swift:133`, `HardwareChanges.swift`, `NightSourceTimelineTests`) | handled: hardware-change floor resets the SWC band and baselines (`SWCBand.swift:37`, `HardwareChangeEngineTests.swcBandRebuildsFromChange`; WHOOP rMSSD -> SDNN-only switch never mixes measures, new `SDNNSourceSwitchTests`); report adds `deviceChanged` data note (`DataNoteKind.swift`) | handled (snapshot carries no source identity; the Apple-night subtitle comes from the cycle ID, `SceneService.writeSnapshot`) | handled with a note: data-source rows follow the *current* source only (`DataSourceRows.rows`, `HomeReadoutsModel.dataSources`); a 28-night chart spanning the switch is annotated by the `deviceChanged` note rather than by per-night source rows (**minor gap G4**) | n/a |
| **Timezone change** (travel, DST) | handled: each sleep keeps its own offset (`SleepRecord.timezoneOffset`); habitual clocks use per-night offsets (`SceneInputsBuilder.sleepClock`); TRAVEL / CLOCK_SHIFT labels | handled: TRAVEL excludes nights from the band and is not assessed (haze `travelNotAssessed`); circadian phase transition (`CircadianTravel.current`, `CircadianTravelTests`) | handled: forecast `timezoneOffset` from the refresh instant; evening entry on the wall-clock 20:00 (`SceneInputsBuilder.eveningEntry`) | handled: Home "today" in the injected time zone (`HomeReadoutsModel.today`); sleep window uses the night's own offset (`HomeReadoutsModel.sleepWindow`, DST tests in `HomeReadoutsModelTests`) | handled: horizon is the next local 04:00 in the widget's calendar (`SceneWidgetPlanner.horizon`); **needs device** for the WidgetKit reload after a zone change |
| **Stale snapshot / settlement** (WHOOP disconnected, app not opened, refresh failed) | handled: no settlement written when the data is not there | handled: haze `stale` (full) | handled: settlement older than 36 h -> `.stale` (`SceneInputsBuilder.swift:106`, `AppCoreConstants.Scene.settlementStaleAfter`): slope dashed, sky blank, chronic body and age line kept (`QualityAxisIndependenceTests.staleSettlementKeepsChronicBody`) | **gap G1**: the app screen and Home readouts draw the latest snapshot with no expiry; until the foreground refresh writes a new one (or when it is refused / fails) yesterday's slope, weather and "Last night" report are shown as current | handled: widget expires the snapshot at the next local 04:00 and shows the stale placeholder (`SceneWidgetPlanner.swift:41-42`, `SceneWidgetPlannerTests`); Live Activity only carries transitions in `(now, now + 3 h]`, so an old timeline yields nothing (`FocusSessionService.swift:458`, `QualityAxisIndependenceTests.oldTimelineHasNoFutureTransitions`) |
| **Current energy missing / expired** (axis independence) | n/a: check-ins are not a scene input yet | n/a: spirit still follows `effectiveStatusTier` (LP4 decouples it) | handled for chronic info: a missing daily input never touches body shape / age line (`QualityAxisIndependenceTests`) | handled: body age reads the latest weekly update even when today's report is withheld (`HomeReadoutsModel.bodyAge`, `:168`) | handled (same parameters) |

## Gaps and minimal proposed fixes

### G1: the app screen does not expire an old snapshot (S4a)

Evidence:

- The widget treats a snapshot as valid until the next local 04:00 after `generatedAt` and then shows the stale placeholder
  (`Sources/WidgetCore/SceneWidgetPlanner.swift:28-43`, spec 10.6 "never present old values as today's").
- The app draws `SceneScreenModel.snapshot` whenever the entitlement admits it (`Sources/AppPresentation/Scene/SceneScreenModel.swift:146-160`
  -> `SceneScreenFrame.parameters(snapshot:at:)`), with no age check. Home readouts read the same drawn snapshot:
  `HomeReadoutsModel.pictureIsCurrent` (`Sources/AppPresentation/Home/HomeReadoutsModel.swift:123`) treats a non-dashed old
  snapshot as current, so `TodayReport.pick` (`Sources/AppPresentation/Readouts/TodayReport.swift:29-31`) returns the report that
  woke *yesterday*, and `WeatherReadout.make` keeps the last weather of yesterday's timeline ("... for the rest of the day";
  pinned by `QualityAxisIndependenceTests.oldTimelineHasNoFutureTransitions`).
- A new snapshot is only written after settlement on the foreground trigger (`Sources/AppCore/Pipeline/TriggerHub.swift:175-183`,
  `:316-321`). Until the WHOOP fetch and settlement finish, and whenever the pipeline gate refuses (maintenance) or the scene
  refresh throws (`TriggerHub.swift:432-447`), the app shows yesterday's picture and readouts.

Minimal fix (Mac-only; not implemented here because it needs the UI-test fixtures checked on the Mac): move the horizon rule
into SceneEngine (a pure `SceneSnapshot.validUntil(calendar:)` with `horizonHour = 4`, used by `SceneWidgetPlanner.horizon`
and by the app), and make `SceneScreenModel.drawnSnapshot` / `parameters(at:)` treat an expired snapshot as "no current
picture": draw `SceneScreenFrame.noDataParameters` while keeping `hasSettledSnapshot` true (so the chrome is not first run and
the slope readout says `.lastNight`). Tests: `SceneScreenModelTests` (expired snapshot -> `drawnSnapshot == nil`, readouts
wait), and `SceneWidgetPlannerTests` unchanged. Check `App/Debug/UITest/UITestFixtures.swift` snapshot dates before landing.

### G2: Home "Today's road" shows 0 % as a reading when the figure is a placeholder (S4a)

Evidence: with low watch wear yesterday (or Health data unreadable), `SceneComposer` forces `position = 0` and sketches the
figure (`Sources/SceneEngine/SceneComposer.swift:53-61`; pinned by `QualityAxisIndependenceTests.lowWearSketchesOnlyFigure`),
but today's steps can still be read. `RoadReadout.make` only waits when *both* steps are missing and the position is 0
(`Sources/AppPresentation/Readouts/RoadReadout.swift:50`), so it renders "0% of today's road" with today's step count, while
its own documentation says the forced u = 0 "is not data".

Minimal fix: let the readout know the position is a placeholder. Smallest exact signal without an engine output change:
`figureSketch` without `lockedBody` only arises from the position branch (calibration always sets both, opt-out sets only
`lockedBody`), so `RoadReadout.make` can return a reading with `percent = nil` (steps only) in that case. The ambiguous
combination (calibrating *and* low wear) needs an explicit flag; adding a `SketchFlags` bit would change SceneEngine output
and needs a version bump and fingerprint update, so it belongs with LP4's scene-contract changes. Test: a `RoadReadoutTests`
case in `Tests/AppPresentationTests` (probe-buildable on Linux).

### G3: the wear gate under a stale settlement uses an old day (S3, minor)

Evidence: `SceneInputsBuilder.facts(settlement:freshness:…)` rewrites scored / provisional / sleep for `.stale`, but keeps
`watchWornYesterday` from the old settlement (`Sources/AppCore/Scene/SceneInputsBuilder.swift:35-45`, `:81-91`). After 36 h
without a settlement, the figure is gated by the wear of a day that is no longer "yesterday". The figure position itself
still comes from today's live steps, so the effect is limited to sketching (or not sketching) the figure.

Minimal fix: for `.stale`, set `watchWornYesterday` from the live intraday read (steps present) rather than the old row, or
leave it `true` as the unsettled path does (`SceneInputsBuilder.unsettledFacts`). AppCore test in `SceneServiceTests`.
Behaviour change, so documented rather than implemented.

### G4: data-source rows name only the current night source (S4a, minor)

Evidence: `DataSourceRows.rows(for:nightSource:)` uses the current `nightSource`; the slope page's 28-night chart can span a
WHOOP -> Apple Watch switch. Device change is announced through `DataNoteKind.deviceChanged`, and the band restarts at the
switch, so nothing old is presented as fresh; only the attribution of the earlier nights is implicit.

Proposed: when the chart window contains a source change, list both sources (the series already carries `deviceEpoch`).
Copy change; needs `tools/strings.py` keys and owner wording. Documented only.

### G5: issued forecasts are recomputed (S3, owned by LP1 / LP3)

Evidence: `SceneService.loadContext` recomputes `WeatherForecaster.timeline` from every sleep in the store on each refresh
(`Sources/AppCore/Scene/SceneService.swift:408-425`); nothing records what was shown before a late nap import. The display
is correct for "now", but a later evaluation cannot score the forecast that was actually issued. This is LP3's persisted
issued-forecast record and LP1's availability-time rule; no separate LP5 change.

## Tests added in this lane

- `Tests/SceneEngineTests/QualityAxisIndependenceTests.swift` (Linux): stale settlement keeps body shape, age line and
  opacity while dashing slope and blanking sky; pending score withholds only the slope; low wear and missing steps sketch
  only the figure; calibration locks only the body; travel withholds only the slope; an old timeline has no future
  transitions inside the Live Activity window and the builder itself does not expire it (the G1 premise).
- `Tests/ModelEngineTests/SDNNSourceSwitchTests.swift` (Linux): a WHOOP (ln rMSSD) -> SDNN-only Apple Watch switch marked as
  a hardware change never mixes the two measures: the 7-night mean is unavailable until five SDNN nights and then reads SDNN
  only; the slope is not assessed until the band is rebuilt from 14 SDNN nights with the 0.20 SDNN floor; no post-switch
  night reads "below" the old rMSSD band.

Existing coverage relied on (not duplicated): `SketchStateTests` (sketch table), `HazeMappingTests`, `SDNNSlopeEngineTests`,
`HardwareChangeEngineTests`, `NightSourceTimelineTests`, `ReportStickinessTests`, `CircadianTravelTests`,
`SceneWidgetPlannerTests` (horizon and stale placeholder), `ReportSceneConsistencyTests` / `InsightsHazeParityTests` (AppCore,
haze <-> sketch parity), `HomeReadoutsModelTests` (DST sleep window).

## What remains for a device round

- Foreground on the morning after a day without opening the app: confirm how long yesterday's picture is visible before the
  refresh lands (G1 severity), with WHOOP and Apple-only night sources.
- Widget after a time-zone change: the stale placeholder appears at the new zone's 04:00 and the app's next refresh reloads it.
- Apple Watch off the wrist for a day while the iPhone counts steps: confirm G2's "0 %" appears on Home.
