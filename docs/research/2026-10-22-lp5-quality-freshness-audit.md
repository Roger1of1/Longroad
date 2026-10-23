# LP5: Quality and Freshness, End-to-End Audit

Date: 22 October 2026, corrected after review on 23 October 2026. Base: `77d408c` (Field Notebook branch with the 14 October
research handoff). Scope: handoff item [LP5](../plans/2026-10-14-state-energy-research-handoff.md#lp5-verify-quality-and-freshness-end-to-end).

This is an integration verification. Longroad already has explicit data-quality and degradation rules; this audit traces
each scenario through the real code path and records evidence. A cell says **gap** only where the code shows a concrete
path by which an unavailable or old value can be presented as fresh, or a valid axis is erased by an unrelated one.
Line numbers are against `77d408c`.

This audit ran on the `77d408c` baseline, in parallel with LP1-LP4. The handoff asks for LP5 against the resulting
integration (handoff lines 50 and 155); see [Re-verification after LP1 / LP3 / LP4](#re-verification-after-lp1--lp3--lp4).

## Verdict legend

- **handled**: the rule exists on this stage and is covered by a test (named) or by a direct code path quoted.
- **gap Gn**: see the gap list below for the evidence and the minimal proposed fix.
- **n/a**: the scenario does not reach this stage.
- **needs device**: correct by construction in code, but the behaviour depends on HealthKit / WHOOP / WidgetKit timing that
  only a device round can confirm.

## Pipeline stages

| Stage | Main code |
|---|---|
| S1 Ingestion | `Sources/WhoopClient/` (`WhoopSession`, `WhoopError`), `Sources/Ingestion/Whoop/WhoopAPIAdapter.swift`, `Sources/Ingestion/Settlement/SettlementCoordinator.swift`, `Sources/Ingestion/AppleNight/AppleNightAssembler.swift`, `Sources/Ingestion/Engine/HardwareChanges.swift`, `Sources/VitalsCore/NightSourceTimeline.swift`, `Sources/HealthKitSource/` |
| S2 Engines | `Sources/ModelEngine` (`Runner/Degradation.swift`, `Baseline/SWCBand.swift`), `Sources/AgeEngine`, `Sources/Insights` (`Readiness/HazeResolver.swift`, `Report/ReportStickiness.swift`, `Series/MetricSeriesBuilder.swift`), `Sources/SceneEngine/SceneComposer.swift` |
| S3 Snapshot | `Sources/AppCore/Scene/SceneInputsBuilder.swift` (freshness rewrite), `Sources/AppCore/Scene/SceneService.swift` (`writeSnapshot`), `Sources/SceneEngine/SceneSnapshot.swift`; the App Group store the widget reads (`Sources/WidgetCore/SceneWidgetStoreGate.swift`, `Sources/WidgetCore/SceneWidgetLoader.swift`) |
| S4a App render | `Sources/AppPresentation/Scene/SceneScreenModel.swift`, `Sources/AppCore/Scene/SceneScreenFrame.swift`, `Sources/SceneEngine/SceneTimelineBuilder.swift`, `Sources/SceneRendering/SceneVocabulary.swift`, `Sources/AppPresentation/Home/HomeReadoutsModel.swift`, `Sources/AppPresentation/Readouts/*`, `App/Home/*` |
| S4b Widget / Live Activity | `Widget/WidgetStoreAccess.swift` (App Group container), `Sources/WidgetCore/SceneWidgetLoader.swift`, `Sources/WidgetCore/SceneWidgetPlanner.swift`, `Sources/AppCore/Focus/FocusSessionService.swift` (`upcomingWeather`), `Widget/` |

## Scenario x stage table

| Scenario | S1 Ingestion | S2 Engines | S3 Snapshot | S4a App (picture + Home readouts) | S4b Widget / Live Activity |
|---|---|---|---|---|---|
| **No watch wear** (Apple Watch not worn yesterday / no watch source) | handled: `watchWornYesterday` = heart buckets >= 120 (`SettlementCoordinator.swift:750`, R-16-1); a locked device writes no settlement instead of recording "not worn" (`SettlementCoordinator.swift:136`, `:732`) | handled: haze `watchWearLow` / `appleDataUnavailable` are *partial* (slope still assessed; `HazeReason.swift:18-20`, `:30`, `HazeMappingTests`); `DataQualityAssessor.assess` marks the day partial (`Sources/Ingestion/Reports/DataQualityAssessor.swift:25-28`, called at `SettlementCoordinator.swift:736`; `SettlementCoordinatorTests` "Apple Watch wear below 120 buckets -> partial") | handled when the freshness is `.current`: `SceneComposer.swift:53-60` sketches the figure at u = 0, no projection; slope, sky and body untouched (new `QualityAxisIndependenceTests.lowWearSketchesOnlyFigure`). **Gap G3** under `.pendingNewerCycle` / `.stale`: the wear flag is carried over from the previous settlement | picture handled; Home "Today's road" **gap G2** (0 % shown as a reading when steps exist) | handled: widget renders the same `SceneParameters` (`SceneWidgetPlanner.swift:41-84`) |
| **Missing sleep** (no main sleep for last night) | handled: unsettled / `.noData`; settlement requires a paired main sleep (`SettlementCoordinator.swift:720`) | handled: haze `noSleepRecord` (full); the forecast may still run on the first-heart-rate or 06:00 wake fallback (`SceneService.firstHeartRateOrFallback`), but the composer blanks the sky whenever `hasSleepRecord` is false | handled when a newer cycle is stored: `SceneComposer.swift:36` dashes slope, blanks sky, sleep term rested; `pendingNewerCycle(hasSleepRecord:)` keeps the sky only when this morning's sleep is in (`SceneInputsBuilder.swift:103-115`). **Gap G9** when the night opened no cycle (unrecorded WHOOP night, Apple night without a main sleep) or the fetch has not landed or failed: below 36 h the old settlement stays `.current` and every refresh redraws it as today's | handled once the picture is dashed: `WeatherReadout.swift:75` waits on `emptySky`; `SlopeReadout.wait` returns `.lastNight` (`SlopeReadout.swift:89-98`); road context `sleepNotIn` (`RoadReadout.swift:57`). **Gap G9** in the no-newer-cycle case: `TodayReport.pick` serves yesterday's report as "Last night" | same parameters, so the same **gap G9** (each refresh re-dates the snapshot and moves the widget horizon); Live Activity carries no transitions when the sky is blank (`FocusSessionService.swift:451-459`) |
| **Missing sensors** (HRV absent; SDNN-only watch; RR / skin temperature absent) | handled: SDNN is filled only for a scored night of a watch that never wrote RMSSD, with enough SDNN samples (`AppleNightAssembler.swift:32`, `:63-65`; `AppleNightAssemblerTests` SDNN-only-watch case); read into the row as ln SDNN at `ModelEngine/Inputs/FeatureRow.swift:243` | handled: `swcHRV = lnRMSSD ?? lnSDNN`, SDNN floor 0.20 (`SWCBand.swift:87`, `SDNNSlopeEngineTests`); missing night keys degrade (`Degradation.swift:5-7`, `EngineParameters+Runner.swift:41`); regressors marginalized (`regressors.marginalized`, `Degradation.swift:19-20`); red gate withheld without RR / skin temp (`cusum.secondaryGateUnassessable`, `Degradation.swift:31-32`) | n/a (snapshot carries tiers, not sensor values) | hero figure handled: the detail page's 7-night figure labels SDNN (`App/Home/Detail/SlopeDetailPage.swift:55`, `:71`, from `SlopeReadout.latestMeasure`); the 28-night chart names no measure: **gap G10**. Home row shows a neutral "ms" value without naming the measure (`App/Home/HomeEntries.swift:174`); greyed age factors shown as "not counted" (`BodyAgeFigures.swift:128`) | n/a (no sensor values on the widget) |
| **Late-arriving records** (WHOOP scores after 14:00, rescoring, late watch sync, imported naps) | handled: provisional settlement then `.corrected` / `rescored` (`SettlementCoordinator.correctionOutcome`); a WHOOP page that succeeds but is empty writes nothing (`SettlementCoordinator.swift:361-366`). Late watch sync: re-aggregated and the engine replays (`SettlementCoordinator.swift:464-473`; quiet period without requests, `refreshPreviousDaytimeLocally`, `:1034-1048`, called from `:384`, `:1015`). **Gap G8**: on an already-settled cycle the settlement's wear facts and the report's coverage / haze are never re-derived | handled: shown daily decision is sticky (R-P7-3, `ReportStickiness.resolve`, `ReportStickinessTests`); engine replays from the checkpoint (`SettlementCoordinator.swift:1044`, `forceReplay: true, earliestChange: previous.start`; checkpoint resume `EngineService.swift:66-77`) | handled for the daily axis (snapshot rewritten on each refresh; `.pendingNewerCycle` while a newer cycle awaits a score). **gap G5** for the forecast axis: the weather timeline is recomputed from all sleeps on every refresh, so a nap imported later changes the timeline of an already-issued forecast (owned by LP1 / LP3); closed for evaluation on the integration branch by LP3's immutable issued-forecast record (see G5) | handled: readouts read the same drawn snapshot (`HomeReadoutsModel.swift:123-140`) | handled for display; the issued forecast is persisted by LP3's immutable record on the integration branch (G5 closed for evaluation, Mac round pending) |
| **Night-source change** (WHOOP <-> Apple Watch) | handled: `NightSourceTimeline` keeps each segment's own source and adds the switch as a hardware change (`NightSourceTimeline.swift:133`, `HardwareChanges.swift`, `NightSourceTimelineTests`) | handled in the engine: hardware-change floor resets the SWC band and baselines (`SWCBand.swift:37`, `HardwareChangeEngineTests.swcBandRebuildsFromChange`); the engine never mixes WHOOP rMSSD and SDNN-only nights (new `SDNNSourceSwitchTests`); report adds `deviceChanged` data note (`DataNoteKind.swift`). **Gap G7, fixed in this lane**: the chart series' 7-night line (`MetricSeriesBuilder.rollingValue`) did not apply the floor and averaged the two measures | handled (snapshot carries no source identity; the Apple-night subtitle comes from the cycle ID, `SceneService.writeSnapshot`) | slope chart: **gap G7** (fixed in this lane: the series' 7-night line stops at the switch and keeps one measure, `MetricSeriesTests.rollingStopsAtSourceSwitch`; the App chart draws it in separate runs instead of joining across the gap, `SlopeReadout.lineRuns`, `SlopeReadoutTests.lineRunsBreakAtGaps`); per-night dots mix ln rMSSD and SDNN across the switch with no marker: **gap G10**. Data-source rows follow the *current* source only (`DataSourceRows.rows`, `HomeReadoutsModel.dataSources`) and series points carry the current source (`MetricSeriesBuilder.swift:32`): **minor gap G4** | n/a |
| **Timezone change** (travel, DST) | handled: each sleep keeps its own offset (`SleepRecord.timezoneOffset`); habitual clocks use per-night offsets (`SceneInputsBuilder.sleepClock`); TRAVEL / CLOCK_SHIFT labels (`VitalsCore/ContextLabeler.swift:82`, `:86`) | handled: TRAVEL excludes nights from the band (`SWCBand.swift:187`, `EngineParameters+Baseline.swift:14`) and is not assessed (haze `travelNotAssessed`, full: `HazeReason.swift:12`, `:29`); circadian phase transition (`CircadianTravel.current`, `CircadianTravelTests`) | handled: forecast `timezoneOffset` from the refresh instant; evening entry on the wall-clock 20:00 (`SceneInputsBuilder.eveningEntry`) | handled: Home "today" in the injected time zone (`HomeReadoutsModel.today`); sleep window uses the night's own offset (`HomeReadoutsModel.sleepWindow`, DST tests in `HomeReadoutsModelTests`) | handled: horizon is the next local 04:00 in the widget's calendar (`SceneWidgetPlanner.horizon`); **needs device** for the WidgetKit reload after a zone change |
| **Stale snapshot / settlement** (WHOOP disconnected, app not opened, refresh failed) | handled: a WHOOP disconnect (`WhoopError.missingCredentials`) or refused token refresh (`.needsReauthorization`, `WhoopClient/WhoopError.swift:5`, `:14`) is mapped by `WhoopAPIAdapter.swift:52-70` to `WhoopReadError.notConnected` / `.needsReauthorization`; offline, 4xx and 5xx map to `.transient` / `.rejected` / `.serverError`. `SettlementCoordinator.swift:260-284` then returns `.noData` / `.needsReauthorization` and writes no settlement (the reauth flag is recorded: `SettlementAgeAndCatchUpTests.reauthorizationFlagFlipsOnce`); a locked device writes none either (`:278-280`, `:732`) | handled: haze `stale` (full; `HazeReason.swift:24`, `:29`; set at `HazeResolver.swift:48`) | handled: settlement older than 36 h -> `.stale` (`SceneInputsBuilder.swift:106`, `AppCoreConstants.Scene.settlementStaleAfter`): slope dashed, sky blank (rewrite at `SceneInputsBuilder.swift:35-38`, `:81-84`; `SceneServiceTests.freshnessRewritesFacts`, `ReportSceneConsistencyTests.freshnessOverridesOnTopOfReport` / `noReportFallsBackToSettlement`); chronic body and age line kept (the rewrite: new `ReportSceneConsistencyTests.staleRewriteKeepsChronicFacts`, AppCore, Mac; the composer: `QualityAxisIndependenceTests.staleSettlementKeepsChronicBody`, facts built by hand). `.stale` is reached only after 36 h: below that, without a newer cycle, the old settlement stays `.current` (**gap G9**) | **gap G1**: the app screen and Home readouts draw the latest snapshot with no expiry; until the first refresh after waking writes a new one (or when it is refused / fails) yesterday's slope, weather and "Last night" report are shown as current. **Gap G9**: once a refresh lands, a settlement younger than 36 h with no newer cycle is redrawn as current | App Group read path handled (`SceneWidgetLoader.swift:58-98`, `SceneWidgetLoaderTests`): store marker missing -> `.noScene`; marker mismatch, or `needsMigrationByApp` on open -> `.needsAppUpdate`; any other open or read failure -> `.unavailable` with a 30-minute retry; no snapshot row -> `.noScene` (or the sketch with the session pose); a payload `SceneSnapshotCodec.decode` cannot read -> `.needsAppUpdate`. None of these draws an old or undecodable snapshot. Expiry: the 04:00 placeholder holds only until the next refresh; below 36 h a refresh redraws the old settlement as current and moves the horizon (**gap G9**). Below the 48-entry cap the timeline ends with a stale placeholder anchored at the next local 04:00 (`SceneWidgetPlanner.swift:82-84`), and a timeline planned after that time is the stale placeholder alone (`:41-42`; `SceneWidgetPlannerTests`). If the expansion reaches `SceneConstants.Scene.Timeline.maxEntries` (48) no anchor is appended (`cappedExpansionHasNoAnchor`) and expiry rests on WidgetKit honouring the `.atEnd` reload; production inputs are not expected to reach the cap. Live Activity: only transitions in `(now, now + 3 h]` (code path `Sources/AppCore/Focus/FocusSessionService.swift:451-459`, Mac; pinned through the service by `FocusSessionServiceTests.liveActivityCarriesUpcomingWeather`) |
| **Body-age calibration** (cold start, at least 3 weeks; chronic axis) | handled: the unsettled first run sets `isAgeCalibrating = true` (`SceneInputsBuilder.unsettledFacts`, `SceneInputsBuilder.swift:130`); afterwards the settlement's `ageIsCalibrating` (`:46`) or the report's `bodyAgeCalibrating` reason (`:92`) | handled: haze `bodyAgeCalibrating` is partial (`HazeReason.swift:22`, `:30`; set at `HazeResolver.swift:47`) | handled: `SceneComposer.swift:65-66` adds `figureSketch` and `lockedBody`; the composed position and projection stay real (`SceneComposer.swift:53-55`; `QualityAxisIndependenceTests.calibrationLocksBodyAndSketchesFigure`) | **gap G6**: consumers read `figureSketch` as "position is a placeholder": focus walking-segment Δu is frozen (`SceneTimelineBuilder.swift:95-97`) and VoiceOver leaves out the position word (`SceneVocabulary.swift:42-50`), while `RoadReadout` shows the real percent | **gap G6** for the widget (same `SceneTimelineBuilder` entries, `SceneWidgetPlanner.swift:48`, `:67`); n/a for the Live Activity (`FocusActivityPresentation` carries no position) |
| **Current energy missing / expired** (axis independence) | n/a: check-ins are not a scene input yet | n/a: spirit still follows `effectiveStatusTier` (LP4 decouples it) | n/a until LP4 (no current-energy input). Proxy checked: a missing daily input never touches body shape / age line (`QualityAxisIndependenceTests`) | n/a until LP4. Proxy: body age reads the latest weekly update even when today's report is withheld (`HomeReadoutsModel.bodyAge`, `:168`) | n/a until LP4 |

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
  pinned by `QualityAxisIndependenceTests.oldTimelineIsNotExpiredByBuilder`).
- On the foreground trigger the new snapshot follows the settle step (`Sources/AppCore/Pipeline/TriggerHub.swift:175-183`,
  `:316-321`), which refreshes the scene whatever the settle result (`refreshPosition` when there is no new settlement). Other
  refreshes rewrite it too, each with `generatedAt = now` (`Sources/AppCore/Scene/SceneService.swift:578`), whether or not the
  settlement is new: hourly HealthKit step and heart-rate observer deliveries (`TriggerHub.swift:218-219`), unlock, background
  refresh, focus sessions, exercise end and the age-line tap. So G1 is limited to the window before the first refresh after
  waking (including while the foreground settle step is in flight), and to refreshes the pipeline gate refuses (maintenance) or
  that throw (`TriggerHub.swift:370-386`, `:432-447`); in that window the app shows yesterday's picture and readouts. An expiry
  keyed on `generatedAt` therefore does not catch old facts once a refresh has run (see G9).

Minimal fix (Mac-only; not implemented here because it needs the UI-test fixtures checked on the Mac): move the horizon rule
into SceneEngine (a pure `SceneSnapshot.validUntil(calendar:)` with `horizonHour = 4`, used by `SceneWidgetPlanner.horizon`
and by the app), and make `SceneScreenModel.drawnSnapshot` / `parameters(at:)` treat an expired snapshot as "no current
picture": draw `SceneScreenFrame.noDataParameters` while keeping `hasSettledSnapshot` true (so the chrome is not first run and
the slope readout says `.lastNight`). Tests: `SceneScreenModelTests` (expired snapshot -> `drawnSnapshot == nil`, readouts
wait), and `SceneWidgetPlannerTests` unchanged. Check `App/Debug/UITest/UITestFixtures.swift` snapshot dates before landing.
This snapshot-level expiry covers only the case with no refresh after 04:00. It cannot catch G9, because each refresh re-dates
the snapshot; the expiry must also be keyed on the settlement (G9), and the two fixes are needed together.

### G2: Home "Today's road" shows 0 % as a reading when the figure is a placeholder (S4a)

Evidence: with low watch wear yesterday (or Health data unreadable), `SceneComposer` forces `position = 0` and sketches the
figure (`Sources/SceneEngine/SceneComposer.swift:53-60`; pinned by `QualityAxisIndependenceTests.lowWearSketchesOnlyFigure`),
but today's steps can still be read. `RoadReadout.make` only waits when *both* steps are missing and the position is 0
(`Sources/AppPresentation/Readouts/RoadReadout.swift:50`), so it renders "0% of today's road" with today's step count, while
its own documentation says the forced u = 0 "is not data".

Which flag sets mean "placeholder" (`SceneComposer.swift:53-67`):

- `[.figureSketch]` without `lockedBody`: only the position branch (low wear or missing steps). Placeholder.
- `[.figureSketch, .lockedBody]` arises from three cases: calibrating with good wear (position real), calibrating with low
  wear (placeholder), and body-age opt-out with low wear (placeholder; opt-out adds `lockedBody` at `:63-64` and never the
  calibration `figureSketch`, so any `figureSketch` under opt-out comes from the position branch).

Minimal fix: let the readout know the position is a placeholder. Without an engine output change the exact signal is
`sketch.contains(.figureSketch) && (!sketch.contains(.lockedBody) || bodyAgeOptOut)`, with `HomeReadoutsModel.bodyAgeOptOut`
(`Sources/AppPresentation/Home/HomeReadoutsModel.swift:111`) passed into `RoadReadout.make` from `App/Home/HomeReadouts+Make.swift`.
Limit: `bodyAgeOptOut` is the current preference, while the drawn snapshot was composed with the preference of its last
refresh, so the two can disagree briefly after a toggle. Only calibrating *and* low wear (opt-out off) stays ambiguous; it
needs the explicit position-placeholder flag described under G6 (a `SketchFlags` bit: SceneEngine output change, version bump
and fingerprint update, bundled with LP4's scene-contract changes).

Surface changes the fix needs: `RoadReadout.percent` (`public let percent: Int`, `RoadReadout.swift:30`) becomes `Int?` (or a
separate placeholder state); the two title sites `App/Home/HomeEntries.swift:385` and `App/Home/Detail/RoadDetailPage.swift:20`
(both `Text("home.road.title \(readout.percent)")`) need a no-percent title key added through `tools/strings.py`, and
`RoadMicroMark` should not draw a solid line at u = 0.

Why not implemented in this lane: the readout logic and its test are buildable in the Linux readouts probe, but the change
also needs new user-facing title copy that Roger has to word, Mac-only view changes that cannot be compiled here, and, for the
calibrating-plus-low-wear case, the LP4 flag; landing a partial rule now would change the Home row twice. Test: new cases in
`RoadAndChartTests` (`Tests/AppPresentationTests/Readouts/RoadAndChartTests.swift`, probe-buildable on Linux, E10):
`[.figureSketch]` with steps -> no percent; `[.figureSketch, .lockedBody]` with `bodyAgeOptOut` true -> no percent;
`[.figureSketch, .lockedBody]` with `bodyAgeOptOut` false -> unchanged.

### G3: the wear gate under a non-current settlement uses an old day (S3; minor in impact, recurs most mornings)

Evidence: both `SceneInputsBuilder.facts` overloads rewrite scored / provisional / sleep for `.pendingNewerCycle`
(`Sources/AppCore/Scene/SceneInputsBuilder.swift:31-34`, `:77-80`) and for `.stale` (`:35-38`, `:81-84`), but keep the wear
fact of the old row: `watchWornYesterday: settlement.watchWornYesterday` (`:45`) and the old report's `watchWearLow` /
`appleDataUnavailable` reasons (`:91`). That flag measures the daytime of the cycle *before* the settlement's own morning
(`SettlementCoordinator.swift:734-735`, `:750`). So once a newer cycle exists (`freshness`, `:109-112`), on morning N+1 the
figure is gated by the wear of day N-1, while the figure shows day N+1's steps (`SceneService.wakeSleep` returns the latest
main sleep for `.pendingNewerCycle(hasSleepRecord: true)`). This is the routine state every morning from waking until the
new cycle settles (WHOOP score, or the 14:00 provisional settlement at the latest; `SceneServiceTests.freshnessRewritesFacts`
is this state), not only after 36 h. It also contradicts `TodayReport.pick`, which stops serving that same old report once
the picture is dashed. The figure position itself still comes from today's live steps, so the effect is limited to
sketching (or not sketching) the figure, and with it the position placeholder.

Minimal fix (proposed, not implemented): for every non-`.current` freshness, in both `SceneInputsBuilder.facts` overloads,
replace the old flag with the wear fact the next settlement will use. That fact is already in the store: when a newer cycle
arrives, `ingestPreviousDaytime` stores the `AppleDailyRecord` of the cycle before it (`SettlementCoordinator.swift:436`,
`:608`), before the pending / provisional branch, and the quiet-period `refreshPreviousDaytimeLocally` (`:1036`) stores it too.

- Add an optional `previousDaytimeWorn: Bool?` parameter to both `facts(...)` overloads.
- In `SceneService.settlementFacts`, take the cycle immediately before `latestCycle` from the cycles it already loads, and look
  up its record in `store.appleDailies(from:to:)`, matching on `cycleID`. Pass
  `(record.heartSampleCount ?? 0) >= DataQualityAssessor.minimumHeartBuckets`, the rule at `SettlementCoordinator.swift:750`.
  A nil count means there is no watch source; that gives false, so iPhone-only users stay sketched (spec line 128,
  `docs/specs/ui-scene-elements.md:1352`).
- Only when no such record exists (the new main sleep has not synced yet, the read failed, or
  `.pendingNewerCycle(hasSleepRecord: false)`), keep today's behaviour: the old settlement or report flag. Do not use a bare
  `true`. In `.stale` with no newer cycle, the cycle before the latest is N-1, so the result equals the old flag.
- Keep `.current` and the calibration bit unchanged; body-age calibration does not depend on the day.

Do not use the intraday heart buckets (an earlier version of this audit proposed `buckets.contains { $0.heartRate != nil }`).
They start at this morning's wake (`SceneService.swift:347`, `wakeSleep` at `:477`) and answer "worn since waking", which would
sketch the figure for someone who charges the watch after waking and un-sketch it for someone who did not wear the watch
yesterday but slept in it. The spec asks for at least 120 heart buckets in the previous cycle's daytime (spec 4.4 and the 10.6
table, line 972; `docs/specs/ui-scene-elements.md:569` fixes wear at settlement).

