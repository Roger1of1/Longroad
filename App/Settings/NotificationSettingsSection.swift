import AppPresentation
import SwiftUI

/// 设置 › Notifications（阶段 6 第 3.4 节；裁定 R-P6-10 的两层开关）：系统权限（`NotificationPermissionRow`）、Strain Alerts（负荷提醒，
/// = `!defersAcuteAlertsToWhoop`）、Alert Layers (Advanced) ▸（三层 readiness，`AlertLayersPage`）。
///
/// 来源中立（附录 C）：负荷提醒的开关与脚注说的是本 app 的提醒本身开不开；只在生效的夜间来源是 WHOOP 时脚注多一句「WHOOP 自己也会
/// 提醒，可以在这里关掉本 app 的」（`NotificationSettingsModel.mentionsWhoopAlerts`）。
struct NotificationSettingsSection: View {
    @State private var model: NotificationSettingsModel

    init(model: NotificationSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        Section {
            NotificationPermissionRow()
            Toggle("settings.notifications.strainAlerts", isOn: $model.strainAlertsOn)
                .accessibilityIdentifier(AccessibilityID.Settings.strainAlertsToggle)
            NavigationLink(value: SettingsRoute.alertLayers) {
                Text("settings.alertLayers.title")
            }
            .accessibilityIdentifier(AccessibilityID.Settings.alertLayers)
        } header: {
            Text("settings.notifications.header").sectionCaption()
        } footer: {
            VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 2) {
                Text("settings.notifications.footer")
                if model.mentionsWhoopAlerts {
                    Text("settings.notifications.whoopNote")
                }
            }
            .sectionCaption()
        }
    }
}
