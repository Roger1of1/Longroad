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

/// The current `DailySettlement`: the class nested in `VitalsSchema.V5`.
///
/// Code everywhere uses this alias, never `VitalsSchema.V5.DailySettlement`. The 4.0.0 class it replaced stays frozen in
/// `VitalsSchema.V3` (`DailySettlementV4.swift`) for the migration from V4.
public typealias DailySettlement = VitalsSchema.V5.DailySettlement

extension VitalsSchema.V5 {
    /// 结算结果（组件不读这张表，只读场景快照）。
    ///
    /// Schema 5.0.0: the 28 columns of 4.0.0 (`VitalsSchema.V3.DailySettlement`) with one change (owner decision 10, research
    /// ST-1): the context labels are stored as explicit `Data`, `contextLabelsPayload` (`ArrayColumnCoding`, a JSON array),
    /// instead of a `[String]` column that SwiftData maps as transformable. `contextLabels` reads and writes them as before,
    /// so callers do not change; it is not a column, so no `#Predicate` or sort can name it. `SchemaV5Tests` pins the layout.
    @Model
    public final class DailySettlement {
        // MARK: - 阶段 1/2 定稿的 15 列（5.0.0 起标签存为 `contextLabelsPayload`）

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
        /// The context labels' raw values (`ContextLabel.rawValue`) in their stored order, as a JSON array; zero bytes = none
        /// (`ArrayColumnCoding`). Read and write them through `contextLabels`.
        public var contextLabelsPayload: Data = Data()

        public var headline: String = ""
        public var advice: String = ""
        public var dataQuality: String = DataQuality.complete.rawValue
        /// 14:00 截止仍未 SCORED 时的临时结算。SCORED 出现后会被覆盖。
        public var isProvisional: Bool = false

        // MARK: - 阶段 3 Task 10 新增的 13 列：年龄与微生命

        /// 周更基准年龄的中心值 Δ_base（`AgeEngine.BaselineAgeEstimate.delta`）。
        public var ageDelta: Double = 0
        /// 滞后后的显示整数 Δ；`nil` = 校准中（`AgeEngine.BaselineAgeEstimate.displayedDelta`）。
        public var ageDisplayDelta: Int? = nil
        /// 基准年龄是否仍在校准中（`AgeEngine.CalibrationGate`）。
        public var ageIsCalibrating: Bool = true
        /// 点小人才出现的年龄行文案，已排好版（`AgeEngine.AgeLineFormatter.line(...)`）；
        /// 校准中固定为 "校准中"。
        public var ageLine: String = "校准中"
        /// 本次估计对应的 ISO 周序号（`AgeEngine.BaselineAgeEstimate.weekIndex`）。
        public var ageWeekIndex: Int = 0
        /// 当日状态项调整的年数（`AgeEngine.StatusAdjustment.years`，单侧、已截断 ±0.375）。
        public var statusAdjustmentYears: Double = 0
        /// 当日微生命的睡眠分量（`AgeEngine.DailyMicrolives.sleepComponent`）。
        public var microlivesSleepComponent: Double = 0
        /// 当日微生命的步数分量（`AgeEngine.DailyMicrolives.stepsComponent`）。
        public var microlivesStepsComponent: Double = 0
        /// 当日微生命是否可评估（`AgeEngine.DailyMicrolives.isEvaluable`；TRAVEL 日为 `false`，数值仍照算）。
        /// 动作引擎按它剔除不可评估日（`ActionInputsBuilder` → `ActionDay.microlivesEvaluable`）。
        public var microlivesIsEvaluable: Bool = true
        /// 画面版位置阶梯（`AgeEngine.MicrolifeLadder`）的 JSON——SceneEngine 只拿它做插值，
        /// 不重新计算。编码：`.sortedKeys` 的 `JSONEncoder`（`SettlementCoordinator` 的共享编码器，无自定义
        /// 日期/浮点策略，标准 `JSONDecoder()` 可直接解）；格式版本随 `ageEngineVersion` 走，不单独开一个版本号。
        /// The encrypted backup carries it verbatim with the other 12 phase 3 columns (`ExportEnvelope.Settlement.AgeColumns`,
        /// since 29 October 2026). Empty = no age settlement wrote the row; the scene then draws with the reference ladder
        /// (`SceneInputsBuilder.ladder(settlement:totalSleepTime:)`).
        public var ladderPayload: Data = Data()
        /// 昨夜是否有 WHOOP 睡眠记录配对（`SettlementFacts.hasSleepRecord` 的落库位）。
        public var hasSleepRecord: Bool = false
        /// Apple Watch 昨日佩戴是否充足（`SettlementFacts.watchWornYesterday` 的落库位）。
        public var watchWornYesterday: Bool = false
        /// 产出以上年龄与微生命字段的 `AgeEngine.version`；空串 = 尚未跑过年龄结算
        /// （V2 迁移来的旧行，或阶段 3 之前写入的行）。
        public var ageEngineVersion: String = ""

        // MARK: - Typed accessor (not a column)

        /// 上下文标签的 rawValue 列表，按存入的顺序（`SettlementCoordinator` 存的是排好序的）。Decoded from and encoded into
        /// `contextLabelsPayload` on every access.
        public var contextLabels: [String] {
            get { ArrayColumnCoding.strings(from: contextLabelsPayload) }
            set { contextLabelsPayload = ArrayColumnCoding.data(fromStrings: newValue) }
        }

        public init(
            cycleID: String = "", sleepID: String = "",
            sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0),
            settledAt: Date = Date(timeIntervalSince1970: 0),
            microlives: Double = 0, microlivesLower: Double = 0, microlivesUpper: Double = 0,
            baselineAgeLower: Double = 0, baselineAgeUpper: Double = 0,
            statusTier: Int = 0, contextLabels: [String] = [],
            headline: String = "", advice: String = "",
            dataQuality: String = DataQuality.complete.rawValue,
            isProvisional: Bool = false,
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
            self.contextLabelsPayload = ArrayColumnCoding.data(fromStrings: contextLabels)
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
}
