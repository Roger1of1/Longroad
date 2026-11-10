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
        /// The picture-combinations preregistration's part B (R4; `docs/plans/2026-11-10-picture-combinations-preregistration.md`,
        /// a draft, lab only): how far the night part's reference moves from the engine's lagged baseline (nights t−21…t−7) toward
        /// the person's own last seven nights. Each heart z (ln RMSSD, sleeping heart rate, breathing rate) becomes
        /// z − w × (the mean of the same z over the reference nights among the previous `recentReferenceNights` calendar days:
        /// those with a finite value, an acute verdict that is not yellow, and no label of the engine's baseline exclusions;
        /// at least `recentReferenceMinimum` of them, else that z is no reading). 0 (production) leaves every z as it is and
        /// reads nothing back; 1 is "last night against the last seven"; 0.5 the half-way blend.
        public var heartReferenceWeight: Double
        /// The same preregistration's part C (R3): a strain morning (acute yellow, or a red night in the last seven) is ranked by
        /// its own score like any day but is never a child's day (a child becomes middle), still stays out of the history, and an
        /// unwell or travel label decides it as on any other day; without a score it stays old. Read only with
        /// `strainOverride`; false (production) keeps the override's forced old day.
        public var strainDayScored: Bool

        public init(
            nightWeight: Double, sleepWeight: Double, movementWeight: Double, oldBelowShare: Double, childFromShare: Double,
            usesHistory: Bool, hysteresis: Double, cycleAdjusted: Bool, strainOverride: Bool, heartReferenceWeight: Double = 0,
            strainDayScored: Bool = false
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
            self.heartReferenceWeight = heartReferenceWeight
            self.strainDayScored = strainDayScored
        }

        /// Rule A (design note §4–5; Roger, 10 November 2026).
        public static let production = Parameters(
            nightWeight: Constants.nightWeight, sleepWeight: Constants.sleepWeight, movementWeight: Constants.movementWeight,
            oldBelowShare: Constants.oldBelowShare, childFromShare: Constants.childFromShare, usesHistory: true, hysteresis: 0,
            cycleAdjusted: true, strainOverride: true
        )
    }
}
