import Foundation
import VitalsCore

/// AgeEngine 3.3.0 的 SRI 周值（阶段 7 Task 6 之前的生产口径），**只供对照**：回放实验室 U 表的「现行（V₀）」行与 lr-inspect 第 8 节的新旧之差。
/// 年龄换算不读它（3.4.0 起是 `SleepRegularityIndex.weekly` 的睡眠日栅格与覆盖）。
///
/// 口径：8 个当地**日历日**（零点切日）、7 对；有效日 = 至少有一条非小睡记录与该日相交，有效日 < 5 → nil；每对 (d, d+1) 只在两日都有效时
/// 计入分母。没戴的那一夜在相邻两个日历日里被算成清醒——审计第 1 项的偏差（规律者漏 1 晚 100 → 81），逐位保留、不修。
///
/// Since AgeEngine 3.7.0 this file also keeps the 3.4.0–3.6.0 weekly value (`legacySleepDayWeekly`, below).
extension SleepRegularityIndex {

    /// 以 `weekEnding` 所在当地日为最后一日，往前共 8 日（7 对）。有效日 <5 → nil。与 3.3.0 的 `weekly` 逐位相同。
    public static func legacyCalendarDayWeekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double? {
        typealias P = AgeParameters.Microlife.SRI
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
        guard validDays >= P.Legacy.minimumValidDays else { return nil }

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

    /// AgeEngine 3.4.0–3.6.0's weekly value, kept bit for bit **for comparison only**: the replay lab's preregistered coverage-aware
    /// variant (phase 7 Task 6, `SRIVariant.coverageAware`), so its numbers still reproduce. The same sleep-day grid, coverage and
    /// pairs as `weekly`, but every minute of a pair is compared, also the first minutes of a day after an unrecorded night that a
    /// sleep running past noon fills on the other day (the defect 3.7.0 fixed: a regular night-shift sleeper scored 96.7 with one
    /// missed night). Body age does not read it.
    public static func legacySleepDayWeekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double? {
        weekly(sleeps: sleeps, weekEnding: weekEnding, calendar: calendar, rule: .everyMinuteOfCoveredPairs)
    }
}
