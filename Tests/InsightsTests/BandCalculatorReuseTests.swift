import Foundation
import Testing
import VitalsCore
@testable import Insights
@testable import ModelEngine

/// Engines review E10 (8 November 2026): `BandCalculator` uses the engine's own hardware-change floor (`HardwareChangeFloor.index`),
/// skin-temperature trend (`RobustBaseline.rollingMedian`) and baseline eligibility (`RobustBaseline.isBaselineEligible`) instead of
/// its copies. `Reference` keeps the copies as they were before (verbatim), and every night of several sequences (labels the
/// baseline excludes and some it keeps, calibration nights, unscored nights, missing values, hardware changes close together and
/// in the first rows) gives the same bits both ways. No Insights output moved, so no version bump.
@Suite("BandCalculator: the engine's helpers give the same bits as the copies they replaced")
struct BandCalculatorReuseTests {

    typealias F = SeriesFixtures

    /// The pre-change code, verbatim apart from the names.
    enum Reference {
        static func skinTempTrend(rows: [FeatureRow], at t: Int) -> Double? {
            typealias B = EngineParameters.Baseline
            guard rows.indices.contains(t) else { return nil }
            let floor = hardwareFloor(rows: rows, at: t, lookback: B.skinTempDetrendWindowDays - 1)
            let start = max(floor, t - (B.skinTempDetrendWindowDays - 1))
            let values = (start...t).compactMap { i -> Double? in
                isBaselineEligible(rows[i]) ? rows[i].skinTemp : nil
            }
            guard values.count >= B.skinTempTrendMinimumValidNights else { return nil }
            return DeterministicStats.median(values)
        }

        static func laggedTypicalRange(nights: [SeriesInputs.Night], value: (FeatureRow) -> Double?) -> [ClosedRange<Double>?] {
            typealias B = EngineParameters.Baseline
            let rows = nights.map(\.row)
            return rows.indices.map { t in
                let start = t - B.lagStartDays
                guard start >= 0 else { return nil }
                let floor = hardwareFloor(rows: rows, at: t, lookback: B.lagStartDays)
                guard max(start, floor) <= t - B.lagEndDays else { return nil }
                let values = (max(start, floor)...(t - B.lagEndDays)).compactMap { i -> Double? in
                    isBaselineEligible(rows[i]) ? value(rows[i]) : nil
                }
                return BandCalculator.robustRange(values, minimum: B.minimumValidNights)
            }
        }

        static func isBaselineEligible(_ row: FeatureRow) -> Bool {
            row.isDetectorEligible && row.labels.isDisjoint(with: EngineParameters.Baseline.excludedLabels)
        }

        static func hardwareFloor(rows: [FeatureRow], at t: Int, lookback: Int) -> Int {
            var index = t
            while index >= max(0, t - lookback) {
                if rows[index].hardwareChanged { return index }
                index -= 1
            }
            return 0
        }
    }

    /// Sequences that exercise every branch of the copies: excluded and kept labels, calibration and unscored nights, missing skin
    /// temperature and SpO₂, and hardware changes (at row 0, two within one window, one late).
    static func sequences() -> [[SeriesInputs.Night]] {
        let labels: [Set<ContextLabel>] = [[], [.travel], [.weekend], [.exogenous], [.luteal], [.altitude, .late], [.feelingUnwell],
                                           [.transientImmune], [.training], [.clockShift]]
        var result: [[SeriesInputs.Night]] = []
        for (variant, changes) in [[Int](), [0], [40, 52], [95, 150], [61, 62, 170]].enumerated() {
            result.append(F.nights(200) { i, spec in
                let phase = Double(i * (variant + 3))
                spec.skin = (i * 7 + variant) % 13 == 0 ? nil : 33.2 + 0.004 * Double(i) + 0.15 * sin(phase / 5)
                spec.spo2 = (i + variant) % 9 == 0 ? nil : 95 + Double((i * 5 + variant) % 4) * 0.5
                spec.labels = (i * 3 + variant) % 4 == 0 ? labels[(i + variant) % labels.count] : []
                spec.calibrating = (i + 2 * variant) % 17 == 0
                spec.scored = (i + variant) % 23 != 5
                spec.hardwareChanged = changes.contains(i)
            })
        }
        return result
    }

    @Test("The skin-temperature trend: the same bits on every night, including out-of-range nights")
    func skinTrend() {
        var compared = 0
        for nights in Self.sequences() {
            let rows = nights.map(\.row)
            for t in -1...(rows.count) {
                let new = BandCalculator.skinTempTrend(rows: rows, at: t)
                let old = Reference.skinTempTrend(rows: rows, at: t)
                #expect(new?.bitPattern == old?.bitPattern, "night \(t)")
                if new != nil { compared += 1 }
            }
        }
        #expect(compared > 500, "premise: most nights have a trend (\(compared))")
    }

    @Test("The SpO₂ lagged range: the same bits on every night")
    func spo2Range() {
        var compared = 0
        for nights in Self.sequences() {
            let new = BandCalculator.laggedTypicalRange(nights: nights, value: \.spo2)
            let old = Reference.laggedTypicalRange(nights: nights, value: \.spo2)
            #expect(new.count == old.count)
            for (t, (a, b)) in zip(new, old).enumerated() {
                #expect(a?.lowerBound.bitPattern == b?.lowerBound.bitPattern && a?.upperBound.bitPattern == b?.upperBound.bitPattern, "night \(t)")
                if a != nil { compared += 1 }
            }
        }
        #expect(compared > 500, "premise: most nights have a range (\(compared))")
    }

    @Test("The helpers themselves: the engine's floor and eligibility equal the copies on every in-range row")
    func helpers() {
        for nights in Self.sequences() {
            let rows = nights.map(\.row)
            for t in rows.indices {
                for lookback in [0, 21, 59, 108] {
                    #expect(HardwareChangeFloor.index(rows: rows, at: t, lookback: lookback)
                        == Reference.hardwareFloor(rows: rows, at: t, lookback: lookback))
                }
                #expect(RobustBaseline.isBaselineEligible(rows: rows, at: t) == Reference.isBaselineEligible(rows[t]))
            }
        }
    }
}
