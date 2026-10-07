import AppCore
import AppPresentation
import SwiftUI

/// WHOOP 连接视图（阶段 6 裁定 R-P6-7、Task 5）：按 `WhoopConnectMethod` 分两种画法；引导的夜间数据一步与设置的 WHOOP 页嵌同一个。
///
/// - 开发者凭据：没配置过（或本人点了「Change Credentials」）是凭据表单（`DeveloperCredentialsForm`，含回调地址脚注）；凭据已存但没连上
///   或要重连是一个连接按钮；配置过之后有「Change Credentials」。
/// - 一键登录：只有「Sign in with WHOOP」一个按钮（`OneTapConnectButton`），没有表单。
/// - 已连接时只显示一行「已连接」（设置页上面另有状态行，断开在设置的 `WhoopDisconnectDialog`，不归这里）。
/// - 最近一次没连上的原因在下面一行（`WhoopConnectOutcome` → 目录键）。
///
/// 一个竖排的块：放进引导是一块，放进设置的 `Form` 是一行。按钮都给了显式样式——`Form` 的一行里有几个默认样式的按钮时，点这一行会把它们
/// 全触发。出现时重读一次连接状态。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 5 只改 body 与私有成员。
struct WhoopConnectView: View {
    let model: WhoopConnectionModel

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            if model.isConnected && !model.showsCredentialForm {
                Label("onboarding.whoop.connected", systemImage: "checkmark.circle")
            }
            switch model.method {
            case .developerCredentials:
                if model.showsCredentialForm {
                    DeveloperCredentialsForm(model: model)
                } else if model.offersConnect {
                    connectButton
                }
                if model.offersCredentialEditing {
                    Button("onboarding.whoop.editCredentials") {
                        model.editCredentials()
                    }
                    .buttonStyle(.borderless)
                    .disabled(model.isWorking)
                    .accessibilityIdentifier(AccessibilityID.Onboarding.editCredentialsButton)
                }
            case .oneTap:
                if model.offersConnect {
                    OneTapConnectButton(model: model)
                }
            }
            if let outcome = model.outcome, outcome != .connected {
                FootnoteText(outcome.messageKey)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Onboarding.whoopConnect)
        .task {
            await model.refresh()
        }
    }

    /// 凭据已存时直接连接（要重连时字是「Reconnect WHOOP」）。
    private var connectButton: some View {
        Button {
            Task { await model.connect() }
        } label: {
            HStack(spacing: ChromeMetrics.itemSpacing / 2) {
                if model.isWorking {
                    ProgressView()
                }
                Text(connectKey)
            }
            .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
        }
        .buttonStyle(.glassProminent)
        .disabled(model.isWorking)
        .accessibilityIdentifier(AccessibilityID.Onboarding.connectButton)
    }

    private var connectKey: LocalizedStringKey {
        model.state == .needsReauthorization ? "onboarding.whoop.reconnect" : "onboarding.whoop.connect"
    }
}
