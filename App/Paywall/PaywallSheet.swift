import AppPresentation
import SwiftUI

/// 付费墙（阶段 6 第 3.5 节、裁定 R-P6-8）。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 4 只改 body 与私有成员。桩带一个「关闭」，弹出后收得回来。
struct PaywallSheet: View {
    let entryPoint: PaywallEntryPoint
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Paywall")
            } icon: {
                Image(systemName: "lock.open")
            }
        } actions: {
            Button("common.close") { dismiss() }
        }
        .accessibilityIdentifier(AccessibilityID.Paywall.sheet)
    }
}
