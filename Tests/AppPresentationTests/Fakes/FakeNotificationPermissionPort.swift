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
        if holdsRequest {
            await withCheckedContinuation { heldRequests.append($0) }
        }
        permission = permissionAfterRequest
    }

    func deferNotificationAuthorization() {
        calls.append("deferNotificationAuthorization")
    }

    // MARK: - 申请挂起（阶段 6 Task 7：「申请进行中再点不重复申请」）

    /// 为真时 `requestNotificationAuthorization` 记下调用后挂起，直到 `releaseRequest()`；缺省假（不挂起，行为同前）。
    var holdsRequest = false
    @ObservationIgnored private var heldRequests: [CheckedContinuation<Void, Never>] = []

    /// 放行挂起的申请。
    func releaseRequest() {
        let held = heldRequests
        heldRequests = []
        for continuation in held {
            continuation.resume()
        }
    }
}
