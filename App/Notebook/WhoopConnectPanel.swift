import AppCore
import AppPresentation
import SwiftUI
import WhoopClient

/// WHOOP 连接（阶段 6 裁定 R-P6-7；A7：「Sign in with WHOOP」是墨色按钮、不放 WHOOP 标志）：设置的 WHOOP 页用整块；引导的夜间数据一页
/// 用同一批件（`WhoopCredentialsFields`、`WhoopCredentialsActions`、`WhoopConnectButton`、`WhoopSignInButton`），按钮放进页脚。
/// 按连接方式（`WhoopConnectMethod`）两种画法，规则都在 `WhoopConnectionModel`：
///
/// - 开发者凭据（正式版本来的连接方式，样稿没画，按本系统设计——D-UI-10 第 17 条）：没配置过（或本人点了「Change credentials」）是凭据
///   字段（`WhoopCredentialsFields`：小型大写的字段名、Reddit Mono 的输入、钢笔蓝的下划线、可选中复制的回调地址）+「Connect WHOOP」；
///   凭据已存但没连上或要重连是一个连接按钮（「Reconnect WHOOP」）；配置过之后有「Change credentials」钢笔链接。
/// - 一键登录（`WhoopSignInButton`）：一个「Sign in with WHOOP」墨色按钮，没有表单。
/// - 已连上：一个「Connected to WHOOP」的勾（`DoneMark`）。最近一次没连上的原因写成状态行（不弹提示）。
///
/// 进行中按钮的字换成「Opening WHOOP…」、按钮不可再点（没有转圈）。整块是一个容器元素 `onboarding.whoopConnect`，从正文列起排；
/// 出现时重读一次连接状态。
struct WhoopConnectPanel: View {
    let model: WhoopConnectionModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.isConnected && !model.showsCredentialForm {
                DoneMark(text: Text("onboarding.whoop.connected"))
            }
            methodContent
            if let outcome = model.outcome, outcome != .connected {
                StatusLine(Text(outcome.messageKey))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Onboarding.whoopConnect)
        .task {
            await model.refresh()
        }
    }

    @ViewBuilder
    private var methodContent: some View {
        switch model.method {
        case .developerCredentials:
            credentialsContent
        case .oneTap:
            if model.offersConnect {
                WhoopSignInButton(model: model)
            }
        }
    }

    @ViewBuilder
    private var credentialsContent: some View {
        if model.showsCredentialForm {
            WhoopCredentialsFields(model: model)
            WhoopCredentialsActions(model: model)
        } else if model.offersConnect {
            WhoopConnectButton(model: model)
        }
        if model.offersCredentialEditing {
            Button {
                model.editCredentials()
            } label: {
                Text("onboarding.whoop.editCredentials")
            }
            .buttonStyle(.notebookLink(.regular))
            .disabled(model.isWorking)
            .accessibilityIdentifier(AccessibilityID.Onboarding.editCredentialsButton)
            // The words start on the text column: the link style's own 6 pt is taken back, as for every other pen link.
            .padding(.leading, -6)
        }
    }
}

/// 凭据已存时直接连接的墨色主按钮（要重连时字是「Reconnect WHOOP」，进行中是「Opening WHOOP…」）。
struct WhoopConnectButton: View {
    let model: WhoopConnectionModel

    var body: some View {
        Button {
            Task { await model.connect() }
        } label: {
            Text(titleKey)
        }
        .buttonStyle(.notebookPrimary)
        .disabled(model.isWorking)
        .accessibilityIdentifier(AccessibilityID.Onboarding.connectButton)
    }

    private var titleKey: LocalizedStringKey {
        if model.isWorking { return "onboarding.whoop.opening" }
        return model.state == .needsReauthorization ? "onboarding.whoop.reconnect" : "onboarding.whoop.connect"
    }
}

/// 一键登录（`oneTap`）：「Sign in with WHOOP」墨色主按钮，不放 WHOOP 标志（A7）。WHOOP 回信之前只在 DEBUG 的 `-DVWhoopConnect oneTap` 下出现。
struct WhoopSignInButton: View {
    let model: WhoopConnectionModel

