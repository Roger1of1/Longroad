import Foundation
import Ingestion

/// 首启引导的完成标志（根路由据它在引导与场景之间切换；删除全部数据后同一进程翻回 false，R-P5-B11）。
///
/// The first day (UI plan lane 3, 21 November 2026): the last page also reads what the watch already holds (`nightHistory()`, a
/// read-only probe; nil while it cannot answer) and how far the early reading of the history has come
/// (`historyReadingProgress()`), and starts that reading on arriving (`readHistoryEarly()`, which the composition root runs only
/// during onboarding, for the Apple Watch night source, without the engine).
@MainActor
public protocol OnboardingPort: AnyObject {
    var onboardingCompleted: Bool { get }
    func completeOnboarding() async
    func nightHistory() async -> NightHistorySummary?
    func historyReadingProgress() async -> BackfillProgress?
    func readHistoryEarly()
}
