import AppPresentation
import Testing

/// 根路由（阶段 6 第 3.1 节）：纯函数，表驱动。
@Suite("根路由")
struct RootRouteTests {

    @Test("组合根未建 → launching；建失败 → startupFailed；引导未完成 → onboarding；完成 → main")
    func routes() {
        #expect(RootRouteResolver.route(environmentReady: false, startupFailed: false, onboardingCompleted: false) == .launching)
        #expect(RootRouteResolver.route(environmentReady: false, startupFailed: false, onboardingCompleted: true) == .launching)
        #expect(RootRouteResolver.route(environmentReady: false, startupFailed: true, onboardingCompleted: false) == .startupFailed)
        #expect(RootRouteResolver.route(environmentReady: true, startupFailed: false, onboardingCompleted: false) == .onboarding)
        #expect(RootRouteResolver.route(environmentReady: true, startupFailed: false, onboardingCompleted: true) == .main)
    }

    @Test("同一进程里 onboardingCompleted 翻回 false（删除全部数据后）→ onboarding")
    @MainActor
    func erasureReturnsToOnboarding() async {
        let port = FakeOnboardingPort()
        await port.completeOnboarding()
        #expect(RootRouteResolver.route(environmentReady: true, startupFailed: false, onboardingCompleted: port.onboardingCompleted) == .main)
        // 删除全部数据：偏好清空、内存副本重读（`resetAfterErasure`），组合根还是同一个。
        port.onboardingCompleted = false
        #expect(RootRouteResolver.route(environmentReady: true, startupFailed: false, onboardingCompleted: port.onboardingCompleted) == .onboarding)
    }
}
