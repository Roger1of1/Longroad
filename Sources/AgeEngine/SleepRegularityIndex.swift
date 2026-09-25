import Foundation
import VitalsCore

/// 睡眠规律性指数 SRI（Phillips 2017 定义；规格 6.3 SRI 行：7 天窗计算后 4 周平滑；截断 [60, 95]）。纯函数、确定性。
///
/// 定义：8 个连续**睡眠日**（7 对相邻日）里，同一时刻（分钟）在相邻两日睡眠 / 清醒状态相同的比例 p，SRI = 200·p − 100
///（完全规律 100，完全随机 0）。状态 s(d, m) = 落在任一 `SleepRecord`（含小睡）的 [start, end) 内为 asleep。
///
/// 阶段 7 Task 6（AgeEngine 3.4.0，裁定 R-P7-7，审计第 1 项、缺陷 1）——**漏戴按缺失，不按清醒**：
/// - **栅格**：睡眠日 k = [D_k 12:00, D_{k+1} 12:00)（窗口日历的当地时刻），与 `FeatureRow.nightAnchorDate` 同一口径：一个睡眠日恰好装下一觉主睡眠。
///   3.3.0 按当地零点切日，一个日历日里有前一夜的后半与当夜的前半，没戴的那一夜就把相邻两日的一截算成清醒（规律者漏 1 晚 100 → 81）。
/// - **覆盖**：睡眠日 D 被覆盖 ⇔ 有一条非小睡记录的夜锚点日是 D——按记录**自己的** `timezoneOffset` 取 `start − 12 h` 的当地日
///  （与 `nightAnchorDate` 用周期自己的时区同理；不出行时就是「开始落在这个睡眠日里」）。轮班者 06:00 入睡的主睡眠归到前一个睡眠日。
///   小睡贡献 asleep 分钟、但不定义覆盖（WHOOP 在没戴的夜也不会有小睡记录，覆盖以主睡眠为准）。
/// - **只比较两日都覆盖的分钟**：相邻对 (k, k+1) 两日都覆盖才进分子分母（Phillips 2017 只比较两天都有效的时段）；可比对 < 4 → nil。
/// - 窗口：以 `weekEnding` 所在当地日 E 为最后一个睡眠日的锚点，睡眠日 E−7 … E（窗口日历，`AgeInputsBuilder` 传的周界不变）。
///   周一清晨周更时，睡眠日 E（周日晚的那一觉）从周日正午到周一正午，结算时刻之后到正午的几个小时还没有记录、按清醒计（裁定 R-P7-A1）。
/// - 方法页注：API 只给整段区间、不给夜内醒段，SRI 会略高估。
public enum SleepRegularityIndex {

    private typealias P = AgeParameters.Microlife.SRI

    // MARK: - 周值

