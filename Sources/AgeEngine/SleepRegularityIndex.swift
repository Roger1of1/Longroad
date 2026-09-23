import Foundation
import VitalsCore

/// 睡眠规律性指数 SRI（Phillips 2017 定义；规格 6.3 SRI 行：7 天窗（≥5 有效日）计算后 4 周平滑；截断 [60, 95]）。纯函数、确定性。
///
/// 定义：8 个连续当地日（7 对相邻日）里，同一时刻（分钟）在相邻两日睡眠/清醒状态相同的比例 p，SRI = 200·p − 100
///（完全规律 100，完全随机 0）。状态 s(d, m) = 落在任一 `SleepRecord`（含小睡）的 [start, end) 内为 asleep。
///
/// - 有效日 = 至少有一条非小睡记录与该日相交；每对 (d, d+1) 只在两日都有效时计入分母（缺一对只缩分母）。
/// - 日边界按传入的 `calendar`（当地，固定偏移），每日取 1440 分钟。
/// - 方法页注：API 只给整段区间、不给夜内醒段，SRI 会略高估。
public enum SleepRegularityIndex {

    private typealias P = AgeParameters.Microlife.SRI

    // MARK: - 周值

    /// 以 `weekEnding` 所在当地日为最后一日，往前共 8 日（7 对）。有效日 <5 → nil。
    public static func weekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double? {
        let dayCount = P.windowDays + 1
        let lastDayStart = calendar.startOfDay(for: weekEnding)
        guard let firstDayStart = calendar.date(byAdding: .day, value: -P.windowDays, to: lastDayStart) else { return nil }
        var boundaries: [Date] = []
        boundaries.reserveCapacity(dayCount + 1)
        for offset in 0...dayCount {
            guard let boundary = calendar.date(byAdding: .day, value: offset, to: firstDayStart) else { return nil }
            boundaries.append(boundary)
        }

        // 栅格按日接成一维：第 day 日第 minute 分钟在 `day × minutesPerDay + minute`。
        let minutesPerDay = P.minutesPerDay
        var asleep = [Bool](repeating: false, count: dayCount * minutesPerDay)
        var isValidDay = [Bool](repeating: false, count: dayCount)
        let windowStart = boundaries[0]
        let windowEnd = boundaries[dayCount]

        // 写入全是幂等置位（`asleep`、`isValidDay` 只会被置 true），结果与记录的遍历顺序无关，不需要排序。
        // 与 8 日窗不相交的记录与每一日都不相交，先整段跳过。
        for record in sleeps where record.end > record.start && record.start < windowEnd && record.end > windowStart {
            for day in 0..<dayCount {
                let dayStart = boundaries[day]
                let dayEnd = boundaries[day + 1]
                guard record.start < dayEnd, record.end > dayStart else { continue }
                if !record.isNap { isValidDay[day] = true }
                // 分钟 m 为 asleep ⇔ dayStart + 60·m ∈ [start, end) ⇔ ceil((start − dayStart)/60) ≤ m < ceil((end − dayStart)/60)。
                let startMinute = max(0, Int(ceil(record.start.timeIntervalSince(dayStart) / 60)))
                let endMinute = min(minutesPerDay, Int(ceil(record.end.timeIntervalSince(dayStart) / 60)))
                guard startMinute < endMinute else { continue }
                let offset = day * minutesPerDay
                for minute in startMinute..<endMinute {
                    asleep[offset + minute] = true
                }
            }
        }

        let validDays = isValidDay.filter { $0 }.count
        guard validDays >= P.minimumValidDays else { return nil }

        var concordant = 0
        var compared = 0
        for day in 0..<(dayCount - 1) where isValidDay[day] && isValidDay[day + 1] {
            let today = day * minutesPerDay
            let tomorrow = today + minutesPerDay
            for minute in 0..<minutesPerDay where asleep[today + minute] == asleep[tomorrow + minute] {
                concordant += 1
            }
            compared += minutesPerDay
        }
        guard compared > 0 else { return nil }
        let p = Double(concordant) / Double(compared)
        return 200 * p - 100
    }

    // MARK: - 4 周平滑

    /// 最近 4 个非 nil 周值的均值（调用方只传非 nil 周，按时间升序；多于 4 个只取最近 4 个），<4 → nil；截断 [60, 95]。
    public static func smoothed(weekly: [Double]) -> Double? {
        let recent = weekly.suffix(P.smoothingWeeks)
        guard recent.count >= P.smoothingWeeks, let mean = DeterministicStats.mean(Array(recent)) else { return nil }
        return min(max(mean, P.clamp.lowerBound), P.clamp.upperBound)
    }
}
