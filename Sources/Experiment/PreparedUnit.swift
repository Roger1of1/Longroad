import Foundation

/// 分析前逐单元算好的事实（排序后、与结局无关的部分）：合格与否、日序号、处理列与 carry 列、协变量、调节变量。
struct PreparedUnit: Sendable, Equatable {
    let unit: ExperimentUnit
    /// 分析周期（`AnalysisInputs.cycleID(of:)`）：标签、急性候选、调节变量与远端分组都按它。
    let cycleID: String
    /// 按 `UnitEligibility`（分析时的最新标签与急性候选）合格。
    let eligible: Bool
    /// 会话当地日历日序号；调用方没给时为 nil（该单元不进任何回归）。
    let dayIndex: Int?
    let walk: Double
    let interval: Double
    let carryWalk: Double
    let carryInterval: Double
    let tier: Double
    let restDay: Double
    let moderators: Set<AnalysisModerator>
}
