import Foundation

/// 跨源静息心率一致性的判定结果（规格 4.4 / 12；阶段 4 Task 6）。`CrossSourceRHRCheck.evaluate(days:)` 给出；
/// `EngineService` 每次运行算一次（`latestCrossSourceStatus()`），状态翻转或每个 ISO 周第一次运行时作为
/// `crossSourceRHR` 事件的 `detail` 落库（`.sortedKeys`）。Task 12 据 `isInconsistent` 抑制 RHR 相关通知。
public struct CrossSourceRHRStatus: Sendable, Equatable, Codable {
    /// 参与判定的最后一个日历日（`CrossSourceRHRDay.date`）；没有任何日子时 nil。
    public let latestDate: String?
    /// 最近 `CrossSourceRHRCheck.runDays` 个日历日的 D_d（Apple 28 日均值 − WHOOP 28 日均值，bpm），时间顺序；
    /// 某天任一源窗内值不足 `minimumPerSource` 个时为 nil。展开的日子不够这么多天时前面补 nil；没有任何日子时为空数组。
    public let recentDifferences: [Double?]
    /// 最近 `runDays` 个日历日的 D_d 全部存在且全部落在 `expectedDifference` 之外 →「设备不一致」。
    public let isInconsistent: Bool

    public init(latestDate: String?, recentDifferences: [Double?], isInconsistent: Bool) {
        self.latestDate = latestDate
        self.recentDifferences = recentDifferences
        self.isInconsistent = isInconsistent
    }
}
