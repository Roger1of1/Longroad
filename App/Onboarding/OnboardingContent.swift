import AppCore
import AppPresentation
import os
import SwiftUI
import VitalsCore

/// 引导的本体（`OnboardingScreen` 带着组合根构造它的模型）。判定（每一步的主动作、有没有「以后再说」、夜间数据选哪条路、试用、收尾）
/// 都在 `OnboardingModel`；这里只排版。
///
/// 版式：顶部进度点 → 本步的内容（滚动，不设字号上限）→ 底部操作栏（`safeAreaInset` + `.bar` 背景；`safeAreaBar` 没用，见计划第 1 节）。
/// 操作栏放 Continue / Allow Notifications / Get Started 与次按钮（Use Apple Watch Instead、Not Now）；连接 WHOOP、Allow Access 的按钮
/// 在内容里（`WhoopConnectView`、`HealthAccessView` 引导与设置共用，自带按钮）。试用一步不用操作栏：条款与试用按钮在同一条滚动流里
/// 紧挨着、条款在上（与付费墙同一理由：大字号时栏会盖住条款而按钮仍可点，指南 3.1.1）。左上「上一步」。
struct OnboardingContent: View {
    @State private var model: OnboardingModel
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let logger = Logger(subsystem: "com.longroad.app", category: "onboarding")

    init(model: OnboardingModel) {
        _model = State(initialValue: model)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
                    OnboardingProgressDots(steps: model.steps, current: model.step)
                    stepContent
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier(AccessibilityID.Onboarding.step(model.step.rawValue))
                }
                .padding(ChromeMetrics.screenPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.Onboarding.screen)
            }
            // 每一步从顶上看起（上一步滚到底的位置不带过来）。
            .id(model.step)
            .safeAreaInset(edge: .bottom) {
                actionBar
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if model.canGoBack {
                        Button("onboarding.back") {
                            model.back()
                        }
                        .accessibilityIdentifier(AccessibilityID.Onboarding.backButton)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .animation(reduceMotion ? nil : .default, value: model.step)
            .animation(reduceMotion ? nil : .default, value: model.tourPage)
        }
        .onChange(of: model.paywall.phase) { _, _ in
            model.trialPhaseChanged()
        }
        .onOpenURL { url in
            // 引导没走完时没有场景屏可回：组件深链也只是把 app 带到前台，留在引导这一步。WHOOP 回调由授权会话截获，不在这里处理。
            logger.notice("引导进行中收到链接（\(String(describing: AppLink.parse(url)), privacy: .public)），留在引导")
        }
    }

    // MARK: - 每一步

    @ViewBuilder
    private var stepContent: some View {
        switch model.step {
        case .tour:
            TourPageView(page: model.tourPage)
        case .whoop:
            NightDataStep(model: model)
        case .health:
            VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
                OnboardingHeader(title: "onboarding.health.title", lead: "onboarding.health.lead")
                HealthAccessView(model: model.healthAccess)
                FootnoteText("onboarding.laterInSettings")
            }
        case .profile:
            OnboardingProfileStep(model: ProfileSettingsModel(settings: environment, health: environment))
        case .whoopWrites:
            VStack(alignment: .leading, spacing: ChromeMetrics.sectionSpacing) {
                OnboardingHeader(title: "onboarding.whoopWrites.title")
                WhoopStepWriteNotice()
            }
        case .notifications:
            NotificationsStep()
        case .trial:
            TrialStep(model: model)
        case .finale:
            FinaleStep()
        }
    }

    // MARK: - 底部操作栏

    /// 试用一步没有操作栏（按钮在条款之下）；其余每一步至少有一个按钮。
    @ViewBuilder
    private var actionBar: some View {
        if model.step != .trial {
            VStack(spacing: ChromeMetrics.itemSpacing) {
                if let title = primaryTitle {
                    Button {
                        Task { await model.performPrimary() }
                    } label: {
                        actionLabel(Text(title), working: model.isRequestingNotifications || model.isFinishing)
                    }
                    .buttonStyle(.glassProminent)
                    .accessibilityIdentifier(AccessibilityID.Onboarding.primaryButton)
                }
                secondaryButton
            }
            .disabled(model.isBusy)
            .padding(ChromeMetrics.screenPadding)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
    }

    /// 栏里主按钮的字；nil = 本步的主动作在内容里（连接 WHOOP、Allow Access、开始试用 / 解锁）。
    private var primaryTitle: LocalizedStringKey? {
        switch model.primaryAction {
        case .next, .continueWithWhoop, .continueWithAppleWatch:
            return "common.continue"
        case .allowNotifications:
            return "onboarding.notifications.allow"
        case .finish:
            return "onboarding.finale.getStarted"
        case .connect, .allowHealth, .startTrial, .unlock:
            return nil
        }
    }

    /// 次按钮：夜间数据一步是换路（没有「以后再说」，R-P6-34）；其余有「以后再说」的步才有。
    @ViewBuilder
    private var secondaryButton: some View {
        if model.step == .whoop {
            switch model.nightPath {
            case .whoop:
                Button {
                    model.chooseAppleWatch()
                } label: {
                    actionLabel(Text("onboarding.night.useAppleWatch"), working: false)
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier(AccessibilityID.Onboarding.useAppleWatchButton)
            case .appleWatch:
                Button {
                    model.chooseWhoop()
                } label: {
                    actionLabel(Text("onboarding.night.useWhoop"), working: false)
                }
                .buttonStyle(.glass)
                .accessibilityIdentifier(AccessibilityID.Onboarding.useWhoopButton)
            }
        } else if model.offersNotNow {
            Button {
                model.notNow()
            } label: {
                actionLabel(Text("common.notNow"), working: false)
            }
            .buttonStyle(.borderless)
            .accessibilityIdentifier(AccessibilityID.Onboarding.notNowButton)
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
}
