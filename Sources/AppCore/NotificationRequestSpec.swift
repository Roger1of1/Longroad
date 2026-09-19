import Foundation

/// 一条待预约的本地通知（规格 10.5「按转换时刻预约本地通知」、7.4「所有本地通知只由主 app 调度」）。
/// 纯值；`isTimeSensitive` 对应 `UNNotificationInterruptionLevel.timeSensitive`。
public struct NotificationRequestSpec: Sendable, Equatable, Hashable, Codable {
    public let id: String
    public let at: Date
    public let title: String
    public let body: String
    public let isTimeSensitive: Bool

    public init(id: String, at: Date, title: String, body: String, isTimeSensitive: Bool) {
        self.id = id
        self.at = at
        self.title = title
        self.body = body
        self.isTimeSensitive = isTimeSensitive
    }
}
