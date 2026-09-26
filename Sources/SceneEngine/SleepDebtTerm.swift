import Foundation

/// 慢性睡眠债项 D（规格 10.3；阶段 7 Task 26，裁定 R-P7-32、R-P7-F1、R-P7-F2；Van Dongen 2003；McCauley 2009）。纯函数、确定性。
///
/// R(t) += κ·D，D（小时）在起床时刻求值、当天不变：
///
///     D = Σᵢ max(0, Lᵢ − 16 h) · exp(−(t_wake − endᵢ) / 7 天)
///
/// - 清醒段 i = 两段相邻的**有记录**睡眠（主睡眠与小睡的并集，重叠合并）之间的空档，Lᵢ 是它的长度、endᵢ 是下一段睡眠的开始；
///   只算 endᵢ 落在 (t_wake − 14 天, t_wake] 的段。小睡把清醒段切开，与 S 过程对小睡的处理一致（R-P7-F2）。
/// - **最近一段清醒（昨夜入睡之前那一段）不算**（R-P7-F2）：它的效果 S₀ 已经带着（醒得越久 S_bed 越高、睡得越短 S₀ 越高），再算进 D
///   就是同一件事记两次；D 管的是 S 每夜几乎清零后留下的、连续几天才显出来的部分。于是只晚睡一晚（规格 10.3 的 5 h、7 h、3 h 算例）
///   D = 0、与 3.4.0 逐位相同；连续两晚以上才开始记。
/// - 空档 > 36 h（`missingRecordGapHours`）是缺记录，不是熬了一天半：不记债（永不填补）；第一段记录之前、最后一段睡眠之后的开放区间
///   也不算（后者是今天正在进行的清醒，S 已经在管）。
/// - `usesSteadyStateStart`（昨夜没有 WHOOP 记录）→ D = 0：与 S₀ 取稳态同一个假设（稳态 16 / 8 不欠债）。
/// - 临界清醒 16 h（R-P7-F1）：稳态 8 h 睡眠的 D 恰为 0，于是规格算例与 3.4.0 逐位相同。
public enum SleepDebtTerm {

    private typealias Debt = SceneConstants.Forecast.SleepDebt
    private static let secondsPerHour: Double = 3_600
    private static let secondsPerDay: Double = 86_400

    /// κ·D（R 的慢性睡眠债项）。D = 0 或 κ = 0 时恰为 0。
    public static func resistance(inputs: ForecastInputs, parameters: ForecastParameters) -> Double {
        let debt = debtHours(inputs: inputs)
        guard debt > 0, parameters.sleepDebtKappa != 0 else { return 0 }
        return parameters.sleepDebtKappa * debt
    }

    /// D（小时，类型注释）。求和按清醒段的时间先后，结果与 `episodes` 的输入顺序无关（逐位）。
    public static func debtHours(inputs: ForecastInputs) -> Double {
        guard !inputs.usesSteadyStateStart else { return 0 }
        let wake = inputs.wakeTime
        let windowStart = wake.addingTimeInterval(-Debt.windowDays * secondsPerDay)
        let tau = Debt.timeConstantDays * secondsPerDay
        var debt = 0.0
        for segment in wakeSegments(episodes: inputs.episodes, before: wake).dropLast() where segment.end > windowStart {
            let hours = segment.end.timeIntervalSince(segment.start) / secondsPerHour
            guard hours <= SceneConstants.Forecast.missingRecordGapHours else { continue }
            let excess = hours - Debt.criticalWakeHours
            guard excess > 0 else { continue }
            debt += excess * exp(-wake.timeIntervalSince(segment.end) / tau)
        }
        return debt
    }

    /// 起床前两段相邻睡眠（并集）之间的清醒段，按时间升序（含最近一段；`debtHours` 去掉它）。睡眠段裁到 `wake` 为止，零长与倒置段丢弃，
    /// 重叠或首尾相接的段合并。
    static func wakeSegments(episodes: [SleepEpisode], before wake: Date) -> [(start: Date, end: Date)] {
        let sorted = episodes
            .filter { $0.end > $0.start && $0.start < wake }
            .map { (start: $0.start, end: min($0.end, wake)) }
            .sorted { lhs, rhs in
                if lhs.start != rhs.start { return lhs.start < rhs.start }
                return lhs.end < rhs.end
            }
        var merged: [(start: Date, end: Date)] = []
        for interval in sorted {
            if let last = merged.last, interval.start <= last.end {
                merged[merged.count - 1].end = max(last.end, interval.end)
            } else {
                merged.append(interval)
            }
        }
        return zip(merged, merged.dropFirst()).map { (start: $0.end, end: $1.start) }
    }
}
