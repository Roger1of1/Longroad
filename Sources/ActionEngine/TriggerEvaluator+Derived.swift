import Foundation
import VitalsCore

/// 派生触发（规格 8.1 触发 2、3）与它们的计数规则。
///
/// 计数日（规格 8.1 禁忌「带 EXOGENOUS / TRAVEL / TRAINING / TRANSIENT_IMMUNE 标签的日子不计入触发 2、3 的计数（计数器暂停而非清零）」）：
/// 有 `ActionDay`、标签不暂停计数（`isCountedDay`）、且该触发要的输入齐（触发 2：Y；触发 3：微生命且可评估）。
/// 非计数日既不推进也不清零：触发 2 的「上一个计数日」跨过它往前找（≤ 14 天，超出断链）；触发 3 的 7 日窗跳过它往前补（[t − 13, t]）。
/// 暂停日当天两个派生触发都不成立。
extension TriggerEvaluator {

    private typealias T = ActionConstants.Triggers

    /// 触发 2：今天是计数日 ∧ Y_t ≥ θ ∧ 上一个计数日的 Y ≥ θ（「连续 2 天」，R-A1 表口径）。上一个计数日距今 > 14 天视为断链（不成立）。
    /// 今天 Y 缺为 nil（不可评估）；今天 Y 在但今天暂停为 false。
    public static func behaviorAgeActive(today: ActionDay, history: [ActionDay], threshold: Double, ageYears: Double) -> Bool? {
        behaviorAgeActive(DaySeries(today: today, history: history), threshold: threshold, ageYears: ageYears)
    }

    /// 触发 3：今天是计数日 ∧ mean7 < median60 − margin。mean7 = [t − 13, t] 里最近 7 个计数日的均值（≥ 5 个），
    /// median60 = [t − 59, t] 全部计数日的中位数（≥ 28 个）；任一样本不足为 nil。今天暂停（或今天的微生命不可评估）为 false。
    public static func microlifeDipActive(today: ActionDay, history: [ActionDay], margin: Double) -> Bool? {
        microlifeDipActive(DaySeries(today: today, history: history), margin: margin)
    }

    // MARK: - 内部（按 DaySeries）

    /// 一天的 Y（表岁当量）；输入缺为 nil。步数项读「活动步数」`yesterdayActivitySteps`（阶段 7 Task 7：与微生命步数项同一口径，
    /// 只在非步数锻炼日与轮椅使用者上与只读步数不同；决定逻辑不变，ActionEngine 不升版）。
    static func behaviorYears(_ day: ActionDay, ageYears: Double) -> Double? {
        behaviorTableYears(steps: day.yesterdayActivitySteps, totalSleepTime: day.lastNight?.totalSleepTime, ageYears: ageYears)
    }

    static func behaviorAgeActive(_ series: DaySeries, threshold: Double, ageYears: Double) -> Bool? {
        guard let yearsToday = behaviorYears(series.today, ageYears: ageYears) else { return nil }
        guard isCountedDay(series.today), yearsToday >= threshold else { return false }

        // 往前找 `behaviorAgeConsecutiveDays − 1` 个计数日，每一环相距 ≤ 14 天；遇到 < θ 的计数日即清零。
        var needed = T.behaviorAgeConsecutiveDays - 1
        var link = series.t
        var index = series.t - 1
        while needed > 0 {
            guard index >= link - T.behaviorAgeChainMaxGapDays else { return false }
            if let day = series.day(at: index), isCountedDay(day), let years = behaviorYears(day, ageYears: ageYears) {
                guard years >= threshold else { return false }
                needed -= 1
                link = index
            }
            index -= 1
        }
        return true
    }

    /// 触发 3 的一天是否计数、计数时的值。
    static func countedMicrolives(_ day: ActionDay) -> Double? {
        guard isCountedDay(day), day.microlivesEvaluable, let value = day.microlives, value.isFinite else { return nil }
        return value
    }

    /// (mean7, median60)，各自样本不足为 nil。
    static func microlifeStatistics(_ series: DaySeries) -> (mean7: Double?, median60: Double?) {
        let recent = series.window(endingToday: T.microlifeRecentSpanDays)
            .compactMap(countedMicrolives)
            .suffix(T.microlifeRecentCount)
        let reference = series.window(endingToday: T.microlifeReferenceWindowDays).compactMap(countedMicrolives)
        let mean7 = recent.count >= T.microlifeRecentMinimum ? DeterministicStats.mean(recent) : nil
        let median60 = reference.count >= T.microlifeReferenceMinimum ? DeterministicStats.median(reference) : nil
        return (mean7, median60)
    }

    static func microlifeDipActive(_ series: DaySeries, margin: Double) -> Bool? {
        let statistics = microlifeStatistics(series)
        guard let mean7 = statistics.mean7, let median60 = statistics.median60 else { return nil }
        guard countedMicrolives(series.today) != nil else { return false }
        return mean7 < median60 - margin
    }
}
