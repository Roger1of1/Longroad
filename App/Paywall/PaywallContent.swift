import AppCore
import AppPresentation
import SwiftUI

/// 付费墙的本体（`PaywallSheet` 带着组合根构造它的模型；阶段 6 第 3.5 节、裁定 R-P6-8，指南 3.1.1、3.1.2；Field Notebook 样稿 `p-pay`;
/// three tiers since 20 November 2026, the pricing baseline).
///
/// 一张详情页式的弹层（`DetailSheetFrame`）：页边栏 `tag`、标签「Longroad plans」+ 小注（试用没开始 / 试用到哪天 / 哪天结束的）、关闭键；
/// 标题与一句导语（on the first of two cards, see `PaywallBody`），然后按阶段——
///
/// - With an offer: the plans, one ruled row each (`PaywallPlanRow`: yearly, monthly, lifetime), the yearly plan selected by default.
///   Each row's value is the billed price, the most prominent number on the sheet (guideline 3.1.2); under the name a smaller
///   line: the yearly plan's per-month equivalent, the monthly plan's anchor, the lifetime's "one payment". Notes beside the name:
///   the yearly plan's free trial (only for an eligible Apple Account), the lifetime's early-bird price, the current plan.
/// - Under the plans the selected plan's terms (`PaywallPlanTerms`, `paywall.terms`): the trial's "14 days free, then $39.99 a
///   year, renews automatically; cancel at least 24 hours before the trial ends", a subscription's renewal and cancellation, or the
///   lifetime's one payment; then the purchase button（「Start free trial」, 「Subscribe」 or 「Buy Lifetime」; D-UI-10 第 12 条：不放
///   固定底栏，UI 测试钉住条款在按钮之上、同屏可见）。
/// - 读价格中、读不到价格（Retry）、等家长批准、购买中：各一句状态行（样稿「No toasts」：结果写在纸上，不弹提示框）。拿不到价格就没有购买按钮。
/// - 「Restore purchases」, 「Terms of Use」 and 「Privacy Policy」 as pen links under the button; 最后是「What's included」。
///
/// 价格只来自 App Store（`displayPrice`）；不用 StoreKit 的 `ProductView` / `StoreView`（它们绕过 `EntitlementService` 的验证与 `finish`）。
/// 权益放行（`phase == .done`）即收起。每个入口都用关闭键收起；引导的试用一页是 `TrialStep`，有自己的「Not now」。
struct PaywallContent: View {
    private let port: any EntitlementPort
    @State private var model: PaywallModel
    /// 已经滚到过包含哪些功能那一张表（只滚一次，之后由人自己滚）。
    @State private var scrolledToIncluded = false
    @Environment(\.dismiss) private var dismiss

    init(port: any EntitlementPort, entryPoint: PaywallEntryPoint) {
        self.port = port
        _model = State(initialValue: PaywallModel(port: port, entryPoint: entryPoint))
    }

    var body: some View {
        ScrollViewReader { proxy in
            frame
                .onChange(of: model.phase) { _, phase in
                    if phase == .done { dismiss() }
                    scrollToIncludedIfAsked(phase, proxy: proxy)
                }
        }
        .task {
            await model.load()
        }
    }

    private var frame: some View {
        DetailSheetFrame(
            mark: .tag,
            label: Text("paywall.purchase.header"),
            stamp: PaywallStamp.text(for: port.entitlement),
            close: closeAction,
            identifier: AccessibilityID.Paywall.sheet
        ) {
            PaywallBody(model: model, entitlement: port.entitlement)
        }
    }

    /// 锁定卡的「What's included」打开时（`PaywallEntryPoint.scrollsToIncluded`）：报价读到、方案排进来之后滚到包含哪些功能那一张表，只滚一次。
    private func scrollToIncludedIfAsked(_ phase: PaywallModel.Phase, proxy: ScrollViewProxy) {
        guard model.entryPoint.scrollsToIncluded, !scrolledToIncluded, case .ready = phase else { return }
        scrolledToIncluded = true
        proxy.scrollTo(PaywallScrollTarget.included, anchor: .top)
    }

    /// 关闭键：每个入口都有（引导的试用一页不弹这张单子，是 `TrialStep`）。
    private var closeAction: NotebookCloseAction {
        NotebookCloseAction(identifier: AccessibilityID.Paywall.closeButton) {
            dismiss()
        }
    }
}

