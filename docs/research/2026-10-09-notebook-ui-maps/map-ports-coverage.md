# Map: data coverage — every Field Notebook readout → port → field → status

Read-only survey of `main` at `6e8b368` (branch `claude/gifted-ride-wodtmy`), 2026-10-09. Sources read: the handoff
(`docs/plans/2026-10-09-ui-notebook-handoff.md`), D-UI-8/9 (`docs/specs/ui-design-decisions.md`), the owner's 12 answers
(`scratchpad/notebook/decisions.md`, they override the mocks), `docs/specs/ui-scene-elements.md`, the five mocks in
`docs/specs/ui-mocks/` (state data taken from the `<script>` blocks, e.g. `night-and-home-states.html` `BASE`, `FIRST`,
`CALIB`, `STEEP`, `AW_WAIT`, `AW_SYNC`), every port in `Sources/AppPresentation/Ports/`, every conformance in `App/Ports/`,
and the underlying types in Insights, AgeEngine, Ingestion, SceneEngine, AppCore and FocusSession. Every file and line claim
below was checked against the code. Mock texts are quoted exactly as they appear in the mock.

Sibling maps cover the copy, layout, icons and IDs for each screen: `map-mock-home.md`, `map-mock-focus.md`,
`map-mock-onboarding.md`, `map-mock-unlock-settings.md` and `map-code-inventory.md`. This map covers the data behind them.

## 0. Status legend and the 12 headline findings

| Code | Meaning | What the plan has to do |
|---|---|---|
| **A** | Available. An existing port member returns it, possibly after a unit conversion. | View only. |
| **D** | Derivable. Existing port data plus a **pure function in `AppPresentation`** (selection, rounding, formatting, date maths; no new algorithm). | Pure function plus a unit test (names given). |
| **P** | Present in the code or the store, but **no port exposes it**. | Add a port member, the `App/Ports` conformance and a fake. Often also a pure function. |
| **M** | Missing. The value exists only transiently inside an AppCore service and is never stored. | Needs a new **public AppCore accessor** plus a port member. This is a hard-rule exception and needs owner approval. |
| **U** | Undefined. No definition exists in the code or the spec. | Owner decision (no new algorithms). A recommended default is given. |

Headline findings:

1. **No view model reads `InsightsPort` today**, and there is no `FakeInsightsPort` (`Tests/AppPresentationTests/FakePortsTests.swift:8` says so). The Home readouts and all four detail pages need a new loader: a model, or an extension of `SceneScreenModel` with `InsightsPort`, `ExperimentStatusPort` and `HealthAccessPort`. That model is itself an exception to "only port fields + pure functions". See §11.
2. **"Today's report" is not a port concept.** `InsightsPort.report(for: CycleID)` needs a cycle id, and `DailyReport.day` is the *night-anchor* day, so this morning's report carries **yesterday's** date (`FeatureRow.nightAnchorDate` = `cycleStart − 12 h`, `Sources/ModelEngine/Inputs/FeatureRow.swift:307`). Pick it with `reports(days: today−1…today)` and `wakeDay ?? day+1 == today`, as a pure function (§3).
3. **Decision 10 (early estimate) is P.** The engine computes `BaselineAgeEstimate.delta` and `.interval` every week while calibrating, and the gate counts too. Both are stored in the `ageWeekly` event (`AgeWeeklyEvent.estimate` + `.gate`), and the estimate also lands in `DailySettlementSnapshot.ageDelta` / `baselineAgeLower` / `baselineAgeUpper`. **No port reaches either.** `DailyReport.bodyAge` is nil while calibrating, and `series(.bodyAge)` skips calibrating weeks. Per-gate pass/fail is `CalibrationGate.gatePasses`, which is **internal**. §8a gives a no-engine-change workaround.
4. **Decision 11 (backfill line) is P**, and it may be **unreachable**. `ScenePort` exposes only `BackfillProgress.Phase`, while the record itself (`BackfillService.progress()`) has per-resource `daysCovered` and `dailiesIngested`. Since T36 a scene snapshot can exist before any settlement, but `SceneChrome.firstRun` returns nil whenever `hasSnapshot` (`Sources/AppPresentation/Scene/SceneChrome.swift:78`), and `SceneScreenModel.load()` reads the phase only when `snapshot == nil`. §8b.
5. **Today's road is mostly M.** "6,240 steps", the cumulative-steps chart, "By bedtime ~9,100" and the 8k/10k grid cap are computed in `SceneService.writeSnapshot` (`stepsNow`, buckets, `rate₁₂₀`, habitual bedtime, `ladder.stepCap`) and never stored. `series(.steps)` holds closed days only. Only u ("62%") and "slept" are available. The weather chart's right edge (the habitual bedtime) is M for the same reason.
6. **Decision 1 is a one-line port change.** Today the kind-by-state rule lives only in `FocusSessionService.performStart`: `kind ?? (recognitionState().current == .exercising ? .exercise : .reading)` (`Sources/AppCore/Focus/FocusSessionService.swift:109–114`), reached by the widget through `FocusToggle.perform` → `start(kind: nil…)`. `FocusPort.startFocus(_ kind: FocusKind)` is non-optional. Nothing checks "HealthKit has a workout in progress" (spec 10.5 l.876, decision 1 wording). §8c.
7. **Source attribution has one reliable signal: `WhoopConnectionPort.nightSource`.** `SeriesPoint.source` is stamped with the *current* night source for every point in the window (`MetricSeriesBuilder.series`, `Sources/Insights/Series/MetricSeriesBuilder.swift:21,32`), so it cannot attribute history across a source switch. Several mock source rows contradict `MetricStyleCatalog`: walking speed is `.iPhone`, not Apple Watch, and the Slope page does not use daytime heart rate. §8d.
8. **Confidence exists only for the slope** (`DailyReport.confidence`; nil when haze is full). Weather, body age and road "High/Medium/Low confidence" are U, as is the weather "less sure" cut. Decision 10 defines exactly one more case, "Early estimate" = 1 mark. §8e.
9. **The body-age title in the mock breaks R-P7-33.** "3 yrs younger than 40" has Δ = −3, but `BodyAgePresentation.classify` makes |Δ| ≤ 4 `.onParWithPeers`. The title must follow `BodyAgeSummary.presentation`.
10. **Privacy leak path.** `InsightsPort.series(.bodyAge, …)` is **not** filtered by `bodyAgeOptOut`; only `report(for:)` and `reports(days:)` are (`InsightsService.presented`). The body-age chart must gate on `SettingsPort.preferences.bodyAgeOptOut`, or the port must filter. Likewise, readouts must be withheld whenever `chrome.drawsLastScene == false` (locked, or predicted locked). This extends R-P5-B6 to numbers.
11. **Units trap.** HRV `rolling7`, `band` and `uncertainty` in both `ReadinessSummary` and `SeriesPoint` are **ln ms**. `SeriesPoint.value` is ms. "46 ms" = `exp(rolling7LnRMSSD)`, a geometric mean. Body-age series values are **integer** `displayDelta` (lagged), not the decimal centre the mock plots. The body-age interval is a Δ in years, not an absolute age.
12. **UI-test fixtures have no reports.** `App/Debug/UITest/UITestFixtures.seed` writes only a scene snapshot and one weekly notification record, with no settlements, `dailyReport` events or nights. Every readout in the screenshot tour would render "not yet" unless the fixtures grow, or a debug Insights stub is added. §12.

---

## 1. Port inventory (what exists today)

| Port (`Sources/AppPresentation/Ports/`) | Conformance (`App/Ports/`) | Members relevant to readouts | Backed by |
|---|---|---|---|
| `InsightsPort` | `AppEnvironment+InsightsPort.swift` | `report(for: CycleID) -> DailyReport?` · `reports(days: ClosedRange<LocalDay>) -> [DailyReport]` · `series(_ MetricID, days:) -> MetricSeries?` (≤ 400 days) · `weeklyDigest(weekIndex:) -> WeeklyDigest?` · `behaviorAssociations(weekIndex:)` · `feelAgreement() -> FeelAgreementReport?` · `wellnessExport`, `exportWellness` | `insightsSlot.current` → `Sources/AppCore/Insights/InsightsService.swift` (+`+Series.swift`); `FeelAgreementJob.latest(store:)`. All nil or empty when there is no profile. |
| `ScenePort` | `AppEnvironment+ScenePort.swift` | `sceneRevision` · `pendingLanding: NotificationLanding?` · `latestSceneSnapshot() -> SceneSnapshot?` · `backfillPhase() -> BackfillProgress.Phase?` · `consumeLanding()` · `recordNotificationFeedback(notificationID:useful:)` | `store.latestSceneSnapshot()` + `SceneSnapshotCodec`; `backfill.progress()?.phase` |
| `ExperimentStatusPort` | `AppEnvironment+ExperimentStatusPort.swift` | `experimentStatus() -> ExperimentDisplay` · `forecastScorecard() -> ForecastScorecard?` | `ExperimentStatusReader`; `ForecastCalibrationJob.latestScorecard(store:)` |
| `FocusPort` | `AppEnvironment+FocusPort.swift` | `currentSession()` · `startFocus(_ FocusKind)` · `endFocus() -> (state, cost)?` · `rateSession` · `rateSegment` · `allowsNewFocusSessions()` · `ratingMemory` | `focus` (`FocusSessionService`), `experiments` |
| `CheckInPort` | `AppEnvironment+CheckInPort.swift` | `recordFeelCheckIn(feel:energy:)` · `latestCheckInToday() -> FeelCheckIn?` · `activeUnwellTag() -> UserStateTag?` · `beginUnwell` / `endUnwell` / `removeUnwell` | `FeelCheckInService`, `UserStateTagService` |
| `SettingsPort` | `AppEnvironment+SettingsPort.swift` | `preferences: AppPreferences` (`hidesAgeLine`, `bodyAgeOptOut`, `effectivelyHidesAgeLine`, `selfRatingEnabled`, `experimentEnabled`, `rhythmOverrides`) · `profileSettings` · `notificationReadiness` · `updatePreferences` · `crossSourceStatus()` | App Group defaults |
| `WhoopConnectionPort` | `AppEnvironment+WhoopConnectionPort.swift` | `whoopState` · **`nightSource: NightSource`** (`.whoop` / `.appleWatch`) · `whoopConnectMethod` | composition root (R-P7-I10) |
| `HealthAccessPort` | `AppEnvironment+HealthAccessPort.swift` | **`healthFacts: HealthProfileFacts?`** (`sex`, `dateOfBirth: DateComponents?`, …; nil = not read yet) · `needsProfile` · `hasWhoopStepWrites` | HealthKit profile reader |
| `EntitlementPort` | `AppEnvironment+EntitlementPort.swift` | `entitlement: EntitlementState?` (`trialAvailable`, `trialActive(until:)`, `trialExpired(endedAt:)`, `unlocked`, `revoked(at:)`) · `cachedEntitlement()` · `entitlementProducts()` | `EntitlementService` |
| `OnboardingPort`, `DataRightsPort`, `NotificationPermissionPort` | `App/Ports/…` | no readouts (state only) | — |

