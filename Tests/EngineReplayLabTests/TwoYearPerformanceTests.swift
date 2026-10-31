import Foundation
import Insights
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab
@testable import Ingestion

/// Two-year performance benchmark (31 October 2026, `docs/research/2026-10-31-two-year-performance.md`): what a long-time
/// user's phone computes, on 730 synthetic nights, for an Apple Watch-only user (the public build) and a WHOOP user.
///
/// Off by default: `DV_PERF_BENCH=1` runs it (it times, it does not gate a merge). Each step is timed with `ContinuousClock`
/// over `DV_PERF_BENCH_RUNS` runs (default 5) after one warm-up, and the median, minimum and maximum are printed;
/// `DV_PERF_BENCH_STEPS=replayWarm,series` times only those steps (for a profiler). Run it optimized for device-like numbers:
///
///     DV_PERF_BENCH=1 swift test -c release -Xswiftc -enable-testing --filter TwoYearPerformanceTests
///
/// Every output a step produces (engine snapshots, daily outputs, checkpoints, reports, chart series, the weekly digest, the
/// assembled Apple nights) is encoded after the clock stops, with the encoder its store uses (`.sortedKeys` JSON for the engine,
/// `CanonicalJSON` for Insights), and folded into a digest per step. `DV_PERF_BENCH_RECORD=<file>` writes the digests;
/// `DV_PERF_BENCH_EXPECT=<file>` compares them with a file written before a change, so an optimisation is checked to leave every
/// byte as it was. Digests are platform-specific (the math library rounds differently on Linux and macOS), so compare files
/// from the same platform.
///
/// The steps follow the production order and use the production functions where they are pure; the store reads and writes
/// (SwiftData, macOS only) are not part of it:
/// - `rows`: the run's row build (`MainSleepIndex`, `FeatureRowBuilder.rows`, `ContextLabelSequencer.labels`), every run.
/// - `replayCold`: a full replay with an empty calibration memo (a backup import: engine state is not in the backup), with the
///   checkpoint captures of `EngineService`. `replayWarm`: the same with the memo of a previous run (a deleted night, a "history
///   changed" signal).
/// - `encode`: the events and state rows of a full replay that rewrites every `engineRun` (every output, the snapshot, the
///   checkpoints). `crossSource`: the cross-source resting heart rate check over all rows.
/// - `morningAdvance`: the Apple Watch morning, one new night on two years (`advance` once from the stored snapshot).
///   `morningResume`: the WHOOP morning (yesterday closed: resume from the T−3 checkpoint, two days).
/// - `reportToday`: the day's report (`DailyReportBuilder.build`, with the night counts of `DailyReportAssembler.nightCounts`).
///   `reportHistory`: every report rebuilt, as after an Insights version bump (`InsightsService`, per cycle).
/// - `readinessToday`: the readiness explanation's measured signals (`ReadinessInputsBuilder.measured`) over the chart's nights.
///   `readinessHistory`: the same for every report of two years, as the history rebuild after a version bump explains them.
/// - `series`: the chart inputs of a 400-day window (`SeriesInputsAssembler`'s night and day loops) and the 16 metric series.
/// - `weeklyDigest`: the weekly digest on the same inputs.
/// - `appleAssemble`, `appleNightsDecode`, `cyclesDecode` (Apple Watch only): the pure part of `AppleNightlyReader.read` on every
///   trigger (below). `reportsDecode`: every stored report decoded, as `DailyReportLog.latestReports(store:)` does.
@Suite("Two-year performance benchmark (DV_PERF_BENCH=1)")
struct TwoYearPerformanceTests {

