import Foundation
import Insights
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// Engines review E1 (Insights 1.4.0, 9 November 2026): Insights rebuilds the engine's windows (the SWC band, the lagged typical
/// ranges, the skin trend, the report's week of valid nights) from rows built out of the stored outputs (`InsightsNightRows`). The
/// engine reads an R1 night as EXOGENOUS on its own day only and, from the next day on, only when the next night confirms it. These
/// tests run the engine day by day on a calm person with three R1 nights, rebuild Insights' rows as a settlement of each day does
/// (the outputs so far, the engine's relabels after that day) and compare every window with the engine's.
///
/// Pure (no store), so it runs in the Linux check as well as on the Mac.
struct InsightsNightRowsTests {

    // MARK: - The person

    /// 130 nights of a calm person (the `SyntheticRows` pattern of ModelEngineTests: each channel is its mean plus a step times a
    /// fixed permutation of 15 residues with a median of 0, so any 15 consecutive nights hold every residue once and no acute rule
    /// fires on its own), plus three drinking nights that fire R1 (ln rMSSD 3.3, about −8 z; REM 40 minutes after about 90).
    enum Night {
        static let count = 130
        /// The next night has no record (a placeholder row): R1b has no RHR to confirm with, so the engine lets the night go.
        static let released = 62
        /// The next night's sleeping RHR is 3 bpm over the median (R1b needs less than median + 2): let go as well.
        static let releasedHighRHR = 84
        /// The next night is ordinary: R1b confirms it (`relabels[103] = .exogenous`).
        static let confirmed = 103
        /// R1 nights, in order.
        static let drinking = [released, releasedHighRHR, confirmed]
        /// Nights with WEEKEND (the sequencer's label; two of the R1 nights carry it, so the rows must keep it).
        static func isWeekend(_ day: Int) -> Bool { day % 7 == 5 || day % 7 == 6 }
    }

    static let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    static let options = BaselineOptions.forProfile(profile)
    /// 2026-01-04 23:00 UTC.
    static let epoch = Date(timeIntervalSince1970: 1_767_567_600)
    static let pattern: [Double] = [0, 3, -4, 2, -2, 4, -3, 1, -4, 3, -1, 2, -3, 4, -2]

    /// Mean + step × residue + a small jitter (|·| ≤ step / 8) from the day alone, exact on every platform.
    static func value(_ mean: Double, step: Double, phase: Int, day: Int) -> Double {
        let residue = pattern[(day + phase) % pattern.count]
        let jitter = (Double((day * 7_919 + phase * 104_729) % 101) / 100 - 0.5) / 4
        return mean + step * (residue + jitter)
    }

    /// The store's records: a cycle, a main sleep and a recovery per recorded night.
    struct Records {
        let cycles: [CycleRecord]
        let sleeps: [SleepRecord]
        let recoveries: [CycleID: RecoveryRecord]
        /// The sequencer's labels (WEEKEND), by cycle.
        let labels: [CycleID: Set<ContextLabel>]
    }

