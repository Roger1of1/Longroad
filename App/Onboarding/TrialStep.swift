import AppCore
import AppPresentation
import SwiftUI

/// 引导的试用一页（Field Notebook 样稿 first-launch 第 9 页；阶段 6 第 3.2 节第七步、裁定 R-P6-8、R-P6-20；指南 3.1.1）：付费墙的引导版，
/// 用付费墙同一个模型（`PaywallModel`，入口 `.onboarding`，由 `OnboardingModel` 持有）与同一份条款（`TrialTerms`）。已放行
///（试用中 / 已解锁）时整页跳过（`OnboardingModel.showsTrial`）。
///
/// 没有页脚：「Start free trial」与「Not now」在**条款下面的正文里**（D-UI-10 第 12 条：大字号下页脚会盖住条款而按钮仍可点；UI 测试钉住
/// 条款在按钮之上）。按阶段——
///
/// - 有试用项：标题「Try Longroad free」，四行条款（试用多久、到期停什么、之后的一次性价格、不用付款信息），然后两个按钮。
/// - 试用用过：标题「Unlock Longroad」，大号的价格与「一次性购买，不是订阅」，「Unlock for $12.99」与「Not now」。
/// - 读价格中、读不到价格（Try again）、等家长批准、购买中：各一句状态行（样稿「No toasts」：结果写在纸上，不弹提示框）。拿不到价格就没有
///   购买按钮，「Not now」照样在。
/// - 按钮下面是「Restore purchases」钢笔链接，结果（没找到、连不上……）也是状态行。
///
/// 价格只来自 App Store。权益放行（`phase == .done`）即翻到收尾一页（`OnboardingModel.trialPhaseChanged`，`OnboardingContent` 在阶段变化时调）；
/// 「试用已开始」那一页不做（第 12 条）。
struct TrialStep: View {
    let model: OnboardingModel
    let context: OnboardingPageContext

    private var paywall: PaywallModel { model.paywall }

    var body: some View {
        OnboardingPage(context: context, label: Text(labelKey), identifier: AccessibilityID.Onboarding.step("trial")) {
            OnboardingTitle(title: Text(titleKey), lead: Text(leadKey), focus: context.titleFocus)
            TrialOfferSection(model: model)
                .padding(.top, 16)
            if paywall.phase != .done {
                Button {
                    Task { await model.restore() }
                } label: {
                    Text("paywall.action.restore")
                }
                .buttonStyle(.notebookLink(.regular))
                .disabled(model.isBusy)
                .padding(.top, 6)
                .padding(.leading, NotebookMetrics.textLeading - 6)
                .accessibilityIdentifier(AccessibilityID.Paywall.restoreButton)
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
    /// 离开的一页不换成「Unlock Longroad」。
    private var offersTrial: Bool {
        model.offersTrial
    }

    private var labelKey: LocalizedStringKey {
        offersTrial ? "onboarding.trial.label" : "paywall.purchase.header"
    }

    private var titleKey: LocalizedStringKey {
        offersTrial ? "onboarding.trial.title" : "paywall.title"
    }

    private var leadKey: LocalizedStringKey {
        offersTrial ? "paywall.subtitle.trial" : "paywall.subtitle.unlock"
    }
}

/// 按阶段的报价、状态与按钮（见 `TrialStep`）。条款铺满整页宽（页边栏在组件里），状态行与按钮从正文列起。
private struct TrialOfferSection: View {
    let model: OnboardingModel

    private var paywall: PaywallModel { model.paywall }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch paywall.phase {
            case .loading:
                status(Text("paywall.loading"))
                actions(purchase: nil)
            case .ready(let offer):
                TrialOfferView(model: model, offer: offer)
            case .working:
                if let offer = paywall.offer {
                    TrialOfferView(model: model, offer: offer)
                }
                status(Text("paywall.purchase.checking"))
            case .unavailable:
                status(Text("paywall.unavailable"))
                actions(purchase: .retry)
            case .awaitingApproval:
                status(Text("paywall.awaitingApproval"))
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

    private func actions(purchase: TrialPurchaseButton.Kind?) -> some View {
        TrialActions(model: model, purchase: purchase)
            .padding(.top, 14)
    }
}

/// 有报价时：有试用项是四行条款，试用用过是大号的价格；下面是购买按钮与「Not now」。购买进行中按钮不可点。
private struct TrialOfferView: View {
    let model: OnboardingModel
    let offer: PaywallOffer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if offer.trial != nil {
                TrialTerms(offer: offer)
            } else {
                PriceFigure(price: offer.unlock.displayPrice)
                    .padding(.leading, NotebookMetrics.textLeading)
                    .padding(.trailing, 24)
            }
            TrialActions(model: model, purchase: offer.trial != nil ? .startTrial : .unlock(offer.unlock.displayPrice))
                .padding(.top, 14)
        }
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

/// 试用一页的主按钮：开始免费试用（`paywall.trialButton`）、以价格解锁（`paywall.unlockButton`）、读不到价格时重试（`paywall.retryButton`）。
private struct TrialPurchaseButton: View {
    enum Kind: Equatable {
        case startTrial
        case unlock(String)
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
        case .unlock(let price):
            Button {
                Task { await model.unlock() }
            } label: {
                Text("paywall.action.unlockFor \(price)")
            }
            .buttonStyle(.notebookPrimary)
            .accessibilityIdentifier(AccessibilityID.Paywall.unlockButton)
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
