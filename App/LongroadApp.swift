import AppCore
import SwiftUI
import os

/// app 入口（规格 10.6「打开 app 只有这一屏」）。阶段 6 Task 1 瘦身：这里只在启动完成前注册必须早注册的三样，根视图交给
/// `AppRootView`（组合根的持有、路由、环境注入与生命周期都在那里）。
///
/// 阶段 3 Task 12：`init` 里注册 BGTask（BGTaskScheduler 要求在启动完成前注册；处理器经 `AppEnvironment.shared()` 拿组合根，
/// 后台唤醒时没有 UI 场景也能建）。阶段 4 Task 12：`init` 里同样先装通知中心代理（「有用 / 无关」动作）。阶段 5 C 线：MetricKit 尽早订阅。
/// 深链：组件的 `widgetURL`（`longroad://scene`）由根视图收下（`AppRootView` 的 `onOpenURL`、`OpenedLinks`），场景屏接着走；引导没走完时
/// `OnboardingContent` 只记日志。WHOOP 的 OAuth 回调由 `ASWebAuthenticationSession` 在会话内截获，不经 `onOpenURL` 处理。
///
/// D1 (8 November 2026): the app delegate (`AppDelegate`) executes the HealthKit observer queries at launch, so a background
/// launch for a HealthKit delivery answers it without a UI scene and without a readable Health profile.
@main
struct LongroadApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        // 通知中心代理与「有用 / 无关」类别：要在启动完成前设好，从通知动作冷启动时才收得到回调（阶段 4 Task 12）。
        NotificationResponseAdapter.shared.install()
        // 诊断包（阶段 5 C 线）：MetricKit 要尽早订阅，积压的载荷在订阅之后才交付。UI 测试（DEBUG 的 `-DVUITest`）不订阅：
        // 存档在 App Group 里，UI 测试不碰 App Group（裁定 R-P6-17）。Release 里 `UITestScenario.current` 恒为 nil。
        if UITestScenario.current == nil {
            MetricKitAdapter.shared.start()
            // What the beta builds' drawn-figure widgets wrote until 20 November 2026 (the review's W-13), gone in every build.
            DrawnFigure.clearWidgetBreadcrumbs()
            // What the simulator's check wants to see of the widgets; nothing in any build but the Internal.
            DrawnFigure.followsTheLaunch()
        }
        BackgroundTaskAdapter().register(identifier: AppCoreConstants.Background.taskIdentifier) { grant in
            // The task's time budget runs from the grant (`AppCoreConstants.Background.taskBudget`): a cold launch's build counts.
            do {
                let environment = try await AppEnvironment.shared()
                return await environment.runBackgroundRefresh(grant: grant, spent: Date().timeIntervalSince(grant.startedAt))
            } catch {
                Logger(subsystem: "com.longroad.app", category: "app")
                    .error("后台刷新时组合根启动失败：\(String(describing: error), privacy: .public)")
                return false
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
        }
    }
}
