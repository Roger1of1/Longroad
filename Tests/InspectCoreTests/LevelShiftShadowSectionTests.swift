import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import Testing
import VitalsCore
@testable import InspectCore

/// Section 16, "Unlabelled level shifts in shadow (RD-2)": the shadow run exactly as the design note declares (its settings, the
/// engine's effective labels, the restarts), the nights used and skipped, the restarts with their reasons, the alarms with
/// production beside them (the tier and its changes, the long-term layer's reports, in the 56 nights after), no physiological
/// value, and determinism.
///
/// Night d starts at 23:00 UTC on 2026-01-01 + d days (section 3 dates it 2026-01-01 + d).
@Suite("Inspect report section 16: unlabelled level shifts in shadow (RD-2)")
struct LevelShiftShadowSectionTests {

    typealias Section = LevelShiftShadowSection
    typealias Shadow = LevelShiftShadow

    private static let origin = Date(timeIntervalSince1970: 1_767_225_600)

    private static func row(
        _ d: Int, rhr: Double?, rmssd: Double? = nil, sdnn: Double? = nil, scored: Bool = true, calibrating: Bool = false,
        hardwareChanged: Bool = false
    ) -> FeatureRow {
        let start = origin.addingTimeInterval(Double(d) * 86_400 + 23 * 3_600)
        return FeatureRow(
            cycleID: CycleID("c\(d)"), cycleStart: start, timezoneOffset: 0, labels: [], lnRMSSD: scored ? rmssd : nil,
            sleepRHR: scored ? rhr : nil, spo2: scored ? 96 : nil, skinTemp: scored ? 33.5 : nil, isCalibrating: calibrating,
            isScored: scored, totalSleepTime: 7 * 3_600, remTime: 5_400, slowWaveTime: 4_800, respiratoryRate: 14.5, sleepOnset: start,
            sleepEnd: start.addingTimeInterval(8 * 3_600), strain: 10, steps: 8_000, walkingSpeed: 1.2, vo2Max: nil, standHours: 10,
            hardwareChanged: hardwareChanged, lnSDNN: scored ? sdnn : nil
        )
    }

    /// Sleeping RHR N(55, 2²) plus `rhrStep` from its night; ln RMSSD N(4.0, 0.15²) (or ln SDNN N(3.8, 0.15²) plus `sdnnStep`
    /// when `sdnnOnly`), independent across nights.
    private static func rows(
        nights: Int, seed: UInt64, rhrStep: (night: Int, size: Double)? = nil, sdnnOnly: Bool = false,
        sdnnStep: (night: Int, size: Double)? = nil
    ) -> [FeatureRow] {
        var g = SeededGenerator(seed: seed)
        return (0..<nights).map { d in
            let rhrNoise = g.nextGaussian()
            let hrvNoise = g.nextGaussian()
            var rhr = 55 + 2 * rhrNoise
            if let rhrStep, d >= rhrStep.night { rhr += rhrStep.size }
            guard sdnnOnly else { return row(d, rhr: rhr, rmssd: 4.0 + 0.15 * hrvNoise) }
            var sdnn = 3.8 + 0.15 * hrvNoise
            if let sdnnStep, d >= sdnnStep.night { sdnn += sdnnStep.size }
            return row(d, rhr: rhr, sdnn: sdnn)
        }
    }

    /// Inputs without a replay: the rows' own labels, no tier, no long-term report, unless given.
    private static func inputs(
        _ rows: [FeatureRow], labels: [Set<ContextLabel>]? = nil, tiers: [StatusTier?]? = nil, findings: [[LongTermFinding]]? = nil
    ) -> Section.Inputs {
        Section.Inputs(
            rows: rows, labels: labels ?? rows.map(\.labels), tiers: tiers ?? rows.map { _ in nil },
            findings: findings ?? rows.map { _ in [] }
        )
    }

    private static func finding(_ key: FeatureKey, _ change: Double, day: Int, kind: LongTermFindingKind? = nil) -> LongTermFinding {
        LongTermFinding(
            key: key, cumulativeChange: change, credibleInterval: (change - 1)...(change + 1), isImprovement: change < 0,
            exceedsMDC: true, exceedsMCID: true, evaluatedAtDay: day, kind: kind
        )
    }

    private static func date(_ d: Int) -> String {
        InspectFormat.date(origin.addingTimeInterval(Double(d) * 86_400), offset: 0)
    }

