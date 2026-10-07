import AppCore
import AppPresentation
import SwiftUI
import UIKit

/// 通知系统权限的两行（`NotificationPermissionRow` 的本体；规格 10.7「每一步都能『稍后』，设置页里能补做」）：状态一行，下面按
/// `NotificationSettingsModel.action` 给一个按钮——没问过 → 「Allow Notifications」弹系统授权窗；拒绝过 → 系统不会再弹，给「Turn On in
/// Settings」开本 app 的系统通知设置；已允许 → 只有状态。进页读一次权限，从系统设置回到前台再读一次（在那边改了，回来就对）。
struct NotificationPermissionControls: View {
    @State private var model: NotificationSettingsModel
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    init(model: NotificationSettingsModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        LabeledContent("settings.notifications.permission") {
            Text(Self.statusKey(model.permission))
        }
        .accessibilityIdentifier(AccessibilityID.Settings.notificationPermission)
        .task {
            await model.load()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await model.load() }
            }
        }
        switch model.action {
        case .request:
            Button("settings.notifications.allow") {
                Task { await model.requestPermission() }
            }
            .disabled(model.isRequestingPermission)
        case .openSystemSettings:
            Button("settings.notifications.openSettings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    openURL(url)
                }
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
