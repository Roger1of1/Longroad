import Foundation

/// 一致率（≥ 60 条后每 4 周出一次；只记录与报告，不自动改阈值——R-P7-40）。
public struct FeelAgreementStats: Sendable, Equatable, Codable {
    public let count: Int
    public let agreeRate: Double
    public let betterRate: Double
    public let worseRate: Double
    /// Wilson 95% 区间。
    public let agreeInterval95: ClosedRange<Double>

    public init(count: Int, agreeRate: Double, betterRate: Double, worseRate: Double, agreeInterval95: ClosedRange<Double>) {
        self.count = count
        self.agreeRate = agreeRate
        self.betterRate = betterRate
        self.worseRate = worseRate
        self.agreeInterval95 = agreeInterval95
    }
}
