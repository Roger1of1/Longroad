import ActionEngine
import AgeEngine
import AppCore
import Foundation
import Ingestion
import Insights
import SceneEngine
import VitalsCore

/// One day of sample data for Home and its four detail pages: the picture's snapshot, the nightly reports, the detail pages'
/// series, the weekly body-age estimate, the forecast scorecard, the backfill progress and today's step detail, assembled from a
/// `Script` of plausible values. It is nobody's data. Two readers:
///
/// - "See an example" (Roger, 31 October 2026): `ExampleHome` answers Home's ports from it, read-only, in every build.
/// - The DEBUG harness's Home scenarios (D-UI-10 item 22): the composition root's Insights, Scene and Experiment port adapters
///   answer from it, so the UI tests, the screenshot tour and the accessibility audit see readouts rather than "Not yet". The
///   harness picks the script by its launch scenario; that mapping stays in `App/Debug/`.
///
/// The classic example's values follow the mock-ups (research map map-mock-home sections 2–3, map-mock-dark-states section 6) except
/// where D-UI-10 changed them; the scene Home's three sample days are `ExampleDay+Samples.swift`. Body age is the same person's
/// everywhere, worked out by the formula (`ExamplePerson`).
///
/// - **Deterministic:** the same script, instant, calendar and language give the same day, value for value. Nothing here reads a
///   clock, a random source, a store or HealthKit; the night-to-night wobble is a fixed sequence.
/// - **Times** are relative to `make`'s `at`: waking before it, the weather's changes and the habitual bedtime after it, so the
///   readouts hold at any hour of the day; the reports' wake day is today (`TodayReport.pick` finds it).
/// - **Body age turned off:** `reports(days:bodyAgeOptOut:)` drops the reports' `bodyAge`, as `InsightsService` does; the
///   weekly estimate is withheld by the port that reads it.
/// - **The picture comes from here too:** since T36 the foreground scene refresh writes a snapshot even without a settlement, so a
///   snapshot written to a store would be replaced at once; this one never goes through a store.
public struct ExampleDay: Sendable, Equatable {
    /// The picture's snapshot now (`ScenePort.latestSceneSnapshot()`).
    public let snapshot: SceneSnapshot
    /// The snapshot was written before any settlement (first run).
    public let snapshotIsUnsettled: Bool
    /// The nightly reports, ascending by night anchor day.
    public let reports: [DailyReport]
    /// The detail pages' series, whole; cut to the days asked for by `series(_:days:)`.
    public let series: [MetricID: MetricSeries]
    public let ageWeekly: AgeWeeklyEvent?
    public let scorecard: ForecastScorecard?
    public let todayDetail: SceneTodayDetail
    public let backfillProgress: BackfillProgress
    /// The figure's daily-age records (phase 2), one per scripted morning (`Script.figureAges`); empty for the classic "See an
    /// example", whose figure keeps the reference.
    public let figureAgeRecords: [FigureAgeShadow]

    /// The reports whose night anchor day falls in `days`, ascending; without `bodyAge` when body age is turned off (the same rule
    /// as `InsightsService`'s readers).
    public func reports(days: ClosedRange<LocalDay>, bodyAgeOptOut: Bool) -> [DailyReport] {
        reports.filter { days.contains($0.day) }.map { Self.presented($0, bodyAgeOptOut: bodyAgeOptOut) }
    }

    public func report(for cycleID: CycleID, bodyAgeOptOut: Bool) -> DailyReport? {
        reports.last { $0.cycleID == cycleID }.map { Self.presented($0, bodyAgeOptOut: bodyAgeOptOut) }
    }

    /// One metric's series over `days`; nil when the day has no such metric.
    public func series(_ metric: MetricID, days: ClosedRange<LocalDay>) -> MetricSeries? {
        guard let whole = series[metric] else { return nil }
        let points = whole.points.filter { days.contains($0.day) }
        return MetricSeries(metric: whole.metric, style: whole.style, days: days, points: points, annotations: [], summary: whole.summary)
    }

    private static func presented(_ report: DailyReport, bodyAgeOptOut: Bool) -> DailyReport {
        guard bodyAgeOptOut, report.bodyAge != nil else { return report }
        return report.enriched(
            bodyAge: nil, action: report.action, feel: report.feel, dataNotes: report.dataNotes, actionVersion: report.versions.action
        )
    }

    /// The day `script` describes, at `now`: days by `calendar` (the Gregorian civil calendar in the device's time zone, as the
    /// composition root uses), the verdict and the snapshot's subtitle in `language`.
    public static func make(_ script: Script, at now: Date, calendar: Calendar, language: CopyLanguage) -> ExampleDay {
        Assembly(script: script, now: now, calendar: calendar, language: language).day()
    }
}

// MARK: - Scripts

extension ExampleDay {