/// 付费墙页眉的小注（样稿 `trial not started` / `free trial · ends Oct 18` / `trial ended Oct 9`）：按此刻的权益；a paid plan, the
/// lifetime purchase and the undecided state have none.
enum PaywallStamp {

    static func text(for entitlement: EntitlementState?) -> Text? {
        switch entitlement {
        case .neverSubscribed?:
            Text("paywall.stamp.notStarted")
        case .subscribed(let subscription)? where subscription.isTrial:
            Text("paywall.stamp.trialEnds \(subscription.accessEndsAt, format: .dateTime.month(.abbreviated).day())")
        case .expired(let endedAt, let wasTrial)? where wasTrial:
            Text("paywall.stamp.trialEnded \(endedAt, format: .dateTime.month(.abbreviated).day())")
        case .expired(let endedAt, _)?:
            Text("paywall.stamp.subscriptionEnded \(endedAt, format: .dateTime.month(.abbreviated).day())")
        case .revoked(let at)?:
            Text("paywall.stamp.refunded \(at, format: .dateTime.month(.abbreviated).day())")
        case .subscribed?, .unlocked?, nil:
            nil
        }
    }
}

/// 付费墙里可以滚到的位置（`ScrollViewReader`）。
private enum PaywallScrollTarget: Hashable {
    /// 包含哪些功能那一张表。
    case included
}

/// 付费墙的正文（导语、按阶段的方案与按钮、恢复购买与两个链接、包含哪些功能）。
///
/// Two cards on the sheet (D-UI-15 carried to the paywall, 28 October 2026): the offer (the title, the lead, the plans with
/// their marks in the card's left column, the terms, the button and the links), then what's included. Both run between Home's
/// edges (`.sheetSpan`), since their rows carry margin marks.
private struct PaywallBody: View {
    let model: PaywallModel
    let entitlement: EntitlementState?

    /// The paywall's cards (constants per place).
    private static let offerSeed: Int = 2
    private static let includedSeed: Int = 9

    var body: some View {
        VStack(alignment: .leading, spacing: NotebookMetrics.pieceSpacing) {
            NotebookCard(seed: Self.offerSeed, placement: .sheetSpan, top: 16, bottom: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    DetailPageTitle(Text("paywall.title"))
                    Text(leadKey)
                        .notebookText(.lead)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 16)
                }
                .paywallTextColumn()
                PaywallOfferSection(model: model, entitlement: entitlement)
                if let failure = model.failure {
                    StatusLine(Text(failure.messageKey), headline: Text(failure.titleKey))
                        .padding(.top, 10)
                        .paywallTextColumn()
                }
                if model.phase != .done {
                    PaywallSecondaryActions(model: model)
                        .padding(.top, 6)
                        .paywallTextColumn()
                }
            }
            NotebookCard(seed: Self.includedSeed, placement: .sheetSpan, top: 14, bottom: 4, endsWithRuledRow: true) {
                IncludedVerdictList(verdict: verdict, stamp: includedStamp)
            }
            .id(PaywallScrollTarget.included)
        }
    }

    /// 导语：the yearly plan's trial is offered「先免费试用年度方案……」，否则「每个方案都包含全部功能……」。
    private var leadKey: LocalizedStringKey {
        model.offer?.trial == nil ? "paywall.subtitle.plans" : "paywall.subtitle.trial"
    }

    /// Paused while locked after a trial, a subscription or a refund; no verdict otherwise (the list is what every plan includes).
    private var verdict: IncludedVerdictList.Verdict? {
        switch entitlement {
        case .expired?, .revoked?: .paused
        case .neverSubscribed?, .subscribed?, .unlocked?, nil: nil
        }
    }

    private var includedStamp: Text? {
        switch entitlement {
        case .expired(let endedAt, _)?:
            Text("paywall.included.pausedSince \(endedAt, format: .dateTime.month(.abbreviated).day())")
        case .revoked(let at)?:
            Text("paywall.included.pausedSince \(at, format: .dateTime.month(.abbreviated).day())")
        case .neverSubscribed?, .subscribed?, .unlocked?, nil:
            nil
        }
    }
}

