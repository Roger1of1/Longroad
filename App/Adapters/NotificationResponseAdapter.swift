import AppCore
import FocusSession
import Foundation
import os
import SceneRendering
import UserNotifications
import VitalsCore

/// 检测器通知的「有用 / 无关」两个动作（规格 7.4「每条通知自带"有用 / 无关"两个通知动作（`UNNotificationAction`，不需要页面）」；
/// 阶段 4 Task 12）：注册类别，把动作转给 `AppEnvironment.recordNotificationFeedback`；app 在前台时让系统以横幅呈现
///（规格 7.4「app 前台时改为 in-app 横幅」——定制的 app 内横幅属 UI 阶段，在那之前用系统横幅）。薄适配器，不是界面。
///
/// `UNUserNotificationCenter.delegate` 必须在 `application(_:didFinishLaunchingWithOptions:)` 返回前设好——从通知动作冷启动时才收得到
/// 回调——所以 `LongroadApp.init` 里 `install()`。代理是弱引用，由 `shared` 持有。点开通知本身、划掉通知不是反馈，忽略。
///
/// 走动提醒的一键自评（阶段 6 裁定 R-P6-11 的通知入口；阶段 7 Task 8，裁定 R-P7-9）：类别 `notification.walk` 的五个后台动作，标题取
/// `SceneVocabulary.selfRatingWord`（安装时的 app 语言）；点了按通知 id 解析（会话号, 读段序号）转给 `AppEnvironment.rateSegment`
///（实验单元服务 `segmentRated`，首击为准，窗内的一击记为对提示的应答）。只有提示决定抽中的走动通知带这个类别（`NotificationPlan`）。
final class NotificationResponseAdapter: NSObject, UNUserNotificationCenterDelegate, Sendable {
    static let shared = NotificationResponseAdapter()

    /// 注册「有用 / 无关」与走动自评两个类别并接管通知中心代理。
    func install() {
        let center = UNUserNotificationCenter.current()
        center.setNotificationCategories([Self.feedbackCategory(), Self.walkRatingCategory(language: AppLanguage.current)])
        center.delegate = self
    }

    /// 五个自评动作（一到五），都不需要解锁、不拉起 app 界面。
    private static func walkRatingCategory(language: CopyLanguage) -> UNNotificationCategory {
        UNNotificationCategory(
            identifier: AppCoreConstants.Notification.walkCategoryID,
            actions: FocusConstants.ratingRange.compactMap { value in
                SelfRating(rawValue: value).map { rating in
                    UNNotificationAction(
                        identifier: SegmentRatingTarget.actionID(for: rating),
                        title: SceneVocabulary.selfRatingWord(value, language: language),
                        options: []
                    )
                }
            },
            intentIdentifiers: [],
            options: []
        )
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
        if let rating = SegmentRatingTarget.rating(fromActionID: response.actionIdentifier) {
            await Self.rateSegment(notificationID: response.notification.request.identifier, rating: rating)
            return
        }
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

    /// 走动提醒的自评动作：id 解析不出（会话, 读段）只记日志；组合根建不起来只记日志（与反馈同一取舍）。
    private static func rateSegment(notificationID: String, rating: SelfRating) async {
        let logger = Logger(subsystem: "com.longroad.app", category: "notifications")
        guard let target = SegmentRatingTarget.walkPrompt(notificationID: notificationID) else {
            logger.notice("自评动作来自不是走动提醒的通知，忽略")
            return
        }
        do {
            let environment = try await AppEnvironment.shared()
            await environment.rateSegment(sessionID: target.sessionID, readingIndex: target.readingIndex, rating: rating)
        } catch {
            logger.error("走动自评到达时组合根启动失败：\(String(describing: error), privacy: .public)")
        }
    }
}
