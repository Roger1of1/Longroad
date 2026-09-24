import Foundation

/// 一个派生触发的校准结果（规格 8.1；阶段 4b 计划 Task 15 规则 B，裁定 R-A13）。`rawValue` 是事件与 App Group 状态里的稳定键。
public enum CalibrationOutcome: String, Sendable, Codable {
    /// 取到了满足「≤ 1 次 / 30 天」的最小网格值。
    case calibrated
    /// 全网格都超目标：取最严值（校准清单第 20、21 条：交 Roger 裁「接受更高频率」还是改口径）。
    case cappedAtStrictest
    /// 该触发可评估的计数日 < 30：保持规格值。
    case insufficientData
}
