import Foundation
import SwiftData

extension VitalsSchema.V3 {
    /// The 4.0.0 `DailySettlement`, **frozen**: the class that wrote every 4.0.0 store (Roger's and the testers' phones, the
    /// committed fixture stores). It exists for `VitalsSchema.V4` and the migration to 5.0.0 only; code uses the current class
    /// through the `DailySettlement` alias (`VitalsSchema.V5.DailySettlement`).
    ///
    /// It stays nested in `V3`, under its simple name, and its code is unchanged since 24 September 2026 (it moved to this
    /// file on 1 November 2026): SwiftData names the entity after the simple name, and keeping the class itself untouched
    /// means opening a 4.0.0 store never depends on anything but its layout (`VitalsSchema.V3`). `SchemaV4Tests` pins its
    /// 28 columns, its nesting and its version hash. **Do not change it.**
    ///
    /// 结算结果（组件不读这张表，只读场景快照）。
    ///
    /// 28 columns: the 15 settled in phases 1 and 2, and the 13 age and microlife columns phase 3 (Task 10) added in
    /// schema 3.0.0, all with defaults.
    @Model
    public final class DailySettlement {
        // MARK: - 阶段 1/2 定稿的 15 列，不改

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
}
