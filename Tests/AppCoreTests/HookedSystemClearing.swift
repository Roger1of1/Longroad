@testable import AppCore

/// 系统清理的假对象，撤未发出的通知时先跑一段测试给的动作（删除做到清系统那一步：库与 App Group 已删、墓碑还在）。
actor HookedSystemClearing: SystemDataClearing {
    private let onRemovePending: @Sendable () async -> Void

    init(onRemovePending: @escaping @Sendable () async -> Void) {
        self.onRemovePending = onRemovePending
    }

    func removePendingNotifications() async { await onRemovePending() }
    func removeDeliveredNotifications() async {}
    func endAllLiveActivities() async {}
    func cancelBackgroundTasks() async {}
    func reloadWidgets() async {}
}
