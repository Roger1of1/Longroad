import Foundation

/// WHOOP 对 cycle / sleep / recovery 三种资源统一使用的打分状态。
///
/// 来源：https://developer.whoop.com/docs/developing/user-data/recovery/ （2026-09-12 核实）
/// `score` 对象只在 `SCORED` 时存在；`PENDING_SCORE` 表示 WHOOP 仍在评估；
/// `UNSCORABLE` 通常是该时间段的用户指标数据不足。
public enum ScoreState: String, Sendable, Codable, CaseIterable {
    case scored = "SCORED"
    case pendingScore = "PENDING_SCORE"
    case unscorable = "UNSCORABLE"

    /// 只有 `SCORED` 的记录带 score 对象，也只有它能进入模型与检测器。
    public var hasScore: Bool { self == .scored }
}
