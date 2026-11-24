import AppCore
import AppPresentation
import Foundation
import Ingestion

/// 阶段 6 第 7.1 节：组合根遵守 `OnboardingPort`（`completeOnboarding` 在 `AppEnvironment.swift`）。
extension AppEnvironment: OnboardingPort {

    /// 根路由据它在引导与场景之间切换；删除全部数据后偏好重读，同一进程翻回 false（R-P5-B11）。
    var onboardingCompleted: Bool {
        preferences.onboardingCompleted
    }

    /// The last page's probe (AppEnvironment+FirstDay.swift).
    func nightHistory() async -> NightHistorySummary? {
        await probeNightHistory()
    }

    func historyReadingProgress() async -> BackfillProgress? {
        await onboardingReadingProgress()
    }

    /// The early reading, without waiting for it (`readHistoryDuringOnboarding()` decides whether it runs).
    func readHistoryEarly() {
        Task { await self.readHistoryDuringOnboarding() }
    }
}
