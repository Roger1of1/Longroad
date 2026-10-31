import AgeEngine
import Foundation
import VitalsCore

/// 动作引擎的逐日输入（一个结算周期一条；Task 16 的 `ActionInputsBuilder` 组装）。纯值，决定是它们的纯函数。
///
/// 周期配对（阶段 4b 计划「偏离量的来源」表）：周期 N 的这一行里，步数是**周期 N − 1** 的 Apple 白天、睡眠是**周期 N** 的主睡眠、
/// strain 是**周期 N − 1** 自己白天的——与 `AgeService` 的「昨日行为项」、`FeatureRow.precedingDaytimeStrain` 同一配对。
public struct ActionDay: Sendable, Equatable, Codable {
    public let cycleID: String
    /// 引擎行下标（`DailyEngineOutput.dayIndex`），连续；缺结算的周期没有 `ActionDay`，但下标照样占位。
    public let dayIndex: Int
    /// 当夜有效标签，已并入事后改标（R1 的 EXOGENOUS、R3 的 TRANSIENT_IMMUNE）。
    public let labels: Set<ContextLabel>
    /// 结算是否临时（WHOOP 未打分，规格 11.4）。
    public let isProvisional: Bool
    /// 当天的引擎切片；引擎没跑出输出为 nil。
    public let engine: EngineSlice?
    /// 周期 N − 1 的 Apple 白天步数（`AppleDailyRecord.steps`）。
    public let yesterdaySteps: Double?
    /// 周期 N 的主睡眠。
    public let lastNight: SleepNight?
    /// 周期 N − 1 自己白天的 WHOOP strain（`CycleRecord.strain`）。
    public let precedingDayStrain: Double?
    /// 当日结算的微生命（`DailySettlementSnapshot.microlives`）。
    public let microlives: Double?
    /// 微生命是否可评估（`DailySettlementSnapshot.microlivesIsEvaluable`；TRAVEL 日不可评估，规格 6.6）。
    public let microlivesEvaluable: Bool
    /// 周期 N − 1 白天的「活动步数」（阶段 7 Task 7，裁定 R-P7-33：步数 + 非步数锻炼的净当量，轮椅使用者为推动 + 当量）——结算时
    /// `AgeService` 算好、落 `activityEquivalents` 事件的那一份，与微生命步数项同一个数。有它时触发 2 的表岁当量读 `total`；
    /// nil = 那天没有可折的锻炼、也不是轮椅使用者（活动步数就是 `yesterdaySteps`）。动作 A 的漂移与典型步数仍读 `yesterdaySteps`（走路本身）。
    public let yesterdayActivity: ActivityEquivalents?

    public init(
        cycleID: String,
        dayIndex: Int,
        labels: Set<ContextLabel>,
        isProvisional: Bool,
        engine: EngineSlice?,
        yesterdaySteps: Double?,
        lastNight: SleepNight?,
        precedingDayStrain: Double?,
        microlives: Double?,
        microlivesEvaluable: Bool,
        yesterdayActivity: ActivityEquivalents? = nil
    ) {
        self.cycleID = cycleID
        self.dayIndex = dayIndex
        self.labels = labels
        self.isProvisional = isProvisional
        self.engine = engine
        self.yesterdaySteps = yesterdaySteps
        self.lastNight = lastNight
        self.precedingDayStrain = precedingDayStrain
        self.microlives = microlives
        self.microlivesEvaluable = microlivesEvaluable
        self.yesterdayActivity = yesterdayActivity
    }

    /// 触发 2 的步数项输入：有活动记录读它的 `total`，否则读 `yesterdaySteps`（与 `AgeService` 的微生命步数项同一个数）。
    public var yesterdayActivitySteps: Double? {
        if let yesterdayActivity { return yesterdayActivity.total }
        return yesterdaySteps
    }
}

// MARK: - Codable

extension ActionDay {
    /// The synthesized encoding written out, with `labels` sorted by raw value (29 October 2026): a `Set` iterates in an order that
    /// follows the per-process hash seed, so the same day had different bytes in two launches whenever it had two or more labels.
    /// Same JSON shape, nil optionals omitted; decoding stays synthesized and accepts any order.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(cycleID, forKey: .cycleID)
        try container.encode(dayIndex, forKey: .dayIndex)
        try container.encode(labels.sorted { $0.rawValue < $1.rawValue }, forKey: .labels)
        try container.encode(isProvisional, forKey: .isProvisional)
        try container.encodeIfPresent(engine, forKey: .engine)
        try container.encodeIfPresent(yesterdaySteps, forKey: .yesterdaySteps)
        try container.encodeIfPresent(lastNight, forKey: .lastNight)
        try container.encodeIfPresent(precedingDayStrain, forKey: .precedingDayStrain)
        try container.encodeIfPresent(microlives, forKey: .microlives)
        try container.encode(microlivesEvaluable, forKey: .microlivesEvaluable)
        try container.encodeIfPresent(yesterdayActivity, forKey: .yesterdayActivity)
    }
}
