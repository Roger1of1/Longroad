import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// RD-1 in the issued-readiness record (shadow only; docs/research/2026-11-01-backend-and-prediction-research.md): P(tier = k) for
/// the slope tier the record shows, Recover, Care, Steady and Go. Never drawn, never told to anyone, and no engine output reads it
/// (`IssuedReadinessGuardTests`): it exists to be scored (EV-3, EV-4; lr-inspect section 12).
///
/// **How.** The engine run that decided the tier recorded the band decision's uncertainty for the day
/// (`ModelEngine.SWCBandUncertainty.Shadow`: P(below), P(within), P(above) of the sustained band position, from the uncertainty of
/// the 7-night mean and of the band's centre and SD, through the tier's hysteresis). Everything else that sets the tier shown is
/// known exactly at issue and is applied as the report applied it: the acute rule (yellow or confirmed red → Recover,
/// `AgeEngine.StatusItem.tier`) and the display rules (`ReadinessPolicy`: "something's off" likely → Recover, low confidence → towards
/// Steady, possible → no Go). So P(tier = k) is the sum of the position probabilities whose position the rules map to k. On an acute
/// night the vector is all Recover; in general it puts all its mass on the tier shown as the band uncertainty goes to zero, because
/// the rules applied to the engine's own position must give the tier shown (else the vector is withheld).
///
/// What it does not model: the acute layer's and the display rules' own uncertainty (they are treated as known), and anything about
/// tomorrow. It is a probability for today's tier; EV-4's T1 scores it against tomorrow's issued tier as a forecast.
public struct TierProbabilities: Sendable, Equatable, Codable {

    /// P(tier = k) for the four tiers; they sum to 1.
    public struct Vector: Sendable, Equatable, Codable {
        public let recover: Double
        public let care: Double
        public let steady: Double
        public let go: Double

        public init(recover: Double, care: Double, steady: Double, go: Double) {
            self.recover = recover
            self.care = care
            self.steady = steady
            self.go = go
        }

        public func probability(of tier: StatusTier) -> Double {
            switch tier {
            case .recover: recover
            case .care: care
            case .steady: steady
            case .go: go
            }
        }

        /// The four probabilities in `StatusTier` order (`rawValue` 0…3, lowest tier first): the order a ranked probability score
        /// reads them in.
        public var ordered: [Double] { StatusTier.allCases.map(probability(of:)) }
    }

    /// Why a recorded band shadow gave no tier vector. Raw values are a contract.
    public enum Withheld: String, Sendable, Codable, CaseIterable {
        /// The shadow is not of the record's engine output (another cycle or day).
        case otherEngineOutput
        /// A band position maps to no tier under the record's facts (a TRAVEL night: the slope has no tier then).
        case noTier
        /// The rules applied to the engine's own sustained position do not give the tier shown: the report drawn was built from
        /// another engine output than the one recorded last by the issue time, so the vector would not collapse to the tier shown.
        case shownTierDiffers
    }

    /// `SWCBandUncertainty.method` of the shadow.
    public let method: String
    /// nil exactly when `withheld` is set.
    public let tiers: Vector?
    public let withheld: Withheld?
    /// The engine run's band shadow, as recorded (its statistics, the hysteresis state before the day, both position vectors).
    public let band: SWCBandUncertainty.Shadow

    public init(method: String, tiers: Vector?, withheld: Withheld?, band: SWCBandUncertainty.Shadow) {
        self.method = method
        self.tiers = tiers
        self.withheld = withheld
        self.band = band
    }

    /// The tier vector of `band` for a record showing `shown`, with the acute flags and labels of `output` (the engine output of the
    /// same run) and the report's `confidence` and "something's off" grade. Pure.
    public static func make(
        band: SWCBandUncertainty.Shadow, output: DailyEngineOutput, confidence: ConfidenceLevel?, offSignal: OffSignalGrade,
        shown: StatusTier
    ) -> TierProbabilities {
        func withheld(_ reason: Withheld) -> TierProbabilities {
            TierProbabilities(method: band.method, tiers: nil, withheld: reason, band: band)
        }
        guard band.cycleID == output.cycleID, band.statistics.dayIndex == output.dayIndex else { return withheld(.otherEngineOutput) }
        // The report's rules (`DailyReportBuilder`): the sustained tier by `StatusItem`, then `ReadinessPolicy`. `isScored: true` is
        // an assumption: a night can have a band position without being scored (the 7-night mean reads the nights before it), and
        // the report gives such a night no sustained tier. Whenever this reproduction differs from the tier shown, the check against
        // `shown` below withholds the vector (`shownTierDiffers`), so the assumption never reaches a record.
        func display(_ position: BandPosition) -> StatusTier? {
            StatusItem.tier(
                band: position, acuteIsYellow: output.acuteIsYellow, cusumIsRed: output.cusumIsRed, labels: output.labels,
                isScored: true
            ).map { ReadinessPolicy.displayTier(sustained: $0, confidence: confidence, offSignal: offSignal).tier }
        }
        let positions: [BandPosition] = [.below, .within, .above]
        let tiers = positions.compactMap(display)
        guard tiers.count == positions.count else { return withheld(.noTier) }
        guard display(band.sustainedBand) == shown else { return withheld(.shownTierDiffers) }
        var mass = [Double](repeating: 0, count: StatusTier.allCases.count)
        for (position, tier) in zip(positions, tiers) {
            mass[tier.rawValue] += band.sustained.probability(of: position)
        }
        return TierProbabilities(
            method: band.method,
            tiers: Vector(recover: mass[0], care: mass[1], steady: mass[2], go: mass[3]),
            withheld: nil, band: band
        )
    }
}
