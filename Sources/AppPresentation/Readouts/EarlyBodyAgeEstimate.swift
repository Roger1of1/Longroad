import AgeEngine
import Foundation

/// 校准期的身体年龄「最可能的预测」（A10，D-UI-10 第 4 条；调研地图 map-mock-dark-states 第 6.2 节）。纯函数，不另算：
/// AgeEngine 每周都算中心 Δ 与区间（`BaselineAgeEstimate.delta` / `.interval`），校准中只是没有显示整数（`displayedDelta == nil`）。
///
/// - 只在**校准中**给（已解除的走 `BodyAgeFigures` 的正式值）；全部灰项（五项都没数据：Δ 0、区间 0…0，不是估计）→ nil。
/// - 中心 Δ 四舍五入（half away from zero）成整数；点与区间同 `BodyAgeFigures`（实际年龄 + 区间两端取整、框住点），不加当日状态项
///  （A10 说的是「每周的中心值与区间」）；类别按 `BodyAgePresentation.classify`（|Δ| ≤ 4 持平，R-P7-33）。
/// - 标「Early estimate」、置信刻痕一道（`ConfidenceTally.earlyEstimate`）；首页与正式值一样默认遮住（C10：有数就遮）。
/// - 关闭身体年龄时端口不给周更（`InsightsPort.latestAgeWeekly()` 为 nil），调用方另挡一次。
public struct EarlyBodyAgeEstimate: Sendable, Equatable {

    /// 数（与正式值同一形状：点、区间、Δ 区间、类别、周）。
    public let figures: BodyAgeFigures
    /// 中心 Δ（未取整，详情页的图点用）。
    public let centreDelta: Double

    public init(figures: BodyAgeFigures, centreDelta: Double) {
        self.figures = figures
        self.centreDelta = centreDelta
    }

    /// 置信刻痕（一道）。
    public var confidenceMarks: Int { ConfidenceTally.earlyEstimate }

    public static func make(estimate: BaselineAgeEstimate, actualAge: Int?) -> EarlyBodyAgeEstimate? {
        guard estimate.isCalibrating, estimate.contributions.contains(where: { !$0.isGreyed }) else { return nil }
        let delta = BodyAgeFigures.rounded(estimate.delta)
        let figures = BodyAgeFigures(
            actualAge: actualAge, delta: delta, interval: estimate.interval.lower...estimate.interval.upper,
            presentation: BodyAgePresentation.classify(displayDelta: delta), weekIndex: estimate.weekIndex
        )
        return EarlyBodyAgeEstimate(figures: figures, centreDelta: estimate.delta)
    }
}
