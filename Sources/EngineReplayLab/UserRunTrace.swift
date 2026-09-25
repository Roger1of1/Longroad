import Foundation
import ModelEngine
import VitalsCore

/// 一个用户一种回放的完整记录：喂给引擎的行、逐日引擎轨迹、结束时的改标（R1 确认、R3 撤销都是事后写的，逐日输出里看不全）。
public struct UserRunTrace: Sendable, Equatable {
    public let scenario: ReplayScenario
    public let effects: [InjectedEffect]
    public let rows: [FeatureRow]
    public let days: [DayTrace]
    public let finalRelabels: [Int: ContextLabel]
    /// 回放过程中引擎锚点换了几次（阶段 7 的逐日锚点；阶段 6 人群恒为 0）。
    public let anchorChanges: Int
    /// 这次回放的 Apple 日聚合（跨源 RHR 检查用，阶段 7 Task 2 的 X 表）。
    public let appleDailies: [CycleID: AppleDailyRecord]

    public init(
        scenario: ReplayScenario, effects: [InjectedEffect], rows: [FeatureRow], days: [DayTrace],
        finalRelabels: [Int: ContextLabel], anchorChanges: Int = 0, appleDailies: [CycleID: AppleDailyRecord] = [:]
    ) {
        self.scenario = scenario
        self.effects = effects
        self.rows = rows
        self.days = days
        self.finalRelabels = finalRelabels
        self.anchorChanges = anchorChanges
        self.appleDailies = appleDailies
    }
}
