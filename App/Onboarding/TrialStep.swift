import AppCore
import AppPresentation
import SwiftUI

/// 引导的试用一步（阶段 6 第 3.2 节第七步、裁定 R-P6-8、R-P6-20；指南 3.1.1）：付费墙的引导版，用付费墙同一个模型
///（`PaywallModel`，入口 `.onboarding`，由 `OnboardingModel` 持有）与同一份条款（`TrialTermsView`）。已放行（试用中 / 已解锁）时整步跳过
///（`OnboardingModel.showsTrial`）。
///
/// 版式是一条滚动流，不用底部操作栏：标题与一句说明 → 有试用项时是试用条款（四项披露：时长、到期停什么、之后的一次性价格、不扣费），
/// 紧贴在「开始免费试用」之上；试用用过时是一次性价格说明 + 「解锁」→ 恢复购买 → 以后再说 → 包含哪些功能。价格只来自 App Store；拿不到
/// 价格就没有购买按钮，只有重试、恢复与以后再说。权益放行（`phase == .done`）即进收尾（`OnboardingModel.trialPhaseChanged`）。
struct TrialStep: View {
    let model: OnboardingModel

    var body: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
            OnboardingHeader(title: titleKey, lead: leadKey)
            offerDetails
            actions
            IncludedFeatureList()
        }
        .task {
            await model.paywall.load()
        }
        .alert(failureTitle, isPresented: showsFailure, presenting: model.paywall.failure) { _ in
            Button("common.ok", role: .cancel) {}
        } message: { failure in
            Text(failure.messageKey)
        }
    }

    // MARK: - 各块

    private var offersTrial: Bool {
        model.primaryAction == .startTrial
    }

    private var titleKey: LocalizedStringKey {
        offersTrial ? "onboarding.trial.title" : "paywall.title"
    }

    private var leadKey: LocalizedStringKey {
        offersTrial ? "paywall.subtitle.trial" : "paywall.subtitle.unlock"
    }

    /// 有试用项时是条款（紧贴在试用按钮之上）；试用用过时是一次性价格说明。都只用 App Store 给的价格。
    @ViewBuilder
    private var offerDetails: some View {
        if let offer = model.paywall.offer {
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
            switch model.paywall.phase {
            case .loading:
                ProgressView("paywall.loading")
            case .ready(let offer):
                purchaseButton(offer, working: nil)
            case .working(let product):
                if let offer = model.paywall.offer {
                    purchaseButton(offer, working: product)
                }
            case .unavailable:
                FootnoteText("paywall.unavailable")
                Button {
                    Task { await model.paywall.load() }
                } label: {
                    actionLabel(Text("common.retry"), working: false)
                }
                .buttonStyle(.glassProminent)
                .disabled(model.isBusy)
                .accessibilityIdentifier(AccessibilityID.Paywall.retryButton)
            case .awaitingApproval:
                FootnoteText("paywall.awaitingApproval")
            case .done:
                Label("paywall.done", systemImage: "checkmark.circle")
                    .font(.headline)
            }
            if model.paywall.phase != .done {
                Button {
                    Task { await model.restore() }
                } label: {
                    actionLabel(Text("paywall.action.restore"), working: model.paywall.phase == .working(nil))
                }
                .buttonStyle(.borderless)
                .disabled(model.isBusy)
                .accessibilityIdentifier(AccessibilityID.Paywall.restoreButton)
                Button {
                    model.notNow()
                } label: {
                    actionLabel(Text("common.notNow"), working: false)
                }
                .buttonStyle(.borderless)
                .disabled(model.isBusy)
                .accessibilityIdentifier(AccessibilityID.Onboarding.notNowButton)
            }
        }
    }

    /// 有试用项：开始免费试用（主按钮，紧贴条款之下）；试用用过：以价格解锁。
    @ViewBuilder
    private func purchaseButton(_ offer: PaywallOffer, working: EntitlementProduct?) -> some View {
        if offer.trial != nil {
            Button {
                Task { await model.startTrial() }
            } label: {
                actionLabel(Text("paywall.action.startTrial"), working: working == .trial)
            }
            .buttonStyle(.glassProminent)
            .disabled(model.isBusy)
            .accessibilityIdentifier(AccessibilityID.Paywall.trialButton)
        } else {
            Button {
                Task { await model.unlock() }
            } label: {
                actionLabel(Text("paywall.action.unlockFor \(offer.unlock.displayPrice)"), working: working == .unlock)
            }
            .buttonStyle(.glassProminent)
            .disabled(model.isBusy)
            .accessibilityIdentifier(AccessibilityID.Paywall.unlockButton)
        }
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

    // MARK: - 失败提示

    /// alert 的开关（关掉即清掉失败，`PaywallModel.isShowingFailure`）。
    private var showsFailure: Binding<Bool> {
        Binding {
            model.paywall.isShowingFailure
        } set: { shown in
            model.paywall.isShowingFailure = shown
        }
    }

    /// alert 的标题（只在有失败时显示）。
    private var failureTitle: LocalizedStringKey {
        model.paywall.failure?.titleKey ?? ""
    }
}
