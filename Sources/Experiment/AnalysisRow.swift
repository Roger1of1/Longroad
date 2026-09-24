import Foundation

/// 回归的一行（单元级：一个合格且有该结局的单元；远端：一个周期）。列值在建行时一次算好，拟合只按 `DesignColumn` 取值。
struct AnalysisRow: Sendable, Equatable {
    /// 日历日序号（HAC 按它聚合，空日计入间隔）。
    var dayIndex: Int
    var outcome: Double
    /// 走动处理列 W − p_w（远端：当日均值）。
    var walk: Double
    /// 间隔处理列 I − p_i（远端：当日均值）。
    var interval: Double
    var isFirst: Double = 0
    var carryWalk: Double = 0
    var carryInterval: Double = 0
    var previousOutcome: Double = 0
    var tier: Double = 1
    var restDay: Double = 0
    var morningDeviation: Double = 0
    /// 取值为 1 的调节变量。
    var moderators: Set<AnalysisModerator> = []
    /// 取值不可知的调节变量（`PreparedUnit.unknownModerators`）：该调节变量的拟合不用这一行（`moderatorEstimates`），其余拟合照用。
    var unknownModerators: Set<AnalysisModerator> = []
    /// 这一行数据里最晚的单元起点（单元级：该单元的 `plannedStart`；远端：该日最晚的单元）。不进设计矩阵，
    /// 只汇总成 `OutcomeAnalysis.latestUnitStart`，供生命周期判断这一周有没有新数据（裁定 R4-10-1）。
    var latestStart: Date = .distantPast

    func treatment(_ factor: ExperimentFactor) -> Double {
        switch factor {
        case .walkLength: walk
        case .readingInterval: interval
        }
    }

    func value(_ column: DesignColumn) -> Double {
        switch column {
        case .intercept: 1
        case .treatment(let factor): treatment(factor)
        case .interaction: walk * interval
        case .isFirst: isFirst
        case .carry(.walkLength): carryWalk
        case .carry(.readingInterval): carryInterval
        case .previousOutcome: previousOutcome
        case .tier: tier
        case .restDay: restDay
        case .morningDeviation: morningDeviation
        case .moderator(let moderator): moderators.contains(moderator) ? 1 : 0
        case .treatmentByModerator(let factor, let moderator): moderators.contains(moderator) ? treatment(factor) : 0
        }
    }
}
