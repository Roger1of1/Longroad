import Foundation

/// What Home's picture showed when the person opened the check-in (LP6 protocol section 3 "Exposure", section 11 LP2 item 3;
/// 31 October 2026). People may lean their energy answer toward the sky they see, so the trial's exposure analysis needs the sky
/// (and the figure's spirit) as drawn, not as recomputed later.
///
/// Taken from the picture Home draws at `shownAt`, the moment the check-in opens: the same scene snapshot and the same per-instant
/// parameters the screen draws (AppPresentation, `SceneScreenModel.checkInExposure(at:)`). The check-in sheet is full height and
/// covers the picture while the person answers, so the picture at opening is the last one seen before the questions. In neutral
/// terms: Insights does not depend on SceneEngine; AppPresentation maps the scene's values.
///
/// Since 31 October 2026 it also records the shadow spirit (`shadowSpirit`, LP4 Step C evidence): what the figure's spirit would show
/// at `shownAt` under the current-energy policy, taken from the same drawn snapshot, so `SpiritShadowEvaluation` can compare it with
/// the energy then answered. Older exposures decode it as nil ("not recorded").
public struct CheckInExposure: Sendable, Equatable, Codable, Hashable {

    /// The sky categories (SceneEngine `Weather`, same raw values).
    public enum Sky: String, Sendable, Codable, CaseIterable, Hashable {
        case clear
        case cloudy
        case rain
    }

    /// The four render vectors the figure's spirit can wear, named by the band that draws them (SceneEngine `SpiritBand`, same raw
    /// values: high = the Go vector, steady = Steady, low = Care, drained = Recover). Under today's morning-tier policy the vector
    /// follows this morning's status tier; from LP4 Step C (SceneEngine 3.11.0) it follows the current-energy reading. `sceneVersion` tells which.
    public enum Spirit: String, Sendable, Codable, CaseIterable, Hashable {
        case high
        case steady
        case low
        case drained

        /// LP4-D5's band of an explicit 1…5 energy answer (the mapping of SceneEngine `SpiritBand(energy:)`, mirrored here because
        /// Insights does not depend on SceneEngine; AppPresentationTests compare the two): 1 drained, 2 low, 3 steady, 4–5 high.
        /// Outside 1…5 → nil.
        public init?(energy: Int) {
            switch energy {
            case 1: self = .drained
            case 2: self = .low
            case 3: self = .steady
            case 4, 5: self = .high
            default: return nil
            }
        }

        /// 0 for high … 3 for drained (SceneEngine `SpiritBand.depth`): the ordinal scale of `SpiritShadowEvaluation`.
        public var depth: Int {
            switch self {
            case .high: 0
            case .steady: 1
            case .low: 2
            case .drained: 3
            }
        }
    }

    /// The figure's spirit at `shownAt` under LP4's current-energy policy (`CurrentEnergyPolicy`; Roger's LP4-D10, 30 October 2026) —
    /// what Step C would draw — while today's picture still wears the morning tier (`spirit`). Taken at the check-in's opening from
    /// the inputs the drawn snapshot was composed with (`SceneSnapshot.spiritReading(at:)`), so it holds only what was known when that
    /// picture was made: the answer being given is stored after the opening and is never part of it. A neutral copy of SceneEngine's
    /// `SpiritReading` (same raw values), plus the body's prediction alone and the policy's rules version.
    public struct ShadowSpirit: Sendable, Equatable, Codable, Hashable {

        /// SceneEngine `SpiritReading.Source`.
        public enum Source: String, Sendable, Codable, CaseIterable, Hashable {
            /// An earlier explicit energy answer, still valid.
            case reported
            /// No valid answer: predicted from the body (the two-process forecast with the person's parameters).
            case predicted
            /// No valid answer and no prediction; the picture would draw the Steady vector (LP4-D6).
            case unknown
        }

        /// SceneEngine `SpiritReading.NoReport`.
        public enum NoReport: String, Sendable, Codable, CaseIterable, Hashable {
            case notReported
            case expired
            case notAssessed
        }

        public let source: Source
        /// The band shown; nil only when `source == .unknown`.
        public let band: Spirit?
        /// The earlier answer (1…5) of a reported reading.
        public let value: Int?
        /// When the reported answer was given, or when the predicted band began.
        public let observedAt: Date?
        /// When the reading would change: the answer's validity end, or the next predicted change (nil = holds).
        public let expiresAt: Date?
        /// Why no answer was in use (predicted and unknown readings).
        public let noReport: NoReport?
        /// The newest expired answer's time when `noReport == .expired`.
        public let lastReportAt: Date?
        /// The body's prediction at `shownAt` whatever the answers (`CurrentEnergyInputs.predictedBand(at:)`): the band a predicted
        /// reading shows; nil = none (no forecast, a blank sky, or before the wake time).
        public let bodyPrediction: Spirit?
        /// The policy's rules version (SceneEngine `SceneConstants.Scene.CurrentEnergy.rulesVersion`).
        public let rulesVersion: Int

        public init(
            source: Source, band: Spirit?, value: Int? = nil, observedAt: Date? = nil, expiresAt: Date? = nil, noReport: NoReport? = nil,
            lastReportAt: Date? = nil, bodyPrediction: Spirit?, rulesVersion: Int
        ) {
            self.source = source
            self.band = band
            self.value = value
            self.observedAt = observedAt
            self.expiresAt = expiresAt
            self.noReport = noReport
            self.lastReportAt = lastReportAt
            self.bodyPrediction = bodyPrediction
            self.rulesVersion = rulesVersion
        }

        /// The band the picture would draw: the reading's, or Steady when unknown (LP4-D6: unknown draws the neutral vector).
        public var drawnBand: Spirit {
            band ?? .steady
        }
    }

    /// The instant whose picture this is (the check-in's opening).
    public let shownAt: Date
    /// The sky drawn; nil = a blank sky (no forecast, no sleep record, line art, or the locked picture).
    public let sky: Sky?
    /// The vector the figure wore; nil = none of the four (no current picture produces that).
    public let spirit: Spirit?
    /// `generatedAt` of the scene snapshot drawn; nil = none was drawn (the line-art picture: no snapshot yet, or locked).
    public let snapshotGeneratedAt: Date?
    /// The SceneEngine version of the picture drawn (`SceneParameters.sceneVersion`).
    public let sceneVersion: String
    /// The shadow spirit at `shownAt` (`ShadowSpirit`); nil = not recorded: exposures before 31 October 2026's shadow record, the
    /// line-art and locked pictures (no snapshot drawn), and snapshots written without the current-energy inputs.
    public let shadowSpirit: ShadowSpirit?

    public init(
        shownAt: Date, sky: Sky?, spirit: Spirit?, snapshotGeneratedAt: Date?, sceneVersion: String, shadowSpirit: ShadowSpirit? = nil
    ) {
        self.shownAt = shownAt
        self.sky = sky
        self.spirit = spirit
        self.snapshotGeneratedAt = snapshotGeneratedAt
        self.sceneVersion = sceneVersion
        self.shadowSpirit = shadowSpirit
    }
}
