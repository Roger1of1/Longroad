import Foundation
import Ingestion
import VitalsCore

/// `InsightsService` 在库之外要读的量（阶段 7 Task 19）：引擎快照的事后改标、跨源一致性、设置里登记的 WHOOP 更换时刻。生产由
/// `live(engine:settings:)` 装配，测试注入假的（`EngineService` 是具体 actor）。
public struct InsightsSources: Sendable {
    /// `EngineService.currentRelabels()`（键为绝对行下标）：按库重算历史报告时并进 7 日窗的有效夜。
    public let relabels: @Sendable () async -> [Int: ContextLabel]
    /// `EngineService.latestCrossSourceStatus()`：数据说明「跨源静息心率偏了」。
    public let crossSource: @Sendable () async -> CrossSourceRHRStatus?
    /// 设置里登记的 WHOOP 更换时刻（`ProfileSettings.whoopHardwareChanges`）：数据说明「换了设备」。
    public let hardwareChanges: @Sendable () -> [Date]

    public init(
        relabels: @escaping @Sendable () async -> [Int: ContextLabel],
        crossSource: @escaping @Sendable () async -> CrossSourceRHRStatus?,
        hardwareChanges: @escaping @Sendable () -> [Date]
    ) {
        self.relabels = relabels
        self.crossSource = crossSource
        self.hardwareChanges = hardwareChanges
    }

    /// 生产装配：更换时刻每次读 App Group 里的设置（改了下一次报告就用上）。
    public static func live(engine: EngineService, preferences: SharedDefaults) -> InsightsSources {
        InsightsSources(
            relabels: { await engine.currentRelabels() },
            crossSource: { await engine.latestCrossSourceStatus() },
            hardwareChanges: { ProfileSettings.load(from: preferences.defaults).whoopHardwareChanges }
        )
    }
}
