import AppCore
import AppPresentation
import Foundation

/// 阶段 6 第 7.1 节：组合根遵守 `HealthAccessPort`。只转发。
extension AppEnvironment: HealthAccessPort {

    /// 引导的「Allow Access」与设置页的补做：一张授权页申请全部读权限，再补齐依赖 HealthKit 的一半。
    ///
    /// During onboarding (UI plan lane 3, 21 November 2026) it then starts, without waiting for them, the read-only probe for the
    /// last page and the early reading of the history (`readHistoryDuringOnboarding()`, which does nothing once onboarding is
    /// completed): the history is read while the remaining pages are on screen.
    func requestHealthAccess() async {
        await requestHealthAuthorizationOnce()
        await ensureHealthReady()
        guard !preferences.onboardingCompleted else { return }
        Task {
            _ = await self.probeNightHistory()
            await self.readHistoryDuringOnboarding()
        }
    }
}