    /// A day's sample values (`Assembly` builds the ports' values from them). Durations count from now: negative is earlier.
    public struct Script: Sendable, Equatable {
        public var nightSource: NightSource = .whoop
        /// The last nights' displayed tiers, oldest first, the last one last night; empty = no settlement yet (first run).
        public var tiers: [StatusTier] = []
        /// Last night's data has not come in yet (Apple Watch only, before the watch syncs): `tiers` end the night before, and
        /// last night has only a provisional report (no sleep record, no readiness).
        public var lastNightPending = false
        /// Each night's HRV (ms), oldest first, the last one last night; nil = no reading that night.
        public var hrvNights: [Double?] = []
        /// The usual HRV range (ms, the mock's 41–55): the band each morning's 7-night mean is read against.
        public var usualHRV: ClosedRange<Double> = 41...55
        /// Each night's sleeping heart rate (bpm), as above.
        public var sleepingHeartRates: [Double?] = []
        public var asleepHours: Double = 7 + 20.0 / 60
        public var inBedHours: Double = 7 + 40.0 / 60
        /// Hours from waking to now; unused on a first run and while last night is pending (no sleep this morning in the data):
        /// today's steps then count from local midnight.
        public var hoursAwake: Double = 3.5
        /// Hours from now to the habitual bedtime; a first run has none (nil).
        public var hoursToBedtime: Double? = 13
        public var confidence: ConfidenceLevel = .high
        public var bodyAge: BodyAgePlan = .none
        /// Today's steps so far, and how many of them fell in the last 120 minutes (the pace = the latter / 120).
        public var steps: Double = 0
        public var stepsLast120: Double = 0
        /// The figure's position u along the day's road, and the projection û.
        public var position: Double = 0
        public var projectedPosition: Double?
        /// The figure's posture all day (the snapshot's base; it carries no posture timeline): walking, as every sample drew it
        /// before 5 December 2026. The UI tests' seated days set the seat `PostureMapper` gives that morning (`reading`, or
        /// `resting` on a Recover morning).
        public var posture: Posture = .walking
        /// The weather's changes (hours from now, weather); the first one at waking. Empty = a blank sky.
        public var weather: [WeatherStep] = []
        public var sketch: SketchFlags = []
        /// The action on the subtitle line (when no system sentence takes it).
        public var action: ActionStep?
        public var hasScorecard = true
        /// The first backfill is still at the night history (first run); otherwise it finished long ago.
        public var backfilling = false
        /// The figure's age on the last mornings, oldest first, the last one this morning's (the daily age's phase 2): each becomes a
        /// record on the night of the matching report, and the last one the snapshot's level, with its reason. Empty (the classic
        /// example and every older scenario): no record and no level, the reference figure as before.
        public var figureAges: [FigureAgeLevel?] = []
        /// What makes a child's day in `figureAges`: a night longer than usual, or (false) a calm night's heart. An old-timer's day
        /// always comes from a short night.
        public var childSleptLonger = false
        /// Each earlier night's sleep (hours asleep), oldest first, ending the night before last: last night's is `asleepHours`
        /// (none while last night is pending). Empty: no sleep series, and the Notebook's "Last 7 days" ledger has no sleep row.
        public var sleepNights: [Double?] = []
        /// The person's usual sleep (hours): the sleep series' four-week mean, the ledger's dashed line.
        public var usualSleepHours: Double?
        /// Each earlier day's steps, oldest first, ending yesterday: today's are `steps`. Empty: no steps series and no steps row.
        public var stepDays: [Double?] = []
        /// The person's usual steps a day: the steps series' four-week mean.
        public var usualSteps: Double?

        public init() {}
    }

    public struct WeatherStep: Sendable, Equatable {
        public let hoursFromNow: Double
        public let weather: Weather

        public init(hoursFromNow: Double, weather: Weather) {
            self.hoursFromNow = hoursFromNow
            self.weather = weather
        }
    }

    public struct ActionStep: Sendable, Equatable {
        public let id: ActionID
        /// What the engine would have found that asks for it: why the pages keep the day easy, or ask for the walk, comes from here
        /// (`DayCall`, `WalkReason`).
        public let source: TriggerSource
        public let parameters: ActionParameters
        public let variant: Int

        public init(id: ActionID, source: TriggerSource, parameters: ActionParameters, variant: Int) {
            self.id = id
            self.source = source
            self.parameters = parameters
            self.variant = variant
        }
    }

    /// The day's body age: whether there is one yet. What it says comes from the sample person's own measurements (`ExamplePerson`).
    public enum BodyAgePlan: Sendable, Equatable {
        /// No weekly estimate yet (first run).
        case none
        /// Out of calibration.
        case released
        /// Still calibrating (A10's early estimate): the four gates' counts.
        case calibrating(gate: CalibrationGateInputs)
    }
}

extension ExampleDay.Script {

    /// Each night's wobble about the centre value (a fixed sequence: deterministic).
    static let wobble: [Double] = [2, -3, 1, 4, -2, 0, -1, 3, -4, 1]

    /// `count` nights wobbling about `centre` (× `scale`).
    static func nights(_ count: Int, around centre: Double, scale: Double = 1) -> [Double?] {
        (0..<count).map { index -> Double? in centre + scale * wobble[index % wobble.count] }
    }