    static func makeRecords() -> Records {
        var cycles: [CycleRecord] = []
        var sleeps: [SleepRecord] = []
        var recoveries: [CycleID: RecoveryRecord] = [:]
        var labels: [CycleID: Set<ContextLabel>] = [:]
        for day in 0..<Night.count where day != Night.released + 1 {
            let drinking = Night.drinking.contains(day)
            let onset = epoch.addingTimeInterval(TimeInterval(day) * 86_400 + value(0, step: 6, phase: 3, day: day) * 60)
            let tst = value(420, step: 8, phase: 14, day: day) * 60
            let cycleID = CycleID("c\(day)")
            let sleepID = SleepID("s\(day)")
            cycles.append(CycleRecord(
                cycleID: cycleID, start: onset, end: onset.addingTimeInterval(86_000), timezoneOffset: 0, strain: 10,
                scoreState: .scored, updatedAt: onset
            ))
            sleeps.append(SleepRecord(
                sleepID: sleepID, start: onset, end: onset.addingTimeInterval(tst + 1_800), timezoneOffset: 0, isNap: false,
                scoreState: .scored, totalSleepTime: tst,
                remTime: drinking ? 40 * 60 : value(90, step: 1.5, phase: 6, day: day) * 60,
                slowWaveTime: value(80, step: 1, phase: 10, day: day) * 60, awakeTime: 1_800,
                respiratoryRate: value(14.5, step: 0.06, phase: 8, day: day) - (drinking ? 0.3 : 0), sleepNeeded: 8 * 3_600,
                updatedAt: onset
            ))
            let rhr = value(52, step: 0.2, phase: 4, day: day) + (day == Night.releasedHighRHR + 1 ? 3 : 0)
            recoveries[cycleID] = RecoveryRecord(
                cycleID: cycleID, sleepID: sleepID, scoreState: .scored, userCalibrating: false, restingHeartRate: rhr,
                hrvRMSSD: exp(drinking ? 3.3 : value(4.0, step: 0.02, phase: 0, day: day)),
                spo2Percentage: value(96, step: 0.05, phase: 2, day: day),
                skinTempCelsius: value(33.2, step: 0.03, phase: 12, day: day) - (drinking ? 0.1 : 0), updatedAt: onset
            )
            if Night.isWeekend(day) { labels[cycleID] = [.weekend] }
        }
        return Records(cycles: cycles, sleeps: sleeps, recoveries: recoveries, labels: labels)
    }

    /// The engine run, day by day: each day's output and the engine's state around it.
    struct Run {
        let records: Records
        let mainSleeps: MainSleepIndex
        /// The engine's rows (the sequencer's labels, no relabels).
        let rows: [FeatureRow]
        let outputs: [DailyEngineOutput]
        /// `snapshot.relabels` before and after each day.
        let relabelsBefore: [[Int: ContextLabel]]
        let relabelsAfter: [[Int: ContextLabel]]
        /// The SWC band the engine compared on each day (`baselineMean ± bandHalfWidth` after the day); nil when not established.
        let bands: [ClosedRange<Double>?]
        /// The store's cycles by ID (placeholder rows have none and, as in the store, no output either).
        let cycleByID: [CycleID: CycleRecord]

        /// The outputs a settlement of day `t` reads: each recorded cycle's, up to `t`.
        func storedOutputs(through t: Int) -> [CycleID: DailyEngineOutput] {
            Dictionary(
                outputs[0...t].filter { cycleByID[$0.cycleID] != nil }.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later }
            )
        }

        /// Insights' rows at a settlement of day `t` (`InsightsNightRows.rows`, as `SeriesInputsAssembler` builds them), up to `t`.
        func insightsRows(through t: Int) -> [FeatureRow] {
            Array(InsightsNightRows.rows(
                cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries, appleDailies: [:],
                outputs: storedOutputs(through: t), relabels: relabelsAfter[t]
            ).prefix(t + 1))
        }

        /// The chart's and the explanation's nights from `rows` (a placeholder row has no output).
        func nights(_ rows: [FeatureRow]) -> [SeriesInputs.Night] {
            rows.enumerated().map { index, row in
                SeriesInputs.Night(
                    day: DailyReportBuilder.day(of: row), row: row,
                    output: cycleByID[row.cycleID] == nil ? nil : outputs[index], sleepNeedHours: nil, bedtimeMinute: nil
                )
            }
        }

