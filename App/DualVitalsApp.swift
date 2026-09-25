import AppCore
import SceneRendering
import SwiftUI
import os

/// app 入口（规格 10.6「打开 app 只有这一屏」）：组合根建好后，首启引导没走完先走引导（规格 10.7），否则满屏场景。
///
/// 阶段 3 Task 12：`init` 里注册 BGTask（BGTaskScheduler 要求在启动完成前注册；处理器经 `AppEnvironment.shared()` 拿组合根，
/// 后台唤醒时没有 UI 场景也能建）；`scenePhase == .active` 走触发 2（`AppEnvironment.appBecameActive`，引导走完之前不做）。
/// 阶段 4 Task 12：`init` 里同样先装通知中心代理（「有用 / 无关」动作）；`scenePhase` 的每次变化记进前台标志（通知的横幅通道）。
/// 深链：组件的唯一 `widgetURL`（`dualvitals://scene`）落在场景屏（`SceneScreen.onOpenURL`，按 `AppLink` 分类：回到场景屏并收起
/// 设置 / 方法页；未知链接记日志忽略）；引导没走完时 `OnboardingScreen` 只记日志。WHOOP 的 OAuth 回调由
/// `ASWebAuthenticationSession` 在会话内截获，不经 `onOpenURL` 处理。
@main
struct DualVitalsApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var environment: AppEnvironment?
    @State private var startupFailure: String?
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "app")

    init() {
        // 通知中心代理与「有用 / 无关」类别：要在启动完成前设好，从通知动作冷启动时才收得到回调（阶段 4 Task 12）。
        NotificationResponseAdapter.shared.install()
        // 诊断包（阶段 5 C 线）：MetricKit 要尽早订阅，积压的载荷在订阅之后才交付。
        MetricKitAdapter.shared.start()
        BackgroundTaskAdapter().register(identifier: AppCoreConstants.Background.taskIdentifier) {
            do {
                return try await AppEnvironment.shared().runBackgroundRefresh()
            } catch {
                Logger(subsystem: "com.thinkspace.dualvitals", category: "app")
                    .error("后台刷新时组合根启动失败：\(String(describing: error), privacy: .public)")
                return false
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let environment {
                    root(environment)
                } else if let startupFailure {
                    Text(startupFailure)
                        .padding()
                } else {
                    ProgressView()
                }
            }
            .sceneTint()
            // 场景旁白的语言（阶段 5 copy-en）：`SceneView` 从环境取。
            .environment(\.copyLanguage, AppLanguage.current)
            .task {
                await start()
            }
            .onChange(of: scenePhase) { _, phase in
                environment?.foreground.set(phase == .active)
                guard phase == .active, let environment else { return }
                Task { await environment.appBecameActive() }
            }
        }
    }

    /// 首启引导没走完先走引导，否则满屏场景。DEBUG 构建的 `-DVScreen` 启动参数可直达某一屏（`DebugLaunchScreen`，Release 恒为 nil）。
    @ViewBuilder
    private func root(_ environment: AppEnvironment) -> some View {
        switch DebugLaunchScreen.current {
        case .onboarding:
            OnboardingScreen(environment: environment)
        case .methods:
            NavigationStack { MethodsScreen() }
        #if DEBUG
        case .debug:
            NavigationStack { DebugScreen(environment: environment) }
        #endif
        case .scene, .settings, .focus, .sessionEnd:
            SceneScreen(environment: environment)
        default:
            if environment.preferences.onboardingCompleted {
                SceneScreen(environment: environment)
            } else {
                OnboardingScreen(environment: environment)
            }
        }
    }

    /// 组合根只建一次；容器建不起来（App Group 缺失）显示原因而不是崩溃。建好后立刻走一次触发 2（首屏即时：
    /// 补齐依赖 HealthKit 的一半、结算与刷新；首启引导没走完时它什么都不做，授权由引导按顺序请求）。
    private func start() async {
        guard environment == nil, startupFailure == nil else { return }
        do {
            let built = try AppEnvironment.shared()
            environment = built
            await built.refreshWhoopState()
            await built.appBecameActive()
        } catch {
            logger.error("组合根启动失败：\(String(describing: error), privacy: .public)")
            startupFailure = "启动失败：\(String(describing: error))"
        }
    }
}
