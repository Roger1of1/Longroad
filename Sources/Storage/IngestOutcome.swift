import Foundation

/// 一次 ingest 的结果。
public enum IngestOutcome: Sendable, Equatable {
    /// 首次见到这条记录。
    case inserted
    /// 已存在且来源未更新（或来源更旧，属于乱序响应）。
    case unchanged
    /// 来源更新更晚，已覆盖。调用方需要重放下游状态。
    case replaced(previousUpdatedAt: Date)

    public var requiresReplay: Bool {
        if case .replaced = self { return true }
        return false
    }
}

/// `DailySettlement` 的值类型镜像，用于跨隔离域传递。
public struct DailySettlementSnapshot: Sendable, Equatable {
    public var cycleID: String
    public var sleepID: String
    public var sourceUpdatedAt: Date
    public var settledAt: Date
    public var microlives: Double
    public var microlivesLower: Double
    public var microlivesUpper: Double
    public var baselineAgeLower: Double
    public var baselineAgeUpper: Double
    public var statusTier: Int
    public var contextLabels: [String]
    public var headline: String
    public var advice: String
    public var dataQuality: DataQuality
    public var isProvisional: Bool

    public init(
        cycleID: String, sleepID: String, sourceUpdatedAt: Date, settledAt: Date,
        microlives: Double, microlivesLower: Double, microlivesUpper: Double,
        baselineAgeLower: Double, baselineAgeUpper: Double, statusTier: Int,
        contextLabels: [String], headline: String, advice: String,
        dataQuality: DataQuality, isProvisional: Bool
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
