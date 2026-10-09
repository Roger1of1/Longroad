import Foundation

/// 个人实验的状态（语言中立；AppCore 从 Experiment 映射）。
public struct ExperimentStatusFact: Sendable, Equatable, Codable {
    /// 因子的键（`Experiment` 的因子 rawValue）。
    public let factorKey: String
    public let verdict: ExperimentVerdict
    /// 已有的分析单元。
    public let units: Int
    /// 到可判定大约还要的单元（T9 的 `ExperimentForecast`）；算不出为 nil。
    public let estimatedUnitsNeeded: Int?

    public init(factorKey: String, verdict: ExperimentVerdict, units: Int, estimatedUnitsNeeded: Int?) {
        self.factorKey = factorKey
        self.verdict = verdict
        self.units = units
        self.estimatedUnitsNeeded = estimatedUnitsNeeded
    }
}