    @Test("An empty store and a store without a replay: the section says so, after the how-to-read line")
    func emptyStore() {
        let dataset = InspectDataset(
            cycles: [], sleeps: [], recoveries: [:], appleDailies: [], settlements: [], degradedEvents: [], undecodableDegradedEvents: 0,
            eventCount: 0, rawCounts: [:], storedSnapshot: nil, source: .inMemory, appleNights: []
        )
        let options = InspectOptions(sex: .male, ageYears: 35, seed: 1, calibrationSimulations: 100, includesForecastSweep: false)
        let text = Section.render(InspectAnalysis(dataset: dataset, options: options))
        #expect(text.hasPrefix(Section.title + "\n"))
        #expect(text.contains("`rd2-level-shift 1.0.0`"))
        #expect(text.contains("How to read it: an alarm is a shadow; nothing changed for the person"))
        #expect(text.hasSuffix("No nights in the store."))
        #expect(!text.contains("| # |"))
        let unprofiled = Section.render(rows: Self.rows(nights: 10, seed: 1), outputs: nil)
        #expect(unprofiled.hasSuffix("Skipped: no profile, so no replay (as in section 3), and the detector reads the labels the engine had on each night. Give `--sex` and `--age`."))
        #expect(InspectReport.sectionTitles.contains(String(Section.title.dropFirst(3))))
    }

