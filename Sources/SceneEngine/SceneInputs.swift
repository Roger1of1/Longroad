import Foundation
import VitalsCore

/// `SceneComposer.compose` 的全部输入（规格 10.1 / 10.2 / 10.4 / 10.6）。由 Task 12 `SceneService` 组装；全是值，时刻由调用方传入。
public struct SceneInputs: Sendable, Equatable, Codable {
    public let facts: SettlementFacts
    /// 当日位置阶梯（Task 5 `MicrolifeLadderBuilder`）。
    public let ladder: MicrolifeLadder
    /// 到此刻的当日累计步数；nil = HealthKit 读不到 / 无手表来源。
    public let stepsNow: Double?
    /// rate₁₂₀：最近 120 分钟的步数速率（步/分）；nil = 数据不足，不画虚线投影。
    public let stepRatePerMinute120: Double?
    /// 活动识别状态（Task 7）。
    public let activity: ActivityRecognizerState
    /// E(now)：10.3 两过程模型的运动后回落项；无运动传 0。
    public let exerciseRecovery: Double
    /// 此刻天气；nil = 天空空白。
    public let weather: Weather?
    /// 体型平滑状态（Task 11 周更后持久化）。
    public let body: BodyShapeState
    /// 专注会话覆盖；非 nil 时姿态由会话种类决定。
    public let session: SessionOverride?
    /// 字幕行（第 8 节动作 / 9.2 中性观察句 / 系统状态句），多数日子为空；参数本身不截断。
    public let subtitle: String
    public let now: Date
    /// 今日的 28 日中位入睡时刻（本地）；nil = 无数据（不画虚线投影、姿态不按入睡前 30 分钟画歇着）。
    /// 虚线投影的剩余清醒分钟由它与 `now` 现算，不另存一份。
    public let habitualBedtime: Date?

    // MARK: Current energy (LP4 Steps A–B; read only under `spiritPolicy == .currentEnergy`)

    /// How spirit is chosen. Default `.morningTier`: today's coupled mapping, bit-identical output; the fields below are then ignored.
    public let spiritPolicy: SpiritPolicy
    /// Candidate energy answers of the current scene day, in any order (`CurrentEnergyPolicy`; AppCore reads them from stored
    /// check-ins observed in `[SceneHorizon.dayStart(containing: now), now]`). Expired ones stay in, so the reading can say "expired".
    public let currentEnergy: [CurrentEnergyReport]
    /// Starts of recorded sleep episodes (main sleep or nap, `end <= now`) that may cut a report (LP4-D4).
    public let knownSleepStarts: [Date]
    /// The end of the current scene day (`SceneHorizon.after(now, calendar:)`); nil = no horizon cut.
    public let spiritHorizon: Date?
    /// The predicted spirit timeline (`CurrentEnergyPolicy.predictedTimeline`) from the same forecast inputs, personal parameters
    /// and window as the sky's timeline; empty without forecast inputs. The composer uses it only when the sky is drawn
    /// (`facts.hasSleepRecord`), so spirit is predicted exactly when the sky is.
    public let predictedSpirit: [SpiritTransition]
    /// What `subtitle` asks for, when it is the day's advice (3.15.0); nil when it is a sentence about the system, an older day's words
    /// or nothing.
    public let advice: DayAdvice?
    /// The day's numbers beside the person's usual ones (3.15.0), of today's own settlement; nil where none is known.
    public let readout: DayReadout?

    public init(
        facts: SettlementFacts,
        ladder: MicrolifeLadder,
        stepsNow: Double?,
        stepRatePerMinute120: Double?,
        activity: ActivityRecognizerState,
        exerciseRecovery: Double,
        weather: Weather?,
        body: BodyShapeState,
        session: SessionOverride?,
        subtitle: String,
        now: Date,
        habitualBedtime: Date?,
        spiritPolicy: SpiritPolicy = .morningTier,
        currentEnergy: [CurrentEnergyReport] = [],
        knownSleepStarts: [Date] = [],
        spiritHorizon: Date? = nil,
        predictedSpirit: [SpiritTransition] = [],
        advice: DayAdvice? = nil,
        readout: DayReadout? = nil
    ) {
        self.facts = facts
        self.ladder = ladder
        self.stepsNow = stepsNow
        self.stepRatePerMinute120 = stepRatePerMinute120
        self.activity = activity
        self.exerciseRecovery = exerciseRecovery
        self.weather = weather
        self.body = body
        self.session = session
        self.subtitle = subtitle
        self.now = now
        self.habitualBedtime = habitualBedtime
        self.spiritPolicy = spiritPolicy
        self.currentEnergy = currentEnergy
        self.knownSleepStarts = knownSleepStarts
        self.spiritHorizon = spiritHorizon
        self.predictedSpirit = predictedSpirit
        self.advice = advice
        self.readout = readout
    }

