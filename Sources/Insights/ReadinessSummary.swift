import Foundation
import VitalsCore

/// 准备度（B2；T16 引擎持续带 + T20 解释）。haze 全时报告里没有它。
public struct ReadinessSummary: Sendable, Equatable, Codable {
    /// 画面用的那一个（R-P7-6）。
    public let displayTier: StatusTier
    /// 引擎持续带 + 急性（T16），未经显示规则。
    public let sustainedTier: StatusTier
    /// 无滞回的逐日档（审计用）。
    public let rawTier: StatusTier
    public let displayAdjustment: DisplayAdjustment?
    /// (7 日 ln 均值 − 带中心) / 半宽，裁到 ±3。
    public let bandPosition: Double?
    public let rolling7LnRMSSD: Double?
    /// ln rMSSD。
    public let band: ClosedRange<Double>?
    /// ≤ 3 条，|偏离| 降序。
    public let contributors: [Contributor]
    public let driver: DriverVerdict
    public let tierChange: TierChange?

    public init(
        displayTier: StatusTier, sustainedTier: StatusTier, rawTier: StatusTier, displayAdjustment: DisplayAdjustment?,
        bandPosition: Double?, rolling7LnRMSSD: Double?, band: ClosedRange<Double>?, contributors: [Contributor],
        driver: DriverVerdict, tierChange: TierChange?
    ) {
        self.displayTier = displayTier
        self.sustainedTier = sustainedTier
        self.rawTier = rawTier
        self.displayAdjustment = displayAdjustment
        self.bandPosition = bandPosition
        self.rolling7LnRMSSD = rolling7LnRMSSD
        self.band = band
        self.contributors = contributors
        self.driver = driver
        self.tierChange = tierChange
    }
}
