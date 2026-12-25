#if DEBUG
import AppCore
import Foundation
import os

/// UI 测试的通知（裁定 R-P6-17）：不碰 `UNUserNotificationCenter`；预约与取消只记下来，权限按场景给定，申请即「已允许」。
final class RecordingNotificationScheduler: NotificationScheduling, NotificationAuthorizing, Sendable {
    private struct State {
        var permission: NotificationPermission
        var scheduled: [NotificationRequestSpec] = []
        var cancelled: [String] = []
    }

    private let state: OSAllocatedUnfairLock<State>

    init(permission: NotificationPermission) {
        state = OSAllocatedUnfairLock(initialState: State(permission: permission))
    }

    func requestAuthorization() async {
        state.withLock { $0.permission = .allowed }
        await UITestRequests.shared.askedForNotifications()
    }

    func permission() async -> NotificationPermission {
        state.withLock { $0.permission }
    }

    func schedule(_ specs: [NotificationRequestSpec]) async {
        state.withLock { $0.scheduled.append(contentsOf: specs) }
    }

    func cancel(ids: [String]) async {
        state.withLock { $0.cancelled.append(contentsOf: ids) }
    }
}
#endif
