import Foundation
import ModelEngine
import Testing
import TestSupport
@testable import EngineReplayLab

/// AC-1's external comparator arms (preregistration `docs/plans/2026-11-02-ac1-external-comparators-preregistration.md`): hand-worked
/// sequences from the published rules and the marked assumptions, the grid and the matching rule, and the run's determinism.
@Suite("AC-1 comparator arms: NightSignal-style, CuSum, matching, determinism")
struct ComparatorArmTests {

    /// Nights 0… with these values (nil = no value).
    static func series(_ values: [Double?], firstNight: Int = 0) -> [ComparatorNight] {
        values.enumerated().map { ComparatorNight(night: firstNight + $0.offset, rhr: $0.element) }
    }

    /// 14 baseline nights at 60 bpm, then `tail`.
    static func afterBaseline(_ tail: [Double?]) -> [ComparatorNight] {
        series(Array(repeating: 60, count: NightSignalArm.minimumBaselineNights) + tail)
    }

    // MARK: - NightSignal-style

    @Test("NightSignal: +4 bpm on the second consecutive night turns red; the first is yellow; red lasts while the run lasts")
    func nightSignalRedOnNightTwo() {
        let alerts = NightSignalArm.alerts(Self.afterBaseline([64, 64, 64, 60]), settings: .published)
        #expect(alerts.prefix(14).allSatisfy { $0 == .unavailable })
        // Baselines: 60 (14 × 60), then 60 (14 × 60 + 64: the 8th of 15), then 60 again (the two middle values of 16 are 60).
        #expect(Array(alerts.suffix(4)) == [.yellow, .red, .red, .green])
    }

