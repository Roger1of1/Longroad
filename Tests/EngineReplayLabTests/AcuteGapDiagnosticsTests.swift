import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// The Apple acute-gap diagnosis (`AcuteGapDiagnostics`, 2 November 2026; lab only): the offline confirmation layer and its
/// removals on hand-built traces, the classification of a missed cluster, parity with the engine and AC-1's tallies on real runs,
/// and determinism.
@Suite("Apple acute-gap diagnosis: removals, miss stages, parity with the engine and AC-1, determinism")
struct AcuteGapDiagnosticsTests {

    /// A hand-built night. k = 0.5; with h = 1 a residual of 2 gives S = 1.5 (over), and a second gives S = 3 (confirmed).
    static func day(
        _ row: Int, residual: Double? = 2, rhrZ: Double? = nil, threshold: Double = 1, labels: Set<ContextLabel> = [],
        acute: AcuteVerdict = .none, context: Bool = false, respiratoryZ: Double? = nil, skinTempZ: Double? = nil,
        statistic: Double = 0, isRed: Bool = false, withheld: Bool = false, rhr: Double? = 60,
        layers: ActiveLayers = TraceFixtures.allLayers
    ) -> DayTrace {
        DayTrace(
            row: row, night: row, isScored: true, daytimeSpan: 1, layers: layers, labels: labels, acute: acute, isYellow: false,
            cusumStatistic: statistic, cusumIsRed: isRed, cusumResidual: residual, rhr: rhr, rhrMedian: nil, rhrMAD: nil,
            respiratoryZ: respiratoryZ, skinTempZ: skinTempZ, threshold: threshold, hasContextLabel: context, resetBeforeStep: false,
            kiviniemiTrigger: false, band: .within, longTermFindings: [], behaviorFindings: [], calibration: nil, activePhi: 0.4,
            rhrZ: rhrZ ?? residual, cusumGateWithheld: withheld
        )
    }

    typealias Rung = AcuteGapDiagnostics.Rung

    static func reds(_ days: [DayTrace], _ rung: Rung) -> [Int] {
        AcuteGapDiagnostics.redRows(in: days, rung: rung)
    }

    // MARK: - Offline removals

    @Test("Production needs the gate: a confirmation without evidence is not red; without the gate it is")
    func gate() {
        let shut = [Self.day(0), Self.day(1)]
        #expect(Self.reds(shut, .production).isEmpty)
        #expect(Self.reds(shut, .gateOpen) == [1] && Self.reds(shut, .all) == [1])
        // Respiratory-rate z ≥ 2 two nights before the confirmation still opens it (the night and the two before).
        let early = [Self.day(0, residual: -1, respiratoryZ: 2), Self.day(1), Self.day(2)]
        #expect(Self.reds(early, .production) == [2])
        // Three nights before is outside the gate's window.
        let late = [Self.day(0, residual: -1, respiratoryZ: 2), Self.day(1, residual: -1), Self.day(2), Self.day(3)]
        #expect(Self.reds(late, .production).isEmpty)
        // A withheld confirmation resets nothing: the next over-threshold night with evidence is red.
        let wait = [Self.day(0), Self.day(1), Self.day(2, skinTempZ: 2.5)]
        #expect(Self.reds(wait, .production) == [2])
    }

    @Test("A hot night's skin temperature opens only the 2.2.0 gate")
    func hotNightSkin() {
        let hot = [Self.day(0), Self.day(1, acute: .hotNight, skinTempZ: 2.5)]
        #expect(Self.reds(hot, .production).isEmpty)
        #expect(Self.reds(hot, .hotNightSkinCounted) == [1])
        #expect(Self.reds(hot, .production) == CUSUMVariant.current.redRows(in: hot))
        #expect(Self.reds(hot, .hotNightSkinCounted) == CUSUMVariant.hotNightSkinCounted.redRows(in: hot))
    }

    @Test("An R1 night between two over-threshold nights breaks the confirmation; fed its z, it does not")
    func droppedResidual() {
        let days = [
            Self.day(0, respiratoryZ: 2.2), Self.day(1, residual: nil, rhrZ: 2, labels: [.exogenous], acute: .exogenousSingleNight),
            Self.day(2),
        ]
        #expect(Self.reds(days, .production).isEmpty)
        #expect(Self.reds(days, .droppedResidualsFed) == [1])
        // A night with no z at all stays missing in every rung.
        let missing = [Self.day(0, respiratoryZ: 2.2), Self.day(1, residual: nil, rhrZ: nil, rhr: nil), Self.day(2)]
        #expect(Self.reds(missing, .all).isEmpty)
    }

