import AppCore
import AppPresentation
import SceneRendering
import SwiftUI
import os

/// 根视图（阶段 6 第 3.1 节）：`@State` 持有组合根，按 `RootRouteResolver` 在启动中 / 启动失败 / 引导 / 场景之间切换，
/// 向下注入组合根（`.environment(environment)`，屏幕以 `@Environment(AppEnvironment.self)` 取端口）、场景旁白的语言
///（`\.copyLanguage`）与视图字的语言环境（`\.locale`，裁定 R-P6-3：语言取 `AppLanguage`、地区取设备地区——SwiftUI 按它查
/// String Catalog，与后端句子同一种语言）。DEBUG 构建的 `-DVScreen` 直达（`DebugLaunchScreen`，Release 恒为 nil）覆盖在路由之上。
///
/// 强调色与底色（Field Notebook，D-UI-9「钢笔蓝只标能点的、或 app 替你标的」；计划 2026-10-10 第 1b、6 步）：根上 `.tint` 钢笔蓝
///（`NotebookColor.pen`，浅、深两档；同一个令牌也生成了 app 的 `AccentColor`，系统弹出的提示框跟它）。原来的 `.sceneTint()`
///（画面的墨线色）只留给组件与 Live Activity。根自己画的两页（启动中、启动失败）也垫笔记本的纸（`.notebookPage`），
/// 字用 Notebook 的字样（阶段 6 的 `ChromeColors` / `ChromeMetrics` 第 6 步删掉）。
///
/// 生命周期（阶段 3 Task 12 起不变）：组合根只建一次；容器建不起来（App Group 缺失）显示原因而不是崩溃。建好后立刻走一次触发 2；
/// `scenePhase` 的每次变化记进前台标志，回到 `.active` 走触发 2（`AppEnvironment.appBecameActive`，引导走完之前不做）。
struct AppRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var environment: AppEnvironment?
    /// 组合根建不起来的原因（诊断信息，原样显示在启动失败页上）。
    @State private var startupFailure: String?
    /// The scene Home's sample day, one for the first run and Home after it: the picture and its walk go on from the one to the other
    /// (`SampleDays`). Empty until one of them asks.
    @State private var sampleDays = SampleDays()
    /// The link the app was opened with, until Home or the first run takes it: neither is there yet when a link starts the app.
    @State private var links = OpenedLinks()
    private let logger = Logger(subsystem: "com.longroad.app", category: "app")

    var body: some View {
        content
            #if DEBUG
            // `-DVLayoutWidth 320`: Home laid out as Display Zoom lays it out; with `-DVLayoutHeight 667` also as the smallest
            // phone (375 x 667) lays it out (DEBUG only; the UI tests and the screenshot tour).
            .modifier(DebugLayoutWidth(width: DebugLaunchScreen.layoutWidth, height: DebugLaunchScreen.layoutHeight))
            .overlay(alignment: .topLeading) {
                if DebugLaunchScreen.marksRequests { UITestRequestMark() }
            }
            #endif
            .environment(environment)
            .environment(sampleDays)
            .environment(links)
            .environment(\.copyLanguage, AppLanguage.current)
            // 只换语言、保留本人在系统里设的格式偏好（24 小时制等；阶段 6 收口跟进）。
            .environment(\.locale, AppLanguage.current.displayLocale(preservingPreferencesOf: .current))
            // Low Power Mode and heat slow the figure down (`SceneEnergy`).
            .observesSceneEnergy()
            .tint(NotebookColor.pen.color)
            .preferredColorScheme(DebugLaunchScreen.colorScheme)
            // 删除全部数据没做完（`AppEnvironment.erasureIncomplete`）：路由已回到引导，弹一次说明，免得本人以为删干净了。
            .alert("root.erasureIncomplete.title", isPresented: erasureIncomplete) {
                Button("common.ok") { environment?.acknowledgeErasureIncomplete() }
            } message: {
                Text("root.erasureIncomplete.message")
            }
            .onOpenURL { url in
                opened(url)
            }
            .task {
                await start()
            }
            .onChange(of: scenePhase) { _, phase in
                environment?.foreground.set(phase == .active)
                guard phase == .active, let environment else { return }
                Task { await environment.appBecameActive() }
            }
    }

    private var erasureIncomplete: Binding<Bool> {
        Binding {
            environment?.erasureIncomplete ?? false
        } set: { presented in
            if !presented { environment?.acknowledgeErasureIncomplete() }
        }
    }

    /// The one place that hears the app's links (`OpenedLinks`): the widget's, for whichever screen stands or comes first. WHOOP's callback is
    /// taken by `ASWebAuthenticationSession` inside its session (`AppLink`).
    private func opened(_ url: URL) {
        switch links.opened(url) {
        case .scene, .answer:
            break
        case .whoopCallback:
            // 不记 URL：里面带授权码。
            logger.notice("WHOOP 回调经 onOpenURL 到达（应由授权会话截获），忽略")
        case .unknown:
            logger.notice("未知链接，忽略：scheme=\(url.scheme ?? "", privacy: .public) host=\(url.host() ?? "", privacy: .public)")
        }
    }

    private var route: RootRoute {
        RootRouteResolver.route(
            environmentReady: environment != nil,
            startupFailed: startupFailure != nil,
            onboardingCompleted: environment?.onboardingCompleted ?? false
        )
    }

    @ViewBuilder
    private var content: some View {
        switch route {
        case .launching:
            ProgressView()
                .accessibilityIdentifier(AccessibilityID.Root.launching)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
        case .startupFailed:
            startupFailed
        case .onboarding, .main:
            if let environment {
                screen(for: route, environment: environment)
            }
        }
    }

    /// 引导或场景；DEBUG 的 `-DVScreen` 直达覆盖路由（`onboarding` 强制走引导，其余跳过引导、不写任何偏好）。付费墙直达它本身；
    /// 锁定首页、落点卡片（场景屏把样例落点放进落点端口，走真路径画在页眉下面）、走动段的分段自评、Home with Notes open 与详情页由首页自己据
    /// `DebugLaunchScreen.current` 画或弹出；设置的子页经首页弹出设置（设置页据 `DebugLaunchScreen.current` 推到子页）；实验一节在方法页。
    /// The audit lab (`auditLab`) is its own DEBUG screen, `AuditLabScreen`. The purchase-free build has no paywall: `paywall` lands on
    /// the scene.
    @ViewBuilder
    private func screen(for route: RootRoute, environment: AppEnvironment) -> some View {
        switch DebugLaunchScreen.current {
        case .onboarding:
            OnboardingScreen()
        case .methods, .experiment, .methodsScorecard:
            NavigationStack { MethodsScreen() }
        #if DEBUG
        case .debug:
            NavigationStack { DebugScreen(environment: environment) }
        case .auditLab:
            AuditLabScreen()
        #endif
        case .paywall where environment.purchasesAvailable:
            PaywallSheet(entryPoint: .settings)
        case .scene, .settings, .focus, .sessionEnd, .hardwareChanges, .alertLayers, .diagnostics, .purchase, .checkIn, .locked,
             .landing, .segmentRating, .exerciseSession, .homeMore, .detailSlope, .detailWeather, .detailBodyAge, .detailRoad, .dataPage, .deleteAll,
             .whoopPage, .appleHealth, .profile, .walkRhythm, .privacyPolicy, .paywall, .example, .exampleRain, .notebook, .notebookWeek,
             .howItWorks, .firstRunNeeds:
            SceneScreen()
        default:
            if route == .main {
                SceneScreen()
            } else {
                OnboardingScreen()
            }
        }
    }

    /// 一句话 + 诊断信息，不崩（第 3.1 节）；「重试」再建一次组合根（`shared()` 不缓存失败）。笔记本的一页：标题字样、诊断照原样印成
    /// 次要的小字（可选中拷走）、「重试」是钢笔链接；正文列从页边线后开始，整页可滚（诊断可能很长，大字号下也读得完）。
    private var startupFailed: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("root.startupFailed")
                    .notebookText(.sectionTitle)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: startupFailure ?? "")
                    .notebookText(.fine)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                Button("common.retry") {
                    startupFailure = nil
                    Task { await start() }
                }
                .buttonStyle(.notebookLink(.regular))
                .accessibilityIdentifier(AccessibilityID.Root.startupRetry)
            }
            .padding(.leading, NotebookMetrics.textLeading)
            .padding(.trailing, NotebookMetrics.trailingGutter)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .notebookPage()
        .accessibilityIdentifier(AccessibilityID.Root.startupFailed)
    }

    private func start() async {
        guard environment == nil, startupFailure == nil else { return }
        #if DEBUG
        // `-DVLink`: the link that starts the app, there before the composition root is.
        if let link = DebugLaunchScreen.link { opened(link) }
        #endif
        do {
            let built = try await AppEnvironment.shared()
            #if DEBUG
            // UI 测试（`-DVUITest`）：第一次画场景之前把夹具写进临时库。
            await built.seedUITestFixturesIfNeeded()
            #endif
            // The first run, and Home for someone who only looks around, open on the sample day: painted from its first frame.
            if SceneHome.isChosen, !built.onboardingCompleted || !built.admitsHealth {
                await sampleDays.loadFirst()
            }
            // The coast behind Home's first picture, decoded beside what is left to do.
            if SceneHome.isChosen { await HomeCoast.decodeAhead(built, sample: sampleDays.shown?.session) }
            environment = built
            await built.refreshWhoopState()
            await built.appBecameActive()
        } catch {
            logger.error("组合根启动失败：\(String(describing: error), privacy: .public)")
            startupFailure = String(describing: error)
        }
    }
}
