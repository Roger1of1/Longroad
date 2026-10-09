import Foundation
import SceneEngine

/// 今天的步数与天气右端（Field Notebook「Today's road」详情页与天气图；例外 E5）。`SceneService.todayDetail(at:)` 只读地重算场景刷新时
/// 已经算过、却不进快照的量——快照只存位置 u 与投影 û，步数、桶、步速、步数上限与习惯入睡都不存。全部来自 `SceneInputsBuilder` 现有的
/// 计算，不另造数：`projectedSteps` 与 `PositionMapper.projection` 同一个式子（测试逐位钉住）。
public struct SceneTodayDetail: Sendable, Equatable {
    /// 算的时刻。
    public let at: Date
    /// 今天的日内桶从哪一刻起：今晨主睡眠结束，没有时当地零点（步数图的左端）。
    public let since: Date
    /// 5 分钟桶（与刷新同一查询：栅格对齐当地日的 5 分钟格）。
    public let buckets: [ActivityBucket]
    /// 今天到此刻的步数（Σ 桶步数）；没有任何步数样本为 nil。
    public let stepsNow: Double?
    /// 近 120 分钟的步速（步/分，规格 10.1「虚线投影」）；窗内没有步数样本为 nil。
    public let stepRatePerMinute120: Double?
    /// 按此刻步速推到习惯入睡的步数：min(步数上限, 步数 + 步速 × 剩余清醒分钟)；步数、步速、习惯入睡缺一为 nil。
    public let projectedSteps: Double?
    /// 阶梯的步数上限（10 000，60 岁及以上 8 000；还没有结算时是参照阶梯的）。
    public let stepCap: Double
    /// 今天的习惯入睡时刻（近 28 日中位）；没有睡眠记录为 nil。
    public let habitualBedtime: Date?
    /// 当日天气时刻表的右端：习惯入睡在起床之后取它，否则起床 + 16 小时（`SceneInputsBuilder.forecastEnd`）。
    public let forecastEnd: Date

    public init(
        at: Date, since: Date, buckets: [ActivityBucket], stepsNow: Double?, stepRatePerMinute120: Double?, projectedSteps: Double?,
        stepCap: Double, habitualBedtime: Date?, forecastEnd: Date
    ) {
        self.at = at
        self.since = since
        self.buckets = buckets
        self.stepsNow = stepsNow
        self.stepRatePerMinute120 = stepRatePerMinute120
        self.projectedSteps = projectedSteps
        self.stepCap = stepCap
        self.habitualBedtime = habitualBedtime
        self.forecastEnd = forecastEnd
    }
}