    // MARK: - Codable (additive: encodings without the LP4 keys decode with the defaults; defaults are not encoded)

    private enum CodingKeys: String, CodingKey {
        case facts, ladder, stepsNow, stepRatePerMinute120, activity, exerciseRecovery, weather, body, session, subtitle, now
        case habitualBedtime
        case spiritPolicy, currentEnergy, knownSleepStarts, spiritHorizon, predictedSpirit
        case advice, readout
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        facts = try container.decode(SettlementFacts.self, forKey: .facts)
        ladder = try container.decode(MicrolifeLadder.self, forKey: .ladder)
        stepsNow = try container.decodeIfPresent(Double.self, forKey: .stepsNow)
        stepRatePerMinute120 = try container.decodeIfPresent(Double.self, forKey: .stepRatePerMinute120)
        activity = try container.decode(ActivityRecognizerState.self, forKey: .activity)
        exerciseRecovery = try container.decode(Double.self, forKey: .exerciseRecovery)
        weather = try container.decodeIfPresent(Weather.self, forKey: .weather)
        body = try container.decode(BodyShapeState.self, forKey: .body)
        session = try container.decodeIfPresent(SessionOverride.self, forKey: .session)
        subtitle = try container.decode(String.self, forKey: .subtitle)
        now = try container.decode(Date.self, forKey: .now)
        habitualBedtime = try container.decodeIfPresent(Date.self, forKey: .habitualBedtime)
        spiritPolicy = try container.decodeIfPresent(SpiritPolicy.self, forKey: .spiritPolicy) ?? .morningTier
        currentEnergy = try container.decodeIfPresent([CurrentEnergyReport].self, forKey: .currentEnergy) ?? []
        knownSleepStarts = try container.decodeIfPresent([Date].self, forKey: .knownSleepStarts) ?? []
        spiritHorizon = try container.decodeIfPresent(Date.self, forKey: .spiritHorizon)
        predictedSpirit = try container.decodeIfPresent([SpiritTransition].self, forKey: .predictedSpirit) ?? []
        advice = try container.decodeIfPresent(DayAdvice.self, forKey: .advice)
        readout = try container.decodeIfPresent(DayReadout.self, forKey: .readout)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(facts, forKey: .facts)
        try container.encode(ladder, forKey: .ladder)
        try container.encodeIfPresent(stepsNow, forKey: .stepsNow)
        try container.encodeIfPresent(stepRatePerMinute120, forKey: .stepRatePerMinute120)
        try container.encode(activity, forKey: .activity)
        try container.encode(exerciseRecovery, forKey: .exerciseRecovery)
        try container.encodeIfPresent(weather, forKey: .weather)
        try container.encode(body, forKey: .body)
        try container.encodeIfPresent(session, forKey: .session)
        try container.encode(subtitle, forKey: .subtitle)
        try container.encode(now, forKey: .now)
        try container.encodeIfPresent(habitualBedtime, forKey: .habitualBedtime)
        // The LP4 fields at their defaults are not encoded: such inputs encode exactly as before the fields existed.
        if spiritPolicy != .morningTier { try container.encode(spiritPolicy, forKey: .spiritPolicy) }
        if !currentEnergy.isEmpty { try container.encode(currentEnergy, forKey: .currentEnergy) }
        if !knownSleepStarts.isEmpty { try container.encode(knownSleepStarts, forKey: .knownSleepStarts) }
        try container.encodeIfPresent(spiritHorizon, forKey: .spiritHorizon)
        if !predictedSpirit.isEmpty { try container.encode(predictedSpirit, forKey: .predictedSpirit) }
        try container.encodeIfPresent(advice, forKey: .advice)
        try container.encodeIfPresent(readout, forKey: .readout)
    }
}
