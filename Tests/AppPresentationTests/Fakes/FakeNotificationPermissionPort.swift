import AppCore
import AppPresentation
import Foundation
import Observation

/// 假通知权限端口：系统权限可改；「允许」之后变成 `permissionAfterRequest`。
@Observable @MainActor
final class FakeNotificationPermissionPort: NotificationPermissionPort {
    var permission: NotificationPermission = .notDetermined
    var permissionAfterRequest: NotificationPermission = .allowed
    private(set) var calls: [String] = []

    func notificationPermission() async -> NotificationPermission {
        calls.append("notificationPermission")
        return permission
    }

    func requestNotificationAuthorization() async {
        calls.append("requestNotificationAuthorization")
        permission = permissionAfterRequest
    }

    func deferNotificationAuthorization() {
        calls.append("deferNotificationAuthorization")
    }
}
