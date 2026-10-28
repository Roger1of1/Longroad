import AppCore
import AppPresentation
import SwiftUI

/// 免费试用条款（计划第 4 节的 `TrialTerms`：付费墙与引导的试用一步共用一个；裁定 R-P6-8，指南 3.1.1 对 0 元非消耗型试用的披露）。
/// 样稿 first-launch 的条款账本（`.ledger`）：四行，每行页边栏一个记号、名字、点线引导、Reddit Mono 的值、一句说明——
///
/// 1. 日历：Free trial ··· 14 days ——「Starts when you tap Start free trial.」（天数取 `PaywallOffer.trialDays`）
/// 2. 暂停：After 14 days ——到期后停什么（来源中立：每晚的数据同步……，R-P6-36）、数据留在本机、可导出可删除
/// 3. 价签：Unlock once ··· $12.99 ——一次性购买，不是订阅（价格只来自 App Store 的 `displayPrice`，不写死）
/// 4. 卡：Payment info ··· None ——现在不用填付款信息，到期不会自动扣费
///
/// - 四项一项不能少，放在试用按钮**之上**、同一条滚动流里（D-UI-10 第 12 条：试用按钮在条款下面的正文里，不放固定底栏——大字号下底栏会盖住条款）。
///   UI 测试钉住「条款在按钮之上、同屏可见」（`PaywallRestoreTests`、`OnboardingFlowTests`）。
/// - 整块是一个容器元素 `paywall.terms`；价格那一行带 `paywall.price`。读屏每行读一整句披露（`paywall.terms.length %lld` 等四句），
///   不读点线与零散的值。
/// - 铺满整页宽（页边栏在组件里）：放进正文从 72 起的弹层里时，调用方给 `.padding(.leading, -NotebookMetrics.textLeading)`。On a card
///   (the paywall's offer card, `NotebookCard` `.sheetSpan`) the rows put their marks in the card's left column by themselves.
struct TrialTerms: View {
    let offer: PaywallOffer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NotebookRule()
            lengthRow
            afterTrialRow
            priceRow
            paymentRow
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("paywall.terms.title"))
        .accessibilityIdentifier(AccessibilityID.Paywall.terms)
    }

    private var days: Int {
        PaywallOffer.trialDays
    }

    private var lengthRow: some View {
        RuledRow(mark: .calendar, title: Text("paywall.terms.trial"), subtitle: Text("paywall.terms.starts")) {
            TermsValue(number: Text(days, format: .number), unit: Text("paywall.terms.daysUnit"))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("paywall.terms.length \(days)"))
    }

    private var afterTrialRow: some View {
        RuledRow(mark: .pause, title: Text("paywall.terms.after \(days)"), subtitle: Text("paywall.terms.stops"), showsChevron: false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("paywall.terms.afterTrial"))
    }

    private var priceRow: some View {
        RuledRow(mark: .tag, title: Text("paywall.terms.unlockOnce"), subtitle: Text("paywall.terms.oneTime")) {
            TermsValue(number: Text(verbatim: offer.unlock.displayPrice), unit: nil)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("paywall.terms.price \(offer.unlock.displayPrice)"))
        .accessibilityIdentifier(AccessibilityID.Paywall.price)
    }

    private var paymentRow: some View {
        RuledRow(mark: .card, title: Text("paywall.terms.payment"), subtitle: Text("paywall.terms.nothingToEnter")) {
            TermsValue(number: Text("paywall.terms.paymentNone"), unit: nil)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("paywall.terms.noCharge"))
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

#if DEBUG
/// 预览：四行条款（样例价格是占位，不是文案）；浅色与深色各一份。
private struct TrialTermsPreview: View {
    private let offer = PaywallOffer(
        trial: EntitlementProductInfo(product: .trial, displayName: "Free trial", displayPrice: "$0.00"),
        unlock: EntitlementProductInfo(product: .unlock, displayName: "Longroad Unlock", displayPrice: "$12.99")
    )

    var body: some View {
        ScrollView {
            TrialTerms(offer: offer)
                .padding(.top, 24)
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
