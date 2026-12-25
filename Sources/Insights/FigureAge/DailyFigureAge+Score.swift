import Foundation
import VitalsCore

extension DailyFigureAge {

    /// Why a day has its level: the stand-out part, the override, or an ordinary day. For the one plain line of phase 2 (note §8)
    /// and lr-inspect section 17. Raw values are a contract (`FigureAgeShadow`); the order is the report's column order.
    public enum Reason: String, Sendable, Codable, CaseIterable {
        /// The night's heart ran calmer than usual (child) or above usual (old).
        case nightHeart
        /// Slept longer (child) or shorter (old) than usual.
        case sleepLength
        /// Went to bed later than usual (old only).
        case lateBedtime
        /// Moved more (child) or less (old) than usual yesterday.
        case movement
        /// An ordinary day for this person (middle, or no stand-out part in the level's direction).
        case usual
        /// Override: an acute yellow night or a red night in the last seven.
        case strain
        /// Override: the person marked feeling unwell (FEELING_UNWELL, or TRANSIENT_IMMUNE once the engine relabels a cluster).
        case unwell
        /// Override: travel.
        case travel

        /// The same reason as the picture carries it (`VitalsCore.FigureAgeCause`, same raw value): AppCore hands it to the scene
        /// with the level of the same record. Case by case, so a new reason does not compile without one.
        public var cause: FigureAgeCause {
            switch self {
            case .nightHeart: .nightHeart
            case .sleepLength: .sleepLength
            case .lateBedtime: .lateBedtime
            case .movement: .movement
            case .usual: .usual
            case .strain: .strain
            case .unwell: .unwell
            case .travel: .travel
            }
        }
    }

    /// How a day's level was decided. Raw values are a contract (`FigureAgeShadow`).
    public enum Basis: String, Sendable, Codable, CaseIterable {
        /// Ranked among the person's own days.
        case history
        /// The fixed cut (fewer than 21 days of history, or parameters without history).
        case fallback
        /// An override (strain, unwell, travel).
        case override
    }

    /// One morning's score: the composite and its parts (each already weighted and renormalized, so they add up to the value), or
    /// nil when the night left nothing to score; and the override, if any.
    public struct Score: Sendable, Equatable {
        public let value: Double?
        /// Last night's heart.
        public let night: Double?
        /// Last night's sleep length and bedtime (the sleep part's two pieces).
        public let sleepLength: Double?
        public let bedtime: Double?
        /// Yesterday's steps.
        public let movement: Double?
        public let override: Reason?

        public init(value: Double?, night: Double?, sleepLength: Double?, bedtime: Double?, movement: Double?, override: Reason?) {
            self.value = value
            self.night = night
            self.sleepLength = sleepLength
            self.bedtime = bedtime
            self.movement = movement
            self.override = override
        }

        /// Whether the day enters the person's history (scored, no override).
        public var countsInHistory: Bool { value != nil && override == nil }
    }

    /// One morning's outcome.
    public struct Outcome: Sendable, Equatable {
        public let day: Int
        public let level: FigureAgeLevel
        public let basis: Basis
        public let reason: Reason
        /// The score the level was decided from (after the cycle adjustment, when one applied).
        public let score: Score
        /// The percentile of today's score among the history (nil for the fixed cut and overrides).
        public let percentile: Double?
        /// The days in the history when the level was decided (scored, no override, in the last 56 days).
        public let historyCount: Int
        /// The cycle adjustment added to a LUTEAL night's night part and score (nil when none applied).
        public let cycleShift: Double?

        public init(
            day: Int, level: FigureAgeLevel, basis: Basis, reason: Reason, score: Score, percentile: Double?, historyCount: Int,
            cycleShift: Double?
        ) {
            self.day = day
            self.level = level
            self.basis = basis
            self.reason = reason
            self.score = score
            self.percentile = percentile
            self.historyCount = historyCount
            self.cycleShift = cycleShift
        }
    }

    // MARK: - The score

