import AppCore
import AppPresentation
import Foundation
import Testing
import VitalsCore

/// 设置 › Notifications 与 Alert Layers (Advanced)（阶段 6 Task 7，裁定 R-P6-10；附录 C 来源中立）：系统权限的三种入口与申请后重读；
/// 负荷提醒只写偏好、高级层只写 readiness，两者互不写对方；WHOOP 那一句只在生效来源是 WHOOP 时出现。
@Suite("通知设置模型")
@MainActor
struct NotificationSettingsModelTests {

    private static func model(
        settings: FakeSettingsPort = FakeSettingsPort(),
        permission: FakeNotificationPermissionPort = FakeNotificationPermissionPort(),
        whoop: FakeWhoopConnectionPort = FakeWhoopConnectionPort()
    ) -> NotificationSettingsModel {
        NotificationSettingsModel(settings: settings, permission: permission, whoop: whoop)
    }

    @Test("通知权限：notDetermined → request；denied → openSystemSettings；allowed → nil；读之前 nil")
    func permissionMapsToSettingsAction() async {
        let cases: [(NotificationPermission, NotificationConsent.SettingsAction?)] = [
            (.notDetermined, .request), (.denied, .openSystemSettings), (.allowed, nil),
        ]
        for (permission, action) in cases {
            let port = FakeNotificationPermissionPort()
            port.permission = permission
            let model = Self.model(permission: port)
            #expect(model.permission == nil && model.action == nil, "构造时不读权限")
            #expect(port.calls.isEmpty)
            await model.load()
            #expect(model.permission == permission)
            #expect(model.action == action, "\(permission)")
            #expect(port.calls == ["notificationPermission"])
        }
    }

    @Test("通知权限：request 后重读权限（允许 → 不再给按钮；拒绝 → 去系统设置）")
    func requestRereadsPermission() async {
        let cases: [(NotificationPermission, NotificationConsent.SettingsAction?)] = [(.allowed, nil), (.denied, .openSystemSettings)]
        for (after, action) in cases {
            let port = FakeNotificationPermissionPort()
            port.permissionAfterRequest = after
            let model = Self.model(permission: port)
            await model.load()
            #expect(model.action == .request)
            await model.requestPermission()
            #expect(port.calls == ["notificationPermission", "requestNotificationAuthorization", "notificationPermission"])
            #expect(model.permission == after)
            #expect(model.action == action)
            #expect(!model.isRequestingPermission)
        }
    }

    @Test("通知权限：申请进行中再点不重复申请")
    func repeatedRequestWhileWorkingIsIgnored() async {
        let port = FakeNotificationPermissionPort()
        port.holdsRequest = true
        let model = Self.model(permission: port)
        let first = Task { await model.requestPermission() }
        while port.calls.isEmpty {
            await Task.yield()
        }
        #expect(model.isRequestingPermission)
        await model.requestPermission()
        #expect(port.calls == ["requestNotificationAuthorization"])

        port.releaseRequest()
        await first.value
        #expect(!model.isRequestingPermission)
        #expect(port.calls == ["requestNotificationAuthorization", "notificationPermission"])
        #expect(model.permission == .allowed)
    }

    @Test("负荷提醒：defers false → 开；拨关写 defers true；拨开写 false；值没变不写")
    func strainAlertsWriteTheInverseOfDeferral() {
        let settings = FakeSettingsPort()
        let model = Self.model(settings: settings)
        #expect(model.strainAlertsOn)

        model.strainAlertsOn = false
        #expect(settings.preferences.defersAcuteAlertsToWhoop)
        #expect(!model.strainAlertsOn)
        #expect(settings.calls == ["updatePreferences"])

        model.strainAlertsOn = false
        #expect(settings.calls == ["updatePreferences"], "值没变不写")

        model.strainAlertsOn = true
        #expect(!settings.preferences.defersAcuteAlertsToWhoop)
        #expect(settings.calls == ["updatePreferences", "updatePreferences"])
    }

