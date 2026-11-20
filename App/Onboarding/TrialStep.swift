import AppCore
import AppPresentation
import SwiftUI

/// 引导的试用一页（Field Notebook 样稿 first-launch 第 9 页；阶段 6 第 3.2 节第七步、裁定 R-P6-8、R-P6-20；指南 3.1.1、3.1.2）：付费墙的引导版，
/// 用付费墙同一个模型（`PaywallModel`，入口 `.onboarding`，由 `OnboardingModel` 持有）。已放行（订阅中 / 终身）时整页跳过
/// （`OnboardingModel.showsTrial`）。Since the three tiers (20 November 2026) it sells the yearly plan only; the monthly and lifetime
/// plans are on the paywall (the lock card and Settings open it).
///
/// 没有页脚：「Start free trial」与「Not now」在**条款下面的正文里**（D-UI-10 第 12 条：大字号下页脚会盖住条款而按钮仍可点；UI 测试钉住
/// 条款在按钮之上）。按阶段——
///
/// - The yearly plan offers its trial to this Apple Account：标题「Try Longroad free」，the trial's terms (`TrialTerms`: the billed price
///   "$39.99 a year" as the hero figure, "14 days free, then $39.99 a year. Renews automatically; cancel at least 24 hours before
///   the trial ends.", then the trial's length, the yearly renewal and when the Apple Account is charged), then「Start free trial」
///   (Apple's sheet) and「Not now」.
/// - No trial (this Apple Account had one, or subscribed before)：the yearly plan's price as the hero figure with its renewal terms,
///   「Subscribe」and「Not now」.
/// - 读价格中、读不到价格（Try again）、等家长批准、购买中：各一句状态行（样稿「No toasts」：结果写在纸上，不弹提示框）。拿不到价格就没有
///   购买按钮，「Not now」照样在。
/// - 按钮下面是「Restore purchases」, 「Terms of Use」 and 「Privacy Policy」 as pen links (guideline 3.1.2)，结果（没找到、连不上……）
///   也是状态行。
///
/// 价格只来自 App Store。权益放行（`phase == .done`）即翻到收尾一页（`OnboardingModel.trialPhaseChanged`，`OnboardingContent` 在阶段变化时调）；
/// 「试用已开始」那一页不做（第 12 条）。
///
/// On the aged pad (D-UI-15 v3; 28 October 2026): the terms (or the price, or the status line in their place while the price
/// loads, cannot be read or awaits a parent) sit on one card, ruled between the terms only; the buttons, 「Restore purchases」 and
/// any result stay on the pad under it, in the shared button styles.
struct TrialStep: View {
    let model: OnboardingModel
    let context: OnboardingPageContext

    /// The offer's card, the same in every phase, so the status card becomes the terms card in place.
    static let offerSeed: Int = 2

    private var paywall: PaywallModel { model.paywall }

    var body: some View {
        OnboardingPage(context: context, label: Text(labelKey), identifier: AccessibilityID.Onboarding.step("trial")) {
            OnboardingTitle(title: Text(titleKey), lead: Text(leadKey), focus: context.titleFocus)
            TrialOfferSection(model: model)
                .padding(.top, NotebookMetrics.onboardingCardLead)
            if paywall.phase != .done {
                RowOrColumnLayout(rowSpacing: 4, columnSpacing: 0) {
                    Button {
                        Task { await model.restore() }
                    } label: {
                        Text("paywall.action.restore")
                    }
                    .buttonStyle(.notebookLink(.regular))
                    .disabled(model.isBusy)
                    .accessibilityIdentifier(AccessibilityID.Paywall.restoreButton)
                    PurchaseLegalLinks()
                }
                .padding(.top, 6)
                .padding(.leading, NotebookMetrics.textLeading - 6)
                .padding(.trailing, NotebookMetrics.trailingGutter)
            }
            // 结果写在恢复链接下面（样稿 `.msg`：「No purchases found」）；购买的失败也写在这里。
            if let failure = paywall.failure {
                StatusLine(Text(failure.messageKey), headline: Text(failure.titleKey))
                    .padding(.top, 4)
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.trailing, 24)
            }
        }
        .task {
            await paywall.load()
        }
    }

    /// 不看当前一步、购买或恢复开始之后按开始那一刻的（`OnboardingModel.offersTrial`）：「Not now」、页眉的返回或试用成交翻走这一页时，
    /// 离开的一页不换样子。
    private var offersTrial: Bool {
        model.offersTrial
    }

    private var labelKey: LocalizedStringKey {
        offersTrial ? "onboarding.trial.label" : "paywall.purchase.header"
    }

    private var titleKey: LocalizedStringKey {
        offersTrial ? "onboarding.trial.title" : "onboarding.trial.titleYearly"
    }

    private var leadKey: LocalizedStringKey {
        offersTrial ? "onboarding.trial.lead" : "onboarding.trial.leadYearly"
    }
}

/// 按阶段的报价、状态与按钮（见 `TrialStep`）。条款铺满整页宽（页边栏在组件里），状态行与按钮从正文列起。The offer, or the status
/// line in its place, is on the offer's card; 「Checking…」 while a purchase runs and 「Unlocked」 stay on the pad, under the buttons.
private struct TrialOfferSection: View {
    let model: OnboardingModel