    var body: some View {
        Button {
            Task { await model.connect() }
        } label: {
            Text(titleKey)
        }
        .buttonStyle(.notebookPrimary)
        .disabled(model.isWorking)
        .accessibilityIdentifier(AccessibilityID.Onboarding.oneTapButton)
    }

    /// 键经 `LocalizedStringKey` 给：三元式里的两个字面量会被推成 `String`，`Text` 就不查目录了。
    private var titleKey: LocalizedStringKey {
        model.isWorking ? "onboarding.whoop.opening" : "onboarding.whoop.oneTap"
    }
}

/// 开发者凭据的字段（规格 11.3）：一句说明、Client ID、Client Secret（可以空 = 公共客户端）、回调地址（`WhoopSession.redirectURI`，可选中复制——
/// 第一次填凭据的人要在 WHOOP Developer Dashboard 里登记它，否则授权必然失败）。字段是小型大写的名字 + Reddit Mono 的输入 + 钢笔蓝的下划线。
/// Secret 输入框不设 `textContentType`：不让系统把它当密码提议存进 iCloud 钥匙串（只存本机）。提交与取消在 `WhoopCredentialsActions`
///（引导把它们放进页脚，设置的 WHOOP 页紧跟在字段下面）。
struct WhoopCredentialsFields: View {
    @Bindable var model: WhoopConnectionModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("onboarding.whoop.credentialsHint")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
            // With an empty prompt the field's title did not reach VoiceOver (the audit found both fields unlabeled), and the
            // printed name above is hidden from VoiceOver: each field carries the name as its label.
            CredentialField(label: Text("onboarding.whoop.clientID")) {
                TextField("onboarding.whoop.clientID", text: $model.clientID, prompt: Text(verbatim: ""))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityLabel(Text("onboarding.whoop.clientID"))
                    .accessibilityIdentifier(AccessibilityID.Onboarding.credentialClientID)
            }
            CredentialField(label: Text("onboarding.whoop.clientSecret")) {
                SecureField("onboarding.whoop.clientSecret", text: $model.clientSecret, prompt: Text(verbatim: ""))
                    .accessibilityLabel(Text("onboarding.whoop.clientSecret"))
                    .accessibilityIdentifier(AccessibilityID.Onboarding.credentialSecret)
            }
            Text("onboarding.whoop.redirect \(WhoopSession.redirectURI)")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }
}

/// 凭据表单的提交（「Connect WHOOP」，Client ID 空白时不可点）与改凭据途中的「Cancel」。
struct WhoopCredentialsActions: View {
    let model: WhoopConnectionModel

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                buttons
            }
            VStack(alignment: .leading, spacing: 4) {
                buttons
            }
        }
    }

    @ViewBuilder
    private var buttons: some View {
        Button {
            Task { await model.saveAndConnect() }
        } label: {
            Text(submitKey)
        }
        .buttonStyle(.notebookPrimary)
        .disabled(!model.canSubmitCredentials)
        .accessibilityIdentifier(AccessibilityID.Onboarding.connectButton)
        if model.canCancelEditing {
            Button {
                model.cancelEditing()
            } label: {
                Text("common.cancel")
            }
            .buttonStyle(.notebookSecondary)
            .disabled(model.isWorking)
        }
    }
}

extension WhoopCredentialsActions {
    /// 提交按钮的字（进行中是「Opening WHOOP…」）。
    fileprivate var submitKey: LocalizedStringKey {
        model.isWorking ? "onboarding.whoop.opening" : "onboarding.whoop.connect"
    }
}

/// 一个凭据字段：小型大写的名字（读屏不重复读，输入框自己带同一个名字）、输入（Reddit Mono 17 细、墨色）、1.5 pt 的钢笔蓝下划线。
private struct CredentialField<Field: View>: View {
    let label: Text
    let field: Field

    init(label: Text, @ViewBuilder field: () -> Field) {
        self.label = label
        self.field = field()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            label
                .notebookText(.factLabel)
                .accessibilityHidden(true)
            field
                .notebookFont(NotebookFont.settingValue)
                .foregroundStyle(NotebookColor.ink.color)
                .padding(.vertical, 8)
                .frame(minHeight: NotebookMetrics.minimumHitTarget)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(NotebookColor.pen.color)
                        .frame(height: 1.5)
                        .accessibilityHidden(true)
                }
        }
    }
}
