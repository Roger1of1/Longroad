import Foundation
import SwiftData

/// 第三层：追加写、不可变的事件日志。
///
/// 随机化实验的分析需要逐日的 I_t、p_t、A_t；检测器的误报率复盘需要
/// 当时的统计量。这张表只加不改。
@Model
public final class EventLogEntry {
    public var recordedAt: Date = Date(timeIntervalSince1970: 0)
    public var cycleID: String = ""
    /// "settlement" / "randomization" / "notification" / "detector" / "correction"
    public var kind: String = ""
    /// 该事件的结构化负载，JSON。
    public var detail: Data = Data()

    public init(
        recordedAt: Date = Date(timeIntervalSince1970: 0),
        cycleID: String = "", kind: String = "", detail: Data = Data()
    ) {
        self.recordedAt = recordedAt
        self.cycleID = cycleID
        self.kind = kind
        self.detail = detail
    }
}
