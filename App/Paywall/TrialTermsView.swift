import AppPresentation
import SwiftUI

/// 免费试用条款（阶段 6 第 3.5 节、裁定 R-P6-8；指南 3.1.1 对 0 元非消耗型试用的披露）：开始试用**之前**同屏可见，放在试用按钮之上。
/// 四项一项不能少：试用时长、到期后停什么（来源中立：每晚的数据同步……，R-P6-36；本机数据保留、可导出可删除）、之后要付的一次性价格
///（`displayPrice` 占位，不写死任何价格与币种）、不需要付款信息且不会自动扣费。
///
/// 付费墙与引导的试用步（T5 `TrialStep`）共用；只在报价有试用项时放（`offer.trial != nil`）。
struct TrialTermsView: View {
    let offer: PaywallOffer

    var body: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
                term(systemImage: "calendar") {
                    Text("paywall.terms.length \(PaywallOffer.trialDays)")
                }
                term(systemImage: "pause.circle") {
                    Text("paywall.terms.afterTrial")
                }
                term(systemImage: "tag") {
                    Text("paywall.terms.price \(offer.unlock.displayPrice)")
                        .accessibilityIdentifier(AccessibilityID.Paywall.price)
                }
                term(systemImage: "creditcard") {
                    Text("paywall.terms.noCharge")
                }
            }
            .padding(.top, ChromeMetrics.itemSpacing / 2)
        } label: {
            Text("paywall.terms.title")
                .accessibilityAddTraits(.isHeader)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Paywall.terms)
    }

    /// 一条条款：符号只作点缀（读屏只读字）。
    private func term<Content: View>(systemImage: String, @ViewBuilder content: () -> Content) -> some View {
        Label {
            content()
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(ChromeColors.secondaryText)
                .accessibilityHidden(true)
        }
    }
}
