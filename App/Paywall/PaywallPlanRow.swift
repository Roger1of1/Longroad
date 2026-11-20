import AppCore
import AppPresentation
import SwiftUI

/// One plan on the paywall (three tiers, 20 November 2026; `PaywallOffer`): a ruled row (`RuledRow`, a button that selects the
/// plan) with the plan's name, a note beside it (the yearly plan's free trial for an eligible Apple Account, the lifetime's
/// early-bird price, or "Current plan"), the billed price as its value (Reddit Mono, the most prominent number of the row and of
/// the sheet, guideline 3.1.2) and a smaller line under the name: the yearly plan's per-month equivalent, the monthly plan's
/// anchor ("the yearly plan costs about 5 months of this"), the lifetime's one payment.
///
/// The selected plan carries a check in the card's left column and the selected trait for VoiceOver, which reads the row as one
/// sentence. Identifier `paywall.plan.<yearly|monthly|lifetime>`. Prices only from the App Store.
struct PaywallPlanRow: View {
    let plan: PaywallPlan
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        RuledRow(mark: isSelected ? .check : nil, title: Text(PaywallPlanCopy.nameKey(plan.product)), note: note, subtitle: subline,
                 action: select) {
            PlanPrice(price: plan.displayPrice, unit: Text(PaywallPlanCopy.unitKey(plan.product)))
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.Paywall.plan(PaywallPlanCopy.identifierName(plan.product)))
    }

    /// Beside the name: the current plan, the trial, the early-bird price (in that order of precedence).
    private var note: Text? {
        if plan.isCurrent {
            return Text("paywall.plan.current")
        }
        if let days = plan.freeTrialDays {
            return Text("paywall.plan.trialBadge \(days)")
        }
        if plan.isEarlyBird {
            return Text("paywall.plan.earlyBird")
        }
        return nil
    }

    /// Under the name, smaller than the billed price.
    private var subline: Text? {
        switch plan.product {
        case .yearly:
            return plan.perMonthPrice.map { perMonth in Text("paywall.plan.perMonth \(perMonth)") }
        case .monthly:
            return plan.monthsOfYearly.map { months in Text("paywall.plan.anchor \(months)") }
        case .lifetime:
            return Text("paywall.plan.lifetimeCaption")
        }
    }
}

/// The billed price and its unit (Reddit Mono 20 and a small unit after it, on the baseline; the App Store's string printed as
/// it is).
private struct PlanPrice: View {
    let price: String
    let unit: Text

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(verbatim: price)
                .notebookText(.value)
            unit
                .notebookText(.unit)
        }
    }
}

/// The selected plan's terms under the plans (`paywall.terms`): what is billed, when, that it renews automatically and how to
/// cancel (guidelines 3.1.1 and 3.1.2), or the lifetime's one payment. A subscriber choosing the lifetime purchase is told it does
/// not cancel the subscription.
struct PaywallPlanTerms: View {
    let plan: PaywallPlan
    /// The person has an active subscription now.
    let subscribedNow: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            lines
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Paywall.terms)
    }

    @ViewBuilder
    private var lines: some View {
        let hours: Int = AppCoreConstants.Entitlement.cancelNoticeHours
        switch plan.product {
        case .yearly:
            if let days = plan.freeTrialDays {
                termsText(Text("paywall.terms.yearlyTrial \(days) \(plan.displayPrice) \(hours)"))
            } else {
                termsText(Text("paywall.terms.yearly \(plan.displayPrice) \(hours)"))
            }
            termsText(Text("paywall.terms.charged"))
        case .monthly:
            termsText(Text("paywall.terms.monthly \(plan.displayPrice) \(hours)"))
            termsText(Text("paywall.terms.charged"))
        case .lifetime:
            termsText(Text("paywall.terms.lifetime \(plan.displayPrice)"))
            if subscribedNow {
                termsText(Text("paywall.terms.lifetimeWhileSubscribed"))
            }
        }
    }

    private func termsText(_ text: Text) -> some View {
        text
            .notebookText(.fine)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The plans' words (the model gives products; the views switch them to catalog keys here, R-P6-2).
enum PaywallPlanCopy {

    static func nameKey(_ product: EntitlementProduct) -> LocalizedStringKey {
        switch product {
        case .yearly: "paywall.plan.yearly"
        case .monthly: "paywall.plan.monthly"
        case .lifetime: "paywall.plan.lifetime"
        }
    }

    /// The unit after the billed price: a year, a month, once.
    static func unitKey(_ product: EntitlementProduct) -> LocalizedStringKey {
        switch product {
        case .yearly: "paywall.price.perYear"
        case .monthly: "paywall.price.perMonth"
        case .lifetime: "paywall.price.once"
        }
    }

    /// The purchase button for the selected plan: the yearly plan's free trial, a subscription, the lifetime purchase.
    static func actionKey(for plan: PaywallPlan) -> LocalizedStringKey {
        switch plan.product {
        case .yearly where plan.freeTrialDays != nil: "paywall.action.startTrial"
        case .yearly, .monthly: "paywall.action.subscribe"
        case .lifetime: "paywall.action.buyLifetime"
        }
    }

    /// The plan's name in its accessibility identifier (`paywall.plan.yearly`).
    static func identifierName(_ product: EntitlementProduct) -> String {
        switch product {
        case .yearly: "yearly"
        case .monthly: "monthly"
        case .lifetime: "lifetime"
        }
    }
}

#if DEBUG
/// 预览：the three plans as the scripted store gives them (the yearly selected, with its trial), and a subscriber's terms for
/// the lifetime；浅色与深色各一份。
private struct PaywallPlanRowPreview: View {
    private let offer: PaywallOffer? = PaywallOffer(products: ScriptedPurchaseStore.sampleProducts, entitlement: .neverSubscribed)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(offer?.plans ?? []) { plan in
                    PaywallPlanRow(plan: plan, isSelected: plan.product == .yearly) {}
                }
                if let yearly = offer?.yearly {
                    PaywallPlanTerms(plan: yearly, subscribedNow: false)
                        .padding(.leading, NotebookMetrics.textLeading)
                        .padding(.top, 14)
                }
            }
            .padding(.top, 24)
        }
        .notebookPage()
    }
}

#Preview("Paywall plans, light") {
    PaywallPlanRowPreview()
}

#Preview("Paywall plans, dark") {
    PaywallPlanRowPreview()
        .preferredColorScheme(.dark)
}
#endif
