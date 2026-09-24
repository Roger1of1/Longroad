import Foundation
import VitalsCore

/// 实验分析的全部输入（阶段 4 计划 Task 9）。引擎输出由调用方（Task 10 的周任务）从 `engineRun` 事件整理成映射传入，
/// 本包不 import ModelEngine。
///
/// 约定：`units` 的 `unitID` 互不相同（Storage 按它 upsert）；每个单元都应在 `unitDayIndex` 里有日序号——缺的单元
/// 无法定位到日，不进任何回归（不崩、不猜）。
///
/// 周期键（`dayLabels`、`acuteCandidateCycles`、`nextCycleDeviation`、`morningDeviation`、`alcoholAnswers`）都按单元的
/// **分析周期**查：`cycleID(of:)` = `unitCycleID[unitID]`，缺键才退回单元计划时记下的 `ExperimentUnit.cycleID`（阶段 4 收口 M1）。
public struct AnalysisInputs: Sendable, Equatable {
    public let units: [ExperimentUnit]
    /// unitID → 分析时该单元所属的周期（调用方按 `plannedStart` 定位到引擎的行：真实周期，或没戴 WHOOP 那一夜的占位行
    /// `missing-yyyy-MM-dd`，阶段 4 收口 R4-C-3）；缺键 = 用单元记下的 `cycleID`。
    public let unitCycleID: [String: String]
    /// cycleID → 分析时该周期的最新有效标签（含次夜的改标）；缺键 = 无标签。
    public let dayLabels: [String: Set<ContextLabel>]
    /// 急性候选（R2 黄）激活的周期。
    public let acuteCandidateCycles: Set<String>
    /// cycleID → 其后一个周期的 ln rMSSD `deviationFromLevel`（远端结局；缺键 = 次夜无值，该日不进远端分析）。
    public let nextCycleDeviation: [String: Double]
    /// cycleID → 该周期当晨的 ln rMSSD `deviationFromLevel`（远端协变量；缺键取 0）。
    public let morningDeviation: [String: Double]
    /// WHOOP journal（规格 11.7）饮酒一问的答案：cycleID → 是否答「是」。nil = 没有任何单元的分析周期配到答案（没导入过、或导入的
    /// 时段与单元不重叠），调节分析不出 alcohol 一项。非 nil 时缺键 = 这个周期没有答案（占位日、导入时段之外的日）：该单元**不进**
    /// alcohol 调节项的拟合（不按「没喝」计）；主效应与其余调节项照常用它（阶段 4 收口遗留项）。
    public let alcoholAnswers: [String: Bool]?
    /// unitID → 会话当地日历日序号（调用方用确定性日历算好；相邻日差 1，空日照样占号）。
    public let unitDayIndex: [String: Int]

    public init(
        units: [ExperimentUnit],
        unitCycleID: [String: String] = [:],
        dayLabels: [String: Set<ContextLabel>],
        acuteCandidateCycles: Set<String>,
        nextCycleDeviation: [String: Double],
        morningDeviation: [String: Double],
        alcoholAnswers: [String: Bool]?,
        unitDayIndex: [String: Int]
    ) {
        self.units = units
        self.unitCycleID = unitCycleID
        self.dayLabels = dayLabels
        self.acuteCandidateCycles = acuteCandidateCycles
        self.nextCycleDeviation = nextCycleDeviation
        self.morningDeviation = morningDeviation
        self.alcoholAnswers = alcoholAnswers
        self.unitDayIndex = unitDayIndex
    }

    /// 单元的分析周期：`unitCycleID` 里有就用它，否则用单元计划时记下的 `cycleID`。
    public func cycleID(of unit: ExperimentUnit) -> String {
        unitCycleID[unit.unitID] ?? unit.cycleID
    }
}
