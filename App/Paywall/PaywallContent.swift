import AppCore
import AppPresentation
import SwiftUI

/// 付费墙的本体（`PaywallSheet` 带着组合根构造它的模型；阶段 6 第 3.5 节、裁定 R-P6-8，指南 3.1.1；Field Notebook 样稿 `p-pay`）。
///
/// 一张详情页式的弹层（`DetailSheetFrame`）：页边栏 `tag`、标签「Longroad Unlock」+ 小注（试用没开始 / 试用到哪天 / 哪天结束的）、关闭键；
/// 标题「Unlock Longroad」与一句导语（on the first of two cards, see `PaywallBody`），然后按阶段——
///
/// - 有试用项（从没试用过）：试用条款（`TrialTerms`，四项披露）→ 紧跟在条款**下面的正文里**的「Start free trial」与「Unlock for $12.99」
///   （D-UI-10 第 12 条：不放固定底栏，大字号下底栏会盖住条款；UI 测试钉住条款在按钮之上、同屏可见）。
/// - 试用用过：大号的价格（Reddit Mono 细，「once」）与「One-time purchase. Not a subscription.」→「Unlock for $12.99」。
/// - 读价格中、读不到价格（Retry）、等家长批准、购买中：各一句状态行（样稿「No toasts」：结果写在纸上，不弹提示框）。拿不到价格就没有购买按钮。
/// - 「Restore purchases」钢笔链接在按钮下面，结果（没找到、连不上）也是状态行；最后是「What's included」与试用之后的结论。
///   从锁定卡的「What's included」打开（`.lockedIncluded`）且有试用项时，报价读到后滚到这张表（样稿 `data-scroll="inc"`）。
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

    /// 锁定卡的「What's included」打开时（`PaywallEntryPoint.scrollsToIncluded`）：报价读到、试用条款排进来之后滚到包含哪些功能那一张表，
    /// 只滚一次。样稿只在有试用项时滚：没有试用项时那张表就在价格与恢复购买下面，不用滚。
    private func scrollToIncludedIfAsked(_ phase: PaywallModel.Phase, proxy: ScrollViewProxy) {
        guard model.entryPoint.scrollsToIncluded, !scrolledToIncluded, case .ready(let offer) = phase, offer.trial != nil else { return }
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

/// 付费墙页眉的小注（样稿 `trial not started` / `free trial · ends Oct 18` / `trial ended Oct 9`）：按此刻的权益；已解锁与未判定不写。
enum PaywallStamp {

    static func text(for entitlement: EntitlementState?) -> Text? {
        switch entitlement {
        case .trialAvailable?:
            Text("paywall.stamp.notStarted")
        case .trialActive(let until)?:
            Text("paywall.stamp.trialEnds \(until, format: .dateTime.month(.abbreviated).day())")
        case .trialExpired(let endedAt)?:
            Text("paywall.stamp.trialEnded \(endedAt, format: .dateTime.month(.abbreviated).day())")
        case .revoked(let at)?:
            Text("paywall.stamp.refunded \(at, format: .dateTime.month(.abbreviated).day())")
        case .unlocked?, nil:
            nil
        }
    }
}

/// 付费墙里可以滚到的位置（`ScrollViewReader`）。
private enum PaywallScrollTarget: Hashable {
    /// 包含哪些功能那一张表。
    case included
}

/// 付费墙的正文（导语、按阶段的报价与按钮、恢复购买、包含哪些功能）。
///
/// Two cards on the sheet (D-UI-15 carried to the paywall, 28 October 2026): the offer (the title, the lead, the terms with their
/// marks in the card's left column, the buttons and Restore purchases), then what's included. Both run between Home's edges
/// (`.sheetSpan`), since their rows carry margin marks.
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
                PaywallOfferSection(model: model)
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

    /// 导语：有试用项「先免费试用全部功能……」，否则「一次性解锁……」（试用条款里另有试用之后的一次性价格）。
    private var leadKey: LocalizedStringKey {
        model.offer?.trial == nil ? "paywall.subtitle.unlock" : "paywall.subtitle.trial"
    }

    private var verdict: IncludedVerdictList.Verdict? {
        switch entitlement {
        case .trialExpired?, .revoked?: .paused
        case .trialAvailable?, .trialActive?, nil: .stops
        case .unlocked?: nil
        }
    }

    private var includedStamp: Text? {
        switch entitlement {
        case .trialExpired(let endedAt)?:
            Text("paywall.included.pausedSince \(endedAt, format: .dateTime.month(.abbreviated).day())")
        case .revoked(let at)?:
            Text("paywall.included.pausedSince \(at, format: .dateTime.month(.abbreviated).day())")
        case .trialAvailable?, .trialActive?, nil:
            Text("paywall.included.afterTrial")
        case .unlocked?:
            nil
        }
    }
}

