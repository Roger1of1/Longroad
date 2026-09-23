import AppCore
import Foundation
import os
import UserNotifications

/// `NotificationScheduling` 的生产实现（规格 7.4「所有本地通知只由主 app 调度」、10.5「时间敏感级别」）。
/// 时间敏感级别需要 entitlement `com.apple.developer.usernotifications.time-sensitive`（`App/DualVitals.entitlements`）。
struct UserNotificationScheduler: NotificationScheduling {
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "notifications")

    init(calendar: Calendar) {
        self.calendar = calendar
    }

    /// 申请通知权限；拒绝不抛（之后的预约静默失败、只记日志）。时间敏感级别靠 entitlement，不在选项里申请（iOS 15 起）。
    func requestAuthorization() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
            logger.info("通知权限：\(granted ? "已授权" : "被拒绝", privacy: .public)")
        } catch {
            logger.error("申请通知权限失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 系统里此刻的通知授权（设置页的手动入口据此决定是申请、去系统设置，还是不给按钮）。
    func permission() async -> NotificationPermission {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        case .authorized, .provisional, .ephemeral: .allowed
        @unknown default: .notDetermined
        }
    }

    func schedule(_ specs: [NotificationRequestSpec]) async {
        let center = UNUserNotificationCenter.current()
        for spec in specs {
            let content = UNMutableNotificationContent()
            content.title = spec.title
            content.body = spec.body
            content.interruptionLevel = spec.isTimeSensitive ? .timeSensitive : .active
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: spec.at)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            do {
                try await center.add(UNNotificationRequest(identifier: spec.id, content: content, trigger: trigger))
            } catch {
                logger.error("预约通知失败 \(spec.id, privacy: .public)：\(String(describing: error), privacy: .public)")
            }
        }
    }

    func cancel(ids: [String]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}