        /// The band's valid nights in the engine's 7-night window at `t` (step 7: the relabels after the day plus the day's own
        /// provisional EXOGENOUS, `EngineRunner.swcOverrides`), and their ln rMSSD in window order.
        func engineWeek(at t: Int) -> [Double] {
            let overrides = EngineRunner.swcOverrides(relabels: relabelsAfter[t], at: t, verdict: outputs[t].acute)
            return (max(0, t - (EngineParameters.SWC.rollingWindowCycles - 1))...t).compactMap { s -> Double? in
                let row = rows[s]
                guard row.isDetectorEligible,
                      row.effectiveLabels(relabel: overrides[s]).isDisjoint(with: EngineParameters.SWC.excludedLabels) else { return nil }
                return row.swcHRV
            }
        }
    }

    static let run: Run = {
        let records = makeRecords()
        let mainSleeps = MainSleepIndex(sleeps: records.sleeps)
        let rows = FeatureRowBuilder.rows(
            cycles: records.cycles, mainSleeps: mainSleeps, recoveries: records.recoveries, appleDailies: [:], labels: records.labels
        )
        var snapshot = EngineSnapshot.initial(profile: profile, seed: 20_261_109, calibrationSimulations: 500)
        var memo = CalibrationMemo()
        var outputs: [DailyEngineOutput] = []
        var before: [[Int: ContextLabel]] = []
        var after: [[Int: ContextLabel]] = []
        var bands: [ClosedRange<Double>?] = []
        for t in rows.indices {
            before.append(snapshot.relabels)
            outputs.append(EngineRunner.advance(&snapshot, rows: rows, at: t, memo: &memo))
            after.append(snapshot.relabels)
            if let center = snapshot.swc.baselineMean, let half = snapshot.swc.bandHalfWidth {
                bands.append((center - half)...(center + half))
            } else {
                bands.append(nil)
            }
        }
        return Run(
            records: records, mainSleeps: mainSleeps, rows: rows, outputs: outputs, relabelsBefore: before, relabelsAfter: after,
            bands: bands,
            cycleByID: Dictionary(records.cycles.map { ($0.cycleID, $0) }, uniquingKeysWith: { _, later in later })
        )
    }()

    /// Days with a recorded night and an active band layer, the days a report reads the band on.
    static var reportDays: [Int] {
        run.rows.indices.filter { run.cycleByID[run.rows[$0].cycleID] != nil && run.outputs[$0].activeLayers.swcBand }
    }

    // MARK: - The scenario

    @Test("The person: three R1 nights, two let go (no next night; the next night's RHR still high) and one confirmed; nothing else fires")
    func scenario() {
        let run = Self.run
        let final = run.relabelsAfter[run.rows.count - 1]
        for day in Night.drinking {
            #expect(run.outputs[day].acute == .exogenousSingleNight, "night \(day)")
            #expect(run.outputs[day].labels.contains(.exogenous), "night \(day)")
            #expect(run.relabelsAfter[day][day] == nil, "night \(day): provisional only")
        }
        #expect(run.rows[Night.released + 1].isScored == false)          // the placeholder row
        #expect(final[Night.released] == nil)
        #expect(final[Night.releasedHighRHR] == nil)
        #expect(final[Night.confirmed] == .exogenous)
        #expect(final.count == 1)
        #expect(run.outputs.enumerated().allSatisfy { Night.drinking.contains($0.offset) || $0.element.acute == .none })
        // WEEKEND is the row's own label: the provisional EXOGENOUS comes on top of it.
        #expect(run.outputs[Night.released].labels == [.weekend, .exogenous])
        #expect(run.outputs[Night.releasedHighRHR].labels == [.exogenous])
        #expect(run.outputs[Night.confirmed].labels == [.weekend, .exogenous])
    }

    // MARK: - Parity with the engine (Insights 1.4.0)

    @Test("Insights' rows carry each night's labels as the engine's later days read them: the row's own labels plus the relabels")
    func rowsCarryTheEngineLabels() {
        let run = Self.run
        for t in [Night.released, Night.released + 1, Night.released + 2, Night.releasedHighRHR + 1, Night.confirmed,
                  Night.confirmed + 1, run.rows.count - 1] {
            let rows = run.insightsRows(through: t)
            for s in rows.indices {
                #expect(rows[s].labels == run.rows[s].effectiveLabels(relabel: run.relabelsAfter[t][s]), "day \(t), night \(s)")
            }
        }
        // The engine's own rule from an output: a night's labels without its own day's provisional EXOGENOUS.
        for output in run.outputs {
            #expect(output.persistentLabels == run.rows[output.dayIndex].labels)
            #expect(output.persistentLabels(relabel: nil).union(output.acute == .exogenousSingleNight ? [.exogenous] : []) == output.labels)
        }
    }

    @Test("The SWC band (chart and explanation) equals the band the engine compared, on every report day, before and after each R1 night")
    func swcBandMatchesTheEngine() {
        let run = Self.run
        for t in Self.reportDays {
            let bands = BandCalculator.swc28(nights: run.nights(run.insightsRows(through: t)))
            #expect(bands[t] == run.bands[t], "day \(t)")
        }
    }

    @Test("A report's week of valid nights is the engine's 7-night window: the day's own R1 night left out, a let-go one counted the next days")
    func weekCountMatchesTheEngine() throws {
        let run = Self.run
        var meansCompared = 0
        for t in Self.reportDays {
            let cycle = try #require(run.cycleByID[run.rows[t].cycleID])
            let counts = InsightsNightRows.nightCounts(
                target: cycle, output: run.outputs[t], cycles: run.records.cycles, recoveries: run.records.recoveries,
                outputs: run.storedOutputs(through: t), relabels: run.relabelsAfter[t]
            )
            let week = run.engineWeek(at: t)
            #expect(counts.validNightsInWeek == week.count, "day \(t)")
            // The same nights as the engine's 7-night mean, bit for bit.
            if let mean = run.outputs[t].swcRolling7Mean {
                #expect(DeterministicStats.mean(week) == mean, "day \(t)")
                meansCompared += 1
            }
        }
        #expect(meansCompared > 80)
    }

    @Test("The lagged typical ranges (respiratory rate, RHR, skin temperature) read the engine's baseline window and the engine's skin trend")
    func laggedBaselineMatchesTheEngine() {
        let run = Self.run
        let channels: [AcuteChannel] = [.sleepRHR, .respiratoryRate, .skinTemp]
        for t in Self.reportDays {
            let rows = run.insightsRows(through: t)
            // `BandCalculator.laggedTypicalRange` assesses the rows without overrides. The engine's step 3 assesses its rows with
            // the relabels it held before the day's acute step; Insights reads the engine's relabels after the day. The two differ
            // only on the day a relabel lands (here R1b's, the day after the confirmed night), and then only in the skin channel's
            // median, whose 60-night trend reaches the night just relabelled: the engine counts it once more that morning. That is
            // the timing of Insights' relabels, not E1, and 1.3.0 had it too; with the relabels after the day every channel agrees.
            let insights = RobustBaseline.assess(rows: rows, at: t, options: Self.options)
            let stepThree = RobustBaseline.assess(rows: run.rows, at: t, labelOverrides: run.relabelsBefore[t], options: Self.options)
            let current = RobustBaseline.assess(rows: run.rows, at: t, labelOverrides: run.relabelsAfter[t], options: Self.options)
            #expect(run.relabelsBefore[t] == run.relabelsAfter[t] || t == Night.confirmed + 1, "day \(t)")
            for channel in channels {
                #expect(insights?.median[channel] == current?.median[channel], "day \(t), \(channel)")
                #expect(insights?.mad[channel] == current?.mad[channel], "day \(t), \(channel)")
                #expect(insights?.mad[channel] == stepThree?.mad[channel], "day \(t), \(channel)")
                if channel != .skinTemp || run.relabelsBefore[t] == run.relabelsAfter[t] {
                    #expect(insights?.median[channel] == stepThree?.median[channel], "day \(t), \(channel)")
                }
            }
            // The 60-night skin trend with the engine's relabels after the day (Insights reads the engine's relabels now).
            #expect(
                BandCalculator.skinTempTrend(rows: rows, at: t)
                    == RobustBaseline.rollingMedian(rows: run.rows, endingAt: t, overrides: run.relabelsAfter[t]),
                "day \(t)"
            )
        }
    }

    @Test("The HRV chart's 7-night line on each report day is the engine's 7-night mean of that day (the day's own R1 night out, a let-go one back in)")
    func chartLineMatchesTheEngineMean() {
        let run = Self.run
        var compared = 0
        for t in Self.reportDays {
            guard let mean = run.outputs[t].swcRolling7Mean else { continue }
            let nights = run.nights(run.insightsRows(through: t))
            let day = nights[t].day
            let inputs = SeriesInputs(nights: nights, vo2SampleSD: 1)
            let point = MetricSeriesBuilder.series(.hrv, inputs: inputs, days: day...day).points[0]
            // The chart averages ln of the drawn milliseconds, exp(ln rMSSD): equal to the engine's mean up to rounding.
            guard let line = point.rolling7 else {
                Issue.record("day \(t): no 7-night line")
                continue
            }
            #expect(abs(line - mean) < 1e-12, "day \(t)")
            compared += 1
        }
        #expect(compared > 80)
    }

    // MARK: - What Insights 1.3.0 showed

    /// Insights 1.3.0's rows: each output's own-day labels (`DailyEngineOutput.labels`) plus the relabels.
    static func rows13(_ run: Run, through t: Int) -> [FeatureRow] {
        let outputs = run.storedOutputs(through: t)
        let base = FeatureRowBuilder.rows(
            cycles: run.records.cycles, mainSleeps: run.mainSleeps, recoveries: run.records.recoveries, appleDailies: [:],
            labels: outputs.mapValues(\.labels)
        )
        return base.prefix(t + 1).enumerated().map { index, row in
            run.relabelsAfter[t][index].map { row.adding(labels: [$0]) } ?? row
        }
    }

    @Test("Insights 1.3.0 kept a let-go R1 night out for good: its band, ranges and week count differed from the engine's after it, never before")
    func insights13DifferedAfterALetGoNight() {
        let run = Self.run
        var bandDays: Set<Int> = []
        var weekDays: Set<Int> = []
        var rangeDays: Set<Int> = []
        for t in Self.reportDays {
            let rows = Self.rows13(run, through: t)
            if BandCalculator.swc28(nights: run.nights(rows))[t] != run.bands[t] { bandDays.insert(t) }
            if ReportNightCounter.validNightsInWeek(rows: rows) != run.engineWeek(at: t).count { weekDays.insert(t) }
            let old = RobustBaseline.assess(rows: rows, at: t, options: Self.options)
            let engine = RobustBaseline.assess(rows: run.rows, at: t, labelOverrides: run.relabelsBefore[t], options: Self.options)
            if old?.median[.respiratoryRate] != engine?.median[.respiratoryRate] || old?.mad[.respiratoryRate] != engine?.mad[.respiratoryRate] {
                rangeDays.insert(t)
            }
        }
        /// The nights `first...last` after each let-go R1 night.
        func afterLetGo(_ first: Int, _ last: Int) -> Set<Int> {
            Set([Night.released, Night.releasedHighRHR].flatMap { ($0 + first)...($0 + last) })
        }
        // Only after the let-go nights: never before the first R1 night, never for the confirmed one, never on an R1 night's own day.
        #expect(bandDays.isSubset(of: afterLetGo(1, 28)))
        #expect(bandDays.contains(Night.released + 2))          // the next report day (night 63 is the placeholder)
        #expect(bandDays.contains(Night.releasedHighRHR + 1))
        // The week: one night short on each of the 6 report days after a let-go night.
        #expect(weekDays == afterLetGo(1, 6).subtracting([Night.released + 1]))
        // The respiratory-rate range: only while the let-go night is in the lagged window (nights t−21…t−7).
        #expect(rangeDays.isSubset(of: afterLetGo(7, 21)))
        #expect(!rangeDays.isEmpty)
    }
}
