import Foundation
import VitalsCore

/// 当日状态项的结果（规格 6.5）：只调区间（单侧）与四档，不进中心值。
public struct StatusAdjustment: Sendable, Equatable, Codable {
    /// 合并、截断 ±1.5、× 增益、× 0.25 之后的年数；正 = 偏老（加到区间上界），负 = 偏年轻（加到下界）。上限 ±0.375。
    public let years: Double
    /// 四档；nil = 不评估（TRAVEL、未打分、SWC 带未建立）。
    public let tier: StatusTier?

    public init(years: Double, tier: StatusTier?) {
        precondition(years.isFinite, "years 必须是有限数")
        self.years = years
        self.tier = tier
    }

    /// TRAVEL 或未打分：years 0、tier nil。
    public static let unavailable = StatusAdjustment(years: 0, tier: nil)
}
