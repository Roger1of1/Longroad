import Foundation

/// 行为层的一个非重叠日历周的汇总统计。规格 7.3「用非重叠的日历周均值（不用 7 日滚动窗，重叠窗口序列强自相关）」。
///
/// `value` 是该周的统计量：`BehaviorTrendTest.weeklyMeans` 给周均值，`BehaviorTrendTest.sleepMidpointSDByWeek`
/// 给该周睡眠中点的样本 SD。`standardError` 是 `value` 作为抽样统计量的标准误，`BehaviorTrendTest.evaluate`
/// 用窗内各周标准误的均值当 SEM 算 MDC（规格 7.2「2.77 × SEM」，R-13-2）。
///
/// 星期效应只在 7 天齐全的周被完整平均掉；`sampleCount` 为 4–6 的周（`minimumDaysPerWeek` 允许缺天）保留星期
/// 构成偏差（例如只有周一–周四有值的周，对工作日步数高的用户会系统性偏高），属已知近似（审查发现 7）。
public struct WeeklyMean: Sendable, Equatable, Codable {
    /// 非重叠日历周序号 = `yearForWeekOfYear × 100 + weekOfYear`（ISO 8601，如 2026 年第 9 周 = 202609）。
    /// 跨年周用 ISO 年：2025-12-29 … 2026-01-04 是 202601。`EngineSnapshot.lastBehaviorEvalWeek` 存的就是它。
    public let weekIndex: Int
    /// 该周的统计量（周均值或周内 SD），单位同每日值（`FeatureFilter.observationValue` 的单位；中点 SD 为秒）。
    public let value: Double
    /// 该周参与统计的有效天数，≥ `EngineParameters.Behavior.minimumDaysPerWeek`。
    public let sampleCount: Int
    /// 该周第一天（周一）所在的月份 1…12，供月份哑变量。
    public let month: Int
    /// `value` 的标准误（R-13-2）。周均值 = 周内样本 SD / √n；周内 SD = s / √(2(n−1))（样本 SD 的正态大样本近似）。
    public let standardError: Double

    public init(weekIndex: Int, value: Double, sampleCount: Int, month: Int, standardError: Double) {
        self.weekIndex = weekIndex
        self.value = value
        self.sampleCount = sampleCount
        self.month = month
        self.standardError = standardError
    }
}
