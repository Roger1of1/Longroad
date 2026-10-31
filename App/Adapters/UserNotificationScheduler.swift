import AppCore
import Foundation
import os
import UserNotifications

/// `NotificationScheduling` 的生产实现（规格 7.4「所有本地通知只由主 app 调度」、10.5「时间敏感级别」）。
/// 时间敏感级别需要 entitlement `com.apple.developer.usernotifications.time-sensitive`（`App/Longroad.entitlements`）。
///
/// 阶段 4 Task 12：检测器通知带类别（「有用 / 无关」两个动作，`NotificationResponseAdapter` 注册）；送达时刻不晚于此刻的（急性红色
/// 在 07:00–22:00 内立即送达）不挂日历触发器、立即送达——日历触发器匹配一个已经过去的时刻就永远不会响。
struct UserNotificationScheduler: NotificationScheduling, NotificationAuthorizing {
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.longroad.app", category: "notifications")

    /// `calendar`：设备日历本身（组合根传 `.current`，不是后端用的公历版本）——`UNCalendarNotificationTrigger` 按设备日历读触发器的年月日，
    /// 手机设成和历、佛历时交公历的年月日会落到别的年份、到点不响。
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
        // The device's zone now, not the launch's (29 October 2026): the trigger's components are read in the zone the device has
        // when it fires, and after a time-zone change the backend's `spec.at` follows the new zone (`AppEnvironment+TimeZone.swift`).
        var calendar = self.calendar
        calendar.timeZone = .current
        for spec in specs {
            let content = UNMutableNotificationContent()
            content.title = spec.title
            content.body = spec.body
            content.interruptionLevel = spec.isTimeSensitive ? .timeSensitive : .active
            if let categoryID = spec.categoryID {
                content.categoryIdentifier = categoryID
            }
            let trigger: UNNotificationTrigger?
            if spec.at.timeIntervalSinceNow <= Self.immediateLeeway {
                trigger = nil
            } else {
                let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: spec.at)
                trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            }
            do {
                try await center.add(UNNotificationRequest(identifier: spec.id, content: content, trigger: trigger))
            } catch {
                logger.error("预约通知失败 \(spec.id, privacy: .private(mask: .hash))：\(String(describing: error), privacy: .public)")
            }
        }
    }

    /// 送达时刻离此刻不到 1 秒（或已过）就立即送达：日历触发器只到秒，排进同一秒可能已经错过。
    private static let immediateLeeway: TimeInterval = 1

    func cancel(ids: [String]) async {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}
