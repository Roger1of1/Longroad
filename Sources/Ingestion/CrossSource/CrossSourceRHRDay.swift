import Foundation

/// 跨源静息心率一致性检查的一个日历日（规格 4.4；阶段 4 Task 6）。由 `CrossSourceRHRCheck.days(rows:appleDailies:)` 按日历日连续展开。
///
/// 一行（一个周期）落在它的夜锚点日（`FeatureRow.nightAnchorDate`，周期自己的时区）上：WHOOP 值是这一夜的睡眠 RHR，
/// Apple 值是这一夜之后那个白天（`AppleDailyRecord` 的窗起点 = 主睡眠 end 所在当地日）的日间 RHR 终值。
/// 没有行的日、占位行的日两边都 nil；缺失不插值（规格 4.4）。
public struct CrossSourceRHRDay: Sendable, Equatable, Codable {
    /// `yyyy-MM-dd`，夜锚点日。
    public let date: String
    /// 该日白天的 Apple 日间 RHR 终值，bpm（`AppleDailyRecord.restingHeartRate`）。
    public let apple: Double?
    /// 该夜的 WHOOP 睡眠 RHR，bpm；仅 `FeatureRow.isDetectorEligible`（打分且非校准，规格 5.7）的夜。
    public let whoop: Double?

    public init(date: String, apple: Double?, whoop: Double?) {
        self.date = date
        self.apple = apple
        self.whoop = whoop
    }
}