    /// 8 个睡眠日（当地正午到次日正午）的周值：只比较两日都覆盖的分钟；可比对 < 4 → nil。
    public static func weekly(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> Double? {
        guard let grid = grid(weekEnding: weekEnding, calendar: calendar) else { return nil }
        let covered = coveredDays(sleeps: sleeps, grid: grid)
        let pairs = comparablePairs(covered)
        guard pairs.count >= P.minimumComparablePairs else { return nil }

        let minutesPerDay = P.minutesPerDay
        let asleep = asleepMinutes(sleeps: sleeps, boundaries: grid.boundaries)
        var concordant = 0
        for day in pairs {
            let today = day * minutesPerDay
            let tomorrow = today + minutesPerDay
            for minute in 0..<minutesPerDay where asleep[today + minute] == asleep[tomorrow + minute] {
                concordant += 1
            }
        }
        let p = Double(concordant) / Double(pairs.count * minutesPerDay)
        return 200 * p - 100
    }

    /// 同一窗口的覆盖：被覆盖的睡眠日数（0…8）与两日都覆盖的相邻对数（0…7）。lr-inspect 第 8 节与测试读它；`weekly` 为 nil ⇔ 对数 < 4。
    public static func coverage(sleeps: [SleepRecord], weekEnding: Date, calendar: Calendar) -> (coveredDays: Int, comparablePairs: Int) {
        guard let grid = grid(weekEnding: weekEnding, calendar: calendar) else { return (0, 0) }
        let covered = coveredDays(sleeps: sleeps, grid: grid)
        return (covered.filter { $0 }.count, comparablePairs(covered).count)
    }

    // MARK: - 4 周平滑

    /// 最近 4 个非 nil 周值的均值（调用方只传非 nil 周，按时间升序；多于 4 个只取最近 4 个），<4 → nil；截断 [60, 95]（展示护栏）。
    public static func smoothed(weekly: [Double]) -> Double? {
        let recent = weekly.suffix(P.smoothingWeeks)
        guard recent.count >= P.smoothingWeeks, let mean = DeterministicStats.mean(Array(recent)) else { return nil }
        return min(max(mean, P.clamp.lowerBound), P.clamp.upperBound)
    }

    // MARK: - 栅格

    /// 窗口：9 个正午边界（8 个睡眠日）与每个睡眠日锚点日的纪元日序号（窗口日历的当地日）。
    private struct Grid {
        let boundaries: [Date]
        let anchorDays: [Int]
    }

    private static func grid(weekEnding: Date, calendar: Calendar) -> Grid? {
        let dayCount = P.windowDays + 1
        let lastDayStart = calendar.startOfDay(for: weekEnding)
        guard let firstDayStart = calendar.date(byAdding: .day, value: -P.windowDays, to: lastDayStart) else { return nil }
        var boundaries: [Date] = []
        var anchorDays: [Int] = []
        boundaries.reserveCapacity(dayCount + 1)
        anchorDays.reserveCapacity(dayCount)
        for offset in 0...dayCount {
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: firstDayStart),
                  let noon = calendar.date(byAdding: .hour, value: P.sleepDayStartHour, to: dayStart) else { return nil }
            boundaries.append(noon)
            if offset < dayCount {
                let local = dayStart.timeIntervalSince1970 + TimeInterval(calendar.timeZone.secondsFromGMT(for: dayStart))
                anchorDays.append(epochDay(local))
            }
        }
        return Grid(boundaries: boundaries, anchorDays: anchorDays)
    }

    /// 每个睡眠日是否被覆盖：有一条非小睡记录的夜锚点日（按记录自己的偏移，`start − 12 h` 的当地日）是它。
    private static func coveredDays(sleeps: [SleepRecord], grid: Grid) -> [Bool] {
        guard let first = grid.anchorDays.first else { return [] }
        var covered = [Bool](repeating: false, count: grid.anchorDays.count)
        let anchorShift = TimeInterval(P.sleepDayStartHour) * 3_600
        for record in sleeps where !record.isNap && record.end > record.start {
            let anchor = epochDay(record.start.timeIntervalSince1970 + record.timezoneOffset - anchorShift)
            let index = anchor - first
            // 锚点日在窗口日历里是连续的纪元日（固定偏移；夏令时日历下同一当地日的纪元日也连续）。
            if covered.indices.contains(index), grid.anchorDays[index] == anchor {
                covered[index] = true
            }
        }
        return covered
    }

    /// 两日都覆盖的相邻对的左端下标。
    private static func comparablePairs(_ covered: [Bool]) -> [Int] {
        guard covered.count >= 2 else { return [] }
        return (0..<(covered.count - 1)).filter { covered[$0] && covered[$0 + 1] }
    }

    /// 栅格按睡眠日接成一维：第 day 日第 minute 分钟在 `day × minutesPerDay + minute`。全部记录（含小睡）的 asleep 分钟。
    /// 写入全是幂等置位，结果与记录的遍历顺序无关；与窗口不相交的记录整段跳过。
    private static func asleepMinutes(sleeps: [SleepRecord], boundaries: [Date]) -> [Bool] {
        let dayCount = boundaries.count - 1
        let minutesPerDay = P.minutesPerDay
        var asleep = [Bool](repeating: false, count: dayCount * minutesPerDay)
        let windowStart = boundaries[0]
        let windowEnd = boundaries[dayCount]
        for record in sleeps where record.end > record.start && record.start < windowEnd && record.end > windowStart {
            for day in 0..<dayCount {
                let dayStart = boundaries[day]
                let dayEnd = boundaries[day + 1]
                guard record.start < dayEnd, record.end > dayStart else { continue }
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
        return asleep
    }

    /// 当地秒（自纪元起、已加偏移）→ 纪元日序号（向下取整）。
    private static func epochDay(_ localSeconds: TimeInterval) -> Int {
        Int((localSeconds / 86_400).rounded(.down))
    }
}
