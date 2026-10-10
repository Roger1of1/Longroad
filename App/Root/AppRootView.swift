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
/// 强调色（Field Notebook，D-UI-9「钢笔蓝只标能点的、或 app 替你标的」；计划 2026-10-10 第 1b 步）：根上 `.tint` 钢笔蓝
///（`NotebookColor.pen`，浅、深两档；同一个令牌也生成了 app 的 `AccentColor`，系统弹出的提示框跟它）。原来的 `.sceneTint()`
///（画面的墨线色）只留给组件与 Live Activity；旧屏在换成 Notebook 之前也是钢笔蓝（纸上 7.8:1、深色 7.4:1，白底与黑底上同样够）。
///
/// 生命周期（阶段 3 Task 12 起不变）：组合根只建一次；容器建不起来（App Group 缺失）显示原因而不是崩溃。建好后立刻走一次触发 2；
/// `scenePhase` 的每次变化记进前台标志，回到 `.active` 走触发 2（`AppEnvironment.appBecameActive`，引导走完之前不做）。
struct AppRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var environment: AppEnvironment?
    /// 组合根建不起来的原因（诊断信息，原样显示在启动失败页上）。
    @State private var startupFailure: String?
    private let logger = Logger(subsystem: "com.longroad.app", category: "app")

    var body: some View {
        content
            .environment(environment)
            .environment(\.copyLanguage, AppLanguage.current)
            // 只换语言、保留本人在系统里设的格式偏好（24 小时制等；阶段 6 收口跟进）。
            .environment(\.locale, AppLanguage.current.displayLocale(preservingPreferencesOf: .current))
            .tint(NotebookColor.pen.color)
            .preferredColorScheme(DebugLaunchScreen.colorScheme)
            // 删除全部数据没做完（`AppEnvironment.erasureIncomplete`）：路由已回到引导，弹一次说明，免得本人以为删干净了。
            .alert("root.erasureIncomplete.title", isPresented: erasureIncomplete) {
                Button("common.ok") { environment?.acknowledgeErasureIncomplete() }
            } message: {
                Text("root.erasureIncomplete.message")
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
        case .startupFailed:
            startupFailed
        case .onboarding, .main:
            if let environment {
                screen(for: route, environment: environment)
            }
        }
    }

    /// 引导或场景；DEBUG 的 `-DVScreen` 直达覆盖路由（`onboarding` 强制走引导，其余跳过引导、不写任何偏好）。付费墙、锁定叠层、落点卡片
    /// 与分段自评条直达它们本身（叠层叠在场景上）；设置的子页经场景屏弹出设置（设置页据 `DebugLaunchScreen.current` 推到子页）；
    /// 实验一节在方法页。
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
        #endif
        case .paywall:
            PaywallSheet(entryPoint: .settings)
        case .locked:
            SceneScreen()
                .overlay { LockedOverlay(reason: .trialEnded, onUnlock: {}, onRestore: {}) }
        case .landing:
            SceneScreen()
                .overlay(alignment: .top) {
                    NotificationLandingCard(landing: DebugLaunchScreen.sampleLanding, onFeedback: { _ in }, onDismiss: {})
                }
        case .segmentRating:
            SceneScreen()
                .overlay(alignment: .bottom) { SegmentRatingStrip(onRate: { _ in }) }
        case .scene, .settings, .focus, .sessionEnd, .hardwareChanges, .alertLayers, .diagnostics, .purchase, .checkIn, .dataPage, .deleteAll,
             .whoopPage, .appleHealth, .profile, .walkRhythm, .privacyPolicy:
            SceneScreen()
        default:
            if route == .main {
                SceneScreen()
            } else {
                OnboardingScreen()
            }
        }
    }

    /// 一句话 + 诊断信息，不崩（第 3.1 节）；「重试」再建一次组合根（`shared()` 不缓存失败）。
    private var startupFailed: some View {
        VStack(alignment: .leading, spacing: ChromeMetrics.itemSpacing) {
            Text("root.startupFailed")
                .font(.headline)
            Text(verbatim: startupFailure ?? "")
                .font(.footnote.monospaced())
                .foregroundStyle(ChromeColors.secondaryText)
                .textSelection(.enabled)
            Button("common.retry") {
                startupFailure = nil
                Task { await start() }
            }
            .accessibilityIdentifier(AccessibilityID.Root.startupRetry)
        }
        .padding(ChromeMetrics.screenPadding)
        .accessibilityIdentifier(AccessibilityID.Root.startupFailed)
    }

    private func start() async {
        guard environment == nil, startupFailure == nil else { return }
        do {
            let built = try AppEnvironment.shared()
            #if DEBUG
            // UI 测试（`-DVUITest`）：第一次画场景之前把夹具写进临时库。
            await built.seedUITestFixturesIfNeeded()
            #endif
            environment = built
            await built.refreshWhoopState()
            await built.appBecameActive()
        } catch {
            logger.error("组合根启动失败：\(String(describing: error), privacy: .public)")
            startupFailure = String(describing: error)
        }
    }
}
