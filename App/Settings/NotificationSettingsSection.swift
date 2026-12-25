import AppCore
import AppPresentation
import SwiftUI
import UIKit

/// 设置的「Notifications」一节（阶段 6 第 3.4 节；裁定 R-P6-10 的两层开关；样稿 `p-set`）：
///
/// - Permission ··· Allowed（系统权限，进页读一次、从系统设置回到前台再读一次）；没问过时下面一个「Allow notifications」钢笔链接（弹系统授权窗），
///   拒绝过时「Turn on in Settings ›」（系统不会再弹，开本 app 的系统通知设置）；已允许没有链接（规格 10.7「设置页里能补做」）。
/// - Strain alerts（负荷提醒，= `!defersAcuteAlertsToWhoop`）小方框。
/// - Alert layers · advanced ··· 3 of 3 on ▸（三层 readiness，`AlertLayersPage`；那一页是另一份模型，从它退回时首页重现、`.task` 重跑
///   `load()` 重读 readiness，计数跟上）。
///
/// 脚注：负荷提醒很少，关掉后周日小结与专注时的起身提醒照常。来源中立（附录 C）：只在生效的夜间来源是 WHOOP 时多一句「WHOOP 自己也会提醒」
///（`NotificationSettingsModel.mentionsWhoopAlerts`）。
struct NotificationSettingsSection: View {
    @State private var model: NotificationSettingsModel
    let open: (SettingsRoute) -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    init(model: NotificationSettingsModel, open: @escaping (SettingsRoute) -> Void) {
        _model = State(initialValue: model)
        self.open = open
    }

    var body: some View {
        IndexSection(
            mark: .bell, title: Text("settings.notifications.header"), footnotes: footnotes,
            style: .card(seed: SettingsCardSeed.notifications)
        ) {
            RuledRow(title: Text("settings.notifications.permission")) {
                Text(Self.statusKey(model.permission))
                    .notebookText(.secondary)
            }
            .accessibilityIdentifier(AccessibilityID.Settings.notificationPermission)
            permissionAction
            TickBoxRow(title: Text("settings.notifications.strainAlerts"), isOn: $model.strainAlertsOn)
                .accessibilityIdentifier(AccessibilityID.Settings.strainAlertsToggle)
            RuledRow(
                title: Text("settings.alertLayers.title"),
                note: Text("settings.alertLayers.advanced"),
                showsChevron: true,
                action: { open(.alertLayers) }
            ) {
                Text("settings.alertLayers.count \(model.readiness.count) \(NotificationLayer.allCases.count)")
                    .notebookText(.secondary)
            }
            .accessibilityIdentifier(AccessibilityID.Settings.alertLayers)
        }
        .task {
            await model.load()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await model.load() }
            }
        }
    }

    /// 脚注：负荷提醒很少；生效来源是 WHOOP 时另起一段说 WHOOP 自己也会提醒。
    private var footnotes: [Text] {
        model.mentionsWhoopAlerts
            ? [Text("settings.notifications.footer"), Text("settings.notifications.whoopNote")]
            : [Text("settings.notifications.footer")]
    }

    @ViewBuilder
    private var permissionAction: some View {
        switch model.action {
        case .request:
            RuledActions {
                Button {
                    Task { await model.requestPermission() }
                } label: {
                    Text("settings.notifications.allow")
                }
                .buttonStyle(.notebookLink(.regular))
                .disabled(model.isRequestingPermission)
            }
        case .openSystemSettings:
            RuledActions {
                Button {
                    if let url = URL.notificationSettings {
                        openURL(url)
                    }
                } label: {
                    Text("settings.notifications.openSettings")
                }
                .buttonStyle(.notebookLink(.regular, showsChevron: true))
            }
        case nil:
            EmptyView()
        }
    }

    private static func statusKey(_ permission: NotificationPermission?) -> LocalizedStringKey {
        switch permission {
        case .allowed: "settings.notifications.status.allowed"
        case .denied: "settings.notifications.status.denied"
        case .notDetermined: "settings.notifications.status.notDetermined"
        case nil: "settings.notifications.status.checking"
        }
    }
}

extension URL {
    /// Longroad's page for notifications in the system settings: the one place where the person can take a refusal back. Settings and
    /// "Remind me then" open it.
    @MainActor static var notificationSettings: URL? {
        URL(string: UIApplication.openNotificationSettingsURLString)
    }
}