    /// A calibrated, calm day: flat ground, Steady for six days (Go before), HRV 46 inside 41–55, clear until it clouds over in
    /// 4 h 10 min and rains in 10 h; body age out of calibration; 6,240 steps, about 9,100 by bedtime at the present pace; the
    /// subtitle a 25-minute walk; a scorecard.
    ///
    /// The last seven days for the Notebook's ledger (21 November 2026: before, only recovery had data there, so its screenshot
    /// showed one row): sleep about the usual 7 h 36 min, one short night (5 h 54 min) and two long ones, and one night with no
    /// record (the dash); steps about the usual 8,400, one low day (4,300) and one long walk (11,900), today 6,240 so far. Only
    /// the ledger reads these two series.
    public static var calibrated: Self {
        var script = Self()
        script.tiers = [StatusTier](repeating: .go, count: 8) + [StatusTier](repeating: .steady, count: 6)
        // 90 nights, so the Recovery chart's range choice has a quarter to draw; the last 28 are the values the page always showed.
        script.hrvNights = nights(62, around: 46) + nights(28, around: 46)
        script.sleepingHeartRates = nights(27, around: 54, scale: 0.5) + [54]
        script.bodyAge = .released
        script.steps = 6_240
        script.stepsLast120 = 440
        script.position = 0.62
        script.projectedPosition = 0.86
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -3.5, weather: .clear),
            ExampleDay.WeatherStep(hoursFromNow: 4 + 10.0 / 60, weather: .cloudy),
            ExampleDay.WeatherStep(hoursFromNow: 10, weather: .rain),
        ]
        script.action = ExampleDay.ActionStep(
            id: .walk, source: .behaviorAge, parameters: ActionParameters(walkMinutes: 25), variant: 1
        )
        // The ledger's columns show, oldest first: these six nights and then last night (7 h 20 min); these six days and today.
        script.sleepNights = nights(21, around: 7.6, scale: 0.15) + [8.1, 7.6, 7.4, 5.9, 8.0, nil]
        script.usualSleepHours = 7.6
        script.stepDays = nights(22, around: 8_400, scale: 300) + [9_200, 8_100, 8_700, 4_300, 11_900, 8_500]
        script.usualSteps = 8_400
        return script
    }

    /// Body age still calibrating (A10): the calibrated day with the body shape held level, the figure in color (SceneEngine 3.10.0,
    /// 9 November 2026: calibration no longer sketches it; body age says "Early" beside its number); the weekly
    /// estimate is only an early one, two of four gates passed (scored nights 21 / 21 and sleep regularity 4 / 4
    /// pass; VO2 max 2 / 3 in all and walking speed 1 / 4 weeks do not; the first scored night was 30 days ago, short of the
    /// 8-week waiver).
    public static var bodyAgeCalibrating: Self {
        var script = calibrated
        let gate = CalibrationGateInputs(
            vo2MaxSamples: 2, vo2MaxSamplesTotal: 2, scoredNights: 21, sriValidWeeks: 4, walkingSpeedWeeks: 1, daysSinceFirstScored: 30
        )
        script.bodyAge = .calibrating(gate: gate)
        script.sketch = [.lockedBody]
        return script
    }

    /// First run, history still coming in (A11): no settlement at all, an unsettled picture (dashed slope, blank sky, body held;
    /// the figure in color, since today's steps are in: SceneEngine 3.10.0), no reports or weekly estimate; the backfill at the
    /// night history, its rule about half full; only today's steps (7,180, not projected: no habitual bedtime yet).
    public static var firstRun: Self {
        var script = Self()
        script.hoursToBedtime = nil
        script.steps = 7_180
        script.stepsLast120 = 900
        script.position = 0.71
        script.sketch = [.dashedGround, .emptySky, .lockedBody]
        script.hasScorecard = false
        script.backfilling = true
        return script
    }

    /// Apple Watch only, last night not synced yet: flat ground, Steady, up to the night before; last night has only a
    /// provisional report; the picture has a dashed slope and a blank sky, the subtitle "Waiting on sleep data" (the Apple-night
    /// sentence of `SubtitleComposer`); body age from the latest weekly estimate; 520 steps. WHOOP appears nowhere.
    public static var appleWatchOnly: Self {
        var script = Self()
        script.nightSource = .appleWatch
        script.tiers = [StatusTier](repeating: .steady, count: 14)
        script.lastNightPending = true
        script.hrvNights = nights(27, around: 46) + [nil]
        script.sleepingHeartRates = nights(27, around: 54, scale: 0.5) + [nil]
        script.hoursToBedtime = 15
        script.bodyAge = .released
        script.steps = 520
        script.stepsLast120 = 380
        script.position = 0.07
        script.projectedPosition = 0.45
        script.sketch = [.dashedGround, .emptySky]
        return script
    }

    /// A steep, rainy day (a Recover day): Recover for three days (Steady before), the 7-night HRV mean about 34, under 41–55;
    /// 5 h 50 min asleep; raining now, cloudy in 1 h 50 min and raining again in 5 h 10 min; 3,410 steps; the subtitle "Take it
    /// easy today".
    public static var steepRain: Self {
        var script = Self()
        script.tiers = [StatusTier](repeating: .steady, count: 10) + [StatusTier](repeating: .recover, count: 3)
        script.hrvNights = nights(21, around: 47) + [40, 36, 33, 32, 34, 31, 33]
        script.sleepingHeartRates = nights(25, around: 54, scale: 0.5) + [58, 60, 61]
        script.asleepHours = 5 + 50.0 / 60
        script.inBedHours = 6
        script.hoursAwake = 7.5
        script.hoursToBedtime = 8
        script.bodyAge = .released
        script.steps = 3_410
        script.stepsLast120 = 300
        script.position = 0.38
        script.projectedPosition = 0.6
        script.weather = [
            ExampleDay.WeatherStep(hoursFromNow: -7.5, weather: .cloudy),
            ExampleDay.WeatherStep(hoursFromNow: -40.0 / 60, weather: .rain),
            ExampleDay.WeatherStep(hoursFromNow: 1 + 50.0 / 60, weather: .cloudy),
            ExampleDay.WeatherStep(hoursFromNow: 5 + 10.0 / 60, weather: .rain),
        ]
        script.action = ExampleDay.ActionStep(id: .easyDay, source: .hrvBelowBand, parameters: .none, variant: 0)
        return script
    }
}

