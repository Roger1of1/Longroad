import Foundation

/// 系统里的通知授权状态，收窄成设置页关心的三种（`UNAuthorizationStatus` 的 provisional / ephemeral 算已允许）。
/// AppCore 不 import UserNotifications，由 app 的适配器映射。
public enum NotificationPermission: Sendable, Equatable {
    case notDetermined
    case allowed
    case denied
}