/// 按阶段的方案与购买按钮。On the offer card, which spans the sheet: the plan rows span it too (their marks sit in the card's left
/// column), everything else keeps to the text column.
private struct PaywallOfferSection: View {
    let model: PaywallModel
    let entitlement: EntitlementState?

    var body: some View {
        switch model.phase {
        case .loading:
            StatusLine(Text("paywall.loading"))
                .paywallTextColumn()
        case .ready(let offer):
            PaywallPlansView(model: model, offer: offer, entitlement: entitlement)
        case .working:
            if let offer = model.offer {
                PaywallPlansView(model: model, offer: offer, entitlement: entitlement)
            }
            StatusLine(Text("paywall.purchase.checking"))
                .padding(.top, 10)
                .paywallTextColumn()
        case .unavailable:
            VStack(alignment: .leading, spacing: 10) {
                StatusLine(Text("paywall.unavailable"))
                Button {
                    Task { await model.load() }
                } label: {
                    Text("common.retry")
                }
                .buttonStyle(.notebookPrimary)
                .accessibilityIdentifier(AccessibilityID.Paywall.retryButton)
            }
            .paywallTextColumn()
        case .awaitingApproval:
            StatusLine(Text("paywall.awaitingApproval"))
                .paywallTextColumn()
        case .done:
            DoneMark(text: Text("paywall.done"))
                .paywallTextColumn()
        }
    }
}

/// The plans, the selected plan's terms and the purchase button. 按钮在购买进行中不可再点。
private struct PaywallPlansView: View {
    let model: PaywallModel
    let offer: PaywallOffer
    let entitlement: EntitlementState?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(offer.plans) { plan in
                    PaywallPlanRow(plan: plan, isSelected: model.selection == plan.product) {
                        model.select(plan.product)
                    }
                }
            }
            if let plan = model.selectedPlan {
                VStack(alignment: .leading, spacing: 14) {
                    PaywallPlanTerms(plan: plan, subscribedNow: entitlement?.subscription != nil)
                    purchaseButton(plan)
                }
                .paywallTextColumn()
            }
        }
        .disabled(model.isWorking)
    }

    private func purchaseButton(_ plan: PaywallPlan) -> some View {
        Button {
            Task { await model.purchaseSelected() }
        } label: {
            Text(PaywallPlanCopy.actionKey(for: plan))
        }
        .buttonStyle(.notebookPrimary)
        .accessibilityIdentifier(plan.freeTrialDays != nil ? AccessibilityID.Paywall.trialButton : AccessibilityID.Paywall.purchaseButton)
    }
}

extension View {
    /// On a paywall card that spans the sheet: keeps this to the text column (72 pt), with the card's 16 pt on its right.
    fileprivate func paywallTextColumn() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, NotebookMetrics.pieceTextInset)
    }
}

/// 恢复购买（指南 3.1.1 的三处入口之一）与 the Terms of Use and Privacy Policy links (guideline 3.1.2): one line of pen links.
private struct PaywallSecondaryActions: View {
    let model: PaywallModel

    var body: some View {
        RowOrColumnLayout(rowSpacing: 4, columnSpacing: 0) {
            Button {
                Task { await model.restore() }
            } label: {
                Text("paywall.action.restore")
            }
            .buttonStyle(.notebookLink(.regular))
            .disabled(model.isWorking)
            .accessibilityIdentifier(AccessibilityID.Paywall.restoreButton)
            PurchaseLegalLinks()
        }
        .padding(.leading, -6)
    }
}

/// 「Terms of Use」 (Apple's standard EULA) and 「Privacy Policy」 (the hosted policy): every screen that sells a subscription shows
/// both (guideline 3.1.2). The paywall and the onboarding trial page.
struct PurchaseLegalLinks: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        if let terms = URL(string: AppCoreConstants.Links.termsOfUse) {
            Button {
                openURL(terms)
            } label: {
                Text("paywall.link.terms")
            }
            .buttonStyle(.notebookLink(.regular))
            .accessibilityIdentifier(AccessibilityID.Paywall.termsLink)
        }
        if let privacy = AppCoreConstants.Links.privacyPolicy.flatMap({ URL(string: $0) }) {
            Button {
                openURL(privacy)
            } label: {
                Text("paywall.link.privacy")
            }
            .buttonStyle(.notebookLink(.regular))
            .accessibilityIdentifier(AccessibilityID.Paywall.privacyLink)
        }
    }
}
