import Foundation

extension DailyFigureAge {

    /// The rule's adjustable parts: the score's weights and the level's split, history, hysteresis, cycle adjustment and strain
    /// override. `.production` is rule A as adopted (10 November 2026, `InsightsConstants.FigureAge`); the replay lab builds its
    /// variants (B–G of section 43) from the same type, so the lab and the app run one implementation. Production code passes
    /// `.production` only (`ShadowIsolationGuardTests`). The inner weights, clips, cuts and windows are not adjustable: they are
    /// the rule's constants.
    public struct Parameters: Sendable, Hashable {
        /// The parts' weights, renormalized over the parts present. A weight of 0 leaves its part out entirely.
        public var nightWeight: Double
        public var sleepWeight: Double
        public var movementWeight: Double
        /// Percentile cut points: below `oldBelowShare` old, at or above `childFromShare` child.
        public var oldBelowShare: Double
        public var childFromShare: Double
        /// Whether the level ranks today among the person's own days (false: the fixed cut every day).
        public var usesHistory: Bool
        /// Hysteresis on the percentile: leaving yesterday's child or old level needs this much past its cut point (production 0).
        public var hysteresis: Double
        /// Whether a LUTEAL night's night part is read against the person's own luteal nights.
        public var cycleAdjusted: Bool
        /// Whether an acute yellow night or a red night in the last seven makes the day old (false: such a day is scored like any
        /// other and enters the history).
        public var strainOverride: Bool

        public init(
            nightWeight: Double, sleepWeight: Double, movementWeight: Double, oldBelowShare: Double, childFromShare: Double,
            usesHistory: Bool, hysteresis: Double, cycleAdjusted: Bool, strainOverride: Bool
        ) {
            self.nightWeight = nightWeight
            self.sleepWeight = sleepWeight
            self.movementWeight = movementWeight
            self.oldBelowShare = oldBelowShare
            self.childFromShare = childFromShare
            self.usesHistory = usesHistory
            self.hysteresis = hysteresis
            self.cycleAdjusted = cycleAdjusted
            self.strainOverride = strainOverride
        }

        /// Rule A (design note §4–5; Roger, 10 November 2026).
        public static let production = Parameters(
            nightWeight: Constants.nightWeight, sleepWeight: Constants.sleepWeight, movementWeight: Constants.movementWeight,
            oldBelowShare: Constants.oldBelowShare, childFromShare: Constants.childFromShare, usesHistory: true, hysteresis: 0,
            cycleAdjusted: true, strainOverride: true
        )
    }
}
