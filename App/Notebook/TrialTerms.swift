import AppCore
import AppPresentation
import SwiftUI

/// 免费试用条款 on the onboarding trial page (计划第 4 节的 `TrialTerms`；裁定 R-P6-8，指南 3.1.1、3.1.2; since the three tiers, 20 November
/// 2026, the yearly plan's free trial, which renews automatically into the yearly price). 样稿 first-launch 的条款账本（`.ledger`）——
///
/// - On top the billed price as the hero figure (`PriceFigure`: "$39.99 a year", the most prominent number on the page, guideline
///   3.1.2), and under it the whole disclosure in one sentence: "14 days free, then $39.99 a year. Renews automatically; cancel at
///   least 24 hours before the trial ends."
/// - Then three ruled rows, each with a margin mark, a name and a line:
///   1. 日历：Free trial ··· 14 days ——「Starts when you tap Start free trial.」（the days are StoreKit's offer, `PaywallPlan.freeTrialDays`）
///   2. 价签：Renews yearly ——「Then the yearly price, every year until you cancel.」
///   3. 卡：Payment ——「Charged to your Apple Account when the trial ends, unless you cancel. Manage or cancel anytime in your Apple
///      Account settings.」
///
/// - 放在试用按钮**之上**、同一条滚动流里（D-UI-10 第 12 条：不放固定底栏）。UI 测试钉住「条款在按钮之上、同屏可见」（`OnboardingFlowTests`）。
/// - 整块是一个容器元素 `paywall.terms`；价格那一块带 `paywall.price`。读屏每行读一整句披露，不读点线与零散的值。
/// - 铺满整页宽（页边栏在组件里）。On a card the rows put their marks in the card's left column by themselves.
struct TrialTerms: View {
    /// The yearly plan, with its free trial (`freeTrialDays`).
    let plan: PaywallPlan

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PriceFigure(
                price: plan.displayPrice, unit: Text("paywall.price.perYear"),
                caption: Text("paywall.terms.yearlyTrial \(days) \(plan.displayPrice) \(hours)"),
                accessibility: Text("paywall.terms.yearlyTrial \(days) \(plan.displayPrice) \(hours)")
            )
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, 24)
            .padding(.top, 14)
            .padding(.bottom, 10)
            NotebookRule()
            lengthRow
            renewalRow
            paymentRow
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("paywall.terms.title"))
        .accessibilityIdentifier(AccessibilityID.Paywall.terms)
    }

    private var days: Int {
        plan.freeTrialDays ?? 0
    }

    private var hours: Int {
        AppCoreConstants.Entitlement.cancelNoticeHours
    }

    private var lengthRow: some View {
        RuledRow(mark: .calendar, title: Text("paywall.terms.trial"), subtitle: Text("paywall.terms.starts")) {
            TermsValue(number: Text(days, format: .number), unit: Text("paywall.terms.daysUnit"))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("paywall.terms.length \(days)"))
    }

    private var renewalRow: some View {
        RuledRow(mark: .tag, title: Text("paywall.terms.renewsYearly"), subtitle: Text("paywall.terms.renewsYearly.detail"),
                 showsChevron: false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("paywall.terms.renews \(plan.displayPrice)"))
    }

    private var paymentRow: some View {
        RuledRow(mark: .card, title: Text("paywall.terms.payment"), subtitle: Text("paywall.terms.chargedAfterTrial"), showsChevron: false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("paywall.terms.chargedAfterTrial"))
    }
}

/// 条款一行的值：Reddit Mono 细体的数（20），可跟一个小号单位（11，次要墨），按基线对齐（样稿 `.ledger .v`）。
private struct TermsValue: View {
    let number: Text
    let unit: Text?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            number
                .notebookText(.value)
            if let unit {
                unit
                    .notebookText(.unit)
            }
        }
    }
}

/// 大号的价格（样稿 `.fig`：Reddit Mono 细 54、后面小号的单位（"a year"），下面一句说明）。价格原样整串印出（App Store 给的本地化字串，
/// 不拆数字）：the billed price, the most prominent number on the page (guideline 3.1.2). 读屏读一整句（`accessibility`），标识
/// `paywall.price`。The onboarding trial page's (with the trial and without it).
struct PriceFigure: View {
    let price: String
    let unit: Text
    let caption: Text
    let accessibility: Text

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: price)
                    .notebookText(.heroValue)
                    .fixedSize(horizontal: false, vertical: true)
                unit
                    .notebookText(.heroUnit)
            }
            caption
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibility)
        .accessibilityIdentifier(AccessibilityID.Paywall.price)
    }
}

#if DEBUG
/// 预览：the yearly plan's trial terms as the scripted store gives them (sample prices, not copy)；浅色与深色各一份。
private struct TrialTermsPreview: View {
    private let plan: PaywallPlan? = PaywallOffer(products: ScriptedPurchaseStore.sampleProducts, entitlement: .neverSubscribed)?.trial

    var body: some View {
        ScrollView {
            if let plan {
                TrialTerms(plan: plan)
                    .padding(.top, 24)
            }
        }
        .notebookPage()
    }
}

#Preview("Trial terms, light") {
    TrialTermsPreview()
}

#Preview("Trial terms, dark") {
    TrialTermsPreview()
        .preferredColorScheme(.dark)
}
#endif
