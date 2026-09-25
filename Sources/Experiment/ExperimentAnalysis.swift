import Foundation

/// 一次实验分析的完整结果（规格 9.3；阶段 4 计划 Task 9）：单元表与引擎输出的纯函数，可落库（`experimentAnalysis` 事件，
/// 经 `ExperimentCodec`）、可重放——同一输入逐位同一结果，与单元的传入顺序无关。
///
/// - `totalUnits`：传入的单元数；`eligibleUnits`：其中按 `UnitEligibility`（分析时的最新标签与急性候选）合格的单元数。
/// - 某结局没有任何可用行时该结局为 nil。
/// - `ratingSensitivity`：自评的敏感性分析（阶段 7 Task 8：合格且有任何自评，`analysis-v1` 的口径），只报方向。
/// - `attrition`：每个因子的有效性门（`AttritionDiagnostics`，裁定 R-P7-10）。
/// - `analysisTag`：分析口径（`Experiment.analysisTag`）；生命周期在口径变化时清零连号（不同口径的票不累加）。
///   后三个是阶段 7 新增字段：旧事件解码时敏感性为 nil、门为空、口径为 `"analysis-v1"`。
public struct ExperimentAnalysis: Sendable, Equatable, Codable {
    public let asOf: Date
    public let totalUnits: Int
    public let eligibleUnits: Int
    public let rating: OutcomeAnalysis?
    public let heartRate: OutcomeAnalysis?
    public let distal: OutcomeAnalysis?
    public let moderators: [ModeratorEstimate]
    public let ratingSensitivity: OutcomeAnalysis?
    public let attrition: [ExperimentFactor: AttritionDiagnostics]
    public let analysisTag: String

    /// 阶段 7 之前的事件没有 `analysisTag`：那时只有一种口径。
    public static let legacyAnalysisTag = "analysis-v1"

    public init(
        asOf: Date,
        totalUnits: Int,
        eligibleUnits: Int,
        rating: OutcomeAnalysis?,
        heartRate: OutcomeAnalysis?,
        distal: OutcomeAnalysis?,
        moderators: [ModeratorEstimate],
        ratingSensitivity: OutcomeAnalysis? = nil,
        attrition: [ExperimentFactor: AttritionDiagnostics] = [:],
        analysisTag: String = Experiment.analysisTag
    ) {
        self.asOf = asOf
        self.totalUnits = totalUnits
        self.eligibleUnits = eligibleUnits
        self.rating = rating
        self.heartRate = heartRate
        self.distal = distal
        self.moderators = moderators
        self.ratingSensitivity = ratingSensitivity
        self.attrition = attrition
        self.analysisTag = analysisTag
    }

    // MARK: - Codable（阶段 7 的三个字段缺键取旧口径：早于它们的 `experimentAnalysis` 事件照样解得开）

    private enum CodingKeys: String, CodingKey {
        case asOf, totalUnits, eligibleUnits, rating, heartRate, distal, moderators, ratingSensitivity, attrition, analysisTag
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        asOf = try container.decode(Date.self, forKey: .asOf)
        totalUnits = try container.decode(Int.self, forKey: .totalUnits)
        eligibleUnits = try container.decode(Int.self, forKey: .eligibleUnits)
        rating = try container.decodeIfPresent(OutcomeAnalysis.self, forKey: .rating)
        heartRate = try container.decodeIfPresent(OutcomeAnalysis.self, forKey: .heartRate)
        distal = try container.decodeIfPresent(OutcomeAnalysis.self, forKey: .distal)
        moderators = try container.decode([ModeratorEstimate].self, forKey: .moderators)
        ratingSensitivity = try container.decodeIfPresent(OutcomeAnalysis.self, forKey: .ratingSensitivity)
        attrition = try container.decodeIfPresent([ExperimentFactor: AttritionDiagnostics].self, forKey: .attrition) ?? [:]
        analysisTag = try container.decodeIfPresent(String.self, forKey: .analysisTag) ?? Self.legacyAnalysisTag
    }
}