    /// The composite: the weighted mean of the parts present, and the override (strain first, then unwell, then travel). Nil value
    /// without a night or sleep part: movement alone never scores a day.
    public static func score(_ inputs: Inputs, parameters: Parameters = .production) -> Score {
        let override: Reason?
        if parameters.strainOverride, inputs.acuteIsYellow || inputs.recentRed {
            override = .strain
        } else if inputs.labels.contains(.feelingUnwell) || inputs.labels.contains(.transientImmune) {
            override = .unwell
        } else if inputs.labels.contains(.travel) {
            override = .travel
        } else {
            override = nil
        }
        let night = parameters.nightWeight > 0 ? nightPart(inputs) : nil
        let sleep = parameters.sleepWeight > 0 ? sleepParts(inputs) : nil
        let movement = parameters.movementWeight > 0 ? movementPart(inputs) : nil
        guard night != nil || sleep != nil else {
            return Score(value: nil, night: nil, sleepLength: nil, bedtime: nil, movement: nil, override: override)
        }
        var weight: Double = 0
        if night != nil { weight += parameters.nightWeight }
        if sleep != nil { weight += parameters.sleepWeight }
        if movement != nil { weight += parameters.movementWeight }
        let nightTerm: Double? = night.map { parameters.nightWeight * $0 / weight }
        let lengthTerm: Double? = sleep.map { parameters.sleepWeight * $0.length / weight }
        let bedtimeTerm: Double? = sleep.map { parameters.sleepWeight * $0.bedtime / weight }
        let movementTerm: Double? = movement.map { parameters.movementWeight * $0 / weight }
        var value: Double = 0
        for term in [nightTerm, lengthTerm, bedtimeTerm, movementTerm] {
            value += term ?? 0
        }
        return Score(
            value: value, night: nightTerm, sleepLength: lengthTerm, bedtime: bedtimeTerm, movement: movementTerm, override: override
        )
    }

    /// The night part: HRV 0.4, sleeping heart rate 0.4, breathing rate (above usual only) 0.2, renormalized over what exists; its
    /// negative side halved on a TRAINING night.
    static func nightPart(_ inputs: Inputs) -> Double? {
        var sum = 0.0
        var weight = 0.0
        if let z = finite(inputs.hrvZ) {
            sum += Constants.nightHRVWeight * clipped(z)
            weight += Constants.nightHRVWeight
        }
        if let z = finite(inputs.rhrZ) {
            sum += Constants.nightRHRWeight * -clipped(z)
            weight += Constants.nightRHRWeight
        }
        if let z = finite(inputs.respiratoryZ) {
            sum += Constants.nightBreathingWeight * -clipped(max(0, z))
            weight += Constants.nightBreathingWeight
        }
        guard weight > 0 else { return nil }
        var part = sum / weight
        if part < 0, inputs.labels.contains(.training) {
            part *= Constants.trainingNightFactor
        }
        return part
    }

    /// The sleep part's two pieces: duration 0.6 (longer than usual counts up to +1.5), a later bedtime −0.4 (an earlier one never
    /// counts), renormalized over the readings present. Nil when neither reading exists.
    static func sleepParts(_ inputs: Inputs) -> (length: Double, bedtime: Double)? {
        let duration = finite(inputs.sleepDurationZ)
        let onset = finite(inputs.sleepOnsetZ)
        guard duration != nil || onset != nil else { return nil }
        let lengthWeight = duration == nil ? 0.0 : Constants.sleepDurationWeight
        let bedtimeWeight = onset == nil ? 0.0 : Constants.sleepBedtimeWeight
        let total = lengthWeight + bedtimeWeight
        let durationClip = Constants.sleepDurationClip
        let bedtimeClip = Constants.bedtimeClip
        let length = duration.map { lengthWeight * clipped($0, durationClip.lowerBound, durationClip.upperBound) } ?? 0
        let bedtime = onset.map { bedtimeWeight * -clipped(max(0, $0), bedtimeClip.lowerBound, bedtimeClip.upperBound) } ?? 0
        return (length / total, bedtime / total)
    }

    /// Yesterday's steps, clipped to [−2.5, +1.5].
    static func movementPart(_ inputs: Inputs) -> Double? {
        let clip = Constants.movementClip
        return finite(inputs.stepsZ).map { clipped($0, clip.lowerBound, clip.upperBound) }
    }

    static func clipped(_ value: Double, _ low: Double = -Constants.zClip, _ high: Double = Constants.zClip) -> Double {
        min(max(value, low), high)
    }

    /// A reading that is not finite is no reading.
    static func finite(_ value: Double?) -> Double? {
        guard let value, value.isFinite else { return nil }
        return value
    }
}
