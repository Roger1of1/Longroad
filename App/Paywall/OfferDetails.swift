import AppPresentation
import SwiftUI

/// 付费墙与引导试用步的报价说明：给试用时是条款（`TrialTermsView`，紧贴在试用按钮之上）；试用用过之后是解锁按钮上方的一次性价格说明。
/// 都只用 App Store 给的价格；还没有报价时什么也不画。
struct OfferDetails: View {
    let offer: PaywallOffer?

    var body: some View {
        if let offer {
            if offer.trial != nil {
                TrialTermsView(offer: offer)
            } else {
                Text("paywall.unlockOnce \(offer.unlock.displayPrice)")
                    .font(.subheadline)
                    .foregroundStyle(ChromeColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(AccessibilityID.Paywall.price)
            }
        }
    }
}
