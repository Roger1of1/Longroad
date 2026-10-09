import Foundation

/// 本地通知调度的抽象（规格 7.4：只由主 app 调度，widget extension 内不能调度）。生产实现是 app target 的
/// `UserNotificationScheduler`（`UNUserNotificationCenter`）；AppCore 不 import UserNotifications。
public protocol NotificationScheduling: Sendable {
    /// 预约（同 id 覆盖）。授权未给时实现记日志、不抛。
    func schedule(_ specs: [NotificationRequestSpec]) async
    /// 取消尚未发出的这些 id。
    func cancel(ids: [String]) async
}
