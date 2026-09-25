import AppCore
import Foundation

/// 通知权限（引导的通知步与设置页的手动入口，`NotificationConsent`）。
@MainActor
public protocol NotificationPermissionPort: AnyObject {
    func notificationPermission() async -> NotificationPermission
    /// 记下「允许」再申请系统权限。
    func requestNotificationAuthorization() async
    /// 只记下「稍后」，不申请。
    func deferNotificationAuthorization()
}