Tests (Mac): `SceneInputsBuilder` cases for `.pendingNewerCycle(hasSleepRecord: true)`, `.pendingNewerCycle(hasSleepRecord: false)`
and `.stale`, combining an old settlement and report whose wear is false or true with `previousDaytimeWorn` true, false or nil;
in `SceneServiceTests`, a charging-after-wake fixture (the record for cycle N has at least 120 buckets, no heart buckets since
waking: the pending snapshot has no `figureSketch`), a low-wear-yesterday fixture (fewer than 120 buckets, heart buckets since
waking: the figure is sketched) and an iPhone-only fixture (nil count: sketched); extend `freshnessRewritesFacts` to assert
`figureSketch`; update `ReportSceneConsistencyTests.freshnessOverridesOnTopOfReport`, whose title says pending keeps the report's
partial reasons (that would then hold for calibration only, not wear). Behaviour change, so documented rather than implemented.

### G4: data-source rows and series points name only the current night source (S4a, minor)

Evidence: `DataSourceRows.rows(for:nightSource:)` uses the current `nightSource`, and `MetricSeriesBuilder.series` gives
every night point the current style's source (`Sources/Insights/Series/MetricSeriesBuilder.swift:32`), so WHOOP nights before
a switch are labelled Apple Watch. The slope page's 28-night chart can span a WHOOP -> Apple Watch switch. Device change is
announced through `DataNoteKind.deviceChanged`, the band restarts at the switch, and since G7 the 7-night line does too; only
the attribution of the earlier nights is implicit (the point source is not drawn in the app today).

