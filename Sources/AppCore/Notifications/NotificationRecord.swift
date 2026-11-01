import Foundation

/// 一条检测器通知的决定（规格 7.1 / 7.4；阶段 4 Task 12）。`notificationSent` / `notificationScheduled` 事件的 detail
///（`CanonicalJSON`：`.sortedKeys` + 日期 `.secondsSince1970`），去重、事件分段与 PPV 反馈都按它的 `id` 对账。
public struct NotificationRecord: Sendable, Equatable, Codable {
    /// 急性 `"acute.<cycleID>"`，周报 `"weekly.<WeekIndex>"`；也是系统本地通知的 identifier。
    public let id: String
    public let kind: NotificationKind
    /// 急性：红夜的周期号；周报为 nil。
    public let cycleID: String?
    /// 急性：红夜的行下标（`DailyEngineOutput.dayIndex`，事件分段按它）；周报为 nil。
    public let dayIndex: Int?
    /// 送达时刻：急性为决定时刻或顺延后的 07:00；周报为周日 20:00。
    public let deliverAt: Date
    public let channel: DeliveryChannel
    public let facts: NotificationFacts

    public init(
        id: String, kind: NotificationKind, cycleID: String?, dayIndex: Int?, deliverAt: Date, channel: DeliveryChannel,
        facts: NotificationFacts
    ) {
        self.id = id
        self.kind = kind
        self.cycleID = cycleID
        self.dayIndex = dayIndex
        self.deliverAt = deliverAt
        self.channel = channel
        self.facts = facts
    }

    /// 急性（首推，或 decision 12 之前的升级）。
    public var isAcute: Bool {
        kind == .acuteInitial || kind == .acuteEscalation
    }
}
