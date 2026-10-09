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
        if holdsCompletion {
            await withCheckedContinuation { heldCompletions.append($0) }
        }
        onboardingCompleted = true
    }

    // MARK: - 收尾挂起（阶段 6 Task 5：「收尾进行中再点不再调用」）

    /// 为真时 `completeOnboarding` 记下调用后挂起，直到 `releaseCompletion()`；缺省假（不挂起，行为同前）。
    @ObservationIgnored var holdsCompletion = false
    @ObservationIgnored private var heldCompletions: [CheckedContinuation<Void, Never>] = []

    /// 放行挂起的收尾。
    func releaseCompletion() {
        let held = heldCompletions
        heldCompletions = []
        for continuation in held {
            continuation.resume()
        }
    }
}
