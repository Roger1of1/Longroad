import ActivityKit
import AppCore
import BackgroundTasks
import Foundation
import UserNotifications
import WidgetKit

/// `SystemDataClearing` 的生产实现（阶段 5 B 线）：权益锁定时撤未发出的通知、取消 BG、reload 组件（R-P5-B5 / B6）；数据删除时再加
/// 撤已送达的通知、立即结束全部 Live Activity（R-P5-B10 / B11）。
struct SystemDataCleaner: SystemDataClearing {
    func removePendingNotifications() async {
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
    }

    func removeDeliveredNotifications() async {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }

    func endAllLiveActivities() async {
        for activity in Activity<FocusActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    func cancelBackgroundTasks() async {
        BGTaskScheduler.shared.cancelAllTaskRequests()
    }

    func reloadWidgets() async {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
