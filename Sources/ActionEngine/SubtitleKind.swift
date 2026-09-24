import Foundation

/// 字幕行允许的内容种类（规格 10.6「内容只能是第 8 节的动作、第 9.2 节的中性观察句，或系统状态句」）。
public enum SubtitleKind: String, Sendable, Codable {
    /// 动作文本（A–D，含参数）。
    case action
    /// E 巩固句（规格 8.2 E；R-A17）。
    case consolidation
    /// 中性观察句（规格 9.2、10.6）。第一版**没有产生方**（裁定 R-A3：B / C 照常写动作，W 走周报），类型保留。
    case neutralObservation
    /// 系统状态句（「等待 WHOOP 打分」「需要重新连接 WHOOP」），由场景侧的字幕合成给出，不归动作引擎。
    case systemState
}