    @Test("负荷提醒开关不碰 readiness；高级层开关不碰 defers")
    func theTwoLayersDoNotWriteEachOther() {
        let settings = FakeSettingsPort()
        let model = Self.model(settings: settings)
        let readiness = settings.notificationReadiness

        model.strainAlertsOn = false
        #expect(settings.notificationReadiness == readiness, "负荷提醒不碰 readiness（含 acute 那一层）")
        #expect(model.readiness == readiness)
        #expect(!settings.calls.contains("updateNotificationReadiness"))

        let other = FakeSettingsPort()
        let layers = Self.model(settings: other)
        layers.setLayer(.acute, on: false)
        #expect(!other.preferences.defersAcuteAlertsToWhoop, "高级层不碰 defers")
        #expect(layers.strainAlertsOn)
        #expect(!other.calls.contains("updatePreferences"))
    }

    @Test("高级层：逐层开关写 updateNotificationReadiness（每次恰好一次、值没变不写）；三层全关允许；模型的开关随写入刷新")
    func layersWriteReadiness() {
        let settings = FakeSettingsPort()
        let model = Self.model(settings: settings)
        #expect(NotificationLayer.allCases.allSatisfy { model.isLayerOn($0) }, "缺省三层全开")

        model.setLayer(.longTerm, on: false)
        #expect(settings.notificationReadiness == [.acute, .behavior])
        #expect(!model.isLayerOn(.longTerm) && model.isLayerOn(.acute) && model.isLayerOn(.behavior))
        #expect(settings.calls == ["updateNotificationReadiness"])

        model.setLayer(.longTerm, on: false)
        #expect(settings.calls == ["updateNotificationReadiness"], "值没变不写")

        model.setLayer(.acute, on: false)
        model.setLayer(.behavior, on: false)
        #expect(settings.notificationReadiness.isEmpty, "三层全关允许")
        #expect(model.readiness.isEmpty)
        #expect(settings.calls.count == 3)

        model.setLayer(.acute, on: true)
        #expect(settings.notificationReadiness == [.acute])
        #expect(model.isLayerOn(.acute))
    }

    @Test("高级层：开关的初值取端口此刻的 readiness")
    func layersStartFromThePort() {
        let settings = FakeSettingsPort()
        settings.notificationReadiness = [.behavior]
        let model = Self.model(settings: settings)
        #expect(model.readiness == [.behavior])
        #expect(!model.isLayerOn(.acute) && !model.isLayerOn(.longTerm) && model.isLayerOn(.behavior))
        #expect(settings.calls.isEmpty, "构造只读不写")
    }

    @Test("load 重读 readiness：另一份模型（Alert layers 页）改过之后，设置首页的计数跟上；只读不写")
    func loadRereadsReadiness() async {
        let settings = FakeSettingsPort()
        let model = Self.model(settings: settings)
        let other = Self.model(settings: settings)
        #expect(model.readiness == Set(NotificationLayer.allCases))

        other.setLayer(.acute, on: false)
        #expect(model.readiness.count == 3, "load 之前仍是构造时读的那份")
        await model.load()
        #expect(model.readiness == [.longTerm, .behavior])
        #expect(settings.calls == ["updateNotificationReadiness"], "load 只读不写")
    }

    @Test("负荷提醒的脚注：生效来源是 WHOOP 时多一句 WHOOP 自己的提醒；只戴 Apple Watch 时不提 WHOOP")
    func whoopNoteOnlyForWhoopNights() {
        let whoop = FakeWhoopConnectionPort(state: .connected)
        let model = Self.model(whoop: whoop)
        #expect(model.mentionsWhoopAlerts)
        // WHOOP 还连着、但显式选了 Apple Watch 作夜间来源：负荷提醒来自本 app 读的 Apple 夜间数据，不提 WHOOP。判定随生效来源即时变。
        whoop.nightSource = .appleWatch
        #expect(!model.mentionsWhoopAlerts)

        // 只戴 Apple Watch（没连 WHOOP）。
        let unconnected = FakeWhoopConnectionPort(state: .notConfigured)
        unconnected.nightSource = .appleWatch
        #expect(!Self.model(whoop: unconnected).mentionsWhoopAlerts)
    }
}
