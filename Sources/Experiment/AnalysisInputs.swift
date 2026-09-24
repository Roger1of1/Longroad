import Foundation
import VitalsCore

/// 实验分析的全部输入（阶段 4 计划 Task 9）。引擎输出由调用方（Task 10 的周任务）从 `engineRun` 事件整理成映射传入，
/// 本包不 import ModelEngine。
///
/// 约定：`units` 的 `unitID` 互不相同（Storage 按它 upsert）；每个单元都应在 `unitDayIndex` 里有日序号——缺的单元
/// 无法定位到日，不进任何回归（不崩、不猜）。
public struct AnalysisInputs: Sendable, Equatable {
    public let units: [ExperimentUnit]
    /// cycleID → 分析时该周期的最新有效标签（含次夜的改标）；缺键 = 无标签。
    public let dayLabels: [String: Set<ContextLabel>]
    /// 急性候选（R2 黄）激活的周期。
    public let acuteCandidateCycles: Set<String>
    /// cycleID → 其后一个周期的 ln rMSSD `deviationFromLevel`（远端结局；缺键 = 次夜无值，该日不进远端分析）。
    public let nextCycleDeviation: [String: Double]
    /// cycleID → 该周期当晨的 ln rMSSD `deviationFromLevel`（远端协变量；缺键取 0）。
    public let morningDeviation: [String: Double]
    /// Alcohol = yes 的周期；只在导入过 WHOOP journal（规格 11.7）时非 nil。
    public let alcoholCycles: Set<String>?
    /// unitID → 会话当地日历日序号（调用方用确定性日历算好；相邻日差 1，空日照样占号）。
    public let unitDayIndex: [String: Int]

    public init(
        units: [ExperimentUnit],
        dayLabels: [String: Set<ContextLabel>],
        acuteCandidateCycles: Set<String>,
        nextCycleDeviation: [String: Double],
        morningDeviation: [String: Double],
        alcoholCycles: Set<String>?,
        unitDayIndex: [String: Int]
    ) {
        self.units = units
        self.dayLabels = dayLabels
        self.acuteCandidateCycles = acuteCandidateCycles
        self.nextCycleDeviation = nextCycleDeviation
        self.morningDeviation = morningDeviation
        self.alcoholCycles = alcoholCycles
        self.unitDayIndex = unitDayIndex
    }
}
