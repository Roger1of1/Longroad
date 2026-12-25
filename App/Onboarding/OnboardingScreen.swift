import AppCore
import AppPresentation
import SwiftUI

/// 首次启动的引导（阶段 6 第 3.2 节八步、裁定 R-P6-20；附录 C R-P6-34、R-P6-36）：价值说明（one page）→ 夜间数据从哪来（WHOOP 或 Apple Watch）
/// → Apple 健康与档案、地区（one page since 23 October 2026）→（WHOOP 往健康写步数时）关掉重复的步数 → 通知 →（没放行时）免费试用
/// → 冷启动时间线与免责。
/// 「以后再说」之后都能在设置里补做；没试用的人进场景看到锁定叠层（R-P5-B3：锁定不挡授权与连接）。
/// The builds that draw the scene Home begin on the sample day instead, and ask one question (D-UI-25; `OnboardingFlow`, `startsOnSample`).
///
/// 无参（`AppRootView` 调它）：从环境取组合根，构造模型（`OnboardingModel`）交给本体 `OnboardingContent`——模型要在
/// 构造时带着组合根，与 `PaywallSheet` / `PaywallContent` 同一写法。DEBUG 的 `-DVStep <步>` 从某一步开始（`DebugLaunchScreen.onboardingStep`）。
struct OnboardingScreen: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        OnboardingContent(
            model: OnboardingModel(
                onboarding: environment,
                whoop: environment,
                health: environment,
                notifications: environment,
                entitlements: environment,
                settings: environment,
                whoopAvailable: environment.whoopAvailable,
                purchasesAvailable: environment.purchasesAvailable,
                startsOnSample: SceneHome.isChosen,
                start: DebugLaunchScreen.onboardingStep,
                now: { AppClock.now() }
            )
        )
    }
}