// MARK: - Assembly

extension ExampleDay {

    /// Builds the ports' values from a `Script`: days by `calendar`, times relative to `now`.
    struct Assembly {
        let script: Script
        let now: Date
        let calendar: Calendar
        let language: CopyLanguage

        static let hour: TimeInterval = 3_600
        static let day: TimeInterval = 86_400
        /// The usual sleeping heart rate range (bpm).
        static let usualSleepingHeartRate: ClosedRange<Double> = 50...58
        /// The step ladder's cap (under 60).
        static let stepCap: Double = 10_000
        static let bucketLength: TimeInterval = 5 * 60
        /// The example's version strings (no engine wrote these values).
        static let versions = EngineVersions(model: "example", age: "example", scene: "example", action: "example", insights: "example")

        var today: LocalDay { LocalDay(date: now, calendar: calendar) }
        /// There has been a settlement (anything but a first run).
        var settled: Bool { !script.tiers.isEmpty }
        /// This morning's waking; nil without this morning's sleep (first run, last night pending).
        var wake: Date? {
            settled && !script.lastNightPending ? now.addingTimeInterval(-script.hoursAwake * Self.hour) : nil
        }
        var habitualBedtime: Date? { script.hoursToBedtime.map { now.addingTimeInterval($0 * Self.hour) } }
        var weekIndex: Int { WeekIndex.index(of: now, calendar: calendar) }

        func day() -> ExampleDay {
            ExampleDay(
                snapshot: snapshot(), snapshotIsUnsettled: !settled, reports: reports(), series: allSeries(), ageWeekly: ageWeekly(),
                scorecard: script.hasScorecard ? scorecard() : nil, todayDetail: todayDetail(), backfillProgress: backfillProgress(),
                figureAgeRecords: figureAgeRecords()
            )
        }

        // MARK: The figure's age (phase 2)

        /// One record per scripted age, on the nights of the last reports (the last age on last night's), each with a reason and
        /// parts that fit its level: a child's day from a calm night or a long one (`Script.childSleptLonger`), a grown-up's day
        /// about usual, an old-timer's day from a short night.
        func figureAgeRecords() -> [FigureAgeShadow] {
            let nights: [LocalDay] = reports().filter { $0.settlementKind == .final }.map(\.day)
            let ages = script.figureAges
            guard !ages.isEmpty, !nights.isEmpty else { return [] }
            var records: [FigureAgeShadow] = []
            for (offset, level) in ages.enumerated() {
                let index = nights.count - ages.count + offset
                guard let level, index >= 0 else { continue }
                let day = nights[index]
                let daysAgo = Double(ages.count - 1 - offset)
                let parts: (night: Double, length: Double, bedtime: Double, movement: Double, reason: DailyFigureAge.Reason) =
                    switch level {
                    case .child where script.childSleptLonger: (0.24, 0.32, 0, 0.04, .sleepLength)
                    case .child: (0.42, 0.18, 0, 0.04, .nightHeart)
                    case .middle: (0.03, -0.04, 0, 0.02, .usual)
                    case .old: (-0.12, -0.36, -0.05, 0.03, .sleepLength)
                    }
                records.append(FigureAgeShadow(
                    engineVersion: "example", cycleID: cycleID(day), day: day, dayIndex: 1_000 + index,
                    recordedAt: now.addingTimeInterval(-daysAgo * Self.day - script.hoursAwake * Self.hour + 10 * 60),
                    settlementKind: .final, level: level, basis: .history, reason: parts.reason,
                    score: parts.night + parts.length + parts.bedtime + parts.movement, night: parts.night, sleepLength: parts.length,
                    bedtime: parts.bedtime, movement: parts.movement, cycleShift: nil, percentile: nil, historyDays: 40
                ))
            }
            return records
        }

        // MARK: The picture

        /// The picture's snapshot: tier, position, posture, weather and sketch flags from the script, the body level, the figure's age
        /// with the reason of the same morning's record, and the subtitle chosen as the scene service chooses it, with what it asks for.
        func snapshot() -> SceneSnapshot {
            let tier: StatusTier? = script.lastNightPending ? nil : script.tiers.last
            let timeline: [WeatherTransition] = script.weather.map { step in
                WeatherTransition(at: now.addingTimeInterval(step.hoursFromNow * Self.hour), weather: step.weather)
            }
            let current: Weather? = script.weather.last { $0.hoursFromNow <= 0 }?.weather
            let generatedAt = now.addingTimeInterval(-5 * 60)
            // LP4 Step C: the sample has no energy answer, so the figure follows the body's estimate, which is low exactly when
            // it rains and high when it is clear (the predicted band rule); a Recover morning caps it at steady (plan row R3).
            let energy = CurrentEnergyInputs(
                reports: [], knownSleepStarts: [], horizon: now.addingTimeInterval(18 * Self.hour),
                predicted: current == nil ? [] : timeline.map { SpiritTransition(at: $0.at, band: Self.estimatedBand($0.weather)) },
                ceiling: tier == .recover ? SceneConstants.Scene.CurrentEnergy.strainCeiling : nil
            )
            let reading: SpiritReading = energy.drawnReading(at: now)
            let figureAge: FigureAgeLevel? = script.figureAges.last ?? nil
            let advised: DayAdvice? = settled && !script.lastNightPending ? line?.advice : nil
            let parameters = SceneParameters(
                slopeTier: SlopeTier(tier: tier), position: script.position, projectedPosition: script.projectedPosition,
                weather: current, body: .level, spirit: reading.spirit, posture: script.posture, keyframePhase: 0,
                sketch: script.sketch, figureOpacity: 1, subtitle: subtitle(), ageLine: "", sceneVersion: SceneEngine.version,
                spiritReading: reading, figureAge: figureAge,
                figureAgeCause: figureAge == nil ? nil : figureAgeRecords().last?.reason.cause, advice: advised
            )
            return SceneSnapshot(
                base: parameters, generatedAt: generatedAt, weatherTimeline: timeline, postureTimeline: [],
                eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil, currentEnergyInputs: energy
            )
        }

