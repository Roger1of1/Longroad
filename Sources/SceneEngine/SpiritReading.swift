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

    public init(
        source: Source, band: SpiritBand? = nil, value: Int? = nil, observedAt: Date? = nil, expiresAt: Date? = nil,
        noReport: NoReport? = nil, lastReportAt: Date? = nil
    ) {
        self.source = source
        self.band = band
        self.value = value
        self.observedAt = observedAt
        self.expiresAt = expiresAt
        self.noReport = noReport
        self.lastReportAt = lastReportAt
    }

    /// The render vector: the band's, or Steady when unknown (LP4-D6: unknown draws the neutral vector, only text says "not noted").
    public var spirit: Spirit {
        (band ?? .steady).spirit
    }
}

/// How the figure's spirit is chosen (LP4 design §5.1). `.morningTier` is today's coupled mapping (spirit = this morning's status
/// tier, the slope's tier) and the default everywhere; `.currentEnergy` reads `CurrentEnergyPolicy` instead. Switching production to
/// `.currentEnergy` is Step C: an engine output change that waits for Roger's go (SceneEngine version, fingerprints, spec §1/§10.1/
/// §10.2/§10.6, methods page, scene-element reference, strings).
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
