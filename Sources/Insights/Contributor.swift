import Foundation

/// 一条贡献因素（R-P7-29）：偏离 = (值 − 中心) / 个人范围半宽；记下的与标签没有偏离。数值单位按 `MetricUnit`（第 4.3 节样式契约）。
public struct Contributor: Sendable, Equatable, Codable {
    public let signal: ContributorSignal
    public let evidence: EvidenceKind
    public let direction: Direction
    /// logged / label 为 nil。
    public let deviation: Double?
    public let value: Double?
    public let range: ClosedRange<Double>?
    public let unit: MetricUnit?

    public init(
        signal: ContributorSignal, evidence: EvidenceKind, direction: Direction, deviation: Double?, value: Double?,
        range: ClosedRange<Double>?, unit: MetricUnit?
    ) {
        self.signal = signal
        self.evidence = evidence
        self.direction = direction
        self.deviation = deviation
        self.value = value
        self.range = range
        self.unit = unit
    }
}