        /// The sample's estimated energy band under a sky (the predicted band rule: a trough exactly when it rains).
        static func estimatedBand(_ weather: Weather) -> SpiritBand {
            switch weather {
            case .clear: .high
            case .cloudy: .steady
            case .rain: .low
            }
        }

        /// The day's line of advice, for its words and for what the pages do with it (`SceneParameters.advice`).
        var line: ActionLine? {
            script.action.flatMap { step in
                ActionCopy.line(action: step.id, parameters: step.parameters, variant: step.variant, consolidatedAfter: nil)
            }
        }

        /// The subtitle line (`SubtitleComposer`): the waiting sentence before any settlement or while last night is pending
        /// (an Apple Watch night says it waits for last night's data), otherwise the action.
        func subtitle() -> String {
            let action: String? = line.map { line in ActionCopy.text(line, language: language) }
            return SubtitleComposer.subtitle(
                isProvisional: !settled || script.lastNightPending, needsReauth: false,
                awaited: script.lastNightPending && script.nightSource == .appleWatch ? .health : .whoop, action: action, language: language
            )
        }

        // MARK: Reports

        /// One report a night for `tiers` (the last one last night, or the night before while last night is pending), and then a
        /// provisional report for last night while it is pending.
        func reports() -> [DailyReport] {
            let tiers = script.tiers
            guard !tiers.isEmpty else { return [] }
            let lastScored = today.adding(days: script.lastNightPending ? -2 : -1)
            var result: [DailyReport] = []
            for (offset, tier) in tiers.enumerated() {
                let day = lastScored.adding(days: offset - (tiers.count - 1))
                result.append(scoredReport(day: day, tier: tier, isLastNight: !script.lastNightPending && offset == tiers.count - 1))
            }
            if script.lastNightPending {
                result.append(pendingReport(day: today.adding(days: -1)))
            }
            return result
        }

        /// A scored night: readiness takes the 7-night mean and the band from that night of the HRV series (the readout and the
        /// chart share one source); body age is that week's released value. Last night's holds the day's advice, as a settlement's does.
        func scoredReport(day: LocalDay, tier: StatusTier, isLastNight: Bool) -> DailyReport {
            let wakeDay = day.adding(days: 1)
            let daysAgo = Double(LocalDay.days(from: wakeDay, to: today))
            let point = hrvPoints().last { $0.day == day }
            let band = point?.band
            let readiness = ReadinessSummary(
                displayTier: tier, sustainedTier: tier, rawTier: tier, displayAdjustment: nil,
                bandPosition: ContributorRanker.bandPosition(rolling7: point?.rolling7, band: band), rolling7LnRMSSD: point?.rolling7, band: band,
                contributors: [], driver: .noClearDriver, tierChange: nil
            )
            let coverage = NightCoverage(
                sleepDetected: true, recoveryScored: true, inBedHours: isLastNight ? script.inBedHours : 7.5,
                asleepHours: isLastNight ? script.asleepHours : 7.2, hrvQuality: .good, channelsPresent: [], watchWearHours: nil,
                watchWearAdequate: true
            )
            return DailyReport(
                cycleID: cycleID(day), day: day,
                generatedAt: now.addingTimeInterval(-daysAgo * Self.day - script.hoursAwake * Self.hour + 10 * 60),
                versions: Self.versions, settlementKind: .final, coverage: coverage,
                baseline: BaselineDepth(validHRVNights: 60, bandEstablished: true), confidence: script.confidence, haze: .clear,
                readiness: readiness, offSignal: .none, bodyAge: bodyAgeSummary(), action: isLastNight ? actionLine() : nil, feel: nil,
                dataNotes: [], revision: nil, wakeDay: wakeDay
            )
        }

        /// The day's advice as a report carries it (`InsightsInputsBuilder.actionLine`): the line of it that Home shows is `subtitle()`.
        func actionLine() -> ActionLineFact? {
            script.action.map { step in
                let parameter: Int? = step.parameters.walkMinutes ?? step.parameters.bedtimeMinuteOfDay ?? step.parameters.extraSleepMinutes
                return ActionLineFact(
                    actionKey: step.id.rawValue, variant: step.variant, sourceKey: step.source.rawValue, parameter: parameter.map(Double.init),
                    basisDays: nil
                )
            }
        }