    @Test("An R0 night is judged against h × 1.5 in production, against h without the multiplier")
    func contextMultiplier() {
        // Night 0: S = 1.5 > h = 1. Night 1 (R0, h = 2): S = 3 is not over 2 × 1.5, so the run breaks; night 2 (R0): S = 4.5 is over
        // 3, but only once in a row. Without the multiplier night 1 confirms, with the respiratory-rate evidence of night 0.
        let days = [
            Self.day(0, threshold: 1, respiratoryZ: 2.2), Self.day(1, threshold: 2, context: true), Self.day(2, threshold: 2, context: true),
        ]
        #expect(Self.reds(days, .production).isEmpty)
        #expect(Self.reds(days, .contextMultiplierOff) == [1])
        #expect(Self.reds(days, .production) == CUSUMVariant.current.redRows(in: days))
    }

    @Test("A night whose only R0 label is CLOCK_SHIFT is judged against h × 1.25, as the engine does, here, in CUSUMVariant and in DayTrace")
    func clockShiftMultiplier() {
        // Night 0 (h = 1): S = 1.5, over. Night 1 (h = 2.2): S = 3.0, over 2.2 × 1.25 = 2.75 but not over 2.2 × 1.5 = 3.3, so the
        // engine confirms on night 1; under 1.5 the run would break there and night 2 (S = 4.5) would be over only once in a row.
        func days(_ labels: Set<ContextLabel>) -> [DayTrace] {
            [
                Self.day(0, threshold: 1, respiratoryZ: 2.2), Self.day(1, threshold: 2.2, labels: labels, context: true),
                Self.day(2, threshold: 2.2, labels: labels, context: true),
            ]
        }
        #expect(Self.reds(days([.clockShift]), .production) == [1])
        // The lab defect fixed on 3 November 2026 (the preregistration's question 5): CUSUMVariant used 1.5 here and found no red.
        #expect(CUSUMVariant.current.redRows(in: days([.clockShift])) == [1])
        #expect(Self.day(1, threshold: 2.2, labels: [.clockShift], context: true, statistic: 3.0).isOverThreshold)
        #expect(!Self.day(1, threshold: 2.2, labels: [.clockShift, .weekend], context: true, statistic: 3.0).isOverThreshold)
        // With WEEKEND as well the larger multiplier, 1.5, applies.
        #expect(Self.reds(days([.clockShift, .weekend]), .production).isEmpty)
        #expect(CUSUMVariant.current.redRows(in: days([.clockShift, .weekend])).isEmpty)
        #expect(AcuteGapDiagnostics.contextMultiplier(Self.day(0, labels: [.clockShift], context: true)) == 1.25)
        #expect(AcuteGapDiagnostics.contextMultiplier(Self.day(0, labels: [.luteal], context: true)) == 1.5)
        #expect(AcuteGapDiagnostics.contextMultiplier(Self.day(0)) == 1)
        // A hand-built R0 night without a named R0 label keeps 1.5.
        #expect(Self.day(0, context: true).contextThresholdMultiplier == 1.5)
    }

    // MARK: - Miss stages and breaks

    @Test("A missed cluster's furthest step: withheld, over but not confirmed, never over, no residual, inactive")
    func missStages() {
        let rows = [0, 1, 2]
        func stage(_ days: [DayTrace]) -> AcuteGapTally.MissStage { AcuteGapDiagnostics.missStage(rows: rows, days: days) }
        #expect(stage([Self.day(0, statistic: 1.5), Self.day(1, statistic: 3, withheld: true), Self.day(2, residual: 0)]) == .gateWithheld)
        #expect(stage([Self.day(0, statistic: 1.5), Self.day(1, residual: nil), Self.day(2, residual: 0)]) == .notConfirmed)
        #expect(stage([Self.day(0, statistic: 0.5), Self.day(1, statistic: 0.9), Self.day(2, residual: 0)]) == .neverOverThreshold)
        #expect(stage((0..<3).map { Self.day($0, residual: nil) }) == .noResidual)
        let inactive = ActiveLayers(acuteRules: true, acuteCUSUM: false, longTerm: true, behavior: true, swcBand: true)
        #expect(stage((0..<3).map { Self.day($0, statistic: 5, layers: inactive) }) == .inactive)
    }

