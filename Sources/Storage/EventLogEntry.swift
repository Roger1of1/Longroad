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

    /// WHOOP 令牌需要重新授权这一事实的 `DegradationDetail.key`（配 `degradedKind`）。
    ///
    /// `WhoopSession.needsReauthorization` 是主 app 进程内存里的状态，widget 进程读不到；
    /// widget 只能读 Storage。阶段 3 起（Task 11/12）在这个标志翻转为 `true` 时调用既有的
    /// `VitalsStore.recordDegradation(cycleID:key:reason:at:)` 落一条这样的事件，重新授权
    /// 成功后再落一条 `key` 相同、`reason == whoopReauthResolvedReason` 的事件"清空"它——
    /// 事件表只加不改（第三层「追加写、不可变」），靠"最近一条同 key 事件决定当前状态"
    /// 表达一个可翻转的布尔标志，不为它单开一张表。`ReadOnlyVitalsStore.latestSettlementFacts()`
    /// 读的就是这个约定。
    public static let whoopReauthKey = "whoop.needsReauthorization"
    /// 见 `whoopReauthKey`：最近一条同 key 事件的 `reason` 等于这个值，表示已经解除。
    public static let whoopReauthResolvedReason = "resolved"
    /// 换夜间来源的记录（阶段 7 车道 I，裁定 R-P7-I10；T32 缺口 ②）：`detail` 是 `NightSourceSwitch` 的 JSON，`cycleID` 空。
    /// 读的一侧（`VitalsStore.cycles` / `sleeps` / `latestCycle`）据此只留当时生效来源的记录。断开 WHOOP 并删 WHOOP 数据时与
    /// 周期一起删掉（不在保留的事件种类里）。
    public static let nightSourceSwitchKind = "nightSourceSwitch"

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

extension EventLogEntry {
    /// `DegradationDetail` 的解码器，模块内共用一个（不逐行新建）。
    private static let degradationDecoder = JSONDecoder()

    /// 最近一条 `degraded` 事件里 `key` 相同的那条的 `reason`；从没有过这个 key → nil。
    ///
    /// `VitalsStore.latestDegradationReason(key:)`（写入方的翻转判定）与 `ReadOnlyVitalsStore` 的重新授权标志
    /// 共用这一段扫描，约定只写一份（`whoopReauthKey` 的类型文档：追加写的事件表靠「最近一条同 key 事件」表达
    /// 一个可翻转的布尔标志）。整表按 kind 取出、按 `recordedAt` 降序，再在内存里按 key 过滤——谓词够不到
    /// `detail` 里的 JSON 字段；解不开的 `detail` 跳过，不抛。
    static func latestDegradationReason(key: String, in context: ModelContext) throws -> String? {
        let kind = degradedKind
        let descriptor = FetchDescriptor<EventLogEntry>(
            predicate: #Predicate { $0.kind == kind },
            sortBy: [SortDescriptor(\.recordedAt, order: .reverse)]
        )
        for entry in try context.fetch(descriptor) {
            guard let detail = try? degradationDecoder.decode(DegradationDetail.self, from: entry.detail),
                  detail.key == key else { continue }
            return detail.reason
        }
        return nil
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