        /// Last night pending (Apple Watch only, before the sync): a provisional settlement, no sleep record, full haze (awaiting
        /// the score).
        func pendingReport(day: LocalDay) -> DailyReport {
            let coverage = NightCoverage(
                sleepDetected: false, recoveryScored: false, inBedHours: nil, asleepHours: nil, hrvQuality: .missing, channelsPresent: [],
                watchWearHours: nil, watchWearAdequate: true
            )
            return DailyReport(
                cycleID: cycleID(day), day: day, generatedAt: now.addingTimeInterval(-10 * 60), versions: Self.versions,
                settlementKind: .provisional, coverage: coverage, baseline: BaselineDepth(validHRVNights: 60, bandEstablished: true),
                confidence: nil, haze: .full([.awaitingScore]), readiness: nil, offSignal: .none, bodyAge: nil, action: nil, feel: nil,
                dataNotes: [], revision: nil, wakeDay: today
            )
        }

        /// The cycle ID: an Apple Watch night is `aw-<night anchor day>` (`AppleNightRecord`), any other `example-<night anchor day>`.
        func cycleID(_ day: LocalDay) -> CycleID {
            let key = String(format: "%04d-%02d-%02d", day.year, day.month, day.day)
            return script.nightSource == .appleWatch ? AppleNightRecord.cycleID(anchorDay: key) : CycleID("example-" + key)
        }

        // MARK: Series

        func allSeries() -> [MetricID: MetricSeries] {
            var result: [MetricID: MetricSeries] = [:]
            if !script.hrvNights.isEmpty {
                result[.hrv] = series(.hrv, points: hrvPoints())
            }
            if !script.sleepingHeartRates.isEmpty {
                result[.sleepingHeartRate] = series(.sleepingHeartRate, points: sleepingHeartRatePoints())
            }
            if settled {
                result[.bedtime] = series(.bedtime, points: bedtimePoints())
            }
            if script.bodyAge == .released {
                result[.bodyAge] = series(.bodyAge, points: bodyAgePoints())
            }
            if !script.sleepNights.isEmpty {
                result[.sleepDuration] = series(.sleepDuration, points: sleepPoints(), usual: script.usualSleepHours)
            }
            if !script.stepDays.isEmpty {
                result[.steps] = series(.steps, points: stepPoints(), usual: script.usualSteps)
            }
            return result
        }

        /// Sleep (hours asleep) a night: the scripted earlier nights, then last night's `asleepHours` (none while it is pending).
        func sleepPoints() -> [SeriesPoint] {
            let values: [Double?] = script.sleepNights + [script.lastNightPending ? nil : script.asleepHours]
            return values.indices.map { index -> SeriesPoint in
                plainPoint(.sleepDuration, day: nightDay(index, of: values.count), value: values[index])
            }
        }

        /// Steps a day: the scripted earlier days, then today's so far.
        func stepPoints() -> [SeriesPoint] {
            let values: [Double?] = script.stepDays + [script.steps]
            return values.indices.map { index -> SeriesPoint in
                plainPoint(.steps, day: today.adding(days: index - (values.count - 1)), value: values[index])
            }
        }

        /// A point of `metric` with a value and nothing else (no rolling mean, band or annotation), from the metric's own source.
        func plainPoint(_ metric: MetricID, day: LocalDay, value: Double?) -> SeriesPoint {
            SeriesPoint(
                day: day, value: value, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil, excludedFromBaseline: false,
                source: MetricStyleCatalog.style(for: metric, nightSource: script.nightSource).source, deviceEpoch: 0, annotationIDs: []
            )
        }

        /// The night anchor day of night `index` of `count` (the last one last night).
        func nightDay(_ index: Int, of count: Int) -> LocalDay {
            today.adding(days: index - count)
        }

        var source: SourceDevice? {
            MetricStyleCatalog.style(for: .hrv, nightSource: script.nightSource).source
        }

        /// HRV: the value (ms), the 7-night mean (ln; only with at least 4 of the last 7 nights read) and the band (ln, the usual
        /// range).
        func hrvPoints() -> [SeriesPoint] {
            let values = script.hrvNights
            let band = log(script.usualHRV.lowerBound)...log(script.usualHRV.upperBound)
            return values.indices.map { index -> SeriesPoint in
                let window: [Double] = values[max(0, index - 6)...index].compactMap { $0 }
                let rolling: Double? = values[index] != nil && window.count >= 4
                    ? window.map { log($0) }.reduce(0, +) / Double(window.count) : nil
                return SeriesPoint.logarithmic(
                    day: nightDay(index, of: values.count), value: values[index], rolling7: rolling, band: band, uncertainty: nil,
                    outlier: nil, excludedFromBaseline: false, source: source, deviceEpoch: 0, annotationIDs: []
                )
            }
        }

        func sleepingHeartRatePoints() -> [SeriesPoint] {
            let values = script.sleepingHeartRates
            return values.indices.map { index -> SeriesPoint in
                SeriesPoint(
                    day: nightDay(index, of: values.count), value: values[index], rolling7: nil, lnValue: nil,
                    band: Self.usualSleepingHeartRate, uncertainty: nil, outlier: nil, excludedFromBaseline: false, source: source,
                    deviceEpoch: 0, annotationIDs: []
                )
            }
        }

