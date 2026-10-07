import Foundation

/// 一条待预约的本地通知（规格 10.5「按转换时刻预约本地通知」、7.4「所有本地通知只由主 app 调度」）。
/// 纯值；`isTimeSensitive` 对应 `UNNotificationInterruptionLevel.timeSensitive`。
public struct NotificationRequestSpec: Sendable, Equatable, Hashable, Codable {
    public let id: String
    public let at: Date
    public let title: String
    public let body: String
    public let isTimeSensitive: Bool
    /// 通知类别（`UNNotificationContent.categoryIdentifier`）。检测器通知（急性、周报）是
    /// `AppCoreConstants.Notification.feedbackCategoryID`，带「有用 / 无关」两个动作（规格 7.4，阶段 4 Task 12）；走动通知在读段被抽中
    /// 提示时是 `walkCategoryID`（五个自评动作，阶段 7 Task 8），否则为 nil。
    public let categoryID: String?

    public init(id: String, at: Date, title: String, body: String, isTimeSensitive: Bool, categoryID: String? = nil) {
        self.id = id
        self.at = at
        self.title = title
        self.body = body
        self.isTimeSensitive = isTimeSensitive
        self.categoryID = categoryID
    }
}
