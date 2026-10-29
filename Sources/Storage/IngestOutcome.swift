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
///
/// 28 个字段 = 阶段 1/2 定稿的 15 个（不变）+ 阶段 3 Task 10 新增的 13 个年龄与微生命
/// 字段（`assign(_:to:)`/`snapshot(of:)` 逐字段映射见 `VitalsStore.swift`）。新增字段
/// 在 `init` 里全部给了默认值——只关心这 15 个的调用方与测试不用跟着改。
/// A backup carries the 13 as one group (`ageColumns` below, `ExportEnvelope.Settlement.AgeColumns`); a backup from before
/// 29 October 2026 carries only the 15, and `importSettlement` then keeps a local row's 13.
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

    // MARK: - 阶段 3 Task 10 新增（与 `VitalsSchema.V3.DailySettlement` 的新列逐一对应）

    public var ageDelta: Double
    public var ageDisplayDelta: Int?
    public var ageIsCalibrating: Bool
    public var ageLine: String
    public var ageWeekIndex: Int
    public var statusAdjustmentYears: Double
    public var microlivesSleepComponent: Double
    public var microlivesStepsComponent: Double
    public var microlivesIsEvaluable: Bool
    public var ladderPayload: Data
    public var hasSleepRecord: Bool
    public var watchWornYesterday: Bool
    public var ageEngineVersion: String

    public init(
        cycleID: String, sleepID: String, sourceUpdatedAt: Date, settledAt: Date,
        microlives: Double, microlivesLower: Double, microlivesUpper: Double,
        baselineAgeLower: Double, baselineAgeUpper: Double, statusTier: Int,
        contextLabels: [String], headline: String, advice: String,
        dataQuality: DataQuality, isProvisional: Bool,
        ageDelta: Double = 0,
        ageDisplayDelta: Int? = nil,
        ageIsCalibrating: Bool = true,
        ageLine: String = "校准中",
        ageWeekIndex: Int = 0,
        statusAdjustmentYears: Double = 0,
        microlivesSleepComponent: Double = 0,
        microlivesStepsComponent: Double = 0,
        microlivesIsEvaluable: Bool = true,
        ladderPayload: Data = Data(),
        hasSleepRecord: Bool = false,
        watchWornYesterday: Bool = false,
        ageEngineVersion: String = ""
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
        self.ageDelta = ageDelta
        self.ageDisplayDelta = ageDisplayDelta
        self.ageIsCalibrating = ageIsCalibrating
        self.ageLine = ageLine
        self.ageWeekIndex = ageWeekIndex
        self.statusAdjustmentYears = statusAdjustmentYears
        self.microlivesSleepComponent = microlivesSleepComponent
        self.microlivesStepsComponent = microlivesStepsComponent
        self.microlivesIsEvaluable = microlivesIsEvaluable
        self.ladderPayload = ladderPayload
        self.hasSleepRecord = hasSleepRecord
        self.watchWornYesterday = watchWornYesterday
        self.ageEngineVersion = ageEngineVersion
    }
}

extension DailySettlementSnapshot {
    /// The 13 age and microlife fields as the one group a backup row carries (`ExportEnvelope.Settlement.ageColumns`).
    /// `exportEnvelope()` reads it; `importEnvelope` sets it to restore a backup's columns or to keep a local row's.
    var ageColumns: ExportEnvelope.Settlement.AgeColumns {
        get {
            ExportEnvelope.Settlement.AgeColumns(
                ageDelta: ageDelta, ageDisplayDelta: ageDisplayDelta, ageIsCalibrating: ageIsCalibrating, ageLine: ageLine,
                ageWeekIndex: ageWeekIndex, statusAdjustmentYears: statusAdjustmentYears,
                microlivesSleepComponent: microlivesSleepComponent, microlivesStepsComponent: microlivesStepsComponent,
                microlivesIsEvaluable: microlivesIsEvaluable, ladderPayload: ladderPayload, hasSleepRecord: hasSleepRecord,
                watchWornYesterday: watchWornYesterday, ageEngineVersion: ageEngineVersion
            )
        }
        set {
            ageDelta = newValue.ageDelta
            ageDisplayDelta = newValue.ageDisplayDelta
            ageIsCalibrating = newValue.ageIsCalibrating
            ageLine = newValue.ageLine
            ageWeekIndex = newValue.ageWeekIndex
            statusAdjustmentYears = newValue.statusAdjustmentYears
            microlivesSleepComponent = newValue.microlivesSleepComponent
            microlivesStepsComponent = newValue.microlivesStepsComponent
            microlivesIsEvaluable = newValue.microlivesIsEvaluable
            ladderPayload = newValue.ladderPayload
            hasSleepRecord = newValue.hasSleepRecord
            watchWornYesterday = newValue.watchWornYesterday
            ageEngineVersion = newValue.ageEngineVersion
        }
    }
}

extension ExportEnvelope.Settlement.AgeColumns {
    /// The 13 columns at their defaults (`DailySettlementSnapshot.init`'s, the same as the `DailySettlement` model's): a row no
    /// age settlement wrote. `exportEnvelope()` leaves such a row's group out, so a backup never carries defaults over real values.
    static let unset = DailySettlementSnapshot(
        cycleID: "", sleepID: "", sourceUpdatedAt: Date(timeIntervalSince1970: 0), settledAt: Date(timeIntervalSince1970: 0),
        microlives: 0, microlivesLower: 0, microlivesUpper: 0, baselineAgeLower: 0, baselineAgeUpper: 0, statusTier: 0,
        contextLabels: [], headline: "", advice: "", dataQuality: .complete, isProvisional: false
    ).ageColumns
}