        /// Bedtimes (local minutes): last night = waking − time in bed; earlier nights wobble about the habitual bedtime; none for
        /// last night while it is pending.
        func bedtimePoints() -> [SeriesPoint] {
            let count = 28
            let lastNight: Double? = wake.map { minuteOfDay($0.addingTimeInterval(-script.inBedHours * Self.hour)) }
            let usual: Double = habitualBedtime.map { minuteOfDay($0) } ?? lastNight ?? 23 * 60
            return (0..<count).map { index -> SeriesPoint in
                let earlier = (usual + 5 * Script.wobble[index % Script.wobble.count]).truncatingRemainder(dividingBy: 1_440)
                let value: Double? = index == count - 1 ? lastNight : (earlier + 1_440).truncatingRemainder(dividingBy: 1_440)
                return SeriesPoint(
                    day: nightDay(index, of: count), value: value, rolling7: nil, lnValue: nil, band: nil, uncertainty: nil, outlier: nil,
                    excludedFromBaseline: false, source: source, deviceEpoch: 0, annotationIDs: []
                )
            }
        }

        func minuteOfDay(_ date: Date) -> Double {
            date.timeIntervalSince(calendar.startOfDay(for: date)) / 60
        }

        /// Body age over 12 weeks (the displayed whole Δ, as `SeriesInputsAssembler` gives it): easing from Δ + 2 down to this
        /// week's value, the interval moving with Δ.
        func bodyAgePoints() -> [SeriesPoint] {
            guard let estimate = bodyAgeEstimate(), let displayed = estimate.displayedDelta else { return [] }
            return (0..<12).map { index -> SeriesPoint in
                let value = Double(displayed + (index < 4 ? 2 : index < 8 ? 1 : 0))
                let lower = value + min(estimate.interval.lower - Double(displayed), 0)
                let upper = value + max(estimate.interval.upper - Double(displayed), 0)
                return SeriesPoint(
                    day: WeekIndexDate.monday(ofWeek: weekIndex - 11 + index), value: value, rolling7: nil, lnValue: nil,
                    band: BandCalculator.onParBand, uncertainty: lower...upper, outlier: nil, excludedFromBaseline: false,
                    source: .derived, deviceEpoch: 0, annotationIDs: []
                )
            }
        }

        /// `usual`: the summary's four-week mean (the Notebook ledger's dashed line); nil for none.
        func series(_ metric: MetricID, points: [SeriesPoint], usual: Double? = nil) -> MetricSeries {
            let valid = points.filter { $0.value != nil }.count
            let days = (points.first?.day ?? today)...(points.last?.day ?? today)
            let summary = SeriesSummary(
                latestWeekMean: nil, previousFourWeekMean: usual, change: nil, verdict: .notEnoughChangeToCall, validDays: valid,
                coverage: points.isEmpty ? 0 : Double(valid) / Double(points.count)
            )
            return MetricSeries(
                metric: metric, style: MetricStyleCatalog.style(for: metric, nightSource: script.nightSource), days: days, points: points,
                annotations: [], summary: summary
            )
        }

        // MARK: Body age

        /// The four calibration gates of a released estimate (all passed).
        static let passedGate = CalibrationGateInputs(
            vo2MaxSamples: 3, vo2MaxSamplesTotal: 14, scoredNights: ExamplePerson.scoredNights, sriValidWeeks: 5, walkingSpeedWeeks: 7,
            daysSinceFirstScored: 120
        )

        /// This week's estimate, the formula's for the sample person; nil on a first run.
        func bodyAgeEstimate() -> BaselineAgeEstimate? {
            guard script.bodyAge != .none else { return nil }
            return ExamplePerson.estimate(
                on: now, calendar: calendar, weekIndex: weekIndex, isCalibrating: script.bodyAge != .released
            )
        }

        func ageWeekly() -> AgeWeeklyEvent? {
            guard let estimate = bodyAgeEstimate() else { return nil }
            var gate = Self.passedGate
            if case .calibrating(let counts) = script.bodyAge { gate = counts }
            return AgeWeeklyEvent(
                ageEngineVersion: AgeEngine.version, weekIndex: weekIndex, estimate: estimate, gate: gate, bodyShape: BodyShapeState()
            )
        }

        /// The report's body age (only once out of calibration), as the settlement hands it to the report.
        func bodyAgeSummary() -> BodyAgeSummary? {
            guard let estimate = bodyAgeEstimate(), let displayed = estimate.displayedDelta else { return nil }
            return BodyAgeSummary(
                displayDelta: displayed, interval: estimate.interval.lower...estimate.interval.upper,
                presentation: BodyAgePresentation.classify(displayDelta: displayed), weekIndex: weekIndex, lowConfidenceItems: []
            )
        }

        // MARK: Scorecard

        /// 48 labels: the forecast right 35 times, "always cloudy" 24, "same as the last one" 28; better than always cloudy, not
        /// distinguishable from persistence.
        func scorecard() -> ForecastScorecard {
            ForecastScorecard(
                evaluatedAt: WeekIndexDate.mondayStart(ofWeek: weekIndex, calendar: calendar) ?? now, sceneVersion: SceneEngine.version,
                labels: 48, forecast: ForecastHitRate(hits: 35, total: 48), alwaysCloudy: ForecastHitRate(hits: 24, total: 48),
                persistence: ForecastHitRate(hits: 28, total: 48), versusAlwaysCloudy: .better, versusPersistence: .indistinguishable,
                parameters: .initial
            )
        }

        // MARK: Today's steps

