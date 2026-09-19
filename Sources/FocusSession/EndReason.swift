import Foundation

/// 会话结束原因（规格 10.5「记录」：endReason ∈ {user, auto, timeout}）。
public enum EndReason: String, Sendable, Equatable, Hashable, Codable, CaseIterable {
    /// 本人点一下结束（组件按钮、app 内单击场景、「结束专注」快捷指令）。
    case user
    /// 运动会话由活动识别的运动结束判定或 HealthKit 锻炼交付自动收尾。
    case auto
    /// 超过兜底时长（读书 3 h / 运动 4 h）自动收尾。
    case timeout
}
