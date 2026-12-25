import AppPresentation
import Foundation
import Ingestion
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

    // MARK: - The first day (UI plan lane 3)

    /// The probe's answer (nil: it cannot answer yet) and the reading's progress; the early reads started.
    @ObservationIgnored var history: NightHistorySummary?
    @ObservationIgnored var readingProgress: BackfillProgress?
    @ObservationIgnored private(set) var earlyReads = 0

    /// Runs before each answer of the probe: a person who goes to the Health app and back while the model asks.
    @ObservationIgnored var beforeHistory: (() -> Void)?

    func nightHistory() async -> NightHistorySummary? {
        beforeHistory?()
        return history
    }

    func historyReadingProgress() async -> BackfillProgress? {
        readingProgress
    }

    func readHistoryEarly() {
        earlyReads += 1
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