    static let isEnabled = ProcessInfo.processInfo.environment["DV_PERF_BENCH"] == "1"
    static let runs = ProcessInfo.processInfo.environment["DV_PERF_BENCH_RUNS"].flatMap(Int.init) ?? 5
    static let steps: [Step] = ProcessInfo.processInfo.environment["DV_PERF_BENCH_STEPS"]
        .map { $0.split(separator: ",").compactMap { Step(rawValue: String($0)) } } ?? Step.allCases
    /// Tuning seed 1 (already used by the lab; reused here for timing only, never for a preregistration, R-P7-43).
    static let populationSeed: UInt64 = ReplayConfiguration.tuningSeeds[0]
    /// Two years; `DV_PERF_BENCH_NIGHTS` takes another length (how a step grows with the history).
    static let nights = ProcessInfo.processInfo.environment["DV_PERF_BENCH_NIGHTS"].flatMap(Int.init) ?? 730
    static let engineSeed: UInt64 = 0x5EED_2026_1031

    @Test("Two years of nights: time each step, digest each output", .enabled(if: isEnabled))
    func benchmark() throws {
        var digests: [(String, String)] = []
        var lines: [String] = []
        let clock = ContinuousClock()
        let datasetStart = clock.now
        let users = [Fixture.make(source: .appleWatch), Fixture.make(source: .whoop)]
        lines.append("dataset: \(users.map(\.summary).joined(separator: "; ")) (built in \(Self.format(clock.now - datasetStart)))")
        for fixture in users {
            for step in Self.steps where step.applies(to: fixture) {
                let (times, digest) = try Self.time(step, fixture: fixture)
                let sorted = times.sorted()
                lines.append(
                    "\(fixture.name).\(step): median \(Self.format(sorted[sorted.count / 2])), "
                        + "min \(Self.format(sorted.first!)), max \(Self.format(sorted.last!)) over \(times.count) runs"
                )
                digests.append(("\(fixture.name).\(step)", digest))
            }
        }
        let text = digests.map { "\($0.0) \($0.1)" }.joined(separator: "\n") + "\n"
        print("TwoYearPerformance\n" + lines.joined(separator: "\n") + "\n" + text, terminator: "")
        let environment = ProcessInfo.processInfo.environment
        if let path = environment["DV_PERF_BENCH_RECORD"] {
            try Data(text.utf8).write(to: URL(fileURLWithPath: path))
        }
        if let path = environment["DV_PERF_BENCH_EXPECT"] {
            let expected = try String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8)
            #expect(expected == text, "outputs differ from \(path)")
        }
    }

    // MARK: - Steps

    enum Step: String, CaseIterable, CustomStringConvertible {
        case rows, replayCold, replayWarm, encode, crossSource, morningAdvance, morningResume
        case reportToday, reportHistory, readinessToday, readinessHistory, series, weeklyDigest
        /// Apple Watch only: what `AppleNightlyReader.read` does on every trigger besides HealthKit and SwiftData. `appleAssemble`
        /// is `AppleNightAssembler.assemble` over every stored night (`assembleStored()`); `appleNightsDecode` decodes the payloads
        /// of every stored night with the store's decoder (`VitalsStore.appleNights`), `cyclesDecode` those of every stored cycle
        /// (what `reclosedSinceStored` reads, from the first cycle on), both without the SQLite fetch.
        case appleAssemble, appleNightsDecode, cyclesDecode
        /// Every stored report decoded (`CanonicalJSON`), as `DailyReportLog.latestReports(store:)` does for the morning's
        /// readiness explanation and for each `InsightsService.reports(days:)`, without the SQLite fetch.
        case reportsDecode
        var description: String { rawValue }

        func applies(to fixture: Fixture) -> Bool {
            switch self {
            case .appleAssemble, .appleNightsDecode, .cyclesDecode: !fixture.appleNights.isEmpty
            default: true
            }
        }
    }

    /// One warm-up, then `runs` timed runs; the digest is the warm-up's (every run must give the same bytes). Digests are taken
    /// after the clock stops.
    static func time(_ step: Step, fixture: Fixture) throws -> (times: [Duration], digest: String) {
        let clock = ContinuousClock()
        let reference = try Digest.of(fixture.run(step))
        var times: [Duration] = []
        for _ in 0..<runs {
            var items: [Item] = []
            let elapsed = try clock.measure { items = try fixture.run(step) }
            #expect(try Digest.of(items) == reference, "\(fixture.name).\(step) is not deterministic")
            times.append(elapsed)
        }
        return (times, reference)
    }

    static func format(_ duration: Duration) -> String {
        let (seconds, attoseconds) = duration.components
        let milliseconds = Double(seconds) * 1_000 + Double(attoseconds) / 1e15
        return String(format: "%.2f ms", milliseconds)
    }

    /// A step's output, digested with the encoder its store uses.
    enum Item {
        case engine(any Encodable)
        case insights(any Encodable)
        case text(String)
        case data(Data)
    }

    // MARK: - Fixture

    enum Source: String { case appleWatch, whoop }

    /// One synthetic user's two years, with what a run before the morning has left in the store (the replay of all nights but
    /// the newest one, its checkpoints and its calibration memo).
    struct Fixture {
        let name: String
        let records: SyntheticRecords
        let profile: UserProfile
        let anchor: MenstrualAnchor?
        let labelToday: Date
        /// The rows of every night (built once; `rows` times the build).
        let rows: [FeatureRow]
        /// A full replay of `rows`: the outputs every report reads, and the warm memo.
        let outputs: [DailyEngineOutput]
        let snapshot: EngineSnapshot
        let warmMemo: CalibrationMemo
        /// Yesterday's run: the snapshot after `rows[...(n−2)]` and its checkpoint at n−3.
        let yesterday: EngineSnapshot
        let yesterdayCheckpoint: EngineSnapshot
        /// What a report history rebuild reads once (`ReportHistory`): cycles by start, the main-sleep index, each cycle's labels.
        let sortedCycles: [CycleRecord]
        let mainSleeps: MainSleepIndex
        let labelsByCycle: [CycleID: Set<ContextLabel>]
        /// Apple Watch: the stored nights (`AppleRecordAssembler`'s input to `AppleNightAssembler`) and the payloads the store
        /// keeps for them and for the cycles (`VitalsStore` encodes with a plain `JSONEncoder`); empty for WHOOP.
        let appleNights: [AppleNightRecord]
        let appleNightPayloads: [Data]
        let cyclePayloads: [Data]
        /// Every recorded night's report as the event log stores it (`CanonicalJSON`), for `reportsDecode`.
        var reportPayloads: [Data] = []

        var summary: String {
            let scored = rows.filter(\.isScored).count
            let payloads = appleNights.isEmpty
                ? ""
                : ", stored payloads \(appleNightPayloads.count) nights / \(appleNightPayloads.reduce(0) { $0 + $1.count }) B and "
                    + "\(cyclePayloads.count) cycles / \(cyclePayloads.reduce(0) { $0 + $1.count }) B"
            return "\(name): \(records.cycles.count) cycles, \(rows.count) rows (\(scored) scored), "
                + "\(profile.sex == .female ? "female" : "male"), night source \(profile.nightSource)" + payloads
                + ", \(reportPayloads.count) reports / \(reportPayloads.reduce(0) { $0 + $1.count }) B"
        }

        static func make(source: Source) -> Fixture {
            let user = SyntheticUser.generate(
                populationSeed: TwoYearPerformanceTests.populationSeed, userIndex: 0,
                dayRange: TwoYearPerformanceTests.nights...TwoYearPerformanceTests.nights, population: .phase7
            )
            let data: ReplayScenario.DataVariant = source == .appleWatch ? .appleWatch : .production
            let observations = PhysiologyModel.observe(user: user, effects: [], data: data)
            let daytime = DaytimeHeartModel.generate(user: user, effects: [], data: data)
            let records: SyntheticRecords
            let profile: UserProfile
            var appleNights: [AppleNightRecord] = []
            switch source {
            case .appleWatch:
                let assembly = AppleRecordAssembler.assemble(user: user, observations: observations, effects: [], daytime: daytime)
                records = assembly.records
                appleNights = assembly.nights
                profile = user.profile.with(nightSource: .appleWatch).with(appleLoad: EngineParameters.Covariates.appleLoadProduction)
            case .whoop:
                let cardio = CardioChannels.generate(user: user, observations: observations, effects: [], daytime: daytime)
                records = RecordAssembler.assemble(user: user, observations: observations, data: data, daytime: daytime, cardio: cardio)
                profile = user.profile
            }
            let storeEncoder = JSONEncoder()
            let appleNightPayloads = appleNights.compactMap { try? storeEncoder.encode($0) }
            let cyclePayloads = appleNights.isEmpty ? [] : records.cycles.compactMap { try? storeEncoder.encode($0) }
            // The anchor the device has on the last night (every period logged by then).
            let anchor = user.anchorSchedule.anchor(night: user.nights.count - 1, nights: user.nights)
            let labelToday = (records.cycles.map(\.start).max() ?? Date(timeIntervalSince1970: 0)).addingTimeInterval(86_400)
            let rows = buildRows(records: records, anchor: anchor, today: labelToday)
            let driver = EngineRunnerDriver()
            var memo = CalibrationMemo()
            let full = driver.replay(
                rows: rows, profile: profile, seed: TwoYearPerformanceTests.engineSeed, anchor: anchor, cycle: nil, memo: &memo,
                capturingAt: []
            )
            var yesterdayMemo = memo
            let head = Array(rows.dropLast())
            let previous = driver.replay(
                rows: head, profile: profile, seed: TwoYearPerformanceTests.engineSeed, anchor: anchor, cycle: nil,
                memo: &yesterdayMemo, capturingAt: [head.count - 3]
            )
            var fixture = Fixture(
                name: source.rawValue, records: records, profile: profile, anchor: anchor, labelToday: labelToday, rows: rows,
                outputs: full.outputs, snapshot: full.snapshot, warmMemo: memo, yesterday: previous.snapshot,
                yesterdayCheckpoint: previous.checkpoints[head.count - 3]!,
                sortedCycles: FeatureRowBuilder.sortedByStart(records.cycles), mainSleeps: MainSleepIndex(sleeps: records.sleeps),
                labelsByCycle: Dictionary(full.outputs.map { ($0.cycleID, $0.labels) }, uniquingKeysWith: { _, later in later }),
                appleNights: appleNights, appleNightPayloads: appleNightPayloads, cyclePayloads: cyclePayloads
            )
            fixture.reportPayloads = rows.indices.filter { records.nightByCycle[rows[$0].cycleID] != nil }
                .compactMap { try? CanonicalJSON.encode(fixture.report(at: $0)) }
            return fixture
        }

        /// `EngineService.runSerially`'s row build: unlabeled rows for the sequencer, then the labels added.
        static func buildRows(records: SyntheticRecords, anchor: MenstrualAnchor?, today: Date) -> [FeatureRow] {
            let mainSleeps = MainSleepIndex(sleeps: records.sleeps)
            let unlabeled = FeatureRowBuilder.rows(
                cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries,
                appleDailies: records.appleDailies, labels: [:], holidays: .weekdayOnly, hardwareChanges: []
            )
            let labels = ContextLabelSequencer.labels(
                cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries, rows: unlabeled, anchor: anchor,
                cycle: nil, holidays: .weekdayOnly, clockShift: LabelSettings.production.clockShift, unwellTags: [], today: today
            )
            return unlabeled.map { $0.adding(labels: labels[$0.cycleID] ?? []) }
        }

        /// One step's work; its outputs are digested after the clock stops (`TwoYearPerformanceTests.time`).
        func run(_ step: Step) throws -> [Item] {
            let driver = EngineRunnerDriver()
            let target = rows.count - 1
            switch step {
            case .rows:
                return Self.buildRows(records: records, anchor: anchor, today: labelToday).map { .engine($0) }
            case .replayCold, .replayWarm:
                var memo = step == .replayCold ? CalibrationMemo() : warmMemo
                let result = driver.replay(
                    rows: rows, profile: profile, seed: TwoYearPerformanceTests.engineSeed, anchor: anchor, cycle: nil, memo: &memo,
                    capturingAt: EngineCheckpointPolicy.replayCaptureIndices(target: target)
                )
                return [.engine(result.snapshot)] + result.outputs.map { .engine($0) }
                    + result.checkpoints.keys.sorted().map { .engine(result.checkpoints[$0]!) }
            case .encode:
                // The work is the encoding itself (`EngineService`'s encoder): every engineRun detail, the snapshot, the checkpoints.
                let encoder = Digest.engineEncoder
                var items = try outputs.map { Item.data(try encoder.encode($0)) }
                items.append(.data(try encoder.encode(snapshot)))
                for _ in EngineCheckpointPolicy.replayCaptureIndices(target: target) {
                    items.append(.data(try encoder.encode(snapshot)))
                }
                return items
            case .crossSource:
                let status = CrossSourceRHRCheck.status(
                    days: CrossSourceRHRCheck.days(rows: rows, appleDailies: records.appleDailies),
                    restarts: CrossSourceRHRCheck.restartDays(rows: rows)
                )
                return [.engine(status)]
            case .morningAdvance:
                var state = yesterday
                var memo = warmMemo
                let output = driver.advance(&state, rows: rows, at: target, memo: &memo)
                return [.engine(output), .engine(state)]
            case .morningResume:
                var state = yesterdayCheckpoint
                var memo = warmMemo
                var items: [Item] = []
                for t in (state.lastDayIndex + 1)...target {
                    items.append(.engine(driver.advance(&state, rows: rows, at: t, memo: &memo)))
                }
                return items + [.engine(state)]
            case .reportToday:
                return [.insights(report(at: target))]
            case .reportHistory:
                return rows.indices.filter { records.nightByCycle[rows[$0].cycleID] != nil }.map { .insights(report(at: $0)) }
            case .readinessToday:
                let inputs = seriesInputs()
                let measured = ReadinessInputsBuilder.measured(nights: inputs.nights, options: .forProfile(profile))
                // `Measured` is not Codable; its description prints every Double in full (round-trip) precision.
                return [
                    .text(String(describing: measured.measured)),
                    .insights(measured.hrvBand.map { [$0.lowerBound, $0.upperBound] } ?? []),
                ]
            case .readinessHistory:
                // `InsightsService.recomputeOutdatedHistory` after a version bump: the context's nights cover every outdated
                // report, and each report's explanation measures the nights up to its own (`readinessInputs(for:context:options:)`).
                // Since 31 October 2026 on one prepared history (`ReadinessInputsBuilder.NightHistory`); before, on
                // `Array(nights[...index])` per report, which gives the same bytes.
                let first = DailyReportBuilder.day(of: rows[0])
                let nights = seriesInputs(days: first...seriesWindow.upperBound).nights
                let history = ReadinessInputsBuilder.NightHistory(nights: nights)
                return nights.indices.filter { nights[$0].output != nil }.map { index in
                    .text(String(describing: ReadinessInputsBuilder.measured(history: history, at: index, options: .forProfile(profile))))
                }
            case .series:
                let inputs = seriesInputs()
                return MetricID.allCases.map { .insights(MetricSeriesBuilder.series($0, inputs: inputs, days: seriesWindow)) }
            case .weeklyDigest:
                let end = seriesWindow.upperBound
                let week = end.adding(days: -6)...end
                let inputs = WeeklyDigestInputs(weekIndex: 0, days: week, series: seriesInputs())
                return [.insights(WeeklyDigestBuilder.build(inputs))]
            case .appleAssemble:
                let assembled = AppleNightAssembler.assemble(appleNights)
                let recoveries = assembled.recoveries.keys.sorted { $0.rawValue < $1.rawValue }.map { assembled.recoveries[$0]! }
                return assembled.cycles.map { .engine($0) } + assembled.sleeps.map { .engine($0) }
                    + recoveries.map { .engine($0) } + [.engine(assembled.deviceChanges)]
            case .appleNightsDecode:
                let decoder = JSONDecoder()
                return try appleNightPayloads.map { .engine(try decoder.decode(AppleNightRecord.self, from: $0)) }
            case .cyclesDecode:
                let decoder = JSONDecoder()
                return try cyclePayloads.map { .engine(try decoder.decode(CycleRecord.self, from: $0)) }
            case .reportsDecode:
                return try reportPayloads.map { .insights(try CanonicalJSON.decode(DailyReport.self, from: $0)) }
            }
        }

        // MARK: Reports

        /// The day's report as a rebuild builds it (`DailyReportAssembler.rebuiltInputs` without the store): the cycle looked up
        /// in the history, the night counts by `DailyReportAssembler.nightCounts`' rule, the main sleep, yesterday's Apple day, no
        /// off-signal facts.
        func report(at index: Int) -> DailyReport {
            let row = rows[index]
            let output = outputs[index]
            let cycles = sortedCycles
            guard let position = cycles.firstIndex(where: { $0.cycleID == row.cycleID }) else {
                preconditionFailure("a report is built for a recorded cycle")
            }
            let cycle = cycles[position]
            let counts = nightCounts(target: cycle, targetDayIndex: index, cycles: cycles)
            let mainSleep = mainSleeps.mainSleep(for: cycle, recovery: records.recoveries[cycle.cycleID])
            let previous = position > 0 ? cycles[position - 1] : nil
            let inputs = ReportInputs(
                settlementKind: .final, generatedAt: cycle.start.addingTimeInterval(9 * 3_600),
                versions: DailyReportAssemblerVersions.core, row: row, output: output, mainSleep: mainSleep,
                apple: previous.flatMap { records.appleDailies[$0.cycleID] }, isAgeCalibrating: false,
                validHRVNights: counts.validHRVNights, validNightsInWeek: counts.validNightsInWeek
            )
            return DailyReportBuilder.build(inputs)
        }

        /// `DailyReportAssembler.nightCounts` (Ingestion, macOS only because the file reads the store), same steps.
        func nightCounts(target: CycleRecord, targetDayIndex: Int, cycles: [CycleRecord]) -> (validHRVNights: Int, validNightsInWeek: Int) {
            let labels = labelsByCycle
            let through = cycles.filter { $0.start <= target.start }
            let hrvNights = ReportNightCounter.validHRVNights(recoveries: through.compactMap { records.recoveries[$0.cycleID] })
            let windowStart = target.start.addingTimeInterval(-TimeInterval(EngineParameters.SWC.rollingWindowCycles + 1) * 86_400)
            let window = through.filter { $0.start >= windowStart }
            let windowRows = FeatureRowBuilder.rows(
                cycles: window, sleeps: [], recoveries: records.recoveries, appleDailies: [:], labels: labels
            )
            let last = windowRows.count - 1
            let relabeled = windowRows.enumerated().map { local, row -> FeatureRow in
                guard let label = snapshot.relabels[targetDayIndex - (last - local)] else { return row }
                return row.adding(labels: [label])
            }
            return (hrvNights, ReportNightCounter.validNightsInWeek(rows: relabeled))
        }

        // MARK: Series

        /// The chart window: the 400 days that end on the newest night (`InsightsService.maximumSeriesDays`).
        var seriesWindow: ClosedRange<LocalDay> {
            let end = DailyReportBuilder.day(of: rows[rows.count - 1])
            return end.adding(days: -399)...end
        }

        /// `SeriesInputsAssembler.inputs`' night and Apple-day loops (macOS only because the file names a Storage type): rows of
        /// every cycle with the outputs' labels and the snapshot's relabels, nights in the window and its lead-in. Weekly SRI and
        /// body age are left out (bounded by weeks, not by the history).
        func seriesInputs(days requested: ClosedRange<LocalDay>? = nil) -> SeriesInputs {
            let days = requested ?? seriesWindow
            let sorted = FeatureRowBuilder.sortedByStart(records.cycles)
            let cycleByID = Dictionary(sorted.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
            let mainSleeps = MainSleepIndex(sleeps: records.sleeps)
            let byCycle = Dictionary(outputs.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
            let built = FeatureRowBuilder.rows(
                cycles: sorted, mainSleeps: mainSleeps, recoveries: records.recoveries, appleDailies: records.appleDailies,
                labels: byCycle.mapValues(\.labels)
            )
            let firstNight = days.lowerBound.adding(days: -SeriesInputs.leadInDays)
            var nights: [SeriesInputs.Night] = []
            for (index, base) in built.enumerated() {
                let row = snapshot.relabels[index].map { base.adding(labels: [$0]) } ?? base
                let day = DailyReportBuilder.day(of: row)
                guard day >= firstNight, day <= days.upperBound else { continue }
                let mainSleep = cycleByID[row.cycleID].flatMap { mainSleeps.mainSleep(for: $0, recovery: records.recoveries[$0.cycleID]) }
                let personalNeed = AppleNightRecord.isAppleNight(row.cycleID) ? PersonalSleepNeed.seconds(rows: built, at: index) : nil
                nights.append(SeriesInputs.Night(
                    day: day, row: row, output: byCycle[row.cycleID],
                    sleepNeedHours: row.sleepOnset == nil ? nil : (mainSleep?.sleepNeeded ?? personalNeed).map { $0 / 3_600 },
                    bedtimeMinute: row.sleepOnset.map { Self.minuteOfDay($0, offset: row.timezoneOffset) }
                ))
            }
            var appleDays: [SeriesInputs.AppleDay] = []
            var vo2: [SeriesInputs.Sample] = []
            let appleFloor = days.lowerBound.adding(days: -(InsightsConstants.Series.vo2RollingDays + 1))
            for daily in records.appleDailies.values.sorted(by: { $0.windowStart < $1.windowStart }) {
                let offset = cycleByID[daily.cycleID]?.timezoneOffset ?? 0
                let day = LocalDay(date: daily.windowStart, calendar: Calendar.deterministic(offset: offset))
                guard day >= appleFloor, day <= days.upperBound else { continue }
                appleDays.append(SeriesInputs.AppleDay(
                    day: day, steps: daily.coversSingleWakingDay ? daily.steps : nil, activityEquivalents: nil,
                    walkingSpeed: daily.walkingSpeed, walkingHeartRate: daily.walkingHeartRateAverage,
                    zeroStepHeartRate: daily.zeroStepHeartRate,
                    isHot: daily.isHot(threshold: EngineParameters.Cardio.heatExclusionCelsius)
                ))
                if let value = daily.vo2Max { vo2.append(SeriesInputs.Sample(day: day, value: value)) }
            }
            return SeriesInputs(
                nights: nights, appleDays: appleDays, vo2Samples: vo2, baselineOptions: .forProfile(profile),
                vo2SampleSD: AgeInputsBuilder.vo2MaxSampleSD, appleDataAvailable: !records.appleDailies.isEmpty,
                nightSource: profile.nightSource
            )
        }

        static func minuteOfDay(_ date: Date, offset: TimeInterval) -> Double {
            let seconds = (date.timeIntervalSince1970 + offset).truncatingRemainder(dividingBy: 86_400)
            return (seconds < 0 ? seconds + 86_400 : seconds) / 60
        }
    }

    /// `DailyReportAssembler.coreVersions` (that file is macOS only).
    enum DailyReportAssemblerVersions {
        static var core: EngineVersions {
            EngineVersions(model: ModelEngine.version, age: "", scene: "", action: "", insights: Insights.version)
        }
    }

    /// FNV-1a (64-bit) over the encoded bytes of every value, with the byte count: it tells identical output from different output,
    /// nothing more. Engine values use `EngineService`'s encoder (`.sortedKeys`); Insights values use `CanonicalJSON`.
    struct Digest {
        private var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        private var bytes = 0
        static let engineEncoder: JSONEncoder = {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            return encoder
        }()

        static func of(_ items: [Item]) throws -> String {
            var digest = Digest()
            for item in items {
                switch item {
                case .engine(let value): digest.fold(try engineEncoder.encode(value))
                case .insights(let value): digest.fold(try CanonicalJSON.encode(value))
                case .text(let text): digest.fold(Data(text.utf8))
                case .data(let data): digest.fold(data)
                }
            }
            return digest.hex
        }

        private mutating func fold(_ data: Data) {
            for byte in data {
                hash ^= UInt64(byte)
                hash = hash &* 0x0000_0100_0000_01b3
            }
            bytes += data.count
        }

        var hex: String { String(format: "%016llx", hash) + "/\(bytes)" }
    }
}
