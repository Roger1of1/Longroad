import AppPresentation
import SwiftUI

/// 通知的系统权限行（请求 / 去系统设置 / 已允许；`NotificationConsent.settingsAction`）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 7 只改 body 与私有成员。无参：从环境取组合根，带着它构造模型，本体在
/// `NotificationPermissionControls`（与 `MethodsScreen` / `MethodsPage` 同一做法：模型由呈现它的视图构造、本体 `@State` 持有）。
struct NotificationPermissionRow: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        NotificationPermissionControls(
            model: NotificationSettingsModel(settings: environment, permission: environment, whoop: environment)
        )
    }
}
