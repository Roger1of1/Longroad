import Foundation
import ModelEngine
import VitalsCore

/// 只戴 Apple Watch 的夜没有 WHOOP 的睡眠需求（`AppleNightAssembler` 恒 nil）：需求改用个人近 28 夜（不含当夜）TST 中位，
/// 窗内有 TST 的夜 < 14 为 nil（不评估）。阶段 7 车道 I T35。动作 C（睡眠债，`ActionInputsBuilder`）与图表的睡眠时长带
///（`SeriesInputsAssembler`）同一口径；WHOOP 的夜不走这里（逐位不变）。窗长与门槛是计划 T35 给的值，校准清单另列。
public enum PersonalSleepNeed {
    /// 回看的夜数（不含当夜）。
    public static let windowNights = 28
    /// 窗内有 TST 的夜少于这个数就不给需求，与 28 日入睡中位的「≥ 14」同一门槛。
    public static let minimumNights = 14

    /// 第 `number` 行的个人需求（秒）：`rows[max(0, number − 28)..<number]` 里有限 TST 的中位；不足 14 个为 nil。
    public static func seconds(rows: [FeatureRow], at number: Int) -> TimeInterval? {
        let start = max(0, number - windowNights)
        guard start < number else { return nil }
        let history = rows[start..<number].compactMap { $0.totalSleepTime }.filter { $0.isFinite }
        guard history.count >= minimumNights else { return nil }
        return DeterministicStats.median(history)
    }
}
