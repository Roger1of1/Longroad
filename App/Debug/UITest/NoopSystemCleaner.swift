#if DEBUG
import AppCore
import Foundation

/// UI 测试的系统清理（裁定 R-P6-17）：没有真通知、Live Activity、BG 请求与组件时间线要清，什么也不做。
struct NoopSystemCleaner: SystemDataClearing {
    func removePendingNotifications() async {}
    func removeDeliveredNotifications() async {}
    func endAllLiveActivities() async {}
    func cancelBackgroundTasks() async {}
    func reloadWidgets() async {}
}
#endif
