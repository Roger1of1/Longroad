import Foundation

/// 专注会话覆盖识别（规格 10.4「识别状态 → 姿态」表最后一行、10.5）：会话进行中姿态由会话种类直接决定，
/// 不看活动识别结果——读段/走动段/运动会话分别对应坐着读书/走路/戴头巾跑。
public enum SessionOverride: String, Sendable, Codable {
    /// 读段：坐着读书。
    case reading
    /// 走动段：走路。
    case walking
    /// 运动会话：戴头巾跑。
    case exercising
}
