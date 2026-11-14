import Foundation

/// What the figure's spirit means at an instant under the current-energy policy (LP4 design §5.1; LP4-D10 as changed by Roger on
/// 30 October 2026: without a valid answer, spirit is predicted from the body).
///
/// | `source` | `band` | `value` | `observedAt` | `expiresAt` | `noReport` / `lastReportAt` |
/// |---|---|---|---|---|---|
/// | `.reported` | the answer's band | the answer (1…5) | when it was answered | end of its validity (§4.3) | nil / nil |
/// | `.predicted` | the forecast's band at `now` | nil | when this predicted band began | the next predicted change (or the horizon); nil = holds | why no answer is used; the last expired answer's time |
/// | `.unknown` | nil | nil | nil | nil | why no answer is used; the last expired answer's time |
///
/// Text surfaces must say "estimated" for `.predicted` and must not call `.unknown` "steady" (the picture still uses the Steady vector).
///
/// Step C (SceneEngine 3.11.0, 10 November 2026): the figure draws the reading (`SceneParameters.spiritReading`). On a strain day the
/// drawn reading is capped (`capped(at:)`, `SceneConstants.Scene.CurrentEnergy.strainCeiling`): `band` is then the ceiling and
/// `uncappedBand` the band the policy gave; every other field is the policy's. `uncappedBand` is nil whenever the cap changed
/// nothing, so a reading that was never capped encodes as before (the key is absent).
public struct SpiritReading: Sendable, Equatable, Codable, Hashable {

    public enum Source: String, Sendable, Codable, Hashable, CaseIterable {
        /// A valid explicit energy answer (LP4-D1, validity LP4-D2–D4).
        case reported
        /// No valid answer: the two-process forecast's value now, in spirit bands with the person's parameters (`CurrentEnergyPolicy`).
        case predicted
        /// No valid answer and no prediction (no forecast, or the `.unknown` fallback).
        case unknown
    }

    /// Why no answer is in use (predicted and unknown readings).
    public enum NoReport: String, Sendable, Codable, Hashable, CaseIterable {
        /// No candidate answer in the current scene day.
        case notReported
        /// There was one, but none is valid now (validity, a recorded sleep or the horizon ended it).
        case expired
        /// Placeholders and line-art frames only (LP4 design §5.4); the policy never produces it.
        case notAssessed
    }

    public let source: Source
    /// nil only when `source == .unknown`.
    public let band: SpiritBand?
    /// The answer (1…5) of a reported reading; 4 and 5 share `.high`.
    public let value: Int?
    public let observedAt: Date?
    public let expiresAt: Date?
    public let noReport: NoReport?
    /// The newest expired answer's `observedAt` when `noReport == .expired`.
    public let lastReportAt: Date?
    /// Step C: the policy's band when a strain day's ceiling lowered it (`capped(at:)`); nil otherwise.
    public let uncappedBand: SpiritBand?

    public init(
        source: Source, band: SpiritBand? = nil, value: Int? = nil, observedAt: Date? = nil, expiresAt: Date? = nil,
        noReport: NoReport? = nil, lastReportAt: Date? = nil, uncappedBand: SpiritBand? = nil
    ) {
        self.source = source
        self.band = band
        self.value = value
        self.observedAt = observedAt
        self.expiresAt = expiresAt
        self.noReport = noReport
        self.lastReportAt = lastReportAt
        self.uncappedBand = uncappedBand
    }

    /// The reading of a line-art frame or placeholder (LP4 design §5.4): no data is drawn, so text never calls it "steady".
    public static let notAssessed = SpiritReading(source: .unknown, noReport: .notAssessed)

    /// This reading never above `ceiling` (Step C's strain-day cap, plan row R3): a band with more energy than the ceiling becomes the
    /// ceiling and keeps the policy's band in `uncappedBand`. Unknown readings, bands at or below the ceiling and a nil ceiling are
    /// returned unchanged.
    public func capped(at ceiling: SpiritBand?) -> SpiritReading {
        guard let ceiling, let band, band.depth < ceiling.depth else { return self }
        return SpiritReading(
            source: source, band: ceiling, value: value, observedAt: observedAt, expiresAt: expiresAt, noReport: noReport,
            lastReportAt: lastReportAt, uncappedBand: band
        )
    }

    /// The render vector: the band's, or Steady when unknown (LP4-D6: unknown draws the neutral vector, only text says "not noted").
    public var spirit: Spirit {
        (band ?? .steady).spirit
    }
}

/// How the figure's spirit is chosen (LP4 design §5.1). `.morningTier` is the coupled mapping of SceneEngine 3.10.0 and earlier
/// (spirit = this morning's status tier, the slope's tier), kept as the `SceneInputs` default and the rollback; `.currentEnergy` reads
/// `CurrentEnergyPolicy` instead. Production composes with `.currentEnergy` since Step C (SceneEngine 3.11.0, 10 November 2026,
/// Roger's go in `docs/plans/2026-11-10-picture-combinations-plan.md` §3): rolling back is the one argument of `SceneService.init`.
public enum SpiritPolicy: String, Sendable, Codable, CaseIterable {
    case morningTier
    case currentEnergy
}

/// A point of the predicted spirit timeline: from `at` the predicted band is `band` (the spirit counterpart of `WeatherTransition`,
/// on the same 5-minute grid from the wake time).
public struct SpiritTransition: Sendable, Equatable, Codable, Hashable {
    public let at: Date
    public let band: SpiritBand

    public init(at: Date, band: SpiritBand) {
        self.at = at
        self.band = band
    }
}
