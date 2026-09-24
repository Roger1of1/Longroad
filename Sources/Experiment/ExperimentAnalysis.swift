import Foundation

/// 一次实验分析的完整结果（规格 9.3；阶段 4 计划 Task 9）：单元表与引擎输出的纯函数，可落库（`experimentAnalysis` 事件，
/// 经 `ExperimentCodec`）、可重放——同一输入逐位同一结果，与单元的传入顺序无关。
///
/// - `totalUnits`：传入的单元数；`eligibleUnits`：其中按 `UnitEligibility`（分析时的最新标签与急性候选）合格的单元数。
/// - 某结局没有任何可用行时该结局为 nil。
public struct ExperimentAnalysis: Sendable, Equatable, Codable {
    public let asOf: Date
    public let totalUnits: Int
    public let eligibleUnits: Int
    public let rating: OutcomeAnalysis?
    public let heartRate: OutcomeAnalysis?
    public let distal: OutcomeAnalysis?
    public let moderators: [ModeratorEstimate]

    public init(
        asOf: Date,
        totalUnits: Int,
        eligibleUnits: Int,
        rating: OutcomeAnalysis?,
        heartRate: OutcomeAnalysis?,
        distal: OutcomeAnalysis?,
        moderators: [ModeratorEstimate]
    ) {
        self.asOf = asOf
        self.totalUnits = totalUnits
        self.eligibleUnits = eligibleUnits
        self.rating = rating
        self.heartRate = heartRate
        self.distal = distal
        self.moderators = moderators
    }
}
