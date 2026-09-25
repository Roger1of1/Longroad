import AppCore
import Testing

/// 阶段 6 Task 3：通知权限的申请与读取抽成 `NotificationAuthorizing`（组合根注入，UI 测试给记录型实现）。设置页与引导据
/// `permission()` 走 `NotificationConsent` 的同一张映射，这里钉住映射不变。
@Suite("通知权限（组合根可注入）")
struct NotificationAuthorizingTests {

    /// 权限可编排；申请之后变成 `afterRequest`。
    private actor ScriptedAuthorizer: NotificationAuthorizing {
        private(set) var current: NotificationPermission
        private let afterRequest: NotificationPermission
        private(set) var requests = 0

        init(_ current: NotificationPermission, afterRequest: NotificationPermission) {
            self.current = current
            self.afterRequest = afterRequest
        }

        func requestAuthorization() async {
            requests += 1
            current = afterRequest
        }

        func permission() async -> NotificationPermission { current }
    }

    @Test("NotificationConsent 与 NotificationAuthorizing 的权限映射不变：没问过 → 申请；拒绝 → 去系统设置；已允许 → 没有按钮")
    func mappingUnchanged() async {
        let cases: [(NotificationPermission, NotificationConsent.SettingsAction?)] = [
            (.notDetermined, .request), (.denied, .openSystemSettings), (.allowed, nil),
        ]
        for (permission, action) in cases {
            let authorizer: any NotificationAuthorizing = ScriptedAuthorizer(permission, afterRequest: permission)
            #expect(NotificationConsent.settingsAction(for: await authorizer.permission()) == action, "\(permission)")
        }
        let authorizer = ScriptedAuthorizer(.notDetermined, afterRequest: .allowed)
        await authorizer.requestAuthorization()
        #expect(NotificationConsent.settingsAction(for: await authorizer.permission()) == nil)
        #expect(await authorizer.requests == 1)
    }
}
