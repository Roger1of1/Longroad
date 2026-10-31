import Foundation

/// 精神预报的一条校准标签（规格 10.3「校准」；阶段 4 计划 Task 11；阶段 7 Task 26 并入感觉打卡）。
///
/// 两个来源，同一结构：会话自评落定时落成 `forecastLabel` 事件（参考时刻 = 本人结束的读书会话的结束时刻，分段自评 = 该读段结束）；
/// 感觉打卡落成 `forecastCheckInLabel` 事件（参考时刻 = 打卡时刻）。评分 1–5，带当时场景用的预报输入。
/// 校准与记分卡只从 `inputs` 按候选参数重算参考时刻的天气档，不存天气本身——参数一变天气就变。
///
/// Since SceneEngine 3.7.0 (research handoff LP2) every label carries an explicit `outcome`: which question the rating answers.
/// Only `.energy` labels (answers to the declared energy question) calibrate and score the energy forecast
/// (`ForecastCalibrator.trainsEnergyForecast`). A check-in writes one `.energy` label when the energy question was answered and one
/// `.feeling` label for the feel answer (`checkInLabels`); session and reading-stretch self-ratings are `.sessionRating` — the
/// personal-experiment outcome, kept identifiable but not used as future energy. Payloads written before 3.7.0 have no `outcome` key
/// and decode as `.legacyUnknown`; `ForecastLabelRecovery` recovers their meaning from the event kind and the retained check-ins.
/// A payload whose `outcome` value this build does not know (written by a newer build) decodes as `.unrecognized` and is never
/// recovered or treated as energy.
///
/// Check-in labels written since 31 October 2026 carry `checkInID`, the id of the `feelCheckIn` event they come from (LP6 protocol
/// section 11, LP2 item 1: the typed energy record links to its check-in). Optional and additive: older labels and session ratings
/// decode it as nil, and nil is not encoded.
public struct ForecastLabel: Sendable, Equatable, Codable {
    /// 会话自评标签的事件种类（`AppCoreConstants.ForecastCalibration.labelEventKind` 取它；`lr-inspect` 不依赖 AppCore 也要数）。
    public static let sessionEventKind = "forecastLabel"
    /// 感觉打卡标签的事件种类（`AppCoreConstants.ForecastCalibration.checkInLabelEventKind` 取它）。
    public static let checkInEventKind = "forecastCheckInLabel"

    /// Which question the rating answers (3.7.0). Payloads without the key decode as `.legacyUnknown`; an unknown value decodes as
    /// `.unrecognized`.
    public let outcome: ForecastLabelOutcome
    /// 自评描述的时刻：取这一刻生效的天气档。
    public let referenceTime: Date
    /// 自评（1–5，越高越精神）。
    public let rating: Int
    /// 当时场景用的预报输入（起床时刻、睡眠段、习惯起床、最近运动结束、时区）。
    public let inputs: ForecastInputs
    /// The `feelCheckIn` event this check-in label comes from (`FeelCheckIn.id`, `feel.<seconds>`); nil for session ratings and for
    /// check-in labels written before 31 October 2026.
    public let checkInID: String?

    public init(outcome: ForecastLabelOutcome, referenceTime: Date, rating: Int, inputs: ForecastInputs, checkInID: String? = nil) {
        self.outcome = outcome
        self.referenceTime = referenceTime
        self.rating = rating
        self.inputs = inputs
        self.checkInID = checkInID
    }

    /// The same label with another outcome (used when recovering the meaning of a legacy payload).
    public func with(outcome: ForecastLabelOutcome) -> ForecastLabel {
        ForecastLabel(outcome: outcome, referenceTime: referenceTime, rating: rating, inputs: inputs, checkInID: checkInID)
    }

    // MARK: - Write path

    /// The labels for one feel check-in: one `.energy` label when the energy question was answered, then one `.feeling` label for
    /// the feel answer. There is no fallback from energy to feel: a check-in without energy produces no energy label. Both carry
    /// `checkInID` (the check-in's id; nil leaves the link out).
    public static func checkInLabels(
        feel: Int, energy: Int?, referenceTime: Date, inputs: ForecastInputs, checkInID: String? = nil
    ) -> [ForecastLabel] {
        var labels: [ForecastLabel] = []
        if let energy {
            labels.append(ForecastLabel(
                outcome: .energy, referenceTime: referenceTime, rating: energy, inputs: inputs, checkInID: checkInID
            ))
        }
        labels.append(ForecastLabel(outcome: .feeling, referenceTime: referenceTime, rating: feel, inputs: inputs, checkInID: checkInID))
        return labels
    }

    /// The label for a focus-session or reading-stretch self-rating (`.sessionRating`).
    public static func sessionRating(_ rating: Int, referenceTime: Date, inputs: ForecastInputs) -> ForecastLabel {
        ForecastLabel(outcome: .sessionRating, referenceTime: referenceTime, rating: rating, inputs: inputs)
    }

    // MARK: - Codable (additive: payloads before 3.7.0 have no `outcome`, payloads before 31 October 2026 no `checkInID`)

    private enum CodingKeys: String, CodingKey {
        case outcome, referenceTime, rating, inputs, checkInID
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // A missing key is a pre-3.7.0 payload (`.legacyUnknown`, recovered by `ForecastLabelRecovery` where certain); a value this
        // build does not know is `.unrecognized`, which is never recovered or guessed.
        if let raw = try container.decodeIfPresent(String.self, forKey: .outcome) {
            outcome = ForecastLabelOutcome(rawValue: raw) ?? .unrecognized
        } else {
            outcome = .legacyUnknown
        }
        referenceTime = try container.decode(Date.self, forKey: .referenceTime)
        rating = try container.decode(Int.self, forKey: .rating)
        inputs = try container.decode(ForecastInputs.self, forKey: .inputs)
        checkInID = try container.decodeIfPresent(String.self, forKey: .checkInID)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(outcome.rawValue, forKey: .outcome)
        try container.encode(referenceTime, forKey: .referenceTime)
        try container.encode(rating, forKey: .rating)
        try container.encode(inputs, forKey: .inputs)
        try container.encodeIfPresent(checkInID, forKey: .checkInID)
    }
}

/// What a forecast label measures (SceneEngine 3.7.0, research handoff LP2). Stored as its raw value in label payloads; cases are
/// only ever added (storage contracts are additive).
public enum ForecastLabelOutcome: String, Sendable, Equatable, Hashable, CaseIterable, Codable {
    /// The answer to the declared energy question of a check-in ("And your energy?"). The only outcome that calibrates and scores
    /// the energy forecast.
    case energy
    /// The answer to the feel question of a check-in ("How do you feel right now?"): feeling / mood, not energy.
    case feeling
    /// A focus-session or reading-stretch self-rating ("How did this session feel?"): session satisfaction, the personal-experiment
    /// outcome. Not used as a future-energy label.
    case sessionRating
    /// A payload written before outcomes were recorded (no `outcome` key) whose meaning cannot be recovered from retained source
    /// records. Never treated as energy.
    case legacyUnknown
    /// A payload whose `outcome` value this build does not know (written by a newer build). `ForecastLabelRecovery` returns it
    /// unchanged and it is never treated as energy. This build never writes it.
    case unrecognized
}
