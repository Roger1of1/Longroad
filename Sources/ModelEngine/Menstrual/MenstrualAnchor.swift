import Foundation

/// 月经周期的真实锚点（阶段 3 Task 2，承接清单第 4 条）：HealthKit `menstrualFlow` 合并出的经期起点列表 +
/// 档案里的中位周期长度。替代阶段 2 `CovariateBuilder.menstrualPhase(dayIndex:profile:)` 的「相位 0 对应 dayIndex 0」占位。
///
/// 纯值、`Codable`（存进 `EngineSnapshot.anchor`）。相位只做秒数算术（1 天 = 86 400 s），不碰日历：
/// 调用方传入的日期是各自日历下的当地日零点（经期起点由 `HealthKitSource` 按当地日归一，夜的锚点是
/// `FeatureRow.nightAnchorDate`），夏令时切换最多带来 1 小时 ≈ 周期的 0.15% 的相位误差，可忽略，
/// 换来引擎包内不需要 `Calendar`（确定性约束）。
public struct MenstrualAnchor: Sendable, Equatable, Codable {
    /// 经期起点，升序（`init` 里排序，调用方不必保证）。
    public let periodStarts: [Date]
    /// 周期长度（天），取 `UserProfile.menstrualCycleLengthDays`。非有限或 ≤ 0 时 `phase` 恒为 nil。
    public let cycleLengthDays: Double

    private static let secondsPerDay: TimeInterval = 86_400

    public init(periodStarts: [Date], cycleLengthDays: Double) {
        self.periodStarts = periodStarts.sorted()
        self.cycleLengthDays = cycleLengthDays
    }

    /// 最近一次不晚于 `date` 的经期起点。`date` 早于全部起点、或没有起点时 nil。
    public func latestPeriodStart(onOrBefore date: Date) -> Date? {
        periodStarts.last { $0 <= date }
    }

    /// 相位 [0, 2π)：从最近一次不晚于 `date` 的经期起点算起，`2π · ((date − start) mod L) / L`。
    /// 无锚点（`date` 早于第一次起点）或周期长度非法时 nil。
    /// 取「最近一次」而不是「第一次 + 固定周期外推」：真实周期长度逐月波动，每次经期都把相位重新对齐到 0。
    public func phase(at date: Date) -> Double? {
        guard cycleLengthDays.isFinite, cycleLengthDays > 0,
              let start = latestPeriodStart(onOrBefore: date) else { return nil }
        let elapsedDays = date.timeIntervalSince(start) / Self.secondsPerDay
        let position = elapsedDays.truncatingRemainder(dividingBy: cycleLengthDays)
        return (2 * Double.pi) * (position / cycleLengthDays)
    }

    /// 黄体期 = 相位 ∈ [π, 2π)（周期后半）。无相位时 false（没有证据就不打标签）。
    public func isLuteal(at date: Date) -> Bool {
        guard let phase = phase(at: date) else { return false }
        return phase >= Double.pi
    }
}
