import Foundation

/// 周报一句的判定（语言中立；每句低于门槛说「变化不够判断」——R-P7-30）。
public enum DigestVerdict: Sendable, Equatable, Codable {
    case changed(metric: MetricID, direction: ChangeVerdict, magnitude: Double, unit: MetricUnit, weeks: Int)
    case notEnoughChangeToCall(metric: MetricID)
    case insufficientData(metric: MetricID)
    case experiment(ExperimentStatusFact)
    case suggestion(SuggestionFact)
}
