import Foundation
import VitalsCore

/// The nights behind one day's band decision, rebuilt from the rows for RD-1 (`SWCBandUncertainty`, shadow only). Nothing in the
/// engine calls this; `step` is unchanged and so is every output and fingerprint.
extension SWCBand {

    /// The two windows the day's band position compared: the 7-night window's eligible nights and the nights the band's centre and
    /// SD were computed from, with the half-width floor that computation used.
    public struct UncertaintyWindows: Sendable, Equatable {
        /// The 7-night window's eligible nights (`rows[max(0, t−6)...t]`), by row index ascending: the values `step` averaged into
        /// the 7-night mean, in its order.
        public let week: [SWCBandUncertainty.Night]
        /// The eligible nights of the window the band was last computed from (`rows[L−28..<L]`, L = `bandDay`), ascending: the
        /// values behind `SWCState.baselineMean` and `bandHalfWidth`, in their order.
        public let baseline: [SWCBandUncertainty.Night]
        /// L, the day of the band's last successful computation (`SWCState.lastRecomputeDay`), ≤ t. Usually t itself: the band is
        /// recomputed every day and keeps its last value only when the window has fewer than 14 eligible nights (R-11-1).
        public let bandDay: Int
        /// The half-width floor of that computation: 0.06, or 0.20 when the window held an SDNN-only night (lane I T38).
        public let halfWidthFloor: Double

        public init(week: [SWCBandUncertainty.Night], baseline: [SWCBandUncertainty.Night], bandDay: Int, halfWidthFloor: Double) {
            self.week = week
            self.baseline = baseline
            self.bandDay = bandDay
            self.halfWidthFloor = halfWidthFloor
        }
    }

    /// The windows behind day t's band position, for `state` = the `SWCState` after `step` at t and `labelOverrides` = the
    /// overrides `step` was given at t (`EngineRunner`: the snapshot's relabels, plus t's provisional EXOGENOUS on an R1 night).
    /// The same eligibility code as `step` (`eligibleValue`, the hardware-change floor at each window's own day, the SDNN floor).
    ///
    /// nil unless the rebuilt windows reproduce the state bit for bit: the baseline nights' mean is `state.baselineMean` and
    /// max(0.5 × their SD, the floor) is `state.bandHalfWidth` (the same functions in the same order), and the 7-night window has
    /// enough eligible nights for a mean. A band kept from an earlier day whose window has since been relabelled does not
    /// reproduce and gives nil, as does a band that is not established. The caller compares the 7-night mean with the engine's
    /// own (`DailyEngineOutput.swcRolling7Mean`).
    public static func uncertaintyWindows(
        rows: [FeatureRow], at t: Int, labelOverrides: [Int: ContextLabel], state: SWCState,
        minimumHalfWidth: Double = EngineParameters.SWC.minimumHalfWidth
    ) -> UncertaintyWindows? {
        guard rows.indices.contains(t), let bandDay = state.lastRecomputeDay, bandDay <= t, bandDay >= 0,
              let center = state.baselineMean, let halfWidth = state.bandHalfWidth else { return nil }
        // `maintainBand`'s window at L: `max(0, L − 28)..<L` once established, `(L − 28)..<L` (L ≥ 28) when it was first
        // established; the two are the same range.
        let bandFloor = HardwareChangeFloor.index(rows: rows, at: bandDay, lookback: hardwareChangeLookbackDays)
        let bandWindow = max(0, bandDay - EngineParameters.SWC.recomputeWindowCycles)..<bandDay
        let baseline = eligibleNights(rows: rows, in: bandWindow, overrides: labelOverrides, floor: bandFloor)
        let values = baseline.map(\.value)
        guard values.count >= EngineParameters.SWC.baselineMinimumValidNights,
              let mean = DeterministicStats.mean(values),
              let sd = DeterministicStats.sampleSD(values) else { return nil }
        let lowerBound = halfWidthLowerBound(
            rows: rows, in: bandWindow, overrides: labelOverrides, floor: bandFloor, minimumHalfWidth: minimumHalfWidth
        )
        guard mean == center, max(EngineParameters.SWC.sdMultiplier * sd, lowerBound) == halfWidth else { return nil }
        let weekFloor = HardwareChangeFloor.index(rows: rows, at: t, lookback: hardwareChangeLookbackDays)
        let week = eligibleNights(rows: rows, in: rollingWindow(at: t), overrides: labelOverrides, floor: weekFloor)
        guard week.count >= rollingMinimumValidNights(at: t) else { return nil }
        return UncertaintyWindows(week: week, baseline: baseline, bandDay: bandDay, halfWidthFloor: lowerBound)
    }

    /// `eligibleValues` with each value's row index.
    static func eligibleNights(
        rows: [FeatureRow], in window: Range<Int>, overrides: [Int: ContextLabel], floor: Int
    ) -> [SWCBandUncertainty.Night] {
        window.compactMap { index in
            eligibleValue(rows, at: index, overrides: overrides, floor: floor).map { SWCBandUncertainty.Night(day: index, value: $0) }
        }
    }
}
