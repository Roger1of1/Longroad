import Foundation

/// 序列摘要：最近一周对前四周（T23 实现门槛表）。
public struct SeriesSummary: Sendable, Equatable, Codable {
    public let latestWeekMean: Double?
    public let previousFourWeekMean: Double?
    public let change: Double?
    public let verdict: ChangeVerdict
    public let validDays: Int
    public let coverage: Double

    public init(
        latestWeekMean: Double?, previousFourWeekMean: Double?, change: Double?, verdict: ChangeVerdict, validDays: Int,
        coverage: Double
    ) {
        self.latestWeekMean = latestWeekMean
        self.previousFourWeekMean = previousFourWeekMean
        self.change = change
        self.verdict = verdict
        self.validDays = validDays
        self.coverage = coverage
    }
}