Fakes exist for every port except `InsightsPort` (`Tests/AppPresentationTests/Fakes/Fake*Port.swift`). A new
`FakeInsightsPort` is required by any model that reads it.

---

## 2. Underlying types cheat sheet (fields the readouts use)

**`Insights.DailyReport`** (`Sources/Insights/Report/DailyReport.swift`): `cycleID`, `day` (night anchor), `wakeDay: LocalDay?` (nil on old reports → `day + 1`), `generatedAt`, `settlementKind` (`.provisional` / …), `coverage: NightCoverage` (`sleepDetected`, `recoveryScored`, `inBedHours`, `asleepHours`, `hrvQuality` good/reduced/missing, `channelsPresent`, `watchWearHours`, `watchWearAdequate`), `baseline: BaselineDepth` (`validHRVNights` ≤ 999, `isTentative` < 21, `bandEstablished`), `confidence: ConfidenceLevel?` (nil iff haze full), `haze: Haze` (`.clear`, `.partial([HazeReason])`, `.full([HazeReason])`), `readiness: ReadinessSummary?` (nil iff haze full), `offSignal`, `bodyAge: BodyAgeSummary?` (nil when calibrating **or** opted out), `action: ActionLineFact?`, `feel: FeelSummary?`, `dataNotes: [DataNote]`, `revision`.

