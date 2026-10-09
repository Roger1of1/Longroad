import AppPresentation
import SwiftUI
import WhoopClient

/// 开发者凭据的表单（阶段 6 裁定 R-P6-7 的 `developerCredentials` 画法；规格 11.3）：Client ID、Client Secret（可以空 = 公共客户端）、
/// 连接按钮，下面一行脚注写回调地址（`WhoopSession.redirectURI`，可选中复制——第一次填凭据的人要在 WHOOP Developer Dashboard 里登记它，
/// 否则授权必然失败）。规则（Client ID 空白不可提交、成功后清掉 Secret）在 `WhoopConnectionModel`。
///
/// Secret 输入框不设 `textContentType`：不让系统把它当密码提议存进 iCloud 钥匙串（规格 11.3：只存本机）。
struct DeveloperCredentialsForm: View {
    @Bindable var model: WhoopConnectionModel

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            FootnoteText("onboarding.whoop.credentialsHint")
            TextField("onboarding.whoop.clientID", text: $model.clientID)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier(AccessibilityID.Onboarding.credentialClientID)
            SecureField("onboarding.whoop.clientSecret", text: $model.clientSecret)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier(AccessibilityID.Onboarding.credentialSecret)
            Button {
                Task { await model.saveAndConnect() }
            } label: {
                HStack(spacing: ChromeMetrics.itemSpacing / 2) {
                    if model.isWorking {
                        ProgressView()
                    }
                    Text("onboarding.whoop.connect")
                }
                .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
            }
            .buttonStyle(.glassProminent)
            .disabled(!model.canSubmitCredentials)
            .accessibilityIdentifier(AccessibilityID.Onboarding.connectButton)
            if model.canCancelEditing {
                Button("common.cancel") {
                    model.cancelEditing()
                }
                .buttonStyle(.borderless)
                .disabled(model.isWorking)
            }
            Text("onboarding.whoop.redirect \(WhoopSession.redirectURI)")
                .font(.footnote)
                .foregroundStyle(ChromeColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
    }
}
