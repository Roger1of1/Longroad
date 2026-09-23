import AppCore
import SwiftUI
import UIKit

/// 通知（规格 10.7「每一步都能『稍后』，设置页里能补做」）：引导第五步点了「稍后」的，在这里手动开启。
/// 没问过 → 「开启通知」弹系统授权窗；拒绝过 → 系统不会再弹，给「去系统设置开启」；已开 → 只显示状态（`NotificationConsent`）。
struct NotificationSection: View {
    let environment: AppEnvironment

    @State private var permission: NotificationPermission?
    @State private var isWorking = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            LabeledContent("状态", value: Self.statusText(permission))
            switch permission.flatMap(NotificationConsent.settingsAction(for:)) {
            case .request:
                Button(isWorking ? "正在申请…" : "开启通知") {
                    Task {
                        isWorking = true
                        await environment.requestNotificationAuthorization()
                        permission = await environment.notificationPermission()
                        isWorking = false
                    }
                }
                .disabled(isWorking)
            case .openSystemSettings:
                Button("去系统设置开启") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            case nil:
                EmptyView()
            }
        } header: {
            Text("通知")
        } footer: {
            Text("专注时到点提醒「起身走走」（时间敏感级别）。以后的急性提示与每周小结也走通知。")
        }
        .task {
            permission = await environment.notificationPermission()
        }
    }

    private static func statusText(_ permission: NotificationPermission?) -> String {
        switch permission {
        case .allowed: "已开启"
        case .denied: "已关闭"
        case .notDetermined: "未开启"
        case nil: "读取中"
        }
    }
}
