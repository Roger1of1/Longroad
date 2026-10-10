import AppCore
import AppPresentation
import os
import SwiftUI

/// 引导的本体（`OnboardingScreen` 带着组合根构造它的模型）。判定（每一步的主动作、有没有「以后再说」、夜间数据选哪条路、试用、收尾、页码）
/// 都在 `OnboardingModel`；这里只排版与翻页。
///
/// Field Notebook（D-UI-9；D-UI-10 第 17 条；样稿 first-launch）：每一步是笔记本的一页（`OnboardingPage`：页眉的返回、页名、「page N」与
/// 走过的刻痕，A8 不带总数；正文；每页同一个位置的页脚）。翻页（样稿 `.leaf` 的 `translateX(104%) → 0`，.46 秒）：往前翻，下一页从右边滑进来、
/// 盖住上一页；往回翻，上一页从左边滑回来。离开的那一页当场淡出、不接点击、读屏不读（翻页途中不会有两个「Continue」）。「减弱动态效果」打开时
/// 不动画。每翻一页读屏焦点落在新一页的标题上；每页从顶上看起（新的一页是新的视图）。夜间数据一页换路（WHOOP ↔ Apple Watch）不算翻页。
///
/// 方向按页在完整流程里的序号比（`pageOrdinal`：价值说明三页 0–2，之后按 `OnboardingStep` 的顺序），不按页码——条件步出现与否会让
/// 页码挪位（试用放行后收尾的页码与试用一页相同），序号不会。
struct OnboardingContent: View {
    @State private var model: OnboardingModel
    /// 上一次画出来的那一页的序号：新的一页插进来的那一刻还是旧值，用来判断往哪边翻；之后跟上。
    @State private var shownOrdinal: Int
    @AccessibilityFocusState private var titleFocused: Bool
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let logger = Logger(subsystem: "com.longroad.app", category: "onboarding")

    init(model: OnboardingModel) {
        _model = State(initialValue: model)
        _shownOrdinal = State(initialValue: Self.ordinal(step: model.step, tourPage: model.tourPage))
    }

    var body: some View {
        ZStack {
            page
                .id(pageOrdinal)
                .transition(pageTransition)
                .zIndex(Double(pageOrdinal))
        }
        .animation(reduceMotion ? nil : Self.pageTurn, value: pageOrdinal)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Onboarding.screen)
        .onChange(of: pageOrdinal) { _, ordinal in
            shownOrdinal = ordinal
            titleFocused = true
        }
        .onChange(of: model.paywall.phase) { _, _ in
            model.trialPhaseChanged()
        }
        .onOpenURL { url in
            // 引导没走完时没有场景屏可回：组件深链也只是把 app 带到前台，留在引导这一步。WHOOP 回调由授权会话截获，不在这里处理。
            logger.notice("引导进行中收到链接（\(String(describing: AppLink.parse(url)), privacy: .public)），留在引导")
        }
    }

    // MARK: - 每一页

    @ViewBuilder
    private var page: some View {
        switch model.step {
        case .tour:
            TourPageView(model: model, context: context)
        case .whoop:
            NightDataStep(model: model, context: context)
        case .health:
            OnboardingHealthStep(model: model, context: context)
        case .profile:
            OnboardingProfileStep(profile: ProfileSettingsModel(settings: environment, health: environment), model: model, context: context)
        case .whoopWrites:
            WhoopWritesStep(model: model, context: context)
        case .notifications:
            NotificationsStep(model: model, context: context)
        case .trial:
            TrialStep(model: model, context: context)
        case .finale:
            FinaleStep(model: model, context: context)
        }
    }

    private var context: OnboardingPageContext {
        OnboardingPageContext(
            pageNumber: model.pageNumber,
            canGoBack: model.canGoBack,
            isBusy: model.isBusy,
            titleFocus: $titleFocused,
            back: { model.back() }
        )
    }

    // MARK: - 翻页

    /// 翻页的动画（样稿 `.46s cubic-bezier(.22,.9,.24,1)`）。
    private static let pageTurn: Animation = .timingCurve(0.22, 0.9, 0.24, 1, duration: 0.46)

    private var pageOrdinal: Int {
        Self.ordinal(step: model.step, tourPage: model.tourPage)
    }

    /// 页在完整流程里的序号：价值说明三页 0–2，之后是 `OnboardingStep` 的顺序（夜间数据 3……收尾 9）。
    private static func ordinal(step: OnboardingStep, tourPage: TourPage) -> Int {
        if step == .tour {
            return tourPage.rawValue
        }
        let index: Int = OnboardingStep.allCases.firstIndex(of: step) ?? 0
        return TourPage.allCases.count - 1 + index
    }

    /// 新的一页怎么进来：序号比上一次画的大是往前翻（从右边滑进来，盖在上面），小是往回翻（从左边滑回来）。离开的一页一律当场淡出、
    /// 不接点击、读屏不读（离开时用的是它上一次画时带的过渡，所以与方向无关）。
    private var pageTransition: AnyTransition {
        let insertion: AnyTransition = .move(edge: pageOrdinal >= shownOrdinal ? .trailing : .leading)
        let removal: AnyTransition = .modifier(active: LeavingPage(isLeaving: true), identity: LeavingPage(isLeaving: false))
        return .asymmetric(insertion: insertion, removal: removal)
    }
}

/// 离开的那一页：淡出、不接点击、读屏不读。
private struct LeavingPage: ViewModifier {
    let isLeaving: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isLeaving ? 0 : 1)
            .allowsHitTesting(!isLeaving)
            .accessibilityHidden(isLeaving)
    }
}
