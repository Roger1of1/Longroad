import Foundation

/// 首启引导的完成标志（根路由据它在引导与场景之间切换；删除全部数据后同一进程翻回 false，R-P5-B11）。
@MainActor
public protocol OnboardingPort: AnyObject {
    var onboardingCompleted: Bool { get }
    func completeOnboarding() async
}
