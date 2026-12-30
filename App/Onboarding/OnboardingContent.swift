import AppCore
import AppPresentation
import os
import SwiftUI

/// 引导的本体（`OnboardingScreen` 带着组合根构造它的模型）。判定（每一步的主动作、有没有「以后再说」、夜间数据选哪条路、试用、收尾、页码）
/// 都在 `OnboardingModel`；这里只排版与翻页。
///
/// Field Notebook（D-UI-9；D-UI-10 第 17 条；样稿 first-launch）：每一步是笔记本的一页（`OnboardingPage`：页眉的返回、页名、「Page N」与
/// 走过的刻痕，A8 不带总数；正文；每页同一个位置的页脚）。翻页（样稿 `.leaf` 的 `translateX(104%) → 0`，.46 秒）：往前翻，下一页从右边滑进来、
/// 盖住上一页，离开的那一页当场淡出；往回翻（样稿 `turn(to, -1)`），当前这一页向右滑走、露出底下不动的上一页。离开的那一页不接点击、
/// 读屏不读（翻页途中不会有两个「Continue」）。「减弱动态效果」打开时不动画。每翻一页读屏焦点落在新一页的标题上；每页从顶上看起（新的一页是新的视图）。夜间数据一页换路（WHOOP ↔ Apple Watch）不算翻页。
///
/// 方向按页在完整流程里的序号比（`pageOrdinal`：`OnboardingStep` 的顺序），不按页码——条件步出现与否会让
/// 页码挪位（试用放行后收尾的页码与试用一页相同），序号不会。
///
/// Pages since 23 October 2026 (Roger: onboarding cut to 5–6 pages): the picture (one page, was three) → night data → Apple Health
/// with "About you" under it (was two pages) → duplicate steps (only when WHOOP writes steps) → notifications → trial (until
/// entitled) → the first weeks.
///
/// Where the first run begins on the sample day (`OnboardingModel.startsOnSample`, D-UI-25, 25 December 2026) the first page is no page
/// of the notebook but the scene Home itself on a sample (`FirstScreen`), and "Use my data" turns to the one page before Apple's
/// sheet (`UseMyDataPage`). The picture stays whole until that page covers it.
struct OnboardingContent: View {
    @State private var model: OnboardingModel
    /// 上一次画出来的那一页的序号：新的一页插进来的那一刻还是旧值，用来判断往哪边翻；之后跟上。
    @State private var shownOrdinal: Int
    /// 往回翻的第一拍：先让当前这一页带着「向右滑走」的离场重画一次，下一拍再换页（离开的一页用的是它上一次画时带的过渡）。
    @State private var turningBack = false
    @AccessibilityFocusState private var titleFocused: Bool
    @Environment(AppEnvironment.self) private var environment
    @Environment(SampleDays.self) private var sampleDays
    @Environment(OpenedLinks.self) private var links
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let logger = Logger(subsystem: "com.longroad.app", category: "onboarding")

    init(model: OnboardingModel) {
        _model = State(initialValue: model)
        _shownOrdinal = State(initialValue: Self.ordinal(step: model.step))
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
        // The sample's page is a container of its own, and a container that holds nothing but another is one with it: the name out here is the
        // one that is found (the Mac's round of 29 December 2026 looked for the sample's in vain). So it is the sample's while that page stands.
        .accessibilityIdentifier(standsOnSample ? AccessibilityID.Sample.screen : AccessibilityID.Onboarding.screen)
        // VoiceOver's escape goes back one page. It hangs on this container, after `.accessibilityElement(children: .contain)`,
        // as on `IndexPage` and `MethodsPage`. On the page's plain VStack it reached every element outside the page body,
        // hidden decoration included (Mac close-out of 22 October 2026: unlabeled elements, static texts audited as controls).
        .accessibilityAction(.escape) {
            goBack()
        }
        .onChange(of: pageOrdinal) { _, ordinal in
            shownOrdinal = ordinal
            titleFocused = true
        }
        .onChange(of: turningBack) { _, back in
            guard back else { return }
            // 当前这一页已带着往回翻的离场画过一次：这一拍换页，并复位（新的一页按往前翻的离场画；换不了页也不会卡住）。
            model.back()
            turningBack = false
        }
        .onChange(of: model.paywall.phase) { _, _ in
            model.trialPhaseChanged()
        }
        .onChange(of: links.waiting, initial: true) {
            // 引导没走完时没有场景屏可回：组件深链也只是把 app 带到前台，留在引导这一步；取走它，免得引导走完以后才开出一页。
            guard let link = links.take() else { return }
            logger.notice("引导进行中收到链接（\(String(describing: link), privacy: .public)），留在引导")
        }
    }

    // MARK: - 每一页

    /// The page is the scene Home on the sample day (`FirstScreen`).
    private var standsOnSample: Bool {
        model.startsOnSample && model.step == .tour
    }

