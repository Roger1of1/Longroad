import Foundation

/// 根路由（阶段 6 第 3.1 节），纯函数：
///
///     启动 ──► launching ──(组合根建好)──► onboardingCompleted ? main : onboarding
///                   └──(App Group 缺失)──► startupFailed
///     main ──(删除全部数据后 onboardingCompleted = false)──► onboarding（同一进程）
///
/// DEBUG 的直达（`DebugLaunchScreen`）在 app 里覆盖它，不经这里。
public enum RootRouteResolver {
    public static func route(environmentReady: Bool, startupFailed: Bool, onboardingCompleted: Bool) -> RootRoute {
        guard environmentReady else { return startupFailed ? .startupFailed : .launching }
        return onboardingCompleted ? .main : .onboarding
    }
}