    private var paywall: PaywallModel { model.paywall }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch paywall.phase {
            case .loading:
                statusCard(Text("paywall.loading"))
                actions(purchase: nil)
            case .ready(let offer):
                if offer.yearly != nil {
                    TrialOfferView(model: model, offer: offer)
                } else {
                    statusCard(Text("paywall.unavailable"))
                    actions(purchase: nil)
                }
            case .working:
                if let offer = paywall.offer, offer.yearly != nil {
                    TrialOfferView(model: model, offer: offer)
                }
                status(Text("paywall.purchase.checking"))
            case .unavailable:
                statusCard(Text("paywall.unavailable"))
                actions(purchase: .retry)
            case .awaitingApproval:
                statusCard(Text("paywall.awaitingApproval"))
                actions(purchase: nil)
            case .done:
                DoneMark(text: Text("paywall.done"))
                    .padding(.leading, NotebookMetrics.textLeading)
            }
        }
    }

    private func status(_ text: Text) -> some View {
        StatusLine(text)
            .padding(.top, 10)
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, 24)
    }

    /// The status line on the offer's card, where the terms will be.
    private func statusCard(_ text: Text) -> some View {
        NotebookCard(seed: TrialStep.offerSeed, top: 16, bottom: 16) {
            StatusLine(text)
                .padding(.leading, NotebookMetrics.textLeading)
                .padding(.trailing, 24)
        }
    }

    private func actions(purchase: TrialPurchaseButton.Kind?) -> some View {
        TrialActions(model: model, purchase: purchase)
            .padding(.top, 14)
    }
}

/// 有报价时：the yearly plan's trial terms (`TrialTerms`), or without a trial its price as the hero figure with its renewal terms,
/// on the offer's card; 下面是购买按钮与「Not now」。购买进行中按钮不可点。The terms' printed rules stay between their rows: the rule
/// under the last is hidden, the card's edge being there.
private struct TrialOfferView: View {
    let model: OnboardingModel
    let offer: PaywallOffer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let trial = offer.trial {
                NotebookCard(seed: TrialStep.offerSeed, top: 4, bottom: 4, endsWithRuledRow: true) {
                    TrialTerms(plan: trial)
                }
            } else if let yearly = offer.yearly {
                NotebookCard(seed: TrialStep.offerSeed, top: 16, bottom: 16) {
                    YearlyFigure(plan: yearly)
                        .padding(.leading, NotebookMetrics.textLeading)
                        .padding(.trailing, 24)
                }
            }
            TrialActions(model: model, purchase: offer.trial != nil ? .startTrial : .subscribe)
                .padding(.top, 14)
        }
    }
}

/// The yearly plan without a trial: its billed price as the hero figure, its renewal and cancellation terms under it.
private struct YearlyFigure: View {
    let plan: PaywallPlan

    var body: some View {
        let hours: Int = AppCoreConstants.Entitlement.cancelNoticeHours
        let terms = Text("paywall.terms.yearly \(plan.displayPrice) \(hours)")
        VStack(alignment: .leading, spacing: 8) {
            PriceFigure(price: plan.displayPrice, unit: Text("paywall.price.perYear"), caption: terms, accessibility: terms)
            Text("paywall.terms.charged")
                .notebookText(.fine)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Paywall.terms)
    }
}

/// 正文里的动作行：购买按钮（可没有）在前、「Not now」在后，一行放不下就竖排。端口调用进行中（购买、恢复）都不可点。
private struct TrialActions: View {
    let model: OnboardingModel
    let purchase: TrialPurchaseButton.Kind?

    var body: some View {
        OnboardingActionRow {
            if let purchase {
                TrialPurchaseButton(model: model, kind: purchase)
            }
            OnboardingNotNowButton(model: model)
        }
        .disabled(model.isBusy)
        .padding(.leading, NotebookMetrics.textLeading)
        .padding(.trailing, NotebookMetrics.trailingGutter)
    }
}

/// 试用一页的主按钮：开始免费试用（`paywall.trialButton`）、subscribe to the yearly plan（`paywall.purchaseButton`）、读不到价格时重试
///（`paywall.retryButton`）。
private struct TrialPurchaseButton: View {
    enum Kind: Equatable {
        case startTrial
        case subscribe
        case retry
    }

    let model: OnboardingModel
    let kind: Kind

    var body: some View {
        switch kind {
        case .startTrial:
            Button {
                Task { await model.startTrial() }
            } label: {
                Text("paywall.action.startTrial")
            }
            .buttonStyle(.notebookPrimary)
            .accessibilityIdentifier(AccessibilityID.Paywall.trialButton)
        case .subscribe:
            Button {
                Task { await model.subscribe() }
            } label: {
                Text("paywall.action.subscribe")
            }
            .buttonStyle(.notebookPrimary)
            .accessibilityIdentifier(AccessibilityID.Paywall.purchaseButton)

        case .retry:
            Button {
                Task { await model.paywall.load() }
            } label: {
                Text("common.retry")
            }
            .buttonStyle(.notebookPrimary)
            .accessibilityIdentifier(AccessibilityID.Paywall.retryButton)
        }
    }
}