Proposed: take each night point's source from its own cycle (`NightSourceTimeline.source(of: row.cycleID)`; the fixtures in
`MetricSeriesTests` use WHOOP-style cycle IDs with `nightSource: .appleWatch`, so they need Apple-style IDs), and when the chart
window contains a source change, list both sources (the series already carries `deviceEpoch`). The row change is a copy change
that needs `tools/strings.py` keys and owner wording. Documented only.

### G5: issued forecasts are recomputed (S3, owned by LP1 / LP3; closed by LP3's record on the integration branch)

Evidence: `SceneService.loadContext` recomputes `WeatherForecaster.timeline` from every sleep in the store on each refresh
(`Sources/AppCore/Scene/SceneService.swift:408-425`); nothing records what was shown before a late nap import. The display
is correct for "now", but a later evaluation cannot score the forecast that was actually issued. This is LP3's persisted
issued-forecast record and LP1's availability-time rule; no separate LP5 change.

Status after integration (23 October 2026, `claude/lanes-integration`, not yet verified on the Mac): closed for evaluation.
After every snapshot write, `SceneService` appends an immutable `issuedForecast` event (LP3, `IssuedForecastRecorder`, at most
one per 30-minute slot and settlement cycle, behind the erasure fence). It holds the band the snapshot showed for +60 min, the
parameters, the SceneEngine version and a compact input summary. A later nap import cannot change it. With LP1 the issued
forecast itself uses only daytime sleep that was available at the issue time (availability = the store-read time), and the
record's nap summary counts exactly that sleep. What stays as before, by design: the drawn timeline is still recomputed on each
refresh (correct for "now"); a snapshot written later in the same slot (for example right after a late nap import) issues no
second record; and the record keeps a compact summary, not the full `ForecastInputs`, so an alternative model cannot be
re-scored on the exact issue-time inputs (shadow candidates need their own records, LP3 plan section 7).

