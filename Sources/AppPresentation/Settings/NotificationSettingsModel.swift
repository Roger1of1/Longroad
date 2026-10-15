import AppCore
import Foundation
import Observation
import VitalsCore

/// 设置 › Notifications 与 Alert Layers (Advanced) 页的模型（阶段 6 Task 7；规格 10.7「设置页里能补做」；裁定 R-P6-10）。
///
/// - **系统权限**：`load()` 读一次（进页、回到前台时）；`action` 由 `NotificationConsent.settingsAction` 定——没问过 → 申请（系统弹窗），
///   拒绝过 → 去系统设置（系统不会再弹），已允许 → 不给按钮。`requestPermission()` 申请后重读权限；进行中再点不重复申请。
/// - **Strain Alerts**（负荷提醒）= `!defersAcuteAlertsToWhoop`（`AlertLayerToggles`），只写偏好。来源中立（附录 C）：生效的夜间来源是
///   WHOOP 时脚注多一句「WHOOP 自己也会提醒，可以在这里关掉本 app 的」（`mentionsWhoopAlerts`）；只戴 Apple Watch 时不提 WHOOP。
/// - **Alert Layers**：三层 readiness，只写 `updateNotificationReadiness`。组合根每次现读 App Group（不可观察），所以模型在构造时读一份、
///   `load()` 时重读一份（设置首页的「N of 3 on」与 Alert layers 页是两份模型，从子页退回时靠这里跟上），写的时候自己同步更新
///  （`readiness`），开关随之刷新。两层开关互不写对方。
@Observable @MainActor
public final class NotificationSettingsModel {

    /// 系统里的通知授权；nil = 还没读。
    public private(set) var permission: NotificationPermission?
    public private(set) var isRequestingPermission = false
    /// 三层检测器里此刻可以推送的层（Alert Layers 页的三个开关）。
    public private(set) var readiness: Set<NotificationLayer>

    @ObservationIgnored private let settings: any SettingsPort
    @ObservationIgnored private let permissionPort: any NotificationPermissionPort
    @ObservationIgnored private let whoop: any WhoopConnectionPort

    public init(settings: any SettingsPort, permission: any NotificationPermissionPort, whoop: any WhoopConnectionPort) {
        self.settings = settings
        permissionPort = permission
        self.whoop = whoop
        readiness = settings.notificationReadiness
    }

    // MARK: - 系统权限

    /// 设置页的手动入口做什么；权限还没读或已允许为 nil。
    public var action: NotificationConsent.SettingsAction? {
        permission.flatMap { NotificationConsent.settingsAction(for: $0) }
    }

    /// 读系统权限，并重读 readiness（进页、从「Alert layers」子页退回、从系统设置回到前台时）。组合根的 readiness 每次现读、不可观察，
    /// 「Alert layers」页用的是另一份模型，所以设置首页的「N of 3 on」靠这里跟上。只读不写。
    public func load() async {
        let current = settings.notificationReadiness
        if current != readiness {
            readiness = current
        }
        permission = await permissionPort.notificationPermission()
    }

    /// 「Allow Notifications」：记下「允许」并申请系统权限，然后重读。进行中再点不重复申请。
    public func requestPermission() async {
        guard !isRequestingPermission else { return }
        isRequestingPermission = true
        defer { isRequestingPermission = false }
        await permissionPort.requestNotificationAuthorization()
        permission = await permissionPort.notificationPermission()
    }

    // MARK: - Strain Alerts

    /// 负荷提醒开关：读写 `!defersAcuteAlertsToWhoop`；值没变不写。不碰 readiness。
    public var strainAlertsOn: Bool {
        get { AlertLayerToggles.strainAlertsOn(settings.preferences) }
        set {
            guard newValue != AlertLayerToggles.strainAlertsOn(settings.preferences) else { return }
            settings.updatePreferences { preferences in
                AlertLayerToggles.setStrainAlerts(newValue, in: &preferences)
            }
        }
    }

    /// 脚注要不要多一句 WHOOP 自己的提醒：只在生效的夜间来源是 WHOOP 时（`WhoopConnectionPort.nightSource`，组合根现算）。
    public var mentionsWhoopAlerts: Bool {
        whoop.nightSource == .whoop
    }

    // MARK: - Alert Layers (Advanced)

    public func isLayerOn(_ layer: NotificationLayer) -> Bool {
        readiness.contains(layer)
    }

    /// 拨一层：只写 readiness（恰好一次 `updateNotificationReadiness`）；值没变不写。不碰偏好。
    public func setLayer(_ layer: NotificationLayer, on: Bool) {
        let updated = AlertLayerToggles.toggled(layer, on: on, in: readiness)
        guard updated != readiness else { return }
        settings.updateNotificationReadiness(updated)
        readiness = updated
    }
}
