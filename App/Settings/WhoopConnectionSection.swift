import AppCore
import SwiftUI
import WhoopClient

/// WHOOP 凭据与连接（规格 11.3 第一版方案：secret 不进二进制，用户在设置页粘贴一次，存 Keychain）。
///
/// 授权走 `ASWebAuthenticationSession`（`WebAuthenticator`），回调 `dualvitals://whoop/callback`：会话自己截获回调，
/// 不需要在 Info.plist 登记 URL scheme；WHOOP Developer Dashboard 里的 Redirect URI 要登记同一个地址。
/// 首启引导第一步复用这一节（`embedded` 时不包 `Section`）。
struct WhoopConnectionSection: View {
    let environment: AppEnvironment
    var embedded = false

    @State private var clientID = ""
    @State private var clientSecret = ""
    @State private var editsCredentials = false
    @State private var isWorking = false
    @State private var message: String?
    @State private var confirmsDisconnect = false

    var body: some View {
        if embedded {
            // 引导第一步没有 Section 脚注：回调地址同样要写出来，否则第一次填凭据的人不知道 Dashboard 里该登记什么，授权必然失败。
            VStack(alignment: .leading, spacing: 12) {
                content
                Text(Self.footnote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            .textFieldStyle(.roundedBorder)
            .buttonStyle(.bordered)
        } else {
            Section {
                content
            } header: {
                Text("WHOOP")
            } footer: {
                Text(Self.footnote)
            }
        }
    }

    private static var footnote: String {
        "凭据只存在这台手机的钥匙串里（仅本机、首次解锁后可读），不进代码与安装包。在 WHOOP Developer Dashboard 登记回调地址 \(WhoopSession.redirectURI)。"
    }

    /// 断开的说明（隐私政策：断开即删除手机上的 WHOOP 凭据；历史数据不删）。
    static let disconnectExplanation =
        "断开会删除这台手机上的 WHOOP 令牌与 Client ID / Secret，已同步到本机的历史数据保留。也可以在 WHOOP 账户里撤销授权。"

    @ViewBuilder
    private var content: some View {
        LabeledContent("状态", value: Self.statusText(environment.whoopState))
        if showsCredentialFields {
            TextField("Client ID", text: $clientID)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            // 不设 textContentType：不让系统把 client secret 当密码提议存进 iCloud 钥匙串（规格 11.3：只存本机）。
            SecureField("Client Secret", text: $clientSecret)
            Button(isWorking ? "正在连接…" : "保存并连接 WHOOP") {
                Task { await saveAndConnect() }
            }
            .disabled(isWorking || clientID.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        if environment.whoopState.offersAuthorization && !showsCredentialFields {
            Button(isWorking ? "正在连接…" : authorizeTitle) {
                Task { await connect() }
            }
            .disabled(isWorking)
        }
        if environment.whoopState != .notConfigured && !editsCredentials {
            Button("更换凭据") { editsCredentials = true }
                .font(.footnote)
        }
        if environment.whoopState != .notConfigured {
            Button("断开 WHOOP", role: .destructive) { confirmsDisconnect = true }
                .disabled(isWorking)
                .confirmationDialog("断开 WHOOP？", isPresented: $confirmsDisconnect, titleVisibility: .visible) {
                    Button("断开并删除凭据", role: .destructive) {
                        Task { await disconnect() }
                    }
                    Button("common.cancel", role: .cancel) {}
                } message: {
                    Text(Self.disconnectExplanation)
                }
            Text(Self.disconnectExplanation)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        if let message {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var showsCredentialFields: Bool {
        environment.whoopState == .notConfigured || editsCredentials
    }

    private var authorizeTitle: String {
        environment.whoopState == .needsReauthorization ? "重新授权 WHOOP" : "连接 WHOOP"
    }

    static func statusText(_ state: WhoopConnectionState) -> String {
        switch state {
        case .notConfigured: "未连接"
        case .credentialsSaved: "未连接（凭据已存）"
        case .connected: "已连接"
        case .needsReauthorization: "需要重新授权"
        }
    }

    private func saveAndConnect() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await environment.saveWhoopCredentials(clientID: clientID, clientSecret: clientSecret)
            clientSecret = ""
            editsCredentials = false
        } catch {
            message = "凭据没存上：\(String(describing: error))"
            return
        }
        await authorize()
    }

    private func disconnect() async {
        isWorking = true
        defer { isWorking = false }
        do {
            try await environment.disconnectWhoop()
            clientID = ""
            clientSecret = ""
            editsCredentials = false
            message = "已断开，手机上的 WHOOP 凭据已删除"
        } catch {
            message = "没能删干净，稍后再试：\(String(describing: error))"
        }
    }

    private func connect() async {
        isWorking = true
        defer { isWorking = false }
        await authorize()
    }

    private func authorize() async {
        do {
            try await environment.connectWhoop()
            message = environment.whoopState == .connected ? "已连接" : nil
        } catch WhoopError.needsReauthorization {
            message = "授权没有完成（取消了，或回调里的 state 对不上）"
        } catch WhoopError.http(let status) {
            message = "WHOOP 拒绝了令牌交换（HTTP \(status)）：检查 Client ID / Secret 与回调地址"
        } catch {
            message = "连接失败：\(String(describing: error))"
        }
    }
}
