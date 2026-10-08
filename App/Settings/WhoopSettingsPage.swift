import AppCore
import AppPresentation
import SwiftUI
import VitalsCore

/// 设置的 WHOOP 页（阶段 6 第 3.4 节；规格 11.3）：状态行、连接与重连（嵌引导同一个 `WhoopConnectView`，按连接方式两种画法，R-P6-7）、
/// Disconnect… → 两个选项（保留历史 / 同时删除 WHOOP 数据，`WhoopDisconnectDialog`）。失败如实说「没删干净，下次打开 app 会接着删」
///（组合根的墓碑留着，启动时续做）。
///
/// 夜间来源是 Apple Watch 时加一句脚注（附录 C 裁定 R-P6-35）：连上 WHOOP 不会自动换来源（R-P7-I10），要在 Night Data 里换。
struct WhoopSettingsPage: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var connection: WhoopConnectionModel
    @State private var disconnect: WhoopDisconnectModel
    @State private var confirmsDisconnect = false

    init(connection: WhoopConnectionModel, disconnect: WhoopDisconnectModel) {
        _connection = State(initialValue: connection)
        _disconnect = State(initialValue: disconnect)
    }

    var body: some View {
        Form {
            Section {
                LabeledContent("settings.whoop.status.label") {
                    Text(Self.statusKey(environment.whoopState))
                }
                WhoopConnectView(model: connection)
            } footer: {
                VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing / 2) {
                    Text("settings.whoop.footer")
                    if environment.nightSource == .appleWatch {
                        Text("settings.whoop.appleWatchSourceNote")
                    }
                }
                .sectionCaption()
            }
            if environment.whoopState != .notConfigured || disconnect.result != nil {
                Section {
                    if environment.whoopState != .notConfigured {
                        Button("settings.whoop.disconnect.button", role: .destructive) {
                            confirmsDisconnect = true
                        }
                        .disabled(disconnect.isWorking)
                        .accessibilityIdentifier(AccessibilityID.Settings.disconnectButton)
                        .whoopDisconnectDialog(isPresented: $confirmsDisconnect) { mode in
                            Task { await disconnect.disconnect(mode) }
                        }
                    }
                    if let result = disconnect.result {
                        resultText(result)
                            .font(.footnote)
                            .foregroundStyle(ChromeColors.secondaryText)
                    }
                } footer: {
                    Text("settings.whoop.disconnect.footer").sectionCaption()
                }
            }
        }
        .accessibilityIdentifier(AccessibilityID.Settings.whoopScreen)
        .navigationTitle("settings.whoop.title")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func resultText(_ result: WhoopDisconnectModel.Result) -> some View {
        switch result {
        case .disconnected(.keepHistory):
            Text("settings.whoop.disconnect.doneKeepHistory")
        case .disconnected(.deleteWhoopData):
            Text("settings.whoop.disconnect.doneDeleteData")
        case .incomplete:
            Text("settings.whoop.disconnect.incomplete")
        }
    }

    /// 连接状态的字（设置根的 WHOOP 一行与本页状态行共用）。
    static func statusKey(_ state: WhoopConnectionState) -> LocalizedStringKey {
        switch state {
        case .notConfigured: "settings.whoop.status.notConnected"
        case .credentialsSaved: "settings.whoop.status.credentialsSaved"
        case .connected: "settings.whoop.status.connected"
        case .needsReauthorization: "settings.whoop.status.needsReauthorization"
        }
    }
}
