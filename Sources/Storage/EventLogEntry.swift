import Foundation
import SwiftData

/// 第三层：追加写、不可变的事件日志。
///
/// 随机化实验的分析需要逐日的 I_t、p_t、A_t；检测器的误报率复盘需要
/// 当时的统计量。这张表只加不改。
@Model
public final class EventLogEntry {
    /// 静默降级事件的 `kind`（阶段 2 计划「命名与版本」表）。承接清单第二节隐患 1：
    /// 每一处「缺失」与「故障」同形的地方都落一条这种事件，`detail` 是 `DegradationDetail` 的 JSON。
    public static let degradedKind = "degraded"

    public var recordedAt: Date = Date(timeIntervalSince1970: 0)
    public var cycleID: String = ""
    /// "settlement" / "randomization" / "notification" / "detector" / "correction"
    /// / "degraded" / "finding" / "engineRun" / "engineReplay"（后四个是阶段 2 新增）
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

/// `EventLogEntry` 的值类型镜像，用于跨隔离域读回。
public struct EventLogSnapshot: Sendable, Equatable {
    public let recordedAt: Date
    public let cycleID: String
    public let kind: String
    public let detail: Data

    public init(recordedAt: Date, cycleID: String, kind: String, detail: Data) {
        self.recordedAt = recordedAt
        self.cycleID = cycleID
        self.kind = kind
        self.detail = detail
    }
}

/// `kind == "degraded"` 事件的 `detail`。
///
/// `key` 是机器可分组的短标识（如 `"heartSampleCount.unavailable"`、Task 14 的
/// `"<featureKey>.missing"`），`reason` 是给人看的完整说明：出了什么错、系统随后按什么处理
/// （例如「数据质量按 partial」）。
public struct DegradationDetail: Sendable, Equatable, Codable {
    public let key: String
    public let reason: String

    public init(key: String, reason: String) {
        self.key = key
        self.reason = reason
    }
}
