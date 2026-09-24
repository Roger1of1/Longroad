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

    public init(
        scenario: ReplayScenario, effects: [InjectedEffect], rows: [FeatureRow], days: [DayTrace],
        finalRelabels: [Int: ContextLabel]
    ) {
        self.scenario = scenario
        self.effects = effects
        self.rows = rows
        self.days = days
        self.finalRelabels = finalRelabels
    }
}
