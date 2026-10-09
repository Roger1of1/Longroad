import Foundation

/// 通知权限的申请与读取（规格 10.7 第五步、设置页的手动入口）。与 `NotificationScheduling`（预约与取消）分开：组合根的通知参数是
/// 两者之和，DEBUG 的 UI 测试组合注入记录型实现（阶段 6 Task 3，裁定 R-P6-17），生产是 app 的 `UserNotificationScheduler`。
/// AppCore 不 import UserNotifications，系统状态由实现映射成 `NotificationPermission`。
public protocol NotificationAuthorizing: Sendable {
    /// 申请通知权限；拒绝不抛（之后的预约静默失败、只记日志）。
    func requestAuthorization() async
    /// 系统里此刻的通知授权。
    func permission() async -> NotificationPermission
}