/// 按阶段的报价与购买按钮。On the offer card, which spans the sheet: the terms span it too (their marks sit in the card's left
/// column), everything else keeps to the text column.
private struct PaywallOfferSection: View {
    let model: PaywallModel

    var body: some View {
        switch model.phase {
        case .loading:
            StatusLine(Text("paywall.loading"))
                .paywallTextColumn()
        case .ready(let offer):
            PaywallOfferView(model: model, offer: offer)
        case .working:
            if let offer = model.offer {
                PaywallOfferView(model: model, offer: offer)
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

/// 有报价时：试用条款 + 两个按钮，或大号价格 + 解锁按钮。按钮在购买进行中不可再点。
private struct PaywallOfferView: View {
    let model: PaywallModel
    let offer: PaywallOffer

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if offer.trial != nil {
                TrialTerms(offer: offer)
                // Side by side or stacked, one pair of buttons (`RowOrColumnLayout`), not a `ViewThatFits` with two copies (the
                // audit flags texts in its hidden copy, see `RowOrColumnLayout`).
                RowOrColumnLayout(rowSpacing: 4, columnSpacing: 4) {
                    trialButtons
                }
                .paywallTextColumn()
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    PriceFigure(price: offer.unlock.displayPrice)
                    unlockButton
                        .buttonStyle(.notebookPrimary)
                }
                .paywallTextColumn()
            }
        }
        .disabled(model.isWorking)
    }

    @ViewBuilder
    private var trialButtons: some View {
        Button {
            Task { await model.startTrial() }
        } label: {
            Text("paywall.action.startTrial")
        }
        .buttonStyle(.notebookPrimary)
        .accessibilityIdentifier(AccessibilityID.Paywall.trialButton)
        unlockButton
            .buttonStyle(.notebookSecondary)
    }

    private var unlockButton: some View {
        Button {
            Task { await model.unlock() }
        } label: {
            Text("paywall.action.unlockFor \(offer.unlock.displayPrice)")
        }
        .accessibilityIdentifier(AccessibilityID.Paywall.unlockButton)
    }
}

/// 大号的价格（样稿 `.fig`：Reddit Mono 细 54、后面小号的「once」，下面一句「One-time purchase. Not a subscription.」）。价格原样整串印出
///（App Store 给的本地化字串，不拆数字）。读屏读一整句（`paywall.unlockOnce %@`），标识 `paywall.price`。
/// 付费墙与引导的试用一步（试用用过、只剩解锁时）共用。
struct PriceFigure: View {
    let price: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(verbatim: price)
                    .notebookText(.heroValue)
                    .fixedSize(horizontal: false, vertical: true)
                Text("paywall.price.once")
                    .notebookText(.heroUnit)
            }
            Text("paywall.price.caption")
                .notebookText(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.bottom, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("paywall.unlockOnce \(price)"))
        .accessibilityIdentifier(AccessibilityID.Paywall.price)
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

/// 恢复购买（指南 3.1.1 的三处入口之一）：一行钢笔链接。
private struct PaywallSecondaryActions: View {
    let model: PaywallModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                Task { await model.restore() }
            } label: {
                Text("paywall.action.restore")
            }
            .buttonStyle(.notebookLink(.regular))
            .disabled(model.isWorking)
            .padding(.leading, -6)
            .accessibilityIdentifier(AccessibilityID.Paywall.restoreButton)
        }
    }
}
