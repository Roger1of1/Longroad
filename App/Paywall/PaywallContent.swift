import AppCore
import AppPresentation
import SwiftUI

/// 付费墙的本体（`PaywallSheet` 带着组合根构造它的模型；阶段 6 第 3.5 节、裁定 R-P6-8，指南 3.1.1）。
///
/// 版式是一条滚动流（不设字号上限）：标题与一句说明 → 试用条款（只在给试用时：时长、到期停什么、之后的一次性价格、不扣费）或一次性
/// 价格说明 → 操作按钮（开始免费试用 / 以价格解锁 / 恢复购买 / 引导里的「Not Now」）→ 包含哪些功能。条款与试用按钮在同一条流里紧挨着、
/// 条款在上——任何字号下按到试用按钮之前都先经过条款。没用常驻底部操作栏（第 4 节的通则）：大字号时栏会盖住条款而按钮仍可点。
///
/// 价格只来自 App Store（`displayPrice`）；拿不到价格就没有购买按钮，只有 Retry 与恢复购买。不用 StoreKit 的 `ProductView` /
/// `StoreView`（它们绕过 `EntitlementService` 的验证与 `finish` 路径）。权益放行（`phase == .done`）即收起；失败经 alert 说明。
struct PaywallContent: View {
    @State private var model: PaywallModel
    @Environment(\.dismiss) private var dismiss

    init(port: any EntitlementPort, entryPoint: PaywallEntryPoint) {
        _model = State(initialValue: PaywallModel(port: port, entryPoint: entryPoint))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
                    header
                    offerDetails
                    actions
                    IncludedFeatureList()
                }
                .padding(ChromeMetrics.screenPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.Paywall.sheet)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // 引导里用「Not Now」收起（在按钮区），其余入口用关闭。
                    if !model.offersNotNow {
                        Button("common.close") { dismiss() }
                    }
                }
            }
        }
        .task {
            await model.load()
        }
        .onChange(of: model.phase) { _, phase in
            if phase == .done { dismiss() }
        }
        .alert(failureTitle, isPresented: $model.isShowingFailure, presenting: model.failure) { _ in
            Button("common.ok", role: .cancel) {}
        } message: { failure in
            Text(failure.messageKey)
        }
    }

    // MARK: - 各块

    private var header: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            Text("paywall.title")
                .font(.largeTitle)
                .bold()
                .accessibilityAddTraits(.isHeader)
            Text(subtitleKey)
                .foregroundStyle(ChromeColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var subtitleKey: LocalizedStringKey {
        model.offer?.trial == nil ? "paywall.subtitle.unlock" : "paywall.subtitle.trial"
    }

    /// 给试用时是条款（在试用按钮之上）；试用用过之后是解锁按钮上方的一次性价格说明。都只用 App Store 给的价格。
    @ViewBuilder
    private var offerDetails: some View {
        if let offer = model.offer {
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

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: ChromeMetrics.itemSpacing) {
            switch model.phase {
            case .loading:
                ProgressView("paywall.loading")
            case .ready(let offer):
                purchaseButtons(offer, working: nil)
            case .working(let product):
                if let offer = model.offer {
                    purchaseButtons(offer, working: product)
                }
            case .unavailable:
                FootnoteText("paywall.unavailable")
                Button {
                    Task { await model.load() }
                } label: {
                    actionLabel(Text("common.retry"), working: false)
                }
                .buttonStyle(.glassProminent)
                .accessibilityIdentifier(AccessibilityID.Paywall.retryButton)
            case .awaitingApproval:
                FootnoteText("paywall.awaitingApproval")
            case .done:
                Label("paywall.done", systemImage: "checkmark.circle")
                    .font(.headline)
                Button {
                    dismiss()
                } label: {
                    actionLabel(Text("common.done"), working: false)
                }
                .buttonStyle(.glassProminent)
            }
            if model.phase != .done {
                restoreButton
                if model.offersNotNow {
                    Button("common.notNow") { dismiss() }
                        .accessibilityIdentifier(AccessibilityID.Paywall.notNowButton)
                }
            }
        }
        .disabled(model.isWorking)
    }

    /// 给试用时：开始免费试用（主）+ 以价格解锁（次）；试用用过之后只有以价格解锁（主）。
    @ViewBuilder
    private func purchaseButtons(_ offer: PaywallOffer, working: EntitlementProduct?) -> some View {
        if offer.trial != nil {
            Button {
                Task { await model.startTrial() }
            } label: {
                actionLabel(Text("paywall.action.startTrial"), working: working == .trial)
            }
            .buttonStyle(.glassProminent)
            .accessibilityIdentifier(AccessibilityID.Paywall.trialButton)
            Button {
                Task { await model.unlock() }
            } label: {
                actionLabel(Text("paywall.action.unlockFor \(offer.unlock.displayPrice)"), working: working == .unlock)
            }
            .buttonStyle(.glass)
            .accessibilityIdentifier(AccessibilityID.Paywall.unlockButton)
        } else {
            Button {
                Task { await model.unlock() }
            } label: {
                actionLabel(Text("paywall.action.unlockFor \(offer.unlock.displayPrice)"), working: working == .unlock)
            }
            .buttonStyle(.glassProminent)
            .accessibilityIdentifier(AccessibilityID.Paywall.unlockButton)
        }
    }

    private var restoreButton: some View {
        Button {
            Task { await model.restore() }
        } label: {
            actionLabel(Text("paywall.action.restore"), working: model.phase == .working(nil))
        }
        .buttonStyle(.borderless)
        .accessibilityIdentifier(AccessibilityID.Paywall.restoreButton)
    }

    /// 按钮的字（可两行）；进行中的那一个前面转圈。
    private func actionLabel(_ title: Text, working: Bool) -> some View {
        HStack(spacing: ChromeMetrics.itemSpacing / 2) {
            if working {
                ProgressView()
            }
            title
        }
        .frame(maxWidth: .infinity, minHeight: ChromeMetrics.minimumHitTarget)
    }

    /// alert 的标题（只在有失败时显示）。
    private var failureTitle: LocalizedStringKey {
        model.failure?.titleKey ?? ""
    }
}
