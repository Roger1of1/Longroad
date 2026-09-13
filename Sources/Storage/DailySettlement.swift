import Foundation
import SwiftData

/// 数据质量。规格 10.1 的降级显示依据。
public enum DataQuality: String, Sendable, CaseIterable {
    /// 全部来源齐备。
    case complete
    /// 部分缺失（WHOOP 未打分、Apple Watch 佩戴不足）。
    case partial
    /// 无法评估（旅行日）。
    case unavailable
}

/// 结算结果。widget 只读这一张表的最新一行。
@Model
public final class DailySettlement {
    public var cycleID: String = ""
    public var sleepID: String = ""
    /// 结算所依据的 recovery.updated_at。用来检测 WHOOP 事后重算。
    public var sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)
    public var settledAt: Date = Date(timeIntervalSince1970: 0)

    /// 当日微生命及其不确定性区间。
    public var microlives: Double = 0
    public var microlivesLower: Double = 0
    public var microlivesUpper: Double = 0

    /// 周更基准年龄的区间。
    public var baselineAgeLower: Double = 0
    public var baselineAgeUpper: Double = 0

    /// 四档状态，0 最低（Recover）到 3 最高（Go For It）。
    public var statusTier: Int = 0
    /// 上下文标签的 rawValue 列表。
    public var contextLabels: [String] = []

    public var headline: String = ""
    public var advice: String = ""
    public var dataQuality: String = DataQuality.complete.rawValue
    /// 14:00 截止仍未 SCORED 时的临时结算。SCORED 出现后会被覆盖。
    public var isProvisional: Bool = false

    public init(
        cycleID: String = "", sleepID: String = "",
        sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0),
        settledAt: Date = Date(timeIntervalSince1970: 0),
        microlives: Double = 0, microlivesLower: Double = 0, microlivesUpper: Double = 0,
        baselineAgeLower: Double = 0, baselineAgeUpper: Double = 0,
        statusTier: Int = 0, contextLabels: [String] = [],
        headline: String = "", advice: String = "",
        dataQuality: String = DataQuality.complete.rawValue,
        isProvisional: Bool = false
    ) {
        self.cycleID = cycleID
        self.sleepID = sleepID
        self.sourceUpdatedAt = sourceUpdatedAt
        self.settledAt = settledAt
        self.microlives = microlives
        self.microlivesLower = microlivesLower
        self.microlivesUpper = microlivesUpper
        self.baselineAgeLower = baselineAgeLower
        self.baselineAgeUpper = baselineAgeUpper
        self.statusTier = statusTier
        self.contextLabels = contextLabels
        self.headline = headline
        self.advice = advice
        self.dataQuality = dataQuality
        self.isProvisional = isProvisional
    }
}