### G6: body-age calibration suppresses live-position consumers through the shared `figureSketch` flag (S4a / S4b)

Evidence: calibration is a chronic-axis state (at least 3 weeks, often 8 or more), including the unsettled first run, where
`SceneInputsBuilder.unsettledFacts` sets `isAgeCalibrating = true` (`SceneInputsBuilder.swift:130`). `SceneComposer` adds
`[.figureSketch, .lockedBody]` when calibrating (`Sources/SceneEngine/SceneComposer.swift:62-67`), while the position branch
(`:50-60`) still computes the real u and projection; spec line 973 puts no position-at-origin rule on calibration (line 972
puts it only on low wear). Two consumers read `figureSketch` as "the position is a placeholder at u = 0":

- `SceneTimelineBuilder.position` returns `base.position` whenever the figure is sketched
  (`Sources/SceneEngine/SceneTimelineBuilder.swift:95-97`), so the focus walking-segment Δu is frozen for every calibrating
  user on the app screen (`SceneScreenFrame`; `SceneFocusTimer.current` gets from == to) and on the widget
  (`SceneWidgetPlanner` entries). This contradicts spec 10.5 line 891 (the figure walks along the path during a walking
  segment). The Live Activity is not affected: `FocusActivityPresentation` carries no position.
- `SceneVocabulary.accessibilityLabel` leaves the position word out (`Sources/SceneRendering/SceneVocabulary.swift:42-50`)
  while the picture draws the real u and `RoadReadout.make` (`RoadReadout.swift:46-59`) shows the real percent, so Home and
  VoiceOver disagree for the whole cold-start period.

