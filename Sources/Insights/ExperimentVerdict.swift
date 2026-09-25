import Foundation

/// 个人实验一个因子的四态（R-P7-11；Experiment 的 `FactorState` 由 AppCore 映射——`Insights` 不依赖 Experiment）。
public enum ExperimentVerdict: String, Sendable, Codable, CaseIterable {
    case helps
    case probablyNoDifference
    case possiblyWorse
    case observing
}