    @ViewBuilder
    private var page: some View {
        switch model.step {
        case .tour where model.startsOnSample:
            FirstScreen(
                days: sampleDays, useMyData: { Task { await model.performPrimary() } }, lookAround: { Task { await model.lookAround() } }
            )
        case .health where model.startsOnSample:
            UseMyDataPage(context: context) { await model.performPrimary() }
        case .tour:
            TourPageView(model: model, context: context)
        case .whoop:
            NightDataStep(model: model, context: context)
        case .health, .profile:
            // `.profile` is a section of this page (`OnboardingFlow.page(of:)`); the model never stops on it.
            OnboardingHealthStep(profile: ProfileSettingsModel(settings: environment, health: environment), model: model, context: context)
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
            back: { goBack() }
        )
    }

    // MARK: - 翻页

    /// 往回翻：「减弱动态效果」时直接换页；否则先置 `turningBack`，换页在 `onChange(of: turningBack)` 里。
    private func goBack() {
        guard model.canGoBack, !turningBack else { return }
        if reduceMotion {
            model.back()
        } else {
            turningBack = true
        }
    }

    /// 翻页的动画（样稿 `.46s cubic-bezier(.22,.9,.24,1)`）。
    private static let pageTurn: Animation = .timingCurve(0.22, 0.9, 0.24, 1, duration: pageTurnDuration)
    private static let pageTurnDuration: TimeInterval = 0.46

    private var pageOrdinal: Int {
        Self.ordinal(step: model.step)
    }

    /// 页在完整流程里的序号：`OnboardingStep` 的顺序（价值说明 0……收尾 7；`.profile` 是健康那一页）。
    private static func ordinal(step: OnboardingStep) -> Int {
        OnboardingStep.allCases.firstIndex(of: OnboardingFlow.page(of: step)) ?? 0
    }

    /// 新的一页怎么进来、旧的一页怎么走：往前翻（序号比上一次画的大），新的一页从右边滑进来盖在上面，旧的一页当场淡出；往回翻，上一页
    /// 就在底下不动（`zIndex` 按序号，它更低），当前这一页向右滑走。离开时用的是它上一次画时带的过渡，所以往回翻的离场要在换页的前一拍
    /// 画上（`turningBack`）。离开的一页一律不接点击、读屏不读。
    ///
    /// The sample day's painted picture does not fade when the page after it comes: gone at once, it would leave a blank screen under a
    /// page still sliding in. It stays whole until it is covered, and only then goes.
    private var pageTransition: AnyTransition {
        let insertion: AnyTransition = pageOrdinal >= shownOrdinal ? .move(edge: .trailing) : .identity
        let removal: AnyTransition
        if turningBack {
            removal = AnyTransition.move(edge: .trailing).combined(with: Self.leaving(fades: false))
        } else if standsOnSample {
            let covered: Animation = Animation.linear(duration: 0.01).delay(Self.pageTurnDuration)
            removal = AnyTransition.opacity.animation(covered).combined(with: Self.leaving(fades: false))
        } else {
            removal = Self.leaving(fades: true)
        }
        return .asymmetric(insertion: insertion, removal: removal)
    }

    private static func leaving(fades: Bool) -> AnyTransition {
        .modifier(active: LeavingPage(isLeaving: true, fades: fades), identity: LeavingPage(isLeaving: false, fades: fades))
    }
}

/// The first screen of a fresh install: the scene Home on the sample day. A touch on its road, sky or person opens that reading's page
/// over it, as on Home, and closing the page leads back here (D-UI-29, 25 December 2026).
private struct FirstScreen: View {
    let days: SampleDays
    let useMyData: () -> Void
    let lookAround: () -> Void

    @State private var detail: HomeDetailRoute?

    var body: some View {
        SampleHomeScreen(place: .firstLaunch, days: days, actions: actions)
            .modifier(HomePictureCover(hidesPicture: detail != nil))
            .modifier(SampleSheets(session: days.shown?.session, detail: $detail, showsDetails: .constant(false), onDismiss: {}))
    }

    private var actions: SampleHomeScreen.Actions {
        SampleHomeScreen.Actions(
            useMyData: useMyData, lookAround: lookAround, openDetail: { page in detail = HomeDetailRoute(page: page) }
        )
    }
}

/// 离开的那一页：不接点击、读屏不读；往前翻时当场淡出（`fades`），往回翻时不淡、整页滑走。
///
/// The page at rest gets no `accessibilityHidden` at all. `.accessibilityHidden(false)` on the whole page, as this modifier
/// applied at rest before, is not neutral: it overrode the hidden decoration inside the page (the paper, the footer's paper,
/// the empty back-button slot on the first page), and the audit reported exactly those three as elements without a description
/// on every onboarding page (Mac close-outs of 22 and 23 October 2026; the settings and methods pages, which share the paper
/// and the container but not this modifier, pass). For the length of a turn the leaving page is one element with nothing to
/// read (`.ignore`): its texts are out of VoiceOver's reach, and focus goes to the new page's title (`titleFocused`). At rest
/// the page is a plain container (`.contain`), which changes nothing for the elements inside it.
private struct LeavingPage: ViewModifier {
    let isLeaving: Bool
    let fades: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isLeaving && fades ? 0 : 1)
            .allowsHitTesting(!isLeaving)
            .accessibilityElement(children: isLeaving ? .ignore : .contain)
    }
}
