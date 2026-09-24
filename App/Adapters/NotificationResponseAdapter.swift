import AppCore
import Foundation
import UserNotifications

/// 检测器通知的「有用 / 无关」两个动作（规格 7.4「每条通知自带"有用 / 无关"两个通知动作（`UNNotificationAction`，不需要页面）」；
/// 阶段 4 Task 12）：注册类别，把动作转给 `AppEnvironment.recordNotificationFeedback`；app 在前台时让系统以横幅呈现
///（规格 7.4「app 前台时改为 in-app 横幅」——定制的 app 内横幅属 UI 阶段，在那之前用系统横幅）。薄适配器，不是界面。
///
/// `UNUserNotificationCenter.delegate` 必须在 `application(_:didFinishLaunchingWithOptions:)` 返回前设好——从通知动作冷启动时才收得到
/// 回调——所以 `DualVitalsApp.init` 里 `install()`。代理是弱引用，由 `shared` 持有。点开通知本身、划掉通知不是反馈，忽略。
final class NotificationResponseAdapter: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = NotificationResponseAdapter()

    /// 注册「有用 / 无关」类别并接管通知中心代理。
    func install() {
        let center = UNUserNotificationCenter.current()
        center.setNotificationCategories([Self.feedbackCategory()])
        center.delegate = self
    }

    /// 两个动作都不需要解锁、不拉起 app 界面：点了就在后台落一条反馈事件。
    private static func feedbackCategory() -> UNNotificationCategory {
        UNNotificationCategory(
            identifier: AppCoreConstants.Notification.feedbackCategoryID,
            actions: [
                UNNotificationAction(identifier: AppCoreConstants.Notification.usefulActionID, title: "有用", options: []),
                UNNotificationAction(identifier: AppCoreConstants.Notification.irrelevantActionID, title: "无关", options: []),
            ],
            intentIdentifiers: [],
            options: []
        )
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let useful: Bool
        switch response.actionIdentifier {
        case AppCoreConstants.Notification.usefulActionID:
            useful = true
        case AppCoreConstants.Notification.irrelevantActionID:
            useful = false
        default:
            return
        }
        let notificationID = response.notification.request.identifier
        await AppEnvironment.recordNotificationFeedback(notificationID: notificationID, useful: useful)
    }
}
