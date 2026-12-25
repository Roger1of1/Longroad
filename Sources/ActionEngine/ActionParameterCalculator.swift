import Foundation
import VitalsCore

/// 动作参数（规格 8.2 参数列；阶段 4b 计划 Task 13 规则 B，裁定 R-A7、R-A10）。纯函数，窗口按 `dayIndex`。
///
/// | 参数 | 公式 | 取不到时 |
/// |---|---|---|
/// | N（A） | 打分夜 < 90 → 25；否则缺口 = 目标 − 典型步数，N = clamp(⌈缺口 / 100 / 5⌉ × 5, 15, 45)，缺口 ≤ 0 → 15 | 典型步数样本不足 → 25 |
/// | X（B） | 最近 30 分钟格(环形中位中点 − 中位 TST / 2 + 30)，并列取早，mod 1440 | 窗内 < 14 夜 → nil（B 不可出） |
/// | M（C） | clamp(四舍五入到 10((sleepNeeded − TST) / 60), 30, 90) | 任一缺 → nil |
///
/// TRAVEL：X 的中点按每夜自己的当地钟点算、X 按当地钟点给，跨时区后自然落在目的地钟点（规格 8.1「按目的地时区的个人中位入睡时刻计算」）；
/// C 的来源在 TRAVEL 夜不成立（`TriggerEvaluator`），这里不另挡。
public enum ActionParameterCalculator {

    private typealias P = ActionConstants.Parameters

    /// A 的 N（分钟）。目标步数 < 60 岁 8,000、≥ 60 岁 6,000（规格 8.2 A）；典型步数 = [t − 27, t] 非 TRAVEL 日昨日步数的中位（≥ 14 个，R-A7）。
    public static func walkMinutes(today: ActionDay, history: [ActionDay], ageYears: Double, scoredNights: Int) -> Int {
        guard scoredNights >= P.walkPersonalMinimumScoredNights,
              let typical = typicalSteps(DaySeries(today: today, history: history)) else {
            return P.walkColdStartMinutes
        }
        return walkMinutes(typicalSteps: typical, ageYears: ageYears)
    }

    /// The day's steps the walk is meant to reach: 8,000, and 6,000 from sixty (spec 8.2 A). Whoever says the goal beside a typical day
    /// takes it from here.
    public static func walkGoal(ageYears: Double) -> Double {
        ageYears < P.walkOver60Age ? P.walkTargetSteps : P.walkTargetStepsOver60
    }

    /// N for a typical day of `typical` steps, once the person's own steps decide it. The Steps page and the Home Screen widget ask it
    /// whether the walk they show is the one these steps give, before they say where its length comes from (D-UI-25).
    public static func walkMinutes(typicalSteps typical: Double, ageYears: Double) -> Int {
        let gap = walkGoal(ageYears: ageYears) - typical
        guard gap > 0 else { return P.walkMinutesRange.lowerBound }
        let minutes = (gap / P.walkStepsPerMinute / P.walkGranularityMinutes).rounded(.up) * P.walkGranularityMinutes
        let clamped = min(max(minutes, Double(P.walkMinutesRange.lowerBound)), Double(P.walkMinutesRange.upperBound))
        return Int(clamped)
    }

    /// B 的 X（当地钟点分钟，30 的倍数，[0, 1440)）。mid = [t − 59, t] 主睡眠中点的环形中位；T = 同窗有 TST 的夜的中位 TST；
    /// X = 最近的 30 分钟格(mid − T / 2 + 30)，恰在两格正中取早的那格，再模 1440。窗内主睡眠 < 14 夜或有 TST 的夜 < 14 为 nil。
    public static func bedtime(today: ActionDay, history: [ActionDay]) -> Int? {
        let nights = DaySeries(today: today, history: history).window(endingToday: P.bedtimeWindowDays).compactMap(\.lastNight)
        let sleepTimes = nights.compactMap(\.totalSleepTime).filter(\.isFinite)
        guard nights.count >= P.bedtimeMinimumNights,
              sleepTimes.count >= P.bedtimeMinimumNights,
              let midpoint = CircularMinutes.median(nights.map(\.localMidpointMinute)),
              let medianSleep = DeterministicStats.median(sleepTimes) else { return nil }
        let raw = Double(midpoint) - medianSleep / ActionConstants.secondsPerMinute / 2 + P.bedtimeOffsetMinutes
        // 最近的格、并列取早：⌈(x − g/2) / g⌉ × g（x 恰在正中时 (x − g/2) / g 是整数，取它本身即较早的那格）。
        let grid = Double(P.bedtimeGranularityMinutes)
        let snapped = ((raw - grid / 2) / grid).rounded(.up) * grid
        // 先在 Double 上模一天（格点是 30 的整数倍，余数精确），再转 Int：TST 再离谱也不会在转换时溢出。
        return CircularMinutes.normalized(Int(snapped.truncatingRemainder(dividingBy: Double(ActionConstants.minutesPerDay))))
    }

    /// C 的 M（分钟，10 的倍数，[30, 90]）：(sleepNeeded − TST) / 60 四舍五入到 10（半数进位）再截断。任一缺或非有限为 nil。
    public static func extraSleep(lastNight: SleepNight) -> Int? {
        guard let debt = TriggerEvaluator.sleepDebtSeconds(lastNight) else { return nil }
        let minutes = debt / ActionConstants.secondsPerMinute
        let rounded = (minutes / P.extraSleepGranularityMinutes).rounded(.toNearestOrAwayFromZero) * P.extraSleepGranularityMinutes
        let clamped = min(max(rounded, Double(P.extraSleepMinutesRange.lowerBound)), Double(P.extraSleepMinutesRange.upperBound))
        return Int(clamped)
    }

    /// C 的钟点（`actions-v2`，阶段 7 Task 27）：[t − 59, t] 主睡眠入睡时刻（当地钟点）的环形中位 − M，模 1440。
    /// 窗内主睡眠 < 14 夜（与 B 同一门槛）为 nil。
    public static func extraSleepBedtime(today: ActionDay, history: [ActionDay], minutes m: Int) -> Int? {
        let onsets = DaySeries(today: today, history: history).window(endingToday: P.bedtimeWindowDays)
            .compactMap { $0.lastNight?.localOnsetMinute }
        guard onsets.count >= P.bedtimeMinimumNights, let median = CircularMinutes.median(onsets) else { return nil }
        return CircularMinutes.normalized(median - m)
    }

    // MARK: - 内部

    /// 典型步数：[t − 27, t] 里非 TRAVEL 日的昨日步数中位（≥ 14 个）；不足为 nil。
    static func typicalSteps(_ series: DaySeries) -> Double? {
        let steps = series.window(endingToday: P.typicalStepsWindowDays)
            .filter { !$0.labels.contains(.travel) }
            .compactMap(\.yesterdaySteps)
            .filter(\.isFinite)
        guard steps.count >= P.typicalStepsMinimumDays else { return nil }
        return DeterministicStats.median(steps)
    }
}