    @Test("NightSignal: no red when the second night is only +3 bpm, or when a missing night separates the two")
    func nightSignalNoRed() {
        #expect(Array(NightSignalArm.alerts(Self.afterBaseline([64, 63]), settings: .published).suffix(2)) == [.yellow, .yellow])
        // A missing night (no value) between two elevated nights (A5).
        #expect(Array(NightSignalArm.alerts(Self.afterBaseline([64, nil, 64]), settings: .published).suffix(3))
            == [.yellow, .unavailable, .yellow])
        // A skipped night index (no row at all) breaks the run too.
        var gapped = Self.afterBaseline([64])
        gapped.append(ComparatorNight(night: 16, rhr: 64))
        #expect(Array(NightSignalArm.alerts(gapped, settings: .published).suffix(2)) == [.yellow, .yellow])
        // +2 bpm is green.
        #expect(NightSignalArm.alerts(Self.afterBaseline([62]), settings: .published).last == .green)
    }

    @Test("NightSignal: n = 3 needs a third night; δ 6 ignores +5; the baseline excludes tonight and averages the two middle values")
    func nightSignalSettingsAndBaseline() {
        let three = NightSignalArm.Settings(redDelta: 4, nights: 3)
        #expect(Array(NightSignalArm.alerts(Self.afterBaseline([64, 64, 64]), settings: three).suffix(3)) == [.yellow, .yellow, .red])
        let six = NightSignalArm.Settings(redDelta: 6, nights: 2)
        #expect(Array(NightSignalArm.alerts(Self.afterBaseline([65, 65]), settings: six).suffix(2)) == [.yellow, .yellow])
        #expect(six.yellowDelta == 5)
        // Values 1…14: no baseline before the 14th earlier value; then the median of 1…14 = 7.5, of 1…15 = 8.
        let baselines = NightSignalArm.baselines(Self.series((1...16).map(Double.init)))
        #expect(baselines.prefix(14).allSatisfy { $0 == nil })
        #expect(baselines[14] == 7.5 && baselines[15] == 8)
        // Missing nights add nothing to the baseline.
        let sparse = NightSignalArm.baselines(Self.series(Array(repeating: 60, count: 13) + [nil, 61, 70]))
        #expect(sparse[14] == nil && sparse[15] == 60)
    }

    // MARK: - CuSum

    /// 28 calibration residuals cycling −1, 0, 1, 2: Q₀.₉₀ = 2 (R type 7: position 24.3 lands among the 2s), so k = 1, and C over them
    /// is 0, 0, 0, 1 repeated: the null's maximum is 1 and C leaves calibration at 1.
    static let calibration: [Double?] = (0..<28).map { Double([-1, 0, 1, 2][$0 % 4]) }

    static func cusum(_ monitoring: [Double?], multiplier: Double = 1) -> (nights: [RHRCuSumArm.Night], alerts: [ComparatorAlert]) {
        let residuals = calibration + monitoring
        let series = series(Array(repeating: 60, count: residuals.count))
        let nights = RHRCuSumArm.statistics(series, residuals: residuals, referenceQuantile: 0.90)
        return (nights, RHRCuSumArm.alerts(series, nights: nights, thresholdMultiplier: multiplier))
    }

    @Test("CuSum: two significant nights with C rising turn red; red holds while significant; C truncates at zero")
    func cusumRedAndReset() {
        let (nights, alerts) = Self.cusum([3, 3, 0, -5, 2])
        #expect(nights.prefix(28).allSatisfy { $0.statistic == nil })
        #expect(nights[28].null == (0..<28).map { $0 % 4 == 3 ? 1.0 : 0 })
        // C: 1 + 3 − 1 = 3, 3 + 3 − 1 = 5, 5 + 0 − 1 = 4, max(0, 4 − 5 − 1) = 0, 0 + 2 − 1 = 1.
        #expect(nights.suffix(5).map(\.statistic) == [3, 5, 4, 0, 1])
        #expect(alerts.prefix(28).allSatisfy { $0 == .unavailable })
        // Night 32: C = 1 equals the null's maximum, so p = 7/28 and it is not significant.
        #expect(Array(alerts.suffix(5)) == [.yellow, .red, .red, .green, .green])
    }

    @Test("CuSum: a candidate whose statistic stops rising is dropped; the multiplier raises the bar")
    func cusumCandidateAndMultiplier() {
        // C: 3, then 3 + 1 − 1 = 3 (significant, not rising: no red), then 3 + 2 − 1 = 4 (rising after a significant night: red).
        #expect(Array(Self.cusum([3, 1, 2]).alerts.suffix(3)) == [.yellow, .yellow, .red])
        // m = 4: C = 3 is under 4 × 1; C = 5 is above (a new candidate); C = 4 equals 4 × 1, so p = 7/28.
        #expect(Array(Self.cusum([3, 3, 0], multiplier: 4).alerts.suffix(3)) == [.green, .yellow, .green])
    }

    @Test("CuSum: k is floored at 0; a night without a residual keeps C and breaks the red run")
    func cusumFloorAndMissing() {
        let residuals: [Double?] = Array(repeating: -1, count: 28) + [0.1, 0.2, nil, 0.3]
        let series = Self.series(Array(repeating: 60, count: residuals.count))
        let nights = RHRCuSumArm.statistics(series, residuals: residuals, referenceQuantile: 0.90)
        // Q₀.₉₀ = −1 → k = max(0, −0.5) = 0; the null is all zeros, so any positive C is significant.
        #expect(nights[28].statistic == 0.1)
        #expect(nights[29].statistic.map { abs($0 - 0.3) < 1e-12 } == true)
        #expect(nights[30].statistic == nights[29].statistic)
        let alerts = RHRCuSumArm.alerts(series, nights: nights, thresholdMultiplier: 1)
        #expect(Array(alerts.suffix(4)) == [.yellow, .red, .unavailable, .yellow])
    }

    @Test("CuSum: more than 14 nights without a value restart the arm (C = 0, a new calibration); 14 do not")
    func cusumRestart() {
        func run(gap: Int) -> [RHRCuSumArm.Night] {
            var series = Self.series(Array(repeating: 60, count: 30))
            series += Self.series(Array(repeating: 60, count: 3), firstNight: 30 + gap)
            let residuals: [Double?] = Self.calibration + [3, 3, 3, 3, 3]
            return RHRCuSumArm.statistics(series, residuals: residuals, referenceQuantile: 0.90)
        }
        let restarted = run(gap: 15)
        #expect(restarted[30].restarted && restarted[30].statistic == nil && restarted[32].statistic == nil)
        let kept = run(gap: 14)
        #expect(!kept[30].restarted && kept[30].statistic == 7 && kept[32].statistic == 11)
    }

    @Test("CuSum residuals: (x − mean) / sample SD over the valid nights of the 28 nights before; 14 needed; none at SD 0")
    func cusumResiduals() {
        // 14 nights alternating 60 and 62: mean 61, sample SD √(14 / 13); then 63.
        let values: [Double?] = (0..<14).map { $0 % 2 == 0 ? 60 : 62 } + [63]
        let residuals = RHRCuSumArm.residuals(Self.series(values))
        #expect(residuals.prefix(14).allSatisfy { $0 == nil })
        #expect(residuals[14].map { abs($0 - 2 / (14.0 / 13).squareRoot()) < 1e-12 } == true)
        // A constant window has SD 0: no residual.
        #expect(RHRCuSumArm.residuals(Self.series(Array(repeating: 60, count: 15))).last == .some(nil))
        // Nights older than 28 leave the window: night 40 sees nights 12…39, of which only 12 and 13 have values.
        var sparse = Self.series(Array(values.dropLast()))
        sparse.append(ComparatorNight(night: 40, rhr: 63))
        #expect(RHRCuSumArm.residuals(sparse).last == .some(nil))
    }

    // MARK: - Grid and matching

    @Test("Grid: 32 cells in four families of eight, the three published cells, Longroad first")
    func grid() {
        #expect(ComparatorArm.catalog.count == 33 && ComparatorArm.catalog.first == .longroad)
        #expect(ComparatorArm.Family.allCases.allSatisfy { $0.cells.count == 8 })
        #expect(Set(ComparatorArm.catalog).count == 33)
        #expect(ComparatorArm.published.allSatisfy(ComparatorArm.catalog.contains))
        #expect(ComparatorArm.published.allSatisfy(\.isPublished) && !ComparatorArm.longroad.isPublished)
        #expect(ComparatorArm.nightSignal(.published).family == .nightSignalTwoNights)
        #expect(ComparatorArm.cusum(.longTerm).family == .cusumLongTerm)
    }

    static func tally(redEvents: Int, detected: Int, total: Int = 100) -> ComparatorTally {
        var tally = ComparatorTally()
        tally.exposureDays = 36_525       // 100 person-years
        tally.redEvents = redEvents
        tally.infections = DetectionTally(total: total, detected: detected, delays: Array(repeating: 2, count: detected), backgroundHits: 0)
        return tally
    }

    @Test("Matching: best detection within the budget; detection ties go to the lower rate, rate ties to the published side")
    func matching() {
        let family = ComparatorArm.Family.nightSignalTwoNights
        let cells = family.cells    // δ 3…10
        var counts = ComparatorCounts()
        counts.tallies[.longroad] = Self.tally(redEvents: 250, detected: 68)
        // Rates 9, 6, 4, 3, 2.4, 2, 1.5, 1 per person-year; detection 90, 85, 80, 75, 70, 70, 60, 50%.
        for (cell, values) in zip(cells, [(900, 90), (600, 85), (400, 80), (300, 75), (240, 70), (200, 70), (150, 60), (100, 50)]) {
            counts.tallies[cell] = Self.tally(redEvents: values.0, detected: values.1)
        }
        // δ 7 (2.4) and δ 8 (2.0) tie at 70%: the lower rate wins.
        #expect(ComparatorSelection.matched(family, counts: counts, budget: 2.5) == .init(arm: cells[5], withinBudget: true))
        // Rates within 0.05: the cell nearer δ 4 wins.
        counts.tallies[cells[5]] = Self.tally(redEvents: 238, detected: 70)
        #expect(ComparatorSelection.matched(family, counts: counts, budget: 2.5) == .init(arm: cells[4], withinBudget: true))
        // Nothing at or under 0.5: the lowest-rate cell, marked.
        #expect(ComparatorSelection.matched(family, counts: counts, budget: 0.5) == .init(arm: cells[7], withinBudget: false))
        // Interpolation at 2.7 between δ 6 (3.0, 75%) and δ 7 (2.4, 70%): 70 + 0.5 × 5 = 72.5%.
        let interpolated = ComparatorSelection.interpolatedDetection(family, counts: counts, budget: 2.7)
        #expect(interpolated.map { abs($0 - 0.725) < 1e-12 } == true)
        #expect(ComparatorSelection.interpolatedDetection(family, counts: counts, budget: 20) == nil)
    }

    // MARK: - Runs

    static let small = ReplayConfiguration(
        populationSeeds: [20_260_923], usersPerSeed: SlowTests.scale(quick: 2, full: 4), dayRange: 400...420,
        calibrationSimulations: 100, scenarios: ComparatorGrid.scenarios
    )

    @Test("Determinism: the parallel run equals the sequential one, bit for bit, and the report is reproducible")
    func determinism() async {
        let sequential = ComparatorGrid.evaluateSequentially(Self.small)
        let parallel = await ComparatorGrid.evaluate(Self.small)
        #expect(sequential == parallel)
        #expect(Set(sequential.panels.keys) == [.whoop, .appleWatch])
        let result = ComparatorGrid.Result(tuning: parallel, holdout: sequential)
        let report = ReplayReport.comparatorsMarkdown(result, command: "test")
        #expect(report == ReplayReport.comparatorsMarkdown(result, command: "test"))
        #expect(report.contains("### 38.A. ") && report.contains("### 38.AC1. ") && report.contains("### 38.AC2h. ")
            && report.contains("### 38.AC3. ") && report.contains("### 38.AC5. "))
        #expect(report.contains("docs/plans/2026-11-02-ac1-external-comparators-preregistration.md"))
        #expect(ComparatorArm.catalog.allSatisfy { parallel.panels[.whoop]?.tallies[$0]?.users == Self.small.usersPerSeed })
    }

    @Test("Longroad's row is the lab's own count on the same traces (NullTally, AcuteVariantTally)")
    func longroadRowMatchesTheLab() {
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 0, dayRange: 400...420, population: .phase7)
        var memo = CalibrationMemo()
        let null = UserReplay.run(user: user, scenario: .null, effects: [], calibrationSimulations: 100, memo: &memo)
        let acute = UserReplay.run(
            user: user, scenario: .acute, effects: EffectSchedule.effects(for: .acute, user: user), calibrationSimulations: 100, memo: &memo
        )
        let counts = ComparatorCounts(user: user, nullTrace: null, acuteTrace: acute)
        let longroad = counts[.longroad]
        let lab = NullTally(trace: null, user: user)
        #expect(longroad.redEvents == lab.redEvents && longroad.redNights == lab.reds && longroad.exposureDays == lab.cusumDays)
        let reference = AcuteVariantTally(user: user, nullTrace: null, acuteTrace: acute)
        #expect(longroad.infections == reference.infections && longroad.vaccines == reference.vaccines)
        #expect(longroad.infections.total > 0)
        // External arms count reds only where the confirmation layer is active.
        for arm in ComparatorArm.catalog {
            let reds = ComparatorRedRows.redRows(days: null.days, arms: [arm])[arm] ?? []
            #expect(reds.allSatisfy { null.days[$0].layers.acuteCUSUM })
        }
    }
}
