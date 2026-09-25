import SwiftUI

/// 设置的购买节（阶段 6 第 3.4 节）：试用中到期日 / 已解锁 / 锁定原因 + Unlock + Restore Purchases。
///
/// 跨车道视图桩（Task 1）：init 签名经地基闸冻结，Task 4 只改 body 与私有成员。
struct PurchaseSection: View {
    var body: some View {
        ContentUnavailableView {
            Label {
                Text(verbatim: "Purchase")
            } icon: {
                Image(systemName: "cart")
            }
        }
        .accessibilityIdentifier(AccessibilityID.Paywall.purchaseSection)
    }
}
