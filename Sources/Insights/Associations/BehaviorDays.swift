import Foundation
import VitalsCore

/// 行为日原料 → 行为关联的表（计划 Task 25「行为定义」，裁定 R-P7-31、R-P7-E32）。纯函数、确定性；按日升序，同一日多条取最后一条。
///
/// | 行为 | 定义 | 不知道的时候 |
/// |---|---|---|
/// | `highStepDay` | 活动步数 ≥ 个人近 60 天（不含当天）中位 + 2,000 | 当天没有步数，或近 60 天有值 < 14 个 |
/// | `workoutDay` | 白天窗里有锻炼 | WHOOP 这个周期没打分 |
/// | `lateWorkout` | 有锻炼在次夜入睡前 3 小时内结束 | 同上，或没有次夜 |
/// | `lateBedtime` | 次夜带 LATE 标签（引擎的入睡偏移判据） | 没有次夜 |
/// | `shortSleep` | 行为日之前那一夜睡不到 6 小时 | 那一夜没有睡眠时长 |
/// | `hardTrainingDay` | 当天负荷 ≥ 个人近 60 天（不含当天）的第 90 百分位 | 当天没有负荷，或近 60 天有值 < 30 个 |
/// | `napDay` | 白天窗里有 WHOOP 小睡 | WHOOP 这个周期没打分 |
/// | `loggedAlcohol` / `loggedLateCaffeine` | 导入的 journal 答「是」 | 那天没答（不当「否」） |
///
/// 结局：次夜 ln rMSSD 与睡眠 RHR 的 d_t、次夜睡眠时长（分钟）、次晨感觉（1–5）。
public enum BehaviorDays {

    public static func table(_ facts: [BehaviorDayFacts]) -> [BehaviorDay] {
        typealias A = InsightsConstants.Associations
        var byDay: [Int: BehaviorDayFacts] = [:]
        for fact in facts { byDay[fact.day.dayNumber] = fact }
        let sorted = byDay.keys.sorted().compactMap { byDay[$0] }
        var steps: [Int: Double] = [:]
        var strain: [Int: Double] = [:]
        for fact in sorted {
            if let value = fact.steps, value.isFinite { steps[fact.day.dayNumber] = value }
            if let value = fact.strain, value.isFinite { strain[fact.day.dayNumber] = value }
        }
        return sorted.map { fact in
            let number = fact.day.dayNumber
            let window = (number - A.personalWindowDays)..<number
            var behaviors: [String: Bool] = [:]
            let recentSteps = window.compactMap { steps[$0] }
            if let value = steps[number], recentSteps.count >= A.personalMinimumDays, let median = DeterministicStats.median(recentSteps) {
                behaviors[BehaviorKey.highStepDay.rawValue] = value >= median + A.highStepMargin
            }
            if fact.whoopDayKnown {
                behaviors[BehaviorKey.workoutDay.rawValue] = !fact.workoutEnds.isEmpty
                behaviors[BehaviorKey.napDay.rawValue] = fact.naps > 0
                if let onset = fact.nextNightOnset {
                    behaviors[BehaviorKey.lateWorkout.rawValue] = fact.workoutEnds.contains { end in
                        end <= onset && onset.timeIntervalSince(end) < A.lateWorkoutHours * 3_600
                    }
                }
            }
            if let late = fact.nextNightLate { behaviors[BehaviorKey.lateBedtime.rawValue] = late }
            if let hours = fact.priorNightSleepHours, hours.isFinite { behaviors[BehaviorKey.shortSleep.rawValue] = hours < A.shortSleepHours }
            let recentStrain = window.compactMap { strain[$0] }
            if let value = strain[number], recentStrain.count >= A.hardTrainingMinimumDays,
               let threshold = DeterministicStats.percentile(recentStrain, A.hardTrainingPercentile) {
                behaviors[BehaviorKey.hardTrainingDay.rawValue] = value >= threshold
            }
            if let alcohol = fact.alcohol { behaviors[BehaviorKey.loggedAlcohol.rawValue] = alcohol }
            if let caffeine = fact.lateCaffeine { behaviors[BehaviorKey.loggedLateCaffeine.rawValue] = caffeine }

            var outcomes: [AssociationOutcome: Double] = [:]
            if let value = fact.nextNightHRVDeviation, value.isFinite { outcomes[.nextNightHRV] = value }
            if let value = fact.nextNightRHRDeviation, value.isFinite { outcomes[.nextNightSleepingHeartRate] = value }
            if let value = fact.nextNightSleepHours, value.isFinite { outcomes[.nextNightSleepDuration] = value * 60 }
            if let value = fact.nextMorningFeel { outcomes[.nextMorningFeel] = Double(value) }
            return BehaviorDay(
                day: fact.day, behaviors: behaviors, outcomes: outcomes, isRestDay: fact.isRestDay,
                load: fact.strain.flatMap { $0.isFinite ? $0 : nil }, loadDayBefore: fact.strainDayBefore.flatMap { $0.isFinite ? $0 : nil }
            )
        }
    }
}
