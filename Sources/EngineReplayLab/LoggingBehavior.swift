import Foundation

/// 经期登记行为（阶段 7 Task 1）。有记录的用户逐个周期：当天登记、晚 1–3 天登记、或整个周期漏登（互斥，概率之和为 1）。
///
/// 取值是**裁定值，计划 Task 1 给的量级**（没有找到 Apple Health / 周期 App 登记延迟分布的发表估计）：80% 当天、15% 晚 1–3 天、5% 漏登。
/// 实验室按「截至某天已登记的起点」逐日给引擎锚点（`AnchorSchedule`），晚登记让锚点在事后变化——现行引擎不续跑（缺陷 10），
/// V 表如实量出，Task 12 修。
public struct LoggingBehavior: Sendable, Equatable {
    /// 用户在 HealthKit 里记经期（引擎拿到中位周期与锚点）。
    public let isTracked: Bool
    /// 一个周期当天登记的概率。
    public let sameDayProbability: Double
    /// 晚 `lateDelayDays` 天登记的概率。
    public let lateProbability: Double

    public init(isTracked: Bool, sameDayProbability: Double, lateProbability: Double) {
        precondition(sameDayProbability >= 0 && lateProbability >= 0 && sameDayProbability + lateProbability <= 1, "概率之和须 ≤ 1")
        self.isTracked = isTracked
        self.sameDayProbability = sameDayProbability
        self.lateProbability = lateProbability
    }

    /// 整个周期漏登的概率。
    public var missedProbability: Double { isTracked ? 1 - sameDayProbability - lateProbability : 1 }

    /// 晚登记的天数范围。
    public static let lateDelayDays: ClosedRange<Int> = 1...3

    /// 有记录的用户（计划 Task 1：80% 当天、15% 晚 1–3 天、5% 漏登）。
    public static let tracker = LoggingBehavior(isTracked: true, sameDayProbability: 0.80, lateProbability: 0.15)
    /// 不记经期的用户。
    public static let untracked = LoggingBehavior(isTracked: false, sameDayProbability: 0, lateProbability: 0)

    /// 由两个 (0, 1) 均匀数定出一个周期的登记延迟（nil = 没登记）。两个数总是都取，调用方的取数次数与结果无关。
    public func logDelay(choice: Double, delay: Double) -> Int? {
        guard isTracked else { return nil }
        if choice < sameDayProbability { return 0 }
        guard choice < sameDayProbability + lateProbability else { return nil }
        let span = Self.lateDelayDays.count
        return Self.lateDelayDays.lowerBound + min(Int((delay * Double(span)).rounded(.down)), span - 1)
    }
}