The Δu freeze for calibration is already recorded in `docs/specs/ui-scene-elements.md` (lines 1338, 1353) and raised as open
item 8 (lines 2494-2497); this audit classifies it as a gap because a valid axis (today's position) is erased by an unrelated
chronic one. Comments that said a sketched figure always sits at the start (`SceneTimelineBuilder.swift:95`,
`SceneVocabulary.swift:42`, `SketchFlags.swift:17`) are corrected in this lane; behaviour is unchanged.

Minimal fix (proposed, not implemented; owner decision, bundled with G2 and LP4): `SceneComposer` emits an explicit
position-placeholder signal, for example `SketchFlags.positionPlaceholder = 1 << 4`, set only in the position else-branch
(`SceneComposer.swift:56-59`). `SceneTimelineBuilder.position`, the `SceneVocabulary` position word and `RoadReadout.make`
(G2) key on that bit instead of `figureSketch`; the renderer keeps using `figureSketch` for the drawing. This changes
SceneEngine and SceneRendering output, so it needs version bumps and fingerprint updates; the Codable change is additive.
Snapshots written before the bit exists keep the old rule (for example through a snapshot payload version, or by falling back
to `figureSketch && !lockedBody`), so that a low-wear snapshot does not start advancing from u = 0 on expected Δu. Tests:
`TimelineTests` (SceneEngine: a calibrating snapshot with a walking interval accumulates Δu), `SceneVocabularyTests` (the
calibrating label includes the position band), and a low-wear snapshot that still freezes Δu and omits the position word.

### G7: the chart's 7-night line mixed devices and HRV measures (S2 / S4a; fixed in this lane)

Evidence (before the fix): `MetricSeriesBuilder.rollingValue` averaged entries d-6...d using only `isComparable`, ignoring
hardware changes and `hrvMeasure`. `SlopeReadout.chart` drops `hrvMeasure`, and only the hero 7-night figure is captioned with
the latest measure (`SlopeDetailPage.swift:55`, `:70-74`); the 28-night chart names no measure (G10).
With 30 WHOOP nights at rMSSD 60 ms followed by SDNN-only nights at 33 ms
(hardware change on the switch night), the chart's line read 55.1, 50.6, 46.4, 42.6, 39.1, 35.9 ms on the six nights after
the switch, a blend of the two measures, while the engine's 7-night mean was unavailable. In production the first four
Apple nights are calibrating and excluded, so the line ran on pre-switch rMSSD for nights s..s+3 and mixed the measures on
s+4 and s+5.

Fix (this lane, Insights, Linux): the window stops at the latest hardware change (inclusive, the same floor as the engine's
`HardwareChangeFloor` and `SWCBand`) for every night metric, and the HRV line keeps only nights whose measure matches the
latest comparable night in the window. The line is nil until three same-device nights exist and never a mix. Tests:
`MetricSeriesTests.rollingStopsAtSourceSwitch` (with and without calibration nights, and without a change marker) and
`MetricSeriesTests.rollingFloorsAtHardwareChange` (a non-HRV night metric).

Review then found the App chart undid this: `NightsChart` drew one `ChartLine` through every non-nil `rolling7`
(`App/Home/Detail/DetailCharts.swift`), and `ChartLine` joins neighbouring points with a smooth curve
(`App/Home/Detail/ChartKit.swift:45-63`), so the line still fell from about 60 ms to about 33 ms across the nil gap, and during
the gap the pen dot and value showed the pre-switch rMSSD average as the latest. The chart now draws one line per run of
consecutive non-nil nights (`SlopeReadout.lineRuns`, AppPresentation; `SlopeReadoutTests.lineRunsBreakAtGaps`, run in a Linux
readouts probe) and draws the end dot and value only when the latest night has a 7-night value (Mac-only view, statically
reviewed).

No `Insights.version` bump: `rolling7` is computed
on read and drawn only by the charts; it is not stored, exported or part of `DailyReport`, and a bump would rebuild every
stored report with an `engineUpgraded` revision. The exception is recorded at the rule (`Sources/Insights/Insights.swift`) and
in the architecture version table; the integration review should confirm it, or bump to 1.3.0 instead.

### G8: late watch sync never re-derives the settled wear facts (S1)

Evidence: the wear fact is derived once, at settlement (`SettlementCoordinator.swift:750`, written at `:766` / `:813`, with
`dataQuality` at `:763` / `:800`), and the report's coverage and haze are built only in `writeSettlement`. When the watch
syncs after the morning settlement, the already-settled branch (`SettlementCoordinator.swift:464-473`) and the quiet-period
`refreshPreviousDaytimeLocally` (`:1034-1048`) only re-run the engine (`forceReplay: true`); the type comment at `:136-138`
notes that a settled day goes `.alreadySettled` and is not filled in again. The scene reads the wear fact from the report haze
or the settlement (`SceneInputsBuilder.swift:45`, `:91`), so `SceneComposer.swift:53-60` keeps the figure sketched at u = 0 and
the haze at `watchWearLow` until the next cycle settles. This is not handled by design: R-P7-3 sticks only the shown display
tier, and coverage and haze take the new values (`ReportStickiness.swift:15-20`, `RevisionReason.inputsLate`).

Minimal fix (proposed, not implemented; Ingestion only, no engine output change): in the already-settled branch, after the
forced replay, when `changes.appleDailyChanged`, the recovery is scored, and
`((daytime.heartBuckets ?? 0) >= DataQualityAssessor.minimumHeartBuckets) != existing.watchWornYesterday`, rewrite the
settlement (`writeSettlement(kind: .final)`, `recordDaytimeDegradation`, log `inputsLate`) and return `.corrected` so
`TriggerHub` refreshes the scene; apply the same check in `refreshPreviousDaytimeLocally` from the store alone
(`store.settlement(forCycle:)`, `store.recovery(forCycle:)`, `DayBoundary.mainSleep`). `ReportStickiness` keeps the shown
tier; haze drops `watchWearLow` and coverage updates. Tests (`SettlementCoordinatorTests`, plus a quiet-period variant in
`SettlementTrafficTests`): settle with 100 heart buckets (`watchWornYesterday == false`, haze `watchWearLow`), then return 150
buckets with the same recovery stamp and expect `.corrected`, `watchWornYesterday == true`, no `watchWearLow` and an unchanged
display tier; unchanged buckets still return `.alreadySettled`. Behaviour change, so documented rather than implemented.

### G9: a refresh before the new night reaches the store re-dates yesterday's settlement as today's (S3 / S4a / S4b)

Evidence:

- `SceneInputsBuilder.freshness` (`Sources/AppCore/Scene/SceneInputsBuilder.swift:103-115`) returns `.stale` only when
  `now - settledAt` exceeds 36 h, and `.pendingNewerCycle` only when the store already holds a newer cycle; otherwise `.current`.
  On the morning after, the store often has no newer cycle: an unrecorded WHOOP night extends the previous cycle and an Apple
  night without a main sleep opens none (spec 4.3, lines 116 and 122); WHOOP opens a cycle only at sleep onset
  (`docs/specs/ui-scene-elements.md:374`); and the new cycle is missing until WHOOP has processed the strap sync and a settle
  has fetched it, or after any failed fetch (`SettlementCoordinator.swift:260-276` -> `.noData`).
- Every refresh then rewrites the snapshot with the old facts. The foreground and unlock triggers run `afterSettle` ->
  `refreshScene(settlementChanged: false)` on `.noData`, `.alreadySettled`, `.pending` and `.rateLimited`
  (`Sources/AppCore/Pipeline/TriggerHub.swift:175-191`, `:316-321`, `:412`); hourly HealthKit `stepCount` / `heartRate` observer
  deliveries do the same (`:218-219`); `.needsReauthorization` refreshes through `refreshAfterSettlement`. Each path writes the
  snapshot with `generatedAt: now` (`SceneService.refreshPosition`, `Sources/AppCore/Scene/SceneService.swift:108-113`, `:578`)
  and facts from the same `.current` freshness (`:519-525`): `hasSleepRecord` stays true and day N's tier stays solid. The only
  guard is the lock check (`SceneService.loadContext`, `:338-341`), so the window opens at the first unlock or foreground.
- The widget horizon (`SceneWidgetPlanner.swift:40-43`) moves to the next 04:00 with each rewrite. On the app,
  `HomeReadoutsModel.pictureIsCurrent` (`:123`) is true for the non-dashed snapshot, so `TodayReport.pick`
  (`TodayReport.swift:29-31`) serves the report that woke yesterday as "Last night".
- Result: from the first refresh after waking until `settledAt + 36 h` (19:30 on day N+1 for a 07:30 settlement), the app, Home
  and the widget show day N's solid slope, a sky forecast from the fallback wake and day N's report as today's. This contradicts
  `docs/specs/ui-scene-elements.md:380` (never use yesterday's tier as a substitute). `SceneService.wakeSleep` (`:477-490`)
  already drops a main sleep that ended more than `AppCoreConstants.Scene.maximumAwakeSpan` (20 h) ago, but only for the wake
  time, not for the facts. `SceneServiceRobustnessTests.staleWakeFallsBackToLocalMidnight` is exactly this state (06:00 on day 1,
  22.5 h after the settlement, no new sleep) and asserts only the wake fallback.

Minimal fix (proposed, not implemented; AppCore, Mac, behaviour change): key the expiry on the settlement, not the snapshot. In
`SceneInputsBuilder.freshness`, after the 36 h check and the newer-cycle check and before returning `.current`, return a
non-current freshness when `now` minus the settled main sleep's end (found in `sleeps` by `settlement.sleepID`; fall back to
`settledAt` when it is not there) exceeds `AppCoreConstants.Scene.maximumAwakeSpan`, the same 20 h rule `wakeSleep` uses.
`.stale` describes the case best; `.pendingNewerCycle(hasSleepRecord: false)` gives identical facts. That yields a dashed slope,
a blank sky and `TodayReport.pick == nil`, and the same rewrite reaches `currentFacts()` (focus tier and Live Activity) and the
`markReportShown` guard. Prefer the awake-span rule over "the first local 04:00 after the settlement", which would dash a
night-shift sleeper's picture partway through their awake day. Owner decision needed: both non-current cases set
`isProvisional = true`, which brings in the "waiting for the score" subtitle even when no new night exists. Tests: extend
`SceneServiceRobustnessTests.staleWakeFallsBackToLocalMidnight` (or a `SceneServiceTests` case from `seedNormalDay` with no cycle
1 and the clock at day 1 08:00) to expect `dashedGround` and `emptySky`; a `SceneInputsBuilder.freshness` case at 20 h plus and
minus one minute after the settled sleep's end; a `TodayReport` / `HomeReadoutsModelTests` case where a dashed snapshot gives
`pick == nil`.

### G10: the slope chart's per-night dots do not name or separate the HRV measure (S4a, minor)

Evidence: `SlopeReadout.ChartNight` (`Sources/AppPresentation/Readouts/SlopeReadout.swift:146-161`) has no measure, and
`SlopeReadout.chart` (`:164-174`) drops `SeriesPoint.hrvMeasure`. `NightsChart` (`App/Home/Detail/DetailCharts.swift`) draws every
night's value as the same solid dot on one ms axis with no switch marker, so after a WHOOP -> SDNN-only switch the dots fall
from about 60 ms (ln rMSSD) to about 33 ms (SDNN) unmarked. The chart section (`SlopeChartSection`,
`App/Home/Detail/SlopeDetailPage.swift:147-165`, "Last 28 nights", legend "Each night", VoiceOver `detail.slope.chart.a11y`)
names no measure; only the hero figure on the reading page does (`:55`, `:70-74`). While the band is rebuilt
(`.waiting(.notAssessed(.bandNotEstablished))`), `SlopeWaitingBody` (`:107-128`) draws the chart with no hero caption, so the
page never says SDNN. `DataNoteKind.deviceChanged` is not rendered in the app. LP5 asks to keep "SDNN versus RMSSD" explicit;
G4 covers only the device attribution of source rows and points.

Minimal fix (proposed, not implemented; AppPresentation + App, no engine output change; copy needs owner wording):

- Add `hrvMeasure: HRVMeasure?` to `SlopeReadout.ChartNight` (init parameter defaulting to nil), filled from `point.hrvMeasure`
  in `chart(_:)`, and a separate `otherMeasure: Bool` (true when the night has a value and its measure differs from
  `latestMeasure(series)`). Do not fold it into `isFlagged`, which means outlier or excluded and is drawn hollow.
- `NightsChart` draws other-measure nights in a distinct style, or draws a vertical rule at the first night of the latest
  measure; the band and the 7-night line already restart at the switch.
- `SlopeChartSection` names the measure when the latest measure is SDNN (for example `detail.slope.chart.title.sdnn`), on both
  the reading and the waiting page. New keys go through `tools/strings.py`.

Test: `SlopeReadoutTests.chartMarksNightsOfOtherMeasure` in `Tests/AppPresentationTests/Readouts/SlopeReadoutTests.swift`, next to
`chartConvertsUnits` (probe-buildable on Linux): WHOOP rMSSD points (`hrvMeasure: nil`) followed by `.sdnn` points, neither an
outlier nor excluded; expect `hrvMeasure` carried through and `otherMeasure == true` only on the rMSSD nights; an all-rMSSD
series stays unmarked.

## Tests added in this lane

- `Tests/SceneEngineTests/QualityAxisIndependenceTests.swift` (Linux, composer level): stale-shaped facts keep body shape,
  age line and opacity while dashing slope and blanking sky; pending score withholds only the slope; low wear and missing
  steps sketch only the figure; calibration locks the body and sketches the figure, while the composed position and
  projection stay real (G6); travel withholds only the slope; the timeline builder does not expire an old snapshot: read the
  next morning, it keeps returning yesterday's last weather (the G1 premise).
- `Tests/ModelEngineTests/SDNNSourceSwitchTests.swift` (Linux): a WHOOP (ln rMSSD) -> SDNN-only Apple Watch switch marked as
  a hardware change never mixes the two measures in the engine: the 7-night mean is unavailable until five SDNN nights and
  then reads SDNN only; the slope is not assessed until the band is rebuilt from 14 SDNN nights with the 0.20 SDNN floor; no
  post-switch night reads "below" the old rMSSD band.
- `Tests/InsightsTests/MetricSeriesTests.swift` (Linux): `rollingStopsAtSourceSwitch` and `rollingFloorsAtHardwareChange` (G7).
- `Tests/AppPresentationTests/Readouts/SlopeReadoutTests.swift` (AppPresentation; run on Linux in a readouts probe package):
  `lineRunsBreakAtGaps`, the slope chart's 7-night line is split into runs at every nil night (G7 in the App chart).
- `Tests/AppCoreTests/ReportSceneConsistencyTests.swift` (Mac): `staleRewriteKeepsChronicFacts`, the AppCore `.stale` rewrite
  keeps the age line, delta and interval in both `facts` overloads and the composed body, age line and opacity.

Existing coverage relied on (not duplicated): `SketchStateTests` (sketch table), `HazeMappingTests`, `SDNNSlopeEngineTests`,
`HardwareChangeEngineTests`, `NightSourceTimelineTests`, `ReportStickinessTests`, `CircadianTravelTests`,
`SceneWidgetPlannerTests` (horizon and stale placeholder), `SceneWidgetLoaderTests` (App Group read path),
`ReportSceneConsistencyTests` / `InsightsHazeParityTests` (AppCore, haze <-> sketch parity), `SceneServiceTests.freshnessRewritesFacts`
(AppCore, pending and 36 h stale rewrite end to end), `FocusSessionServiceTests.liveActivityCarriesUpcomingWeather` (AppCore,
Live Activity window), `HomeReadoutsModelTests` (DST sleep window). Optional Mac step not added: move the clock in
`liveActivityCarriesUpcomingWeather` to the next morning and expect `upcomingWeather.isEmpty`.

## Re-verification after LP1 / LP3 / LP4

This audit ran on `77d408c`, in parallel with LP1-LP4. Before LP5 is closed, re-run this scenario x stage table on the
integrated LP1 / LP3 / LP4 head, in particular: fill the current-energy row (source, observation time, expiry, unknown or
neutral spirit through snapshot, app and widget), confirm on the Mac the G5 closure recorded above (LP3's persisted issued
forecasts with LP1's nap availability time, integrated 23 October 2026), and fold the G2 / G6 position-placeholder flag into LP4's scene-contract change. G3 (AppCore, Mac,
behaviour change), G4 (copy, owner wording), G8 (Ingestion, behaviour change), G9 (AppCore, Mac, behaviour change; owner
decision on the provisional subtitle) and G10 (AppPresentation + App, copy, owner wording) stay open until decided.

## What remains for a device round

- Foreground on the morning after a day without opening the app: confirm how long yesterday's picture is visible before the
  refresh lands (G1 severity), with WHOOP and Apple-only night sources.
- A WHOOP morning before the strap sync is processed, and a night without the watch: measure how long day N's slope and
  "Last night" report are shown as today's after waking (G9), on the app, Home and the widget.
- Widget after a time-zone change: the stale placeholder appears at the new zone's 04:00 and the app's next refresh reloads it.
- Apple Watch off the wrist for a day while the iPhone counts steps: confirm G2's "0 %" appears on Home.
- A watch that syncs after the morning settlement: confirm the figure stays sketched and the haze keeps `watchWearLow` for the
  day (G8 severity).
- During body-age calibration, start a focus session with a walking segment: confirm the figure does not move on the app
  screen and the widget (G6), and listen to the VoiceOver label.
