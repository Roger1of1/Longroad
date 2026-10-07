import AppPresentation
import SwiftUI

/// 一键登录的画法（阶段 6 裁定 R-P6-7 的 `oneTap`）：一个「Sign in with WHOOP」按钮，没有表单。WHOOP 回信（PKCE 或登录中继）之前只在
/// DEBUG 的 `-DVWhoopConnect oneTap` 下预览；常量 `AppCoreConstants.Whoop.connectMethod` 换过来之后就是正式画法。
struct OneTapConnectButton: View {
    let model: WhoopConnectionModel

    var body: some View {
        Button {
            Task { await model.connect() }
        } label: {
            HStack(spacing: ChromeMetrics.itemSpacing / 2) {
                if model.isWorking {
                    ProgressView()
                }
                Label("onboarding.whoop.oneTap", systemImage: "person.badge.key")
            }
            .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
        }
        .buttonStyle(.glassProminent)
        .disabled(model.isWorking)
        .accessibilityIdentifier(AccessibilityID.Onboarding.oneTapButton)
    }
}
