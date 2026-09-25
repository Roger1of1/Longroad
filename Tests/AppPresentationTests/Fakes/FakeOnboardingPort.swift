import AppPresentation
import Foundation
import Observation

/// 假引导端口：完成标志可改；`completeOnboarding` 置真并记一次。
@Observable @MainActor
final class FakeOnboardingPort: OnboardingPort {
    var onboardingCompleted = false
    private(set) var calls: [String] = []

    func completeOnboarding() async {
        calls.append("completeOnboarding")
        onboardingCompleted = true
    }
}
