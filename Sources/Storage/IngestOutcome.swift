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

/// 观测写入核心（`VitalsStore.applyObservation`）的细粒度结果。
///
/// 拉取路径的 `upsertObservation` 把它折成 `IngestOutcome`：`.stale` 并入 `.unchanged`——
/// 对拉取而言「乱序拿到旧版本」与「没变」都是不写、不重放。导入路径（`importEnvelope`）
/// 要把 `.stale` 单独计成 `ImportSummary.skipped`（本地更新，备份里的是旧版本）。
enum ObservationWrite: Sendable, Equatable {
    case inserted
    case unchanged
    case replaced(previousUpdatedAt: Date)
    /// 传入的 `sourceUpdatedAt` 比库里的旧，以本地为准，没写。
    case stale
}

/// 没有版本戳的表（结算、journal 标签）按内容合并的结果。`VitalsStore.applySettlement`
/// 返回它，`importEnvelope` 的 journal 标签合并也用它。没有 `stale`：没有版本戳就谈不上
/// 新旧，内容不同一律以传入的为准（R-18-1：结算以备份为准）。
enum MergeWrite: Sendable, Equatable {
    case inserted
    case unchanged
    case updated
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
