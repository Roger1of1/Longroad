import Foundation
import VitalsCore

/// 准备度（B2；T16 引擎持续带 + T20 解释）。haze 全时报告里没有它。
public struct ReadinessSummary: Sendable, Equatable, Codable {
    /// 画面用的那一个（R-P7-6）。
    public let displayTier: StatusTier
    /// 引擎持续带 + 急性（T16），未经显示规则。带位置不可用的夜见 `bandUnavailable`。
    public let sustainedTier: StatusTier
    /// 无滞回的逐日档（审计用）。带位置不可用的夜见 `bandUnavailable`。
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
    /// Set only on a night whose SWC band position was unavailable while the acute layer (yellow or confirmed red) or a likely
    /// "something's off" set the slope to Recover (Insights 1.3.0, Roger's decision of 29 October 2026; `DailyReportBuilder`):
    /// the reason the band was unavailable (`weekWindowThin` or `bandNotEstablished`). The report's haze leaves that reason out,
    /// because the slope is assessed; it moves here so the report still says why there is no band reading.
    ///
    /// On such a night the engine has no band tier (`AgeEngine.StatusItem.tier` is nil), so `sustainedTier` and `rawTier` are not
    /// band tiers: Recover when the acute layer set it (its rule does not read the band), otherwise Steady as a stand-in for
    /// "no sustained tier" (the tier the picture uses when it has none, spec 10.6), and the display rule "likely → Recover"
    /// (`ReadinessPolicy`) records `possibleOffSignal`. nil on every other night and then not encoded, so reports from before
    /// 1.3.0 decode unchanged and every other report encodes as before.
    public let bandUnavailable: HazeReason?

    public init(
        displayTier: StatusTier, sustainedTier: StatusTier, rawTier: StatusTier, displayAdjustment: DisplayAdjustment?,
        bandPosition: Double?, rolling7LnRMSSD: Double?, band: ClosedRange<Double>?, contributors: [Contributor],
        driver: DriverVerdict, tierChange: TierChange?, bandUnavailable: HazeReason? = nil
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
        self.bandUnavailable = bandUnavailable
    }
}
