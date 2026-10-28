import AppCore
import AppPresentation
import SwiftUI
import VitalsCore

/// 设置的 WHOOP 页（阶段 6 第 3.4 节；规格 11.3；样稿没画，按本系统：一张索引页）：页眉「Settings」、标题「WHOOP」、导语（凭据只在本机钥匙串）；
/// 「Connection」一节：状态一行，下面是连接（`WhoopConnectPanel`，按连接方式两种画法，R-P6-7；「Sign in with WHOOP」墨色、不放标志，A7）；
/// 夜间来源是 Apple Watch 时一条页边注（连上 WHOOP 不会自动换来源，R-P7-I10，要在 Night data 里换）；配置过之后「Disconnect WHOOP…」
/// → 系统确认框的两个选项（保留历史 / 同时删除 WHOOP 数据，`WhoopDisconnectDialog`）。断开是破坏性的，但不是锈红（A5：锈红只给删除全部数据）。
/// 失败如实说「没删干净，下次打开 app 会接着删」（组合根的墓碑留着，启动时续做）。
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
        IndexPage(
            backLabel: Text("common.settings"),
            title: Text("settings.whoop.title"),
            lead: Text("settings.whoop.footer"),
            identifier: AccessibilityID.Settings.whoopScreen
        ) {
            IndexSection(mark: .band, title: Text("settings.whoop.connection"), style: .card(seed: Self.connectionSeed)) {
                RuledRow(title: Text("settings.whoop.status.label")) {
                    Text(Self.statusKey(environment.whoopState))
                        .notebookText(.secondary, color: .ink)
                }
                WhoopConnectPanel(model: connection)
                    .padding(.top, 14)
                    .padding(.bottom, 12)
                if environment.nightSource == .appleWatch {
                    MarginNote(mark: .watch, text: Text("settings.whoop.appleWatchSourceNote"))
                        .padding(.top, -6)
                        .padding(.bottom, 11)
                }
            }
            if environment.whoopState != .notConfigured || disconnect.result != nil {
                NotebookCard(seed: Self.disconnectSeed, top: 8, bottom: 16) {
                    disconnectBlock
                }
                .padding(.top, NotebookMetrics.pieceSpacing)
            }
        }
    }

    /// The page's cards (constants per place): the connection, then disconnecting (D-UI-15 carried to settings, 28 October 2026).
    private static let connectionSeed: Int = 3
    private static let disconnectSeed: Int = 9

    /// 断开：次按钮（钢笔蓝）→ 系统确认框；结果写成状态行；脚注说断开总会删凭据。
    private var disconnectBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            if environment.whoopState != .notConfigured {
                Button {
                    confirmsDisconnect = true
                } label: {
                    Text("settings.whoop.disconnect.button")
                }
                .buttonStyle(.notebookSecondary)
                .padding(.leading, -10)
                .disabled(disconnect.isWorking)
                .accessibilityIdentifier(AccessibilityID.Settings.disconnectButton)
                .whoopDisconnectDialog(isPresented: $confirmsDisconnect) { mode in
                    Task { await disconnect.disconnect(mode) }
                }
            }
            if let result = disconnect.result {
                StatusLine(resultText(result))
            }
            Text("settings.whoop.disconnect.footer")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.pieceTextInset)
    }

    private func resultText(_ result: WhoopDisconnectModel.Result) -> Text {
        switch result {
        case .disconnected(.keepHistory):
            Text("settings.whoop.disconnect.doneKeepHistory")
        case .disconnected(.deleteWhoopData):
            Text("settings.whoop.disconnect.doneDeleteData")
        case .incomplete:
            Text("settings.whoop.disconnect.incomplete")
        }
    }

    /// 连接状态的字（设置首页 Connections 的 WHOOP 一行与本页状态行共用）。
    static func statusKey(_ state: WhoopConnectionState) -> LocalizedStringKey {
        switch state {
        case .notConfigured: "settings.whoop.status.notConnected"
        case .credentialsSaved: "settings.whoop.status.credentialsSaved"
        case .connected: "settings.whoop.status.connected"
        case .needsReauthorization: "settings.whoop.status.needsReauthorization"
        }
    }
}
