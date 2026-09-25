import SwiftUI

/// 通知的系统权限行（请求 / 去系统设置 / 已允许；`NotificationConsent.settingsAction`）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 7 只改 body 与私有成员。
struct NotificationPermissionRow: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Notifications")
            } icon: {
                Image(systemName: "bell")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.notificationPermission)
    }
}