        /// Today's step detail, in the shape `SceneService.todayDetail(at:)` gives: 5-minute buckets aligned to the local day from
        /// this morning's waking (local midnight without one), the pace over the last 120 minutes, projected to the habitual
        /// bedtime (the formula of `SceneInputsBuilder.projectedSteps`), and the schedule's right end.
        func todayDetail() -> SceneTodayDetail {
            let startOfDay = calendar.startOfDay(for: now)
            let since: Date = wake ?? min(startOfDay, now.addingTimeInterval(-Self.hour))
            let rateMinutes = SceneConstants.Scene.Projection.rateWindowMinutes
            let buckets = Self.buckets(
                from: gridStart(for: since), to: now, steps: script.steps, recent: script.stepsLast120, rateMinutes: rateMinutes
            )
            let stepsNow: Double? = buckets.isEmpty ? nil : buckets.compactMap(\.steps).reduce(0, +)
            let windowStart = now.addingTimeInterval(-rateMinutes * 60)
            let recent: [Double] = buckets.filter { $0.start >= windowStart }.compactMap(\.steps)
            let rate: Double? = recent.isEmpty ? nil : recent.reduce(0, +) / rateMinutes
            var projected: Double?
            if let stepsNow, let rate, let habitualBedtime {
                projected = min(Self.stepCap, stepsNow + rate * max(0, habitualBedtime.timeIntervalSince(now) / 60))
            }
            let wakeTime = wake ?? startOfDay.addingTimeInterval(TimeInterval(AppCoreConstants.Scene.fallbackWakeHour) * Self.hour)
            let forecastEnd = habitualBedtime.flatMap { $0 > wakeTime ? $0 : nil }
                ?? wakeTime.addingTimeInterval(SceneConstants.Forecast.steadyWakeHours * Self.hour)
            return SceneTodayDetail(
                at: now, since: since, buckets: buckets, stepsNow: stepsNow, stepRatePerMinute120: rate, projectedSteps: projected,
                stepCap: Self.stepCap, habitualBedtime: habitualBedtime, forecastEnd: forecastEnd
            )
        }

        /// The start of the 5-minute slot (on the grid of `since`'s local day, from midnight) that holds `since`.
        func gridStart(for since: Date) -> Date {
            let midnight = calendar.startOfDay(for: since)
            let slots = (since.timeIntervalSince(midnight) / Self.bucketLength).rounded(.down)
            return midnight.addingTimeInterval(slots * Self.bucketLength)
        }

        /// The 5-minute buckets from `start` to now: `recent` steps fall in the last `rateMinutes` minutes, the rest in the earlier
        /// buckets, spread by a fixed wobble (whole steps); every bucket has a heart rate.
        static func buckets(from start: Date, to now: Date, steps: Double, recent: Double, rateMinutes: Double) -> [ActivityBucket] {
            let count = Int((now.timeIntervalSince(start) / bucketLength).rounded(.down))
            guard count > 0 else { return [] }
            let starts: [Date] = (0..<count).map { start.addingTimeInterval(Double($0) * bucketLength) }
            let windowStart = now.addingTimeInterval(-rateMinutes * 60)
            let late: [Int] = starts.indices.filter { starts[$0] >= windowStart }
            let early: [Int] = starts.indices.filter { starts[$0] < windowStart }
            let lateTotal = early.isEmpty ? steps : min(recent, steps)
            var allocation = [Double](repeating: 0, count: count)
            allocate(lateTotal, over: late, into: &allocation)
            allocate(steps - lateTotal, over: early, into: &allocation)
            return starts.indices.map { ActivityBucket(start: starts[$0], steps: allocation[$0], heartRate: 72) }
        }

        /// Spreads `total` steps over `indices` by a fixed wobble: whole steps, the remainder to the last bucket.
        static func allocate(_ total: Double, over indices: [Int], into allocation: inout [Double]) {
            guard let last = indices.last else { return }
            let weights: [Double] = indices.map { 1 + 0.6 * sin(Double($0) * 0.7) }
            let sum = weights.reduce(0, +)
            var given = 0.0
            for (position, index) in indices.enumerated() where index != last {
                let share = (total * weights[position] / sum).rounded(.down)
                allocation[index] = share
                given += share
            }
            allocation[last] = total - given
        }

        // MARK: Backfill

        /// First run: at the night history, sleeps and recoveries fetched, cycles back 52 days, workouts 26 (`BackfillFill` about
        /// 0.5); otherwise finished a month ago.
        func backfillProgress() -> BackfillProgress {
            let window = TimeInterval(BackfillPlanner.windowDays) * Self.day
            guard script.backfilling else {
                let end = now.addingTimeInterval(-30 * Self.day)
                var done = BackfillProgress(window: end.addingTimeInterval(-window)..<end, startedAt: end)
                done.phase = .completed
                done.completedAt = end.addingTimeInterval(Self.hour)
                return done
            }
            var progress = BackfillProgress(window: now.addingTimeInterval(-window)..<now, startedAt: now.addingTimeInterval(-2 * Self.hour))
            progress.sleeps.isDone = true
            progress.recoveries.isDone = true
            progress.cycles.pages = 2
            progress.cycles.oldestStart = now.addingTimeInterval(-52 * Self.day)
            var workouts = BackfillResourceProgress()
            workouts.pages = 1
            workouts.oldestStart = now.addingTimeInterval(-26 * Self.day)
            progress.workouts = workouts
            progress.requestsUsed = 9
            return progress
        }
    }
}
