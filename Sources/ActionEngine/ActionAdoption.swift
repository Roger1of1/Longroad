import Foundation

/// 一条已投放动作的采纳判定（Task 16 落 `actionAdoption` 事件，`detail` 为 CanonicalJSON；每条决定至多一条）。
/// 日动作挂 `cycleID`，W 挂 `weekIndex`。
public struct ActionAdoption: Sendable, Equatable, Codable {
    /// 日动作（A–D）所属周期；W 为 nil。
    public let cycleID: String?
    /// W 的周序号；日动作为 nil。
    public let weekIndex: Int?
    public let action: ActionID
    public let outcome: AdoptionOutcome
    /// 判据用到的量（审计与校准清单第 32 条「各判据的余量分布」；调用方按 `AdoptionJudge` 各判据的输入填）。
    /// 编码为对象、配 `.sortedKeys` 逐字节稳定；非有限的量不入（JSON 编不了，也不是可复盘的量）。
    public let evidence: [String: Double]
    /// 判定时刻（调用方的时钟）。
    public let evaluatedAt: Date

    public init(
        cycleID: String?, weekIndex: Int?, action: ActionID, outcome: AdoptionOutcome, evidence: [String: Double], evaluatedAt: Date
    ) {
        self.cycleID = cycleID
        self.weekIndex = weekIndex
        self.action = action
        self.outcome = outcome
        self.evidence = evidence.filter { $0.value.isFinite }
        self.evaluatedAt = evaluatedAt
    }
}
