import Foundation
import VitalsCore

/// 一次触发里编排器要做的追赶（承接清单第一节第 1 条）。由 `CatchUpPlanner.plan` 算出，`SettlementCoordinator` 执行。
public struct CatchUpPlan: Sendable, Equatable {
    /// 从这个时刻起用 `cycles(start:end:)` 分页拉齐周期（连同它们的睡眠）；nil = 库与页之间没有缺口，不需要分页追赶。
    public let cycleFetchStart: Date?
    /// 需要逐个补拉 recovery 的周期，按 `start` 升序，已按当日剩余预算截断。
    public let recoveryCycleIDs: [CycleID]

    public init(cycleFetchStart: Date?, recoveryCycleIDs: [CycleID]) {
        self.cycleFetchStart = cycleFetchStart
        self.recoveryCycleIDs = recoveryCycleIDs
    }

    /// 两项都空。
    public var isEmpty: Bool { cycleFetchStart == nil && recoveryCycleIDs.isEmpty }

    public static let none = CatchUpPlan(cycleFetchStart: nil, recoveryCycleIDs: [])
}