    @Test("What followed an over-threshold night: dropped by a label, no baseline z, missing, R0, fell below, window end")
    func breaks() {
        func kinds(_ days: [DayTrace]) -> [AcuteGapTally.ConfirmationBreak: Int] {
            var tally = AcuteGapTally()
            AcuteGapDiagnostics.recordBreaks(&tally, rows: Array(days.indices), days: days)
            return tally.breaks
        }
        let over = Self.day(0, statistic: 1.5)
        #expect(kinds([over, Self.day(1, residual: nil, rhrZ: 2, labels: [.exogenous])]) == [.droppedByLabel: 1])
        #expect(kinds([over, Self.day(1, residual: nil, rhrZ: nil)]) == [.noBaselineZ: 1])
        #expect(kinds([over, Self.day(1, residual: nil, rhr: nil)]) == [.missingNight: 1])
        #expect(kinds([over, Self.day(1, threshold: 1, context: true, statistic: 1.2)]) == [.contextMultiplier: 1])
        #expect(kinds([over, Self.day(1, statistic: 0.4)]) == [.fellBelow: 1])
        #expect(kinds([Self.day(0, statistic: 0.2), over]) == [.windowEnd: 1])
    }

    // MARK: - Real runs

    static let small = ReplayConfiguration(
        populationSeeds: [20_260_923], usersPerSeed: SlowTests.scale(quick: 2, full: 4), dayRange: 400...420,
        calibrationSimulations: 100, scenarios: ComparatorGrid.scenarios
    )

    @Test("The production rung is the engine's red, night for night, on both panels")
    func productionParity() {
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 0, dayRange: 400...420, population: .phase7)
        var memo = CalibrationMemo()
        for scenario in ComparatorGrid.scenarios {
            let trace = UserReplay.run(
                user: user, scenario: scenario, effects: EffectSchedule.effects(for: scenario, user: user), calibrationSimulations: 100,
                memo: &memo
            )
            #expect(Self.reds(trace.days, .production) == trace.days.filter(\.cusumIsRed).map(\.row))
        }
    }

    @Test("Determinism, parity and agreement with AC-1's tallies on the same traces; the report is reproducible")
    func runs() async {
        let sequential = AcuteGapDiagnostics.evaluateSequentially(Self.small)
        let parallel = await AcuteGapDiagnostics.evaluate(Self.small)
        #expect(sequential == parallel)
        #expect(Set(parallel.panels.keys) == [.whoop, .appleWatch])
        for (panel, tally) in parallel.panels {
            #expect(tally.users == Self.small.usersPerSeed)
            #expect(tally.parityMismatches == 0)
            let longroad = tally.comparator[.longroad]
            let reference = tally.comparator[.nightSignal(AcuteGapDiagnostics.reference(panel))]
            #expect(longroad.infections.total > 0)
            let both = tally.clusterCount(.both)
            #expect(both + tally.clusterCount(.longroadOnly) == longroad.infections.detected)
            #expect(both + tally.clusterCount(.referenceOnly) == reference.infections.detected)
            #expect(AcuteGapTally.ClusterGroup.allCases.reduce(0) { $0 + tally.clusterCount($1) } == longroad.infections.total)
            let production = tally.ladder[.production]
            #expect(production?.redEvents == longroad.redEvents && production?.exposureDays == longroad.exposureDays)
            #expect(production?.infections.detected == longroad.infections.detected)
            #expect(production?.recoveredReferenceOnly == 0)
            for group in [AcuteGapTally.ClusterGroup.referenceOnly, .neither] {
                let staged = AcuteGapTally.MissStage.allCases.reduce(0) { $0 + tally.stageCount(group, $1) }
                #expect(staged == tally.clusterCount(group))
            }
            #expect(tally.falseReds.longroadNights == longroad.redNights && tally.falseReds.referenceNights == reference.redNights)
            // Every Longroad red passed the gate.
            let reds = tally.falseReds
            #expect(reds.longroadRespiratoryOnly + reds.longroadSkinOnly + reds.longroadBoth == reds.longroadNights)
        }
        let report = ReplayReport.acuteGapMarkdown(parallel, command: "test")
        #expect(report == ReplayReport.acuteGapMarkdown(sequential, command: "test"))
        #expect(report.contains("### 39.A. ") && report.contains("### 39.AG1. ") && report.contains("### 39.AG8. ")
            && report.contains("### 39.AG10. "))
        #expect(report.contains("docs/plans/2026-11-02-apple-acute-gap-preregistration.md"))
    }
}
