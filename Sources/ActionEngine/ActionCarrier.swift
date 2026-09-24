import Foundation

/// 动作的投放位置（规格 8.2 载体表，2026-09-18 与第 10.5 节对齐）：动作没有自己的页面，只有专注会话、组件字幕行、周通知三处。
public enum ActionCarrier: String, Sendable, Codable {
    /// 读书专注的走动段（A 的主载体，分期投放；当日走动段累计 ≥ N 即投放完成）。
    case sessionWalks
    /// 坡度本身与会话节奏表（D：Care / Recover 档走动段 10 分钟、读段缩短；由今晨状态档决定，动作引擎不参与）。
    case slopeAndRhythm
    /// 组件字幕行的早间位（结算后至当日 12:00 写入，规格 8.3「可接受性门控」、10.6）。
    case morningLine
    /// 组件字幕行 20:00 的 timeline 条目（晚间动作 B、C 再渲染一次，规格 8.3）。
    case eveningLine
    /// 周通知（星期日晚，规格 7.4）；组件不放周动作。
    case weeklyDigest
}
