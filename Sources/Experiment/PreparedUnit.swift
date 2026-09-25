import Foundation

/// 分析前逐单元算好的事实（排序后、与结局无关的部分）：合格与否、日序号、处理列与 carry 列、协变量、调节变量。
struct PreparedUnit: Sendable, Equatable {
    let unit: ExperimentUnit
    /// 分析周期（`AnalysisInputs.cycleID(of:)`）：标签、急性候选、调节变量与远端分组都按它。
    let cycleID: String
    /// 按 `UnitEligibility`（分析时的最新标签与急性候选）合格。
    let eligible: Bool
    /// 除「过短」外合格（不合格原因至多只有 `tooShort`）：有效性门数完成率的单元（阶段 7 Task 8，`AttritionDiagnostics`）。
    let eligibleExceptDuration: Bool
    /// 会话当地日历日序号；调用方没给时为 nil（该单元不进任何回归）。
    let dayIndex: Int?
    let walk: Double
    let interval: Double
    let carryWalk: Double
    let carryInterval: Double
    let tier: Double
    let restDay: Double
    let moderators: Set<AnalysisModerator>
    /// 取值不可知的调节变量（目前只有 alcohol：导入过 journal、但这个单元的分析周期没有饮酒答案）。这些调节变量的拟合不用本单元。
    let unknownModerators: Set<AnalysisModerator>
}