**`ReadinessSummary`**: `displayTier` (the one the picture uses), `sustainedTier`, `rawTier` (all `StatusTier` go/steady/care/recover), `displayAdjustment`, `bandPosition: Double?` (`(rolling7 − centre)/half`, clipped ±3), `rolling7LnRMSSD: Double?` (**ln**), `band: ClosedRange<Double>?` (**ln**, the same night's `BandCalculator.swc28`), `contributors: [Contributor]` (≤ 3; `value`/`range` already in ms for `hrvWeek`), `driver`, `tierChange: TierChange?` (`from`, `to`, `evaluableDaysHeld`). `band`, `bandPosition`, `contributors` and `tierChange` are nil or empty **until** `InsightsService.afterSettlement` enriches the report (T20).

**`HazeReason`**: `awaitingScore`, `unscorable`, `noSleepRecord`, `travelNotAssessed`, `weekWindowThin`, `bandNotEstablished` and `stale` are slope-relevant. `watchWearLow`, `appleDataUnavailable` and `bodyAgeCalibrating` affect only the figure. English sentences already exist in `ReportCopy.haze(_:)` (`Sources/Insights/Report/ReportCopy.swift:23–58`). `hazeAwaitingScore` is *verbatim* the mock's Slope wait lead: "Last night's data hasn't come in yet, so today's reading is on hold".

**`ConfidenceLevel`** (`Readiness/ConfidenceLevel.swift`): `low = 0`, `medium = 1`, `high = 2`; rules in `ConfidenceAssessor` (R-P7-5).

**`BodyAgeSummary`**: `displayDelta: Int`, `interval: ClosedRange<Double>` (**Δ years**), `presentation: BodyAgePresentation` (`onParWithPeers` |Δ| ≤ 4, `youngerThanPeers` ≤ −5, `olderThanPeers` ≥ +5), `weekIndex`, `lowConfidenceItems` (always `[]` today).

**`MetricSeries`** (`Series/MetricSeries.swift`): `metric`, `style: MetricStyle` (`source: SourceDevice`, `unit`, `scale`, `cadence`, `band: BandKind`, `displayFractionDigits`, `higherIsBetter`), `days`, `points: [SeriesPoint]`, `annotations`, `summary` (`latestWeekMean`, `previousFourWeekMean`, `change`, `verdict`, `validDays`, `coverage`).
**`SeriesPoint`**: `day`, `value` (storage unit; HRV ms), `rolling7` (HRV **ln**; VO₂ = 60-day mean; weekly metrics nil), `lnValue`, `band` (HRV **ln**), `uncertainty`, `outlier`, `excludedFromBaseline`, `source: SourceDevice?`, `deviceEpoch`, `annotationIDs`, `hrvMeasure` (`.sdnn` on SDNN-only Apple nights).
`MetricID`: `hrv`, `sleepingHeartRate`, `respiratoryRate`, `skinTemperature`, `bloodOxygen`, `sleepDuration`, `sleepRegularity`, `bedtime` (minute of day of the main-sleep **start**, `row.sleepOnset`), `steps` (closed days only), `activityEquivalents`, `cardioFitness`, `walkingSpeed`, `walkingHeartRate`, `heartRateRecovery`, `daytimeRestingHeartRate`, `bodyAge` (weekly integer `displayDelta`, `uncertainty` = Δ interval, `band` = `BandCalculator.onParBand` ±4).

**`SceneSnapshot`** (`Sources/SceneEngine/SceneSnapshot.swift`): `base: SceneParameters`, `generatedAt`, `weatherTimeline: [WeatherTransition]` (`at`, `weather`), `postureTimeline`, `eveningEntryAt`, `ageLineUntil`, `eveningSubtitle`.
**`SceneParameters`**: `slopeTier` (`flat`/`gentle`/`uphill`/`steep`), `position` u ∈ [0, 1], `projectedPosition` û (nil unless û − u > 0.05), `weather: Weather?`, `body`, `spirit`, `posture`, `sketch: SketchFlags` (`dashedGround`, `emptySky`, `figureSketch`, `lockedBody`), `figureOpacity`, `subtitle`, `ageLine`. `SceneTimelineBuilder.parameters(at:snapshot:)` expands the snapshot to "now", and `SceneScreenModel.parameters(at:)` wraps it (locked → no-data line art).

**`ForecastScorecard`** (`Sources/SceneEngine/ForecastScorecard.swift`): `evaluatedAt` (Monday 00:00), `sceneVersion`, `labels` (n scored), `forecast` / `alwaysCloudy` / `persistence: ForecastHitRate` (`hits`, `total`, `rate`, `interval95`), `versusAlwaysCloudy` / `versusPersistence`, `parameters`. Nil until there are ≥ 20 scored labels. Recomputed every 4 weeks.

**`AgeWeeklyEvent`** (`Sources/Ingestion/Age/AgeWeeklyEvent.swift`, event kind `AgeService.weeklyEventKind = "ageWeekly"`): `ageEngineVersion`, `weekIndex`, `estimate: BaselineAgeEstimate` (`delta: Double`, `interval: AgeInterval` (`lower`, `upper`, `systematic`, `statisticalHalfWidth`, `biasHalfWidth`, `hypertensionUpperExtension`, `halfWidth`), `displayedDelta: Int?` (nil = calibrating), `isCalibrating`, `contributions: [MetricContribution]` (`metric` vo2Max/sleepRHR/sleepRegularity/walkingSpeed/systolicBP, `deviation`, `years`, `weight`, `retention`, `isGreyed`), `weekIndex`), `gate: CalibrationGateInputs` (`vo2MaxSamples` (8-week window), `vo2MaxSamplesTotal`, `scoredNights`, `sriValidWeeks`, `walkingSpeedWeeks` (8-week window), `daysSinceFirstScored`), `bodyShape`, `vo2`.

**`DailySettlementSnapshot`** (`Sources/Storage/IngestOutcome.swift`): age fields `ageDelta: Double` (centre, also while calibrating), `baselineAgeLower` / `baselineAgeUpper` (Δ interval), `ageIsCalibrating`, `ageDisplayDelta: Int?`, `ageWeekIndex`, `ageLine` (frozen zh storage form), `ageEngineVersion`. **Skeleton rows** (no age service, e.g. a missing profile, `SettlementCoordinator.swift:752–767`) carry defaults: `ageDelta 0`, `0…0`, `ageIsCalibrating true`, `ageWeekIndex 0`, `ageEngineVersion ""`.

**`BackfillProgress`** (`Sources/Ingestion/Backfill/BackfillProgress.swift`): `phase` (`whoop`, `health`, `replay`, `completed`, `notNeeded`), `windowStart`/`windowEnd` (90 days, `BackfillPlanner.windowDays`), `sleeps` / `recoveries` / `cycles` / `workouts: BackfillResourceProgress` (`pages`, `records`, `isDone`, `oldestStart`, `daysCovered(windowEnd:windowDays:)`), `dailiesIngested`, `dailiesUnavailable`, `dailiesFailed`, `issue`, `completedAt`, … With an Apple night source the `.whoop` phase reads Apple nights (no WHOOP requests).

**Focus**: `FocusSessionState` (`id`, `kind`, `start`, `rhythm`, `statusTier`, `plannedSegments`, `end`, `endReason`, `selfRating`, `cost: FocusCost?` (`elevationBPM`, `slopePer10Min`, `recoveryMinutes`, `seatedMinutes`, `hrCoverage`, `hasSufficientHRCoverage`)); `FocusPanelState` (`progress: SessionProgress` (`stage` reading/walking/exercising, `interval`, `countsDown`), `bucket: ProgressBucket`, `segmentRating`); `SessionEndSummary` (`sessionID`, `sentence`, `asksForRating`); `NotificationLanding` (`notificationID`, `kind`, `title`, `body`, `isRevised`).

**Check-in**: `FeelCheckIn` (`recordedAt`, `timezoneOffset`, `slot: CheckInSlot` morning/afternoon/evening, `feel`, `energy`); `FeelSummary` (`latest`, `agreement: FeelAgreement` agrees/feelsBetterThanData/feelsWorseThanData/noData); `FeelAgreementReport` (`weekIndex`, `totalCheckIns`, `stats: FeelAgreementStats` (`count`, `agreeRate`, `betterRate`, `worseRate`, `agreeInterval95`)).

---

## 3. Cross-cutting conventions every readout needs (pure functions)

| Need | Rule (from existing code) | Proposed pure function (`Sources/AppPresentation/Readouts/…`) | Test (`Tests/AppPresentationTests/…`) |
|---|---|---|---|
| Today's report | `report.wakeDay ?? report.day.adding(days: 1) == today`. Several candidates: the last one by `generatedAt`. None → readouts are "not yet". | `TodayReport.pick(_ reports: [DailyReport], today: LocalDay) -> DailyReport?`, fed by `reports(days: today.adding(days: -1)...today)` | `TodayReportTests.picksByWakeDayNotNightAnchor`, `.fallsBackToDayPlusOneWhenWakeDayMissing`, `.nilWhenOnlyYesterdaysWake` |
| Gate all numbers like the picture | Show readouts only when `chrome.drawsLastScene` (locked, or pending with a cached lock → none). R-P5-B6 extended to numbers. | Reuse `SceneChromeState.drawsLastScene` (exists) | extend `SceneScreenModelTests`: `lockedHidesReadouts` |
| Week label from `weekIndex` | Monday = 2020-01-06 + 7 × weekIndex (`WeekIndex.epochComponents`, `Sources/Ingestion/Profile/WeekIndex.swift:14`) | `WeekIndexDate.monday(of: Int, calendar:) -> Date` | `WeekIndexDateTests.epochIsMonday2020_01_06`, `.weekIndexRoundTrips` (against `WeekIndex.index(of:calendar:)`) |
| Actual age | `UserProfileBuilder.ageYears(dateOfBirth:on:calendar:)` (public, `Sources/Ingestion/Profile/UserProfileBuilder.swift:24`), the same floor the engine uses; input `HealthAccessPort.healthFacts?.dateOfBirth` | call directly (no new function) | covered in `BodyAgeFiguresTests` |
| ln → ms | `exp(ln)` for HRV `rolling7`, `band`, `uncertainty` (as `ReadinessInputsBuilder` `displayValue`) | inside `SlopeReadout.make` | `SlopeReadoutTests.convertsLnBandToMilliseconds` |
| Sleep window | start = `series(.bedtime)` point on `report.day` (minute of day of the main-sleep start); end = start + `coverage.inBedHours` | `SleepWindow.make(bedtimeMinute:inBedHours:day:offset:) -> ClosedRange<Date>?` | `SleepWindowTests.crossesMidnight`, `.nilWithoutBedtime` |
| Today-line label "today" vs "now" | `.subtitle` is action text **or** a system sentence (`AppCoreConstants.Subtitle.awaitingScore` "Awaiting WHOOP score" / `.awaitingNightData` "Waiting on sleep data" / `.needsReauth` "Reconnect WHOOP"); `firstRun`/`setup`/`notice`/`pendingStart` are "now" | `TodayLineLabel.kind(for: SceneChromeState, language:) -> .today / .now` | `TodayLineLabelTests.systemSentenceReadsAsNow`, `.actionReadsAsToday` |
| Micro-mark domain | The mock uses hand-picked 34–62 and 30–46. This is a layout rule, not an algorithm. | `MicroMarkDomain.range(band:value:reference:)` (e.g. band ± one band-width, widened to include value and reference) | `MicroMarkDomainTests.containsValueAndBand` |
| Confidence marks | high 3, medium 2, low 1; decision 10 "Early estimate" 1 | `ConfidenceTally.marks(_ level: ConfidenceLevel?) -> Int?` + `.earlyEstimate = 1` | `ConfidenceTallyTests.levels` |

---

## 4. Home — four readouts, every state

The mock states come from `field-notebook.html` (BASE) and `night-and-home-states.html` (`FIRST`, `CALIB`, `STEEP`, `AW_WAIT`, `AW_SYNC`, `NIGHT`).
In "Report" below, `R` = `TodayReport.pick(...)` and `S` = `ScenePort.latestSceneSnapshot()` expanded at now.

### 4.0 Header, picture, today line, actions

| Readout (exact mock text) | Port.member | Underlying field | Status |
|---|---|---|---|
| Date "Thu, Oct 9" | — | clock | A |
| Picture | `ScenePort.latestSceneSnapshot` → `SceneScreenModel.parameters(at:)` | `SceneParameters` | A |
| Today line "A 25-min walk will do" / "Take it easy today" | `SceneScreenModel.chrome` → `.subtitle(String)` | `SceneTimelineBuilder.parameters(at:snapshot:).subtitle` (action A–E or system sentence; `eveningSubtitle` after 20:00) | A |
| "now · Waiting on sleep data" | same | `AppCoreConstants.Subtitle.awaitingNightData` (Apple nights) / `.awaitingScore` "Awaiting WHOOP score" | A (+ D label kind) |
| "now · Getting your history from WHOOP" + pen rule (`progress: [58, '52 of 90 days read']`) | `chrome == .firstRun(.fetchingHistory)` | key `scene.firstRun.fetchingHistory` = "Getting your history" (no device name, R-P6-36); fill fraction → §8b | A text / **P** fill |
| First-run "waiting" | `.firstRun(.waitingForFirstScore)` | `scene.firstRun.waitingForFirstScore` = "Your first hillside arrives after tomorrow morning's data" | A |
| "Start focus" / "End focus" | `SceneScreenModel.isSessionActive` | `FocusSessionState.isEnded` | A; kind → §8c |
| "How do you feel?" | `CheckInModel(port: CheckInPort)` | — | A |

### 4.1 Slope entry

| Part | Mock (BASE / STEEP / FIRST / AW_WAIT) | Port.member | Underlying field | Status |
|---|---|---|---|---|
| Tier | "Gentle slope · Steady" / "Steep slope · Recover" | `InsightsPort.reports(days:)` → R | `R.readiness.displayTier` → `SlopeTier(tier:)` (public, `Sources/SceneEngine/SlopeTier.swift`). Cross-check `S.base.slopeTier` (same source, R-P7-3). | A. Words: slope word = `SceneVocabulary.slopeWord` ("Gentle slope"); **tier words Go/Steady/Care/Recover have no catalog copy** (only InspectCore literals) → new keys |
| Stamp "since Oct 3" / "since Oct 7" | | `reports(days: today−60…today)` | walk back over reports with `readiness != nil`, same `displayTier`; skip haze-full days (non-evaluable, as `ContributorRanker.tierChange`). `tierChange.evaluableDaysHeld` is a count, not a date. | **D** `SlopeRun.since(_ reports:) -> LocalDay?`; tests `SlopeRunTests.skipsHazeDays`, `.stopsAtTierChange`, `.usesWakeDayForLabel` |
| Value "46 ms" / "34 ms" | | R | `exp(R.readiness.rolling7LnRMSSD)` | **D** (ln→ms) |
| Unit / measure | ms (SDNN on SDNN-only Apple nights) | `series(.hrv, days:)` | last valued `SeriesPoint.hrvMeasure == .sdnn` | A (caption must say SDNN, T38) |
| Usual "usual 41–55" + hatched band in the mark | | R | `exp(R.readiness.band)`. **Nil until enriched** → fallback `series(.hrv).points.last(where: band != nil).band` (same `swc28`) | **D** |
| Micro-mark domain | `markRange(34, 62, …)` / `(26, 62, …)` | — | layout | **D** (`MicroMarkDomain`) |
| Not-yet title / context | FIRST: "After tomorrow morning's score" · "dashed until then"; AW_WAIT: "On hold until last night's data" · "dashed for now"; value "—", dashed mark | R + S | `R == nil` or `R.haze.isFull` or `R.readiness == nil` or `S.base.sketch.contains(.dashedGround)`; reason from `R.haze.reasons` | A. Copy new; **"…morning's score" conflicts with R-P6-36** (the existing key says "data") |
| a11y | "Slope, Gentle slope · Steady. Open details" / "Slope, not yet: …" | — | copy | — |

### 4.2 Weather entry

| Part | Mock | Port.member | Underlying field | Status |
|---|---|---|---|---|
| Margin icon | `weather-clear` / `weather-rain` / `pending` | `ScenePort.latestSceneSnapshot` | `SceneTimelineBuilder.parameters(at: now, snapshot:).weather` (nil or `.emptySky` → `pending`) | A |
| Stamp "10:00 AM" / "2:40 PM" | | same | `S.generatedAt` (the timeline is rebuilt at every refresh) | A |
| Title "Clear until 2:10 PM" / "Rain until 4:30 PM" | | same | current weather + first `weatherTimeline` transition with `at > now` | **D** `WeatherReadout.make(snapshot:at:)`; tests `WeatherReadoutTests.untilNextTransition`, `.emptySkyIsPending`, `.noFurtherChange` |
| Value "4h 10m" / "1h 50m" | | same | `nextTransition.at − now` | **D**. **U** when there is no later transition (the timeline ends at the habitual bedtime; after it the sky stays): copy needed, e.g. "for the rest of the day" |
| Strip `markStrip([[250,'clear'],[230,'cloud']])` (8 h) | | same | timeline clipped to [now, now + 8 h] | **D**; the right edge beyond the timeline end is **M** (§5.2) |
| Context "hit rate 72%" | | `ExperimentStatusPort.forecastScorecard()` | `.forecast.rate` | A. Nil (< 20 scored labels): **U** short copy (from `ForecastScorecardCopy.notEnough`, "…once there are {N} ratings…", N = 21) |
| Not-yet | FIRST "Starts tomorrow morning" · "from when you wake"; AW_WAIT "Starts with last night's sleep" · "after the sync" | S | `S.base.sketch.contains(.emptySky)` / `weather == nil` | A (copy new) |

### 4.3 Body age entry (default hidden, decision 4)

| Part | Mock | Port.member | Underlying field | Status |
|---|---|---|---|---|
| Hidden state | "Hidden for privacy" · veil "Tap to show" · ctx "updates Mondays" | `SettingsPort.preferences` | `hidesAgeLine` (default **false**), `bodyAgeOptOut`, `effectivelyHidesAgeLine` (`Sources/AppCore/Settings/AppPreferences.swift:12,30,53`) | A. **U**: whether "Tap to show" persists (needs a stored flag = AppCore change, or a default flip of `hidesAgeLine`) and how it relates to the widget age line, which reads the same key (`WidgetCore/AgeLinePreference.swift`) |
| Stamp "Mon, Oct 6" | | R | `R.bodyAge.weekIndex` → Monday | **D** `WeekIndexDate` |
| Shown value "37 yrs" | | R + `HealthAccessPort.healthFacts` | `actualAge + R.bodyAge.displayDelta` | **D** `BodyAgeFigures.make(summary:actualAge:)` |
| Shown context "range 35–39" + `markRange(30,46,35,39,37, ref 40)` | | same | `actualAge + interval` rounded half away from zero, widened to contain the point (the `AgeLineFormatter.ageLine` rule **without** the daily status term) | **D**; test `BodyAgeFiguresTests.roundsHalfAwayFromZeroAndContainsPoint` |
| Shown title "3 yrs younger than 40" | | R | `R.bodyAge.presentation` | A. **Conflict:** Δ = −3 is `.onParWithPeers` (R-P7-33), so the title must be on-par wording. Younger/older wording only at \|Δ\| ≥ 5. |
| Calibrating (decision 10) | CALIB: "Calibrating · about 3 more weeks" · "2 of 4" · `markSteps(2,4)` · "checks passed" | **none** | `AgeWeeklyEvent.estimate` + `.gate`; settlement `ageDelta` / `baselineAge*` | **P** → §8a. "about 3 more weeks" is **U** (not approved; would be a new rule) |
| First run | "Calibrating" · "a few weeks" | R | `R.bodyAge == nil` + no `ageWeekly` event yet | A / P |
| Opted out | not drawn | `SettingsPort.preferences.bodyAgeOptOut` | — | **U** (omit the entry, or a quiet "Off" entry) |
| Actual age unknown | not drawn | `healthFacts == nil` or no `dateOfBirth` | — | **U** (fall back to Δ-only wording) |

### 4.4 Today's road entry

| Part | Mock | Port.member | Underlying field | Status |
|---|---|---|---|---|
| Title "62% of today's road" (38%, 71%, 7%, 24%) | | `SceneScreenModel.parameters(at: now)` | `.position` (u; already includes the session walking Δu) | A (round(u × 100) is a new numeric rendering, allowed by D-UI-8) |
| Stamp "10:00 AM" | | S | `S.generatedAt` | A |
| Value "6,240 steps" | | **none** | `SceneInputsBuilder.stepsNow(buckets:)`, computed in `SceneService.writeSnapshot` (`Sources/AppCore/Scene/SceneService.swift:500`) and never stored. `series(.steps)` = closed days only. | **M** → §9 `ScenePort.todayDetail()` |
| Mark `markRoad(0.62)` | solid to u, dashed rest (**not** û) | same as title | u | A |
| Context "slept 7 h 20 min" / "slept 5 h 50 min" | | R | `R.coverage.asleepHours` (TST, the quantity the road's sleep term uses) | A. Note: the mock pairs 7 h 20 with an 11:10 PM–6:30 AM window (= in bed). Real TST < in-bed. |
| Not-yet / partial | FIRST "steps only so far"; AW_WAIT "sleep not in yet" | R + (M) | `R == nil` or `!R.coverage.sleepDetected`; steps nil = no steps from wake (the figure is a sketch and u is fixed at 0) | A / M |

---

## 5. Detail pages

The frame is shared (`top()` + body). The stamp, title and figure follow the entry.

### 5.1 Slope page (`slopeSheet`, `slopeWaitSheet`)

| Readout (mock) | Port.member | Field | Status |
|---|---|---|---|
| Stamp "since Fri, Oct 3" | `reports(days:)` | `SlopeRun.since` | D |
| Tier scale, current ring (`TIERS` Flat·Go, Gentle·Steady, Uphill·Care, Steep·Recover) | R | `readiness.displayTier` | A (copy new) |
| Big "46 ms" + "Heart rate variability, 7-night average" | R | `exp(rolling7LnRMSSD)` | D. SDNN caption variant (A via `hrvMeasure`) |
| "High confidence" (3 marks) | R | `R.confidence` | A (nil when haze is full → no marks) |
| Fact "Your usual range 41–55 ms · Within range" / "Below range" | R | `exp(band)`; word from `readiness.bandPosition` (≤ −1 below, ≥ +1 above, else within) | **D** `SlopeReadout.bandWord`. Note: the tier has hysteresis (1.1w/0.9w) and display adjustments (low confidence, off-signal, acute), so "Within range" can sit next to "Steep · Recover". The fact is about HRV, not the tier. Keep the wording factual. |
| Fact "Sleeping heart rate 54 bpm · Last night" | `series(.sleepingHeartRate, days: R.day...R.day)` | `points.last?.value` | A (one extra call; a contributor carries it only when it is one) |
| Wait fact "Your usual range 41–55 ms · From your past 4 weeks"; "Last night's HRV — · Not in yet" | `series(.hrv)` | last band; today's value nil | A/D |
| Chart "Last 28 nights", meta "Sep 12 – Oct 9" | `series(.hrv, days: today−28...today−1)` | `value` (ms dots), `rolling7` (ln → exp line), `band` (ln → exp, **per night**; the mock draws one constant band), `outlier` / `excludedFromBaseline`, `annotationIDs` (travel, device change, revision…) | D (exp); decide per-night ribbon vs latest band |
| End label "46"; pencil note "within your usual" / "below your usual" / "not in yet" | R | `bandPosition` word; last value nil | D |
| aria "Nightly HRV over the last 28 nights … ends at 46 ms, inside your usual range of 41 to 55 ms." | same | numbers above | D (copy with placeholders) |
| Wait lead "Last night's data hasn't come in yet, so today's reading is on hold." | R or chrome | `ReportCopy.hazeAwaitingScore` (exact) | A (Insights `LocalizedCopy`; or a catalog key with the same text) |
| "How it's figured" / "Why it waits" | — | copy | — |
| Data source rows (+ "Data by WHOOP", decision 7) | `WhoopConnectionPort.nightSource` | §8d | D |
| Not in mock but available | R | `readiness.contributors` + `driver` (`ReportCopy+Readiness`: "No clear driver today", "Worth noting"…), `offSignal`, `dataNotes`, `revision` | A (optional; the "why" layer of D-UI-8) |

### 5.2 Weather page (`weatherSheet`, `weatherWaitSheet`)

| Readout (mock) | Port.member | Field | Status |
|---|---|---|---|
| Stamp "forecast at 10:00 AM" | S | `generatedAt` | A |
| Title "Clear until 2:10 PM" | S | `WeatherReadout` | D |
| Big "4h 10m" · "Focus time left before the afternoon dip" (clear) / "1h 50m" · "Until the dip lifts" (rain) | S | next transition − now | D; **cloudy-state caption U**. "afternoon dip" is copy, not a computed fact: the next change may be morning or evening. |
| "Medium confidence" | — | — | **U** (no forecast confidence in code) → recommend omit |
| Fact "Then cloudy 2:10 PM · A dip until 8:00 PM"; "Rain 8:00 PM · In a dip. A walk helps." (rain state: "Then cloudy 4:30 PM · Lighter until 7:50 PM"; "Rain again 7:50 PM · Into the evening") | S | the next two transitions in `weatherTimeline` | D (`WeatherReadout.nextTwo`) |
| Chart "Rest of today", meta "10 AM – 10 PM"; washes, "Now", markers | S | timeline from now to **timeline end** | D for the segments; **end = M**: the timeline runs to the habitual bedtime (`SceneInputsBuilder.habitualBedtimeSecondsOfDay`, or wake + 16 h), which is not in the snapshot |
| Cut "less sure" after 6 PM | — | — | **U** (no certainty concept; the 3-hour window feeds only the Live Activity `upcomingWeather`) → recommend omit |
| "How often it's right", meta "48 of your ratings"; bars "This forecast" 72%, "Always “cloudy”" 51% | `ExperimentStatusPort.forecastScorecard()` | `labels`, `forecast.rate`, `alwaysCloudy.rate` (`persistence.rate` also exists; Methods shows it) | A |
| Small "Guessing “cloudy” every time would be right 51% … The forecast has to beat that to be worth showing." | — | — | **Copy conflict**: nothing hides the forecast when it loses (R-P7-F6 "只记录与报告"). Reword. |
| Source "Your ratings · 48 focus check-ins since Aug 20" | scorecard | `labels` | A for the count; "since Aug 20" = first label date is **not stored** (P/U) → drop the date. Labels = focus self-ratings ∪ feel check-ins, so "focus check-ins" is inaccurate. |
| Wait: "Woke up —", "Slept —" | R + `series(.bedtime)` | wake = `SleepWindow` end; slept = `asleepHours` | D |
| Data source rows | `nightSource` | §8d | D |

### 5.3 Body age page (`bodySheet(st)`, `calibSheet`)

| Readout (mock) | Port.member | Field | Status |
|---|---|---|---|
| Stamp "updated Mon, Oct 6" | R | `bodyAge.weekIndex` | D (Monday label; the estimate itself is computed at the first settlement after Monday 00:00) |
| Title "3 yrs younger than 40" / hidden "Body age is hidden" | R | `presentation` | A (**R-P7-33**: on-par wording for \|Δ\| ≤ 4) |
| Big "37 yrs" · "Compared with people your age and sex" | R + `healthFacts` | `BodyAgeFigures` | D |
| "Medium confidence" | — | — | **U**. Body age has no confidence; only `SceneParameters.figureOpacity` from the interval half-width. Recommend omit, except "Early estimate" (1 mark, decision 10). |
| Fact "Likely range 35–39 yrs" (decision 4: values only, no "About 2 yrs either way") | R | `interval` + actual age | D |
| Fact "Your age 40 yrs · By the calendar" | `HealthAccessPort.healthFacts?.dateOfBirth` | `UserProfileBuilder.ageYears` | D |
| Chart "Last 12 weeks", meta "Jul 21 – Oct 6"; reference "your age"; hatched "Likely range" | `series(.bodyAge, days: 12 weeks)` | weekly `value` = **integer** `displayDelta` (lagged); `uncertainty` = Δ interval; `band` = on-par ±4; calibrating weeks absent; **not filtered by opt-out** | D (+ actual age). The mock's decimal centres (38.6 → 37.0) are not in the series. The decimal `ageDelta` exists only in settlements (P). **Design-rule conflict:** D-UI-9 hatching means "usual range or hidden" only, so a hatched *likely* range is a third meaning. The series' own `band` (on par ±4) is the natural "usual" band. |
| Hidden chart "Hidden with the number" | `preferences` | — | A |
| "What moves it": Cardio fitness "44" helps · Sleeping heart rate "54 bpm" helps · Sleep regularity "82" neutral · Walking speed "–" not counted | **none** | `AgeWeeklyEvent.estimate.contributions` (`years` sign; `weight == 0` (walking speed under 50) or `isGreyed` → not counted). **Metric values are not in the event:** `deviation = clamped(value + offset) − reference`. | **P** for the rows; values **U/P**: either reconstruct `value = deviation + reference` from public `AgeParameters` references (VO₂ via the HUNT norm, which needs age and sex; RHR = 60/64 or `ProfileSettings` override; SRI 81; walking 1.3) in a pure function, or show effect words only. **"neutral" threshold U**. A fifth row, **systolic BP**, is live since 2026-10-08 (≥ 3 readings in 30 days) and is not in the mock. |
| "Hide on Home again" / "Show" | `SettingsPort.updatePreferences` | `hidesAgeLine` | A (semantics U, see 4.3) |
| Calibrating: title "Calibrating · about 3 more weeks"; big "2 of 4" · "Checks passed. Walking speed sets the wait." | none | gate counts | **P** (§8a); "about 3 more weeks" and "sets the wait" are **U** (not approved) |
| Checklist rows: "Scored nights · Overnight HRV and heart rate · 21 of 21"; "Sleep regularity · Weeks with enough nights · 4 of 4 wks"; "Cardio fitness · VO₂ max estimates from the watch · 2 of 3 · one more"; "Walking speed · Weeks with walking data, of the last 8 · 1 of 4 wks · ~3 more weeks" | none | `CalibrationGateInputs` + `AgeParameters.Display.CalibrationExit` (21, 4, 3, 4, 56) | **P**; "one more" is D (required − count); "~3 more weeks" is **U** |
| Small "If a watch reading still hasn't come in 8 weeks after your first scored night, it stops holding things up." | none | `daysSinceFirstScored ≥ 56 && windowCount == 0` → waived | P (the copy matches the code: VO₂ and walking-speed gates only) |
| "Last 12 weeks · No age line yet" | `series(.bodyAge)` empty | — | A |
| Early estimate (decision 10; not in mock) | none | `estimate.delta`, `estimate.interval` | **P** (§8a) |
| Data source rows | `nightSource` | §8d | D |

### 5.4 Today's road page (`roadSheet`)

| Readout (mock) | Port.member | Field | Status |
|---|---|---|---|
| Stamp "10:00 AM"; title "62% of today's road" | S / model | `generatedAt`, u | A |
| Big "6,240" · "Steps so far today" | none | `stepsNow` | **M** |
| "High confidence" / "Low" (first run) / "Medium" (Apple, before sync) | — | — | **U** → recommend omit |
| Fact "Slept 7 h 20 min · 11:10 PM – 6:30 AM" | R + `series(.bedtime)` | `asleepHours`; window = `SleepWindow` | D (see the TST vs in-bed note in 4.4) |
| Fact "By bedtime ~9,100 steps · At today's pace, by 11 PM" | none | `steps_proj = min(stepCap, stepsNow + rate₁₂₀ × minutes to habitual bedtime)`; only û is stored (and hidden when û − u ≤ 0.05) | **M** |
| Chart "Steps today", meta "6 AM – 11 PM": cumulative area, dashed projection, grid "5k"/"10k" | none | 5-min `ActivityBucket`s, `rate₁₂₀`, habitual bedtime, `ladder.stepCap` (10,000, or **8,000 at ≥ 60**) | **M** |
| aria "Steps today: 6,240 by 10:00 AM. At today's pace, about 9,100 by 11 PM." | none | same | M |
| "How it's figured" (+ first-run variant "Until Longroad knows your usual day, … against a typical one"; the code uses the reference ladder, T36: matches) | — | copy | — |
| Data source rows | `nightSource` | §8d | D |

### 5.5 First-run detail sheet (`firstSheet`, any entry while history imports)

| Readout | Status |
|---|---|
| "Your first hillside arrives after tomorrow morning's score" | **R-P6-36 conflict** ("data", not "score"; the existing key `scene.firstRun.waitingForFirstScore` already says data) |
| "Getting your history", meta "52 of 90 days"; bars "From WHOOP 52", "From Apple Health 90"; "Days read, of the last 90." | **Decision 11 overrides**: no numbers. A thin rule only, fed by `BackfillProgress` (P, §8b). The per-source split (WHOOP vs Apple days) is available in the record (`daysCovered` per resource vs `dailiesIngested`) but would print numbers. |
| "What comes when" rows; "Once there's enough data, body age appears…" | copy; must change with decision 10 (an early estimate appears during calibration) |

---

## 6. Focus, check-in, notification landing, Live Activity

Full copy and component detail: `map-mock-focus.md`. Data only here.

| Surface · readout (mock) | Port.member | Field | Status |
|---|---|---|---|
| Session entry label "Reading" / "Walk break" / "Exercising" | `SceneScreenModel.panel(at:)` | `FocusPanelState.progress.stage` → `SessionProgress.title(_:)` | A |
| Stamp "since 10:02 AM" | same | `progress.interval.lowerBound` | A |
| Page / road fill (no digits, decision 2) | same | `FocusPanelState.fraction(of:at:)` (static, **internal**) | D (make public, or recompute from `progress.interval`) |
| Bucket words "Just started" / "Halfway through" / "Almost done" | same | `bucket: ProgressBucket` (< 1/3, < 2/3, else) | A |
| "· then walk 5 min" | `SceneScreenModel.session` | the next walk `Segment` in `plannedSegments` | **D** `FocusPanelState.nextWalkMinutes` (pure); test `FocusPanelStateTests.nextWalkMinutesFromPlan` |
| Walk break "· then back to the book"; "How did that reading stretch feel?" | `panel.segmentRating` | `SegmentRatingPrompt` | A |
| "Noted for that reading stretch: Good" | — | model collapses at once (`ratedSegmentPrompts`) | view-local state |
| Exercise trail position (no end) | `progress.interval` (start … 4 h timeout) | — | D (presentation rule needed) |
| Ended sheet stamp "10:02 – 11:47 AM" | `SceneScreenModel.session` | `start`, `end` | A |
| Ended title = cost sentence | `endSheet: SessionEndSummary` | `.sentence` | A |
| Facts "Seated 95 min · 3 stretches", "Heart rate +8 bpm · over your usual", "After walks ≤5 min · back to usual"; exercise "Heart rate +22 bpm", "Session 48 min · wrapped up on its own" | `session.cost: FocusCost` + `plannedSegments`, `endReason` | `seatedMinutes`, `elevationBPM` (only if `hasSufficientHRCoverage`), `recoveryMinutes` | **D** `SessionEndFacts.make(state:)`; "≤5" is the band ceiling `FocusConstants.Cost.recoveryFastMax`, not a measurement (decide) |
| Check-in stamp "10:00 AM"; "Morning check-in" | `CheckInPort.latestCheckInToday()` | `FeelCheckIn.recordedAt`, `.slot` | A (3 slot strings) |
| "How you felt this morning matches today's reading" / "better than" / "worse than" | `InsightsPort.reports(days:)` → R | `R.feel.agreement` (`FeelAgreement`; `.noData` needs a 4th text) | A, but the check-in model needs `InsightsPort` (the model takes only `CheckInPort` today) |
| "On 14 of your last 20 mornings, how you felt matched the reading." | `InsightsPort.feelAgreement()` | `stats.count`, `stats.agreeRate` (report exists only after ≥ 60 total check-ins) | A (hide when nil) |
| "on since Oct 9 · ends by itself Oct 23" | `CheckInPort.activeUnwellTag()` | `UserStateTag` first day + `maximumOpenDays` (14, counting the start day → +13) | D |
| Landing label "Weekly summary" / "Strain alert"; title; body | `SceneScreenModel.landing` | `NotificationLanding.kind`, `title`, `body` | A |
| Landing stamp "Sun, Oct 5" / "7:12 AM" | — | not on `NotificationLanding` (resolver has `record.deliverAt`) | **P** (add `deliverAt` to the AppCore type), or D from the id |
| Landing measure "98 bpm" + 4 Sundays + "92 on Sep 14" (weekly); "61 bpm" + 7 nights + "usual 50–56" (strain) | `weeklyDigest(weekIndex:)` (`charts: [MetricID]`, `pushedFindingKey`), `series(_:days:)`, `report(for:)` | weekly index / cycle id parsed from `notificationID` (`weekly.<n>` / `acute.<cycleID>`); band = `series(.sleepingHeartRate).band` (lagged typical range) | **D** `LandingMeasure.make(...)`. The weekly digest window is 8 weeks, not the mock's 3. |
| Live Activity "Clouds at 2:10 PM" / "Rain at 8:00 PM" | (widget) `LiveActivityContent.upcomingWeather` (3 h) | — | A (WidgetCore) |
| Live Activity end stamp "10:02 – 11:47 AM" | — | `LiveActivityContent` has no times after the end | P (FocusSession contract) — or omit |

---

## 7. Settings, Methods, Paywall/Locked, Onboarding (data-bearing parts only)

Full copy and states: `map-mock-unlock-settings.md`, `map-mock-onboarding.md`.

| Readout (mock) | Port.member | Field | Status |
|---|---|---|---|
| Free trial "ends Oct 18", "day 6 of 14", "ended Oct 9", "paused since Oct 9" | `EntitlementPort.entitlement` | `trialActive(until:)`, `trialExpired(endedAt:)`, `revoked(at:)`; `AppCoreConstants.Entitlement.trialLength` = 14 d | **D** `TrialDates.make(_:now:)` |
| Price "$8.99" | `EntitlementPort.entitlementProducts()` → `PaywallOffer` | `displayPrice` | A (Settings never loads products today) |
| Night data "WHOOP" / "Apple Watch"; stamp "now WHOOP" | `WhoopConnectionPort.nightSource` | — | A |
| WHOOP "Connected" | `whoopState` | — | A ("connected 10:02 AM" time: not stored → drop) |
| Sex / Birth year "from Health" | `HealthAccessPort.healthFacts` → `ProfileFactsDisplay` | — | A |
| Region, VO₂ calibration "not calibrated", Sleeping RHR reference "60 bpm · Default for men." | `SettingsPort.profileSettings` | `region`, `vo2MaxCalibration`, RHR override ?? `AgeParameters…referenceMale/Female` (60/64) | A/D |
| Personal experiment "Still watching (38/60)" | `ExperimentStatusPort.experimentStatus()` | `ExperimentFactorDisplay.Status.observing(n:needed:reason:)` (per factor) | A (plus a rule when the two factors' n differ) |
| Walk rhythm "today · 40 + 5 min" | `ScenePort.latestSceneSnapshot` → `base.slopeTier` → `RhythmTableModel.rhythm(for:)` | — | D (SlopeTier ↔ StatusTier mapping) |
| Methods § 9 bars 72 / 58 / 51 %, "Scored every 4 weeks, last on Mon, Oct 6" | `forecastScorecard()` | `forecast/persistence/alwaysCloudy.rate`, `evaluatedAt` | A (`MethodsModel` exposes only `forecastLines: [String]?` → add fields) |
| Methods § 10 coefficient table | — | `AgeParameters` constants; **the SRI row in the mock is stale** (quintile knots since AgeEngine 3.4.0) | A/U |
| Methods § 22 experiment | `experimentStatus()` | `ExperimentDisplay` | A |
| Onboarding profile facts / health requested | `HealthAccessPort` | — | A |

---

## 8. The five specific questions

### 8a. Decision 10: early estimate and the four-gate checklist during calibration

**What the engine computes.** `WeeklyAgeUpdater.update` (`Sources/AgeEngine/WeeklyAgeUpdater.swift:14–37`) always
computes `contributions` → `delta` (centre, b 0.09, r mid, shrink and ±10 clamp) and `interval` (`AgeIntervalPropagator`).
It sets `isCalibrating = gateIsCalibrating && lag.displayedDelta == nil`, and only then nils `displayedDelta`. So
**`BaselineAgeEstimate.delta` and `.interval` exist every week while calibrating.** Once calibration has been released it is
latched (it never re-enters calibration).

**Where they are persisted (and nowhere else):**

| Store | Fields | Written by | Notes |
|---|---|---|---|
| `DailySettlementSnapshot` (every settlement) | `ageDelta`, `baselineAgeLower`, `baselineAgeUpper` (Δ years), `ageIsCalibrating`, `ageDisplayDelta` (nil while calibrating), `ageWeekIndex`, `ageEngineVersion` | `SettlementCoordinator.swift:795–806` from `settlement.weekly` | Skeleton rows (no age service / no profile) default to `0, 0…0, calibrating, week 0, version ""` → must not be read as an estimate |
| `ageWeekly` event (`AgeWeeklyEvent`, once per age week, plus a recompute on an AgeEngine bump or backfill invalidation) | `estimate` (delta, interval, displayedDelta, isCalibrating, **contributions**), **`gate: CalibrationGateInputs`** (the six counts), `bodyShape`, `vo2` | `AgeService.persistWeekly` (`Sources/Ingestion/Age/AgeService.swift:343`), plain `JSONEncoder` (sortedKeys) → decode with plain `JSONDecoder()` | **The only place the gate counts and contributions live.** `_ageWeekly` state row = private `WeeklyRecord{estimate, scoredNights ledger}` (no gate). |
| Scene snapshot | `ageLine` = "Calibrating" (`AgeLineText.calibrating`), `sketch` has `figureSketch` + `lockedBody`, `figureOpacity` from the half-width | `SceneService` | text only, no numbers |

**Reachable through any port? No.**
- `InsightsPort.report(for:)` / `reports(days:)` → `DailyReport.bodyAge` is nil while calibrating (`InsightsInputsBuilder.bodyAge`, `Sources/AppCore/Insights/InsightsInputsBuilder.swift:16–25`: `guard !settlement.ageIsCalibrating, let delta = settlement.ageDisplayDelta`).
- `InsightsPort.series(.bodyAge)` skips settlements where `ageIsCalibrating || ageDisplayDelta == nil` (`SeriesInputsAssembler.weeklyBodyAge`, `Sources/Ingestion/Reports/SeriesInputsAssembler.swift:107–125`).
- `DailyReport.haze` carries `.partial([.bodyAgeCalibrating])`. That says it is calibrating, but carries no numbers or counts.
- `ScenePort`: only the text "Calibrating" and the sketch flags.

**Per-gate pass/fail.** `CalibrationGate.isCalibrating(...)` is public, but `gatePasses(windowCount:totalCount:required:windowElapsed:)`
is **internal** (`Sources/AgeEngine/CalibrationGate.swift:41`), and the engine package must not change. A no-algorithm workaround
in AppPresentation probes each gate through the public API by saturating the other three with the public thresholds
`AgeParameters.Display.CalibrationExit` (`scoredNights 21`, `sriValidWeeks 4`, `vo2MaxSamples 3`, `walkingSpeedWeeks 4`,
`sampleWindowDays 56`). Example: VO₂ passes ⇔ `!isCalibrating(vo2: c.vo2MaxSamples, total: c.vo2MaxSamplesTotal, scored: 21, sri: 4, walking: 4, days: c.daysSinceFirstScored)`.
That reuses the engine's own logic and duplicates nothing. The "waived" state = window count 0 and `daysSinceFirstScored ≥ 56`.

**Minimal addition.**

```swift
// Sources/AppPresentation/Ports/InsightsPort.swift (append)
/// 最新一条身体年龄周更（`ageWeekly` 事件：周估计——校准中也有中心值与区间——与校准门六个计数）。关闭身体年龄、没有档案或还没周更为 nil。
func latestAgeWeekly() async -> AgeWeeklyEvent?
```
- Conformance `App/Ports/AppEnvironment+InsightsPort.swift`: `try await store.events(kind: AgeService.weeklyEventKind)`, decode `AgeWeeklyEvent` with `JSONDecoder()`, take the max by `(weekIndex, recordedAt)`, return nil when `AppPreferences.load(from: defaults).bodyAgeOptOut`. This is the same pattern as `feelAgreement()` and `ForecastCalibrationJob.latestScorecard`. No AppCore change.
- `Package.swift`: add `"AgeEngine"` to `AppPresentation` dependencies (and the test target), because the views and pure functions touch `MetricContribution` / `AgeInterval`. The file's own comment asks for explicit deps.
- New `FakeInsightsPort` (`Tests/AppPresentationTests/Fakes/FakeInsightsPort.swift`).

**Pure functions + tests** (`Sources/AppPresentation/Readouts/`):

| Function | Rule | Tests |
|---|---|---|
| `EarlyBodyAgeEstimate.make(event:actualAge:optedOut:) -> (point: Int, lower: Int, upper: Int, presentation: BodyAgePresentation)?` | Only when `estimate.isCalibrating`, at least one contribution `!isGreyed` (all-missing gives Δ 0, interval 0…0) and the actual age is known; point = actualAge + round-half-away(delta); bounds as `BodyAgeFigures`; presentation = `BodyAgePresentation.classify(displayDelta: round(delta))` | `EarlyBodyAgeEstimateTests.calibratingShowsCentreAndInterval`, `.allGreyedGivesNil`, `.optedOutGivesNil`, `.releasedWeekIsNotEarly` |
| `CalibrationChecklist.rows(_ gate: CalibrationGateInputs) -> [Row]` (`.scoredNights(n, of: 21)`, `.sleepRegularity(n, of: 4)`, `.cardioFitness(window: n, total: m, of: 3, waived:)`, `.walkingSpeed(n, of: 4, waived:)`, each `.done / .waiting / .waived`) + `passedCount` | probe through `CalibrationGate.isCalibrating` (above) | `CalibrationChecklistTests.matchesEngineGate` (for random counts, `passedCount == 4 ⇔ !isCalibrating`), `.vo2NeedsWindowAndTotal`, `.waiverAfter56DaysWithZeroSamples` |

**Caveats for the plan:** the counts are "as of the weekly update" (Monday), which is the snapshot the engine judged. The Home stamp
"Mon, Oct 6" fits that. The spec (6.4, §14 "校准中不显示年龄") and the comment on `BodyAgeSummary` ("关闭或校准中报告里没有它")
must be revised. The mock's "about 3 more weeks", "~3 more weeks" and "Walking speed sets the wait" are not approved and would
be a new rule (U).

### 8b. Decision 11: backfill progress (fraction)

- **Exists:** `BackfillService.progress() async -> BackfillProgress?` (public, `Sources/Ingestion/Backfill/BackfillService.swift:162`). `AppEnvironment.backfill` (`App/AppEnvironment.swift:163`). Per-resource `BackfillResourceProgress.daysCovered(windowEnd:windowDays:)` (`BackfillResourceProgress.swift:23`). `dailiesIngested` / `dailiesUnavailable` / `dailiesFailed`. `BackfillPlanner.windowDays = 90`. The debug digest already renders "WHOOP <resource> x/90 天" and "Apple 日聚合 n/90" (`Sources/AppCore/Diagnostics/DebugDigest.swift:110–119`).
- **Port today:** `ScenePort.backfillPhase() -> BackfillProgress.Phase?` only. No backfill event carries a fraction (`BackfillEvent` is the completion summary).
- **Minimal addition** (replace, don't add beside): `ScenePort.backfillProgress() async -> BackfillProgress?` replaces `backfillPhase()`. Conformance: `await backfill.progress()`. `SceneScreenModel` keeps the record and passes `.phase` to `SceneChromeInputs` (unchanged). Update `FakeScenePort` and the `SceneChromeTests` / `SceneScreenModelTests` helpers.
- **Pure function:** `BackfillFill.fraction(_ p: BackfillProgress) -> Double?`. nil when `isFinished`. `.whoop`: the mean of the four resources' `daysCovered/90` (done = 1) × w₁. `.health`: w₁ + (`dailiesIngested + dailiesUnavailable + dailiesFailed`)/90 clamped × w₂. `.replay`: w₁ + w₂ + small constant. The phase weights are a presentation constant to write down. Tests: `BackfillFillTests.monotoneAcrossPhases`, `.whoopPhaseAveragesResources`, `.finishedIsNil`, `.appleNightSourceUsesSamePhases`.
- **Reachability risk (must fix in the same step):** `SceneChrome.firstRun` returns nil when `hasSnapshot`, and since T36 `SceneService` writes snapshots without a settlement (`AppCoreConstants.Scene.unsettledCycleID`). `SceneScreenModel.load()` also reads the backfill only when `snapshot == nil`. So the decision-11 line can disappear the moment a position refresh writes the first unsettled snapshot, while the backfill is still running. Fix inside AppPresentation (pure function `SceneChrome.firstRun` + model load), with a test `SceneChromeTests.fetchingHistoryShowsEvenWithUnsettledSnapshot`. Owner-visible because R-P6-24 changes anyway (decision 11 adds the line).
- Copy: "Getting your history from WHOOP" names the device. The existing key is device-neutral (R-P6-36). Keep it neutral, or branch on `nightSource`.

### 8c. Decision 1: reading vs exercise for the Home "Start focus" button

- **The widget logic to reuse:**
  1. `Widget/Views/FocusButton.swift` → `Button(intent: ToggleFocusIntent(buttonShowsEnd: focusActive))`.
  2. → (app process) `App/Intents/FocusIntentHandler.toggle(buttonShowsEnd:)` (refuses the start when `startRefusal()` is set).
  3. → `AppCore.FocusToggle.perform(buttonShowsEnd:on:now:)` (`Sources/AppCore/Focus/FocusToggle.swift:38`) → `focus.start(kind: nil, rhythm: nil, route: .widgetButton)`.
  4. → `FocusSessionService.performStart`: `resolvedKind = kind ?? (await scene.recognitionState().current == .exercising ? .exercise : .reading)` (`Sources/AppCore/Focus/FocusSessionService.swift:109–114`).
- **The kind rule is the activity recognizer only.** `ActivityRecognizer` judges from 5-minute HR/steps buckets (`isIntermittentWorkout` only shapes the exit grace). There is **no** "HealthKit workout in progress" check. Spec 10.5 l.876 and the decision-1 wording both mention one. Third-party apps cannot read another app's live workout session, only saved `HKWorkout`s. Recommendation: reuse the recognizer rule exactly ("same as the widget") and correct the spec wording.
- **Minimal change:** `FocusPort.startFocus(_ kind: FocusKind)` → `startFocus()` (or `startFocus(_ kind: FocusKind?)`). The conformance (`App/Ports/AppEnvironment+FocusPort.swift`) calls `focus.start(kind: nil)` with the default `.budgeted` route (an app-initiated start counts as today). `SceneScreenModel.start(_:)` → `startFocus()`. Its callers (canvas taps, accessibility actions) are deleted with decision 1. App Shortcuts keep explicit kinds via `FocusIntentHandler.start(_:)`, which does not use the port. Update `FakeFocusPort` and the tests (`SceneScreenFocusTests`, `SceneScreenModelTests`). The label flips on `isSessionActive`; End stays available when locked (R-P6-9).
- Optional, not in the mock: the button could say which kind will start. The recognizer state is not on any port (`recognitionState()` is AppCore). Recommend not.

### 8d. "Data by WHOOP" and source attribution (decision 7)

**Signals that exist:**

| Signal | Where | Reliability |
|---|---|---|
| `WhoopConnectionPort.nightSource` (`.whoop` / `.appleWatch`) | port | **Use this.** It is the effective night source now. R-P6-36 / `SceneScreenModel.showsWhoopLink`: never name WHOOP when `.appleWatch`. |
| `MetricSeries.style.source` = `MetricStyleCatalog.style(for:nightSource:).source` | `InsightsPort.series` | Correct for "where this metric comes from now". The night metrics (HRV, sleeping HR, respiratory rate, skin temperature, SpO₂, sleep duration, sleep regularity, bedtime) switch WHOOP → Apple Watch with the night source. |
| `SeriesPoint.source` | same | **Not per-night truth.** Every valued point is stamped with the current style's source (`MetricSeriesBuilder.series`, line 32: `source = entry?.value == nil ? nil : style.source`). After a source switch, older WHOOP nights read as Apple. The per-cycle origin (`AppleNightRecord.isAppleNight(CycleID)`, `aw-` prefix) is on no port. |
| `DataNote` | report | No source field (only `kind` / `value` / `unit` / `since`). `deviceChanged` marks switches. |
| `NightCoverage.channelsPresent` | report | Which channels, not which device. |

**Which readouts come from where (from `MetricStyleCatalog` and the inputs code):**

| Page | Metrics / inputs | Source when nightSource = `.whoop` | When `.appleWatch` | Mock row accuracy |
|---|---|---|---|---|
| Slope | `hrv`, `sleepingHeartRate` (the slope uses only the night channels) | WHOOP | Apple Watch | Mock adds "Apple Watch · Daytime heart rate". The slope does not use it (daytime HR feeds only figure haze and the cross-source RHR note). Drop it, or reword to the cross-source check. |
| Weather | wake time and last night's sleep / sleep debt (night source), workouts (Apple **and** WHOOP: `workouts + whoop`, `SceneService.swift:244–254`), HR buckets (Apple) | WHOOP + Apple | Apple | Mock: "Apple Watch · Wake time, workouts, daytime heart rate" is wrong. Wake time comes from the night source. |
| Body age | `cardioFitness` (Apple Watch), `sleepingHeartRate` (night source), `sleepRegularity` (night source sleeps), `walkingSpeed` (**iPhone**), systolic BP (Health, cuff) | mixed | Apple | Mock: "Apple Watch · VO₂ max and walking speed" is wrong for walking speed (iPhone). |
| Today's road | `steps` (Apple Watch + iPhone, HealthKit merged), sleep TST (night source) | Apple + WHOOP | Apple | Mock is OK. |

**Proposal:** a pure `DataSourceRows.rows(for page: DetailPage, nightSource: NightSource) -> [DataSourceRow]` built from
`MetricStyleCatalog.style(for:nightSource:).source` for each page's metric list, plus a short static list for non-metric
inputs (workouts, HR buckets). `showsDataByWhoop = rows.contains { $0.device == .whoop }`. Links come from
`AppCoreConstants.Links.whoop` / `.health` (the same as `BottomLinks`). Tests: `DataSourceRowsTests.appleWatchOnlyNeverNamesWhoop`,
`.whoopNightAddsDataByWhoopOnSlope`, `.walkingSpeedIsIPhone`. Copy: new keys (`detail.source.*`, "Data by WHOOP").
The onboarding source-neutrality test (`OnboardingCatalogTests.sourceNeutralOutsideTheNightStep`) covers `onboarding.*` only.

### 8e. Confidence (three marks + word) and "your usual range" hatching

**Confidence:**

| Readout | Field | Status |
|---|---|---|
| Slope | `DailyReport.confidence: ConfidenceLevel?` (high 3 / medium 2 / low 1 marks; nil when haze is full → no marks). Rules: `ConfidenceAssessor` (R-P7-5): low = tentative baseline (< 21 valid HRV nights) or partial haze in the readiness sense; medium = 3–4 week nights, HRV quality ≠ good, or provisional. Existing sentences: `ReportCopy.confidenceHigh` "Solid data behind today's reading", `.confidenceMedium` "Reasonable data…" (+ low). | A |
| Body age early estimate | decision 10: "Early estimate" + 1 mark | defined by the owner (no field needed) |
| Body age (released) | none (`lowConfidenceItems` always `[]`; only `figureOpacity` from the half-width) | **U** → omit |
| Weather | none | **U** → omit (including "less sure") |
| Today's road | none | **U** → omit |

**"Your usual range" hatching:**

| Chart / mark | Field | Units / notes |
|---|---|---|
| Slope entry mark + Slope facts | `ReadinessSummary.band` (ln) → exp → ms | nil until enriched → fall back to the series band |
| Slope 28-night chart | `series(.hrv).points[].band` (`BandKind.swc28`, ln, per night; nil before the band exists) | Draw it as a per-night ribbon, or use the latest band as the constant (mock). Decide. |
| Strain landing "usual 50–56" | `series(.sleepingHeartRate).points[].band` (`laggedTypicalRange`) | bpm |
| Weekly landing (walking HR) | `series(.walkingHeartRate).band` (`rollingMedianIQR28`) | bpm |
| Body-age chart | `series(.bodyAge)`: `band` = on par ±4 (R-P7-33); `uncertainty` = the likely Δ interval | The mock hatches the likely range, which conflicts with D-UI-9's two hatch meanings. Choose on-par = hatched, likely = another treatment, or amend the rule. |
| "Hidden" veil | `preferences.hidesAgeLine` / reveal state | hatching meaning #2 |

---

## 9. Consolidated port additions (minimal, each with conformance + fake + tests)

| # | Port change | Conformance | Serves | Status class |
|---|---|---|---|---|
| 1 | `InsightsPort.latestAgeWeekly() async -> AgeWeeklyEvent?` (nil when opted out) | `AppEnvironment+InsightsPort.swift`: `store.events(kind: AgeService.weeklyEventKind)` → `JSONDecoder` | decision 10, "What moves it" | P (no AppCore change) |
| 2 | `ScenePort.backfillProgress() async -> BackfillProgress?` **replacing** `backfillPhase()` | `await backfill.progress()` | decision 11 | P |
| 3 | `FocusPort.startFocus()` (kind by state) **replacing** `startFocus(_ kind:)` | `focus.start(kind: nil)` | decision 1 | port signature |
| 4 | `ScenePort.todayDetail() async -> SceneTodayDetail?` with `buckets: [ActivityBucket]` (5 min, since wake / local midnight), `stepsNow: Double?`, `stepRatePerMinute120: Double?`, `projectedSteps: Double?`, `stepCap: Double`, `habitualBedtime: Date?`, `forecastEnd: Date?` | needs a **new public AppCore accessor** `SceneService.todayDetail(at:)` that reuses `SceneInputsBuilder.stepsNow`, `.stepRatePerMinute120`, `.habitualBedtimeSecondsOfDay` / `.habitualBedtime`, the bucket query and the settlement ladder (`SceneInputsBuilder.ladder(settlement:)` / `.referenceLadder`). `projectedSteps = min(ladder.stepCap, stepsNow + rate × max(0, minutesLeft))`, pinned by a test: `PositionMapper.position(ladder:, steps: projectedSteps) == PositionMapper.projection(...)`. | Today's road value, chart, "By bedtime", grid cap; weather chart end | **M (hard-rule exception)** |
| 5 | (optional) `NotificationLanding.deliverAt: Date` | `NotificationLandingResolver` (AppCore) | landing stamp | P (AppCore type) |
| 6 | Readout loader: either a new `@Observable HomeReadoutsModel(insights:experiment:health:settings:scene:)` in AppPresentation, or `SceneScreenModel` gains these ports | — | Home + four detail pages + check-in agreement | view-model exception (§11) |

No change is needed for: slope (all A/D), weather entry (A/D except the end), body age released (A/D via `HealthAccessPort`),
scorecard (A), check-in agreement (A via `InsightsPort`), settings (A/D), methods (A, plus model fields).

**New pure functions** (all in `Sources/AppPresentation/Readouts/` unless noted; tests in `Tests/AppPresentationTests/<Name>Tests.swift`):
`TodayReport`, `SlopeRun`, `SlopeReadout` (value ms, band ms, band word, measure, not-yet reason), `WeatherReadout` (current,
next, next-two, duration, strip segments), `BodyAgeFigures`, `EarlyBodyAgeEstimate`, `CalibrationChecklist`, `WeekIndexDate`,
`SleepWindow`, `TodayLineLabel`, `MicroMarkDomain`, `ConfidenceTally`, `DataSourceRows`, `BackfillFill`, `TrialDates`
(`Paywall/`), `FocusPanelState.nextWalkMinutes` (`Focus/`), `SessionEndFacts` (`Focus/`), `LandingMeasure` (`Scene/`), and the
`SceneChrome.firstRun` fix (`Scene/`). Each is selection, rounding or date maths over existing fields. None re-derives an engine number.

---

## 10. Undefined items (U): owner decisions needed, with recommended defaults

| # | Item | Recommended default |
|---|---|---|
| U1 | Confidence marks for weather, body age (released) and road | Omit. Show marks only on the slope and on the body-age early estimate. |
| U2 | Weather "less sure" cut | Omit. |
| U3 | Weather value and caption when cloudy, and when there is no later transition | "Cloudy until 3:40 PM" / "{weather} for the rest of the day". Caption by state, written as copy. |
| U4 | "neutral" in "What moves it" | Use only helps / adds years / not counted (sign of `years`; `weight == 0` or `isGreyed`), or the owner gives a threshold. |
| U5 | Metric values in "What moves it" | Effect words only (no values), or `value = deviation + reference` as a pure function (test against `AgeInputsBuilder` fixtures). |
| U6 | "about 3 more weeks" / "~3 more weeks" / "sets the wait" | Drop. Show only counts and "N of 4 checks" (decision 10). |
| U7 | Home body-age entry when opted out; when the birth date is unknown | Omit the entry when opted out. Δ-only wording without a birth date. |
| U8 | "Tap to show" persistence vs `hidesAgeLine` (and the widget's use of that key) | Reveal is per screen visit (not stored). `hidesAgeLine = true` removes the reveal (the row stays veiled). Ask. |
| U9 | Micro-mark domains | `MicroMarkDomain` rule (band ± one band-width, widened to include value and reference). |
| U10 | Weather "Your ratings … since Aug 20" | Drop the date. Say "ratings", not "focus check-ins". |
| U11 | Body-age chart hatching (likely vs on-par) and decimal vs integer line | Hatch on-par (±4) as "usual". Likely range as a light outline. Plot the integer displayed value (matches the headline). |
| U12 | First-run sheet's per-source "days read" bars | Drop the numbers (decision 11). One thin rule only. |

---

## 11. Hard-rule exceptions the plan must list for owner approval

The handoff allows "port fields + pure functions" only. These items cannot be done that way:

1. **A readout loader model** (Home + detail pages + check-in agreement). No model reads `InsightsPort` today.
2. **`ScenePort.todayDetail()` + `SceneService.todayDetail(at:)`** (AppCore public accessor). Without it, Today's road shows only u and "slept", and the weather chart has no honest right edge.
3. **`SceneScreenModel` behaviour changes:** decision 1 (`startFocus()`, delete the tap / age-line members, `GestureArbiter`, `TapKind`, `SceneScreenFrame.showsAgeLine`) and decision 11 (hold `BackfillProgress`, read it even with a snapshot).
4. **`SceneChrome.firstRun` semantics** (show the history line while the backfill runs even if an unsettled snapshot exists).
5. **`Package.swift`**: `AgeEngine` as an explicit dependency of `AppPresentation` and its test target.
6. Optional: `NotificationLanding.deliverAt` (AppCore type), `MethodsModel` scorecard fields, `CheckInModel` reading `InsightsPort`.
7. Spec and ruling text to revise alongside: spec 6.4 / §14 (no age while calibrating → early estimate), R-P6-24 (no progress → thin line), spec 10.5 l.876 (HealthKit live workout), `BodyAgeSummary` and `FirstRunStatus` doc comments.

---

## 12. Other risks found while mapping

- **Screenshot tour and UI tests have no data behind readouts.** `UITestFixtures.seed` (`App/Debug/UITest/UITestFixtures.swift:33`) writes a snapshot and a weekly notification record only. There are no settlements, `dailyReport` events, nights or `ageWeekly` events, so every readout and chart renders "not yet". Options: extend the fixtures, which means writing cycles, sleeps, recoveries, settlements, `engineRun` and `dailyReport` events (heavy; series need ≥ 28 nights), or add a DEBUG-only canned Insights source behind the same port (`UITestComposition`). Decide in step 1, because the screen-by-screen comparison with the mocks depends on it.
- **Enrichment lag.** The slope band, band position, contributors and tier change are nil until `InsightsService.afterSettlement` runs (after the action step, before the scene refresh). Reading too early shows the value without the band. Use the series fallback.
- **Report vs scene time base.** The report is per night (frozen at settlement), the scene snapshot is per refresh, and staleness (> 36 h) is known only to the scene (`HazeFacts.isStale` is always false in the report). For "not yet", trust `S.base.sketch` (`dashedGround`, `emptySky`) over an old report.
- **Two body-age ranges.** The scene / widget `ageLine` includes the daily status term (`AgeLineFormatter`, `statusAdjustment`); the report interval does not. If the widget keeps its age line (it is out of scope), the same day can show two slightly different ranges. Decision 4 removes the app's age line, so the app should use the report interval only.
- **Locked numbers.** Readouts must follow `chrome.drawsLastScene`, and the landing card is already dropped when locked. Otherwise the app would show numbers it refuses to draw (R-P5-B6).
- **Opt-out on the series** (finding 10): gate `series(.bodyAge)` in the loader, or filter in `InsightsService.series` (an AppCore change). The loader is the minimal fix.

Output file: `/tmp/claude-0/-home-user-Longroad/d038225c-1dcc-56a5-bc81-a8ffa88bc36d/scratchpad/notebook/map-ports-coverage.md`
