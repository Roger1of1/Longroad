import AppPresentation
import SwiftUI

/// WHOOP 连接视图（阶段 6 裁定 R-P6-7）：按 `WhoopConnectMethod` 分两种画法；引导的连接步与设置的 WHOOP 页嵌同一个。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 5 只改 body 与私有成员。
struct WhoopConnectView: View {
    let model: WhoopConnectionModel

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "WHOOP")
            } icon: {
                Image(systemName: "link")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Onboarding.whoopConnect)
    }
}