    @Test("Too few clean nights: both series still warming up after a hardware change; the nights not used by reason")
    func tooFewCleanNights() throws {
        // 40 nights on an SDNN-only Watch: a hardware change on night 20, night 30 unscored, night 31 calibrating, and the engine's
        // labels put TRAVEL on nights 25 and 26 (not on the rows) and WEEKEND (not skipped) on night 27.
        var rows = Self.rows(nights: 40, seed: 3, sdnnOnly: true)
        rows[20] = Self.row(20, rhr: rows[20].sleepRHR, sdnn: rows[20].lnSDNN, hardwareChanged: true)
        rows[30] = Self.row(30, rhr: 55, sdnn: 3.8, scored: false)
        rows[31] = Self.row(31, rhr: rows[31].sleepRHR, sdnn: rows[31].lnSDNN, calibrating: true)
        var labels = rows.map(\.labels)
        labels[25] = [.travel]
        labels[26] = [.travel, .weekend]
        labels[27] = [.weekend]
        let evaluation = Section.evaluate(Self.inputs(rows, labels: labels))
        #expect(evaluation.result == Shadow.run(rows: rows, labels: labels, settings: .declared))
        #expect(evaluation.alarms.isEmpty)
        for summary in evaluation.series {
            #expect(summary.rows == 40)
            #expect(summary.used == 36 && summary.warmUpNights == 36 && summary.runningRows == 0)
            #expect(summary.noValue == 1 && summary.notEligible == 1 && summary.labelled == 2 && summary.labelCounts == [.travel: 2])
            #expect(summary.restarts == [.init(day: 0, reason: .firstRow), .init(day: 20, reason: .hardwareChange)])
            #expect(summary.warmingUp == 16 && summary.runningSince == nil)
            #expect(summary.used == evaluation.result.nights[summary.series]?.filter { $0.value != nil }.count)
        }
        let hrv = try #require(evaluation.series.last)
        #expect(hrv.constructs == [.lnSDNN: 36])
        let text = Section.bodyLines(evaluation, rows: rows).joined(separator: "\n")
        #expect(text.contains(
            "- Sleeping RHR: 40 rows, 36 clean nights used (36 in warm-ups, 0 while running); not used 4: no value 1, not scored or "
                + "calibrating 1, a skipped label 2 (TRAVEL 2). Restarts: \(Self.date(0)) the first row; \(Self.date(20)) a hardware "
                + "change. Never running, so no alarm could fire. Now warming up: 16 of 28 clean nights since \(Self.date(20)); nothing "
                + "to report until then."
        ))
        #expect(text.contains("- HRV the slope reads (ln SDNN 36): 40 rows, 36 clean nights used"))
        #expect(text.hasSuffix("No alarm: the detectors are still warming up."))
        #expect(text.contains("A clean night is scored, not calibrating, has the value, and carries none of TRAVEL, EXOGENOUS, "
            + "TRANSIENT_IMMUNE, LUTEAL, ALTITUDE, FEELING_UNWELL."))
    }

    @Test("Restarts after a long gap and at a switch of HRV construct")
    func restartReasons() {
        // Sleeping RHR missing on nights 50–119 (70 rows) while HRV goes on; HRV switches from ln RMSSD to ln SDNN on night 100.
        let rows: [FeatureRow] = (0..<200).map { d in
            let wobble = Double(d % 7) * 0.3
            let rhr: Double? = (50..<120).contains(d) ? nil : 55 + wobble
            return d < 100 ? Self.row(d, rhr: rhr, rmssd: 4 + wobble / 20) : Self.row(d, rhr: rhr, sdnn: 3.8 + wobble / 20)
        }
        let evaluation = Section.evaluate(Self.inputs(rows))
        #expect(evaluation.series.first?.restarts == [.init(day: 0, reason: .firstRow), .init(day: 120, reason: .gap(rows: 70))])
        #expect(evaluation.series.last?.restarts == [.init(day: 0, reason: .firstRow), .init(day: 100, reason: .constructSwitch)])
        #expect(evaluation.series.last?.constructs == [.lnRMSSD: 100, .lnSDNN: 100])
        let text = Section.bodyLines(evaluation, rows: rows).joined(separator: "\n")
        #expect(text.contains("Restarts: \(Self.date(0)) the first row; \(Self.date(120)) after 70 rows without a clean night."))
        #expect(text.contains("- HRV the slope reads (ln RMSSD 100, ln SDNN 100): 200 rows"))
        #expect(text.contains("\(Self.date(100)) a switch of HRV construct."))
        #expect(Section.reasonName(.constructSwitchAfterGap(rows: 61)) == "a switch of HRV construct after 61 rows without a clean night")
    }

    @Test("A hand-built step raises one alarm; production beside it comes from the same replay; no physiological value")
    func oneAlarm() throws {
        // +4 bpm (2 SD) from night 100 of 190; HRV stationary. A real replay gives the labels, the tiers and the long-term reports.
        let rows = Self.rows(nights: 190, seed: 7, rhrStep: (100, 4))
        let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
        let outputs = EngineRunner.replay(rows: rows, profile: profile, seed: 7, calibrationSimulations: 200).outputs
        let inputs = Section.Inputs(rows: rows, outputs: outputs)
        let evaluation = Section.evaluate(inputs)
        // Exactly as declared: the declared settings and the labels the engine had on each night.
        #expect(evaluation.result == Shadow.run(rows: rows, labels: outputs.map(\.labels), settings: .declared))
        #expect(evaluation.alarms.count == 1)
        let row = try #require(evaluation.alarms.first)
        let alarm = row.alarm
        #expect(alarm.series == .sleepingRHR && alarm.construct == .sleepingRHR && alarm.isRise)
        #expect(abs(alarm.changeStart - 100) <= 3)
        #expect((115...135).contains(alarm.day))
        #expect(row.sizeInSDs >= 0.5)
        let production = row.production
        #expect(production.key == .sleepRHR)
        #expect(production.tierWhenFired == StatusItem.tier(output: outputs[alarm.day], isScored: true))
        #expect(production.nightsAfter == min(56, rows.count - 1 - alarm.day))
        let after = (alarm.day + 1)..<(alarm.day + 1 + production.nightsAfter)
        let reportedAfter = after.flatMap { t in outputs[t].longTermFindings.filter { $0.key == .sleepRHR }.map { _ in t } }
        #expect(production.reportsAfter.map(\.day) == reportedAfter)
        let tiers = after.compactMap { StatusItem.tier(output: outputs[$0], isScored: rows[$0].isScored) }
        #expect(production.tierChanges.count <= tiers.count)

        let text = Section.render(rows: rows, outputs: outputs)
        #expect(text.contains(
            "| # | Series | Fired (row) | Direction | Change start (nights before) | Size SD | p | Tier when fired | Nights after | "
                + "Tier changes after | Long-term, change start to fired | Long-term, after |"
        ))
        let start = "| 1 | sleeping RHR | \(Self.date(alarm.day)) (\(alarm.day)) | rise | \(Self.date(alarm.changeStart)) "
            + "(\(alarm.day - alarm.changeStart)) | \(InspectFormat.signed(row.sizeInSDs, 1)) | "
            + "\(InspectFormat.number(alarm.probability, 2)) | \(EngineReplaySection.tierName(production.tierWhenFired)) |"
        #expect(text.contains(start))
        #expect(text.contains("- Sleeping RHR: 190 rows, "))
        #expect(text.contains("- For comparison: production's tier changed \(evaluation.tierFlips) times over the "))
        for value in [alarm.reference, alarm.scale, alarm.shift] {
            for digits in [1, 2, 3] {
                #expect(!text.contains(" " + InspectFormat.number(value, digits) + " "), "a physiological value: \(value)")
            }
        }
        #expect(!text.contains("bpm"))
    }

    @Test("Production beside each alarm: the tier changes and the long-term reports in their windows; ln SDNN is not read")
    func productionBeside() throws {
        // An SDNN-only Watch with a +4 bpm step from night 100 and a −0.5 ln SDNN step from night 130, 200 nights.
        let rows = Self.rows(nights: 200, seed: 7, rhrStep: (100, 4), sdnnOnly: true, sdnnStep: (130, -0.5))
        let alarms = Shadow.run(rows: rows).alarms
        #expect(alarms.map(\.series) == [.sleepingRHR, .nightlyHRV])
        let rhr = try #require(alarms.first)
        let hrv = try #require(alarms.last)
        #expect(hrv.construct == .lnSDNN && !hrv.isRise && abs(hrv.changeStart - 130) <= 3)
        // Steady, no tier two nights after the RHR alarm, Care on its nights 5–9; the long-term layer reports a rise on sleeping
        // RHR between the change start and the alarm, a year-over-year fall after it, and ln RMSSD (another feature) after it.
        var tiers: [StatusTier?] = rows.map { _ in .steady }
        tiers[rhr.day + 2] = nil
        for t in (rhr.day + 5)...(rhr.day + 9) { tiers[t] = .care }
        var findings: [[LongTermFinding]] = rows.map { _ in [] }
        findings[rhr.changeStart + 5] = [Self.finding(.sleepRHR, 3, day: rhr.changeStart + 5)]
        findings[rhr.day + 20] = [Self.finding(.lnRMSSD, -0.1, day: rhr.day + 20), Self.finding(.sleepRHR, -2.5, day: rhr.day + 20, kind: .yearOverYear)]
        let evaluation = Section.evaluate(Self.inputs(rows, tiers: tiers, findings: findings))
        #expect(evaluation.alarms.map(\.alarm) == alarms)
        let first = try #require(evaluation.alarms.first).production
        #expect(first.key == .sleepRHR && first.tierWhenFired == .steady && first.nightsAfter == 56)
        #expect(first.tierChanges == [
            .init(day: rhr.day + 5, from: .steady, to: .care), .init(day: rhr.day + 10, from: .care, to: .steady),
        ])
        #expect(first.reportsBefore == [.init(day: rhr.changeStart + 5, rise: true, yearOverYear: false)])
        #expect(first.reportsAfter == [.init(day: rhr.day + 20, rise: false, yearOverYear: true)])
        let second = try #require(evaluation.alarms.last).production
        #expect(second.key == nil && second.reportsBefore.isEmpty && second.reportsAfter.isEmpty)
        #expect(second.nightsAfter == min(56, rows.count - 1 - hrv.day))
        let text = Section.bodyLines(evaluation, rows: rows).joined(separator: "\n")
        let changes = "| 2: Steady → Care \(Self.date(rhr.day + 5)), Care → Steady \(Self.date(rhr.day + 10)) | "
            + "rise \(Self.date(rhr.changeStart + 5)) | fall \(Self.date(rhr.day + 20)) (year over year) |"
        #expect(text.contains("| Steady | 56 " + changes))
        #expect(text.contains("| 2 | HRV (ln SDNN) | \(Self.date(hrv.day)) (\(hrv.day)) | fall | "))
        #expect(text.contains("| not read (ln SDNN) | not read (ln SDNN) |"))
        #expect(text.contains("- For comparison: production's tier changed 2 times over the 199 nights with a tier (0.6 per 56 nights;"))
        // A store that ends sooner: the nights after count what there is.
        let short = Array(rows.prefix(rhr.day + 10))
        let truncated = Section.production(for: rhr, inputs: Self.inputs(short, tiers: Array(tiers.prefix(short.count))))
        #expect(truncated.nightsAfter == 9 && truncated.tierChanges.count == 1)
        #expect(Section.cells(index: 0, row: .init(alarm: rhr, production: truncated), rows: short)[8] == "9 of 56")
        #expect(Section.tierChangesText((0..<7).map { .init(day: $0, from: .steady, to: .go) }, rows: rows).hasSuffix(", and 2 more"))
    }

    @Test("Deterministic: the same rows and replay give the same evaluation and the same text")
    func determinism() {
        let rows = Self.rows(nights: 200, seed: 11, rhrStep: (90, -4), sdnnOnly: true, sdnnStep: (140, 0.6))
        var tiers: [StatusTier?] = rows.map { _ in .steady }
        for t in stride(from: 0, to: rows.count, by: 9) { tiers[t] = .care }
        let inputs = Self.inputs(rows, tiers: tiers)
        let first = Section.evaluate(inputs)
        #expect(first == Section.evaluate(inputs))
        #expect(!first.alarms.isEmpty)
        #expect(Section.bodyLines(first, rows: rows) == Section.bodyLines(Section.evaluate(inputs), rows: rows))
        // The incremental tracker, row by row, gives the alarms the whole run gives.
        var tracker = Shadow.Tracker()
        var alarms: [Shadow.Alarm] = []
        for (t, row) in rows.enumerated() {
            alarms.append(contentsOf: tracker.advance(row: row, labels: row.labels, day: t).compactMap(\.alarm))
        }
        #expect(alarms.sorted { ($0.day, $0.series) < ($1.day, $1.series) } == first.alarms.map(\.alarm))
    }
}
