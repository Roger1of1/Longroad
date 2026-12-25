import AppCore
import AppPresentation
import Foundation

/// 阶段 6 第 7.1 节：组合根遵守 `HealthAccessPort`。只转发。
extension AppEnvironment: HealthAccessPort {

    /// 引导的「Allow Access」与设置页的补做：一张授权页申请全部读权限，再补齐依赖 HealthKit 的一半。
    ///
    /// During onboarding (UI plan lane 3, 21 November 2026) it then reads the history ahead (`readHistoryAhead()`).
    /// Health put off by someone who came by the sample day (D-UI-25; "Look around first", or "Use my data" and a sheet without an answer):
    /// the button here is then the other "Use my data", with everything that follows from it (`startUsingHealth()`); asking alone would
    /// leave the history unread. After the tour's own unanswered sheet it is the sheet alone that comes again.
    func requestHealthAccess() async {
        guard !isHealthPutOff || preferences.healthChoice == nil else {
            await startUsingHealth()
            return
        }
        askForHealthAgain()
        await requestHealthAuthorizationOnce()
        await ensureHealthReady()
        guard !preferences.onboardingCompleted else { return }
        readHistoryAhead()
    }

    /// Without waiting for them: the read-only probe for the first day's words, then the early reading of the history while onboarding
    /// is still on screen (`readHistoryDuringOnboarding()`, which does nothing once onboarding is completed).
    func readHistoryAhead() {
        Task {
            _ = await self.probeNightHistory()
            await self.readHistoryDuringOnboarding()
        }
    }
}
