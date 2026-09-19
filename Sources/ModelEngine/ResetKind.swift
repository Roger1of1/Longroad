import Foundation

/// 连续缺失后的重置级别。规格 5.7「连续缺失 >14 天重置检测器统计量；>60 天重新进入冷启动」。
/// rawValue 会进事件日志，不要改。
public enum ResetKind: String, Sendable, Codable {
    /// 不重置。
    case none
    /// 重置检测器统计量（CUSUM、急性规则状态、SWC 带），DLM 状态与校准保留（R-10-2）。
    case detectors
    /// 重新冷启动：检测器、校准与 `firstScoredDay` 都重置，`scoredNights` 与 `daysSinceFirstScored` 归零（R-13-1），
    /// 各层重新按 `ColdStartGate.activeLayers` 逐步启用。
    case coldStart
}
