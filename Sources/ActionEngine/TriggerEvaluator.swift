import AgeEngine
import Foundation
import VitalsCore

/// 触发源判定（规格 8.1、8.2 候选条件列；阶段 4b 计划 Task 13 规则 A）。纯函数：同一输入逐位同一输出，历史给入的顺序无关。
///
/// | 源 | 成立 | 不可评估 |
/// |---|---|---|
/// | acute（限制） | 当夜黄，或 [t−6, t] 内有红且该夜不在 `revisedTransientDays`（R-A16） | 今天无引擎输出且窗内没有已知的红 |
/// | stepsDrift | [t−6, t] 内某天的行为层有步数下降（R-A14） | — |
/// | behaviorAge | 今天是计数日 ∧ Y_t ≥ θ₂ ∧ 上一个计数日（≤ 14 天内）的 Y ≥ θ₂（R-A1） | 今天 Y 缺 |
/// | microlifeDip | 今天是计数日 ∧ mean7 < median60 − m₃ | mean7 样本 < 5 或 median60 样本 < 28 |
/// | lateOnset | 昨夜入睡相对 [t−60, t−1] 环形中位的带符号差 > 60 分钟（R-A8） | 窗内有入睡的夜 < 14，或昨夜无主睡眠 |
/// | sleepDebt | sleepNeeded − TST ≥ 30 分钟 ∧ 非 TRAVEL（规格 8.1 禁忌） | 任一缺 |
/// | hrvBelowBand | 带 == `.below` | 无引擎输出或带 == `.unavailable` |
/// | hrvDailyDrop | Kiviniemi ∧ d_t ≤ −0.23（R-A5） | 无引擎输出或 d_t 缺 |
/// | consecutiveHardDays | 前一白天 strain(t) 与 strain(t−1) 都 ≥ P90（R-A6） | P90 样本 < 14，或 t−1 不在历史里，或任一 strain 缺 |
///
/// 「窗」一律按 `dayIndex`。W 的两个源（`aerobicDecline`、`vo2Stale`）只在周选择里评估，不出现在这里的结果里。
/// 本函数不看冷启动：来源照常判定，开放与否由 Task 14 用 `ActionColdStart` 挡。
public enum TriggerEvaluator {

    private typealias T = ActionConstants.Triggers

    /// history：严格早于 today 的日子（任意顺序，函数内按 dayIndex 排序；同一 dayIndex 取最后一个；不早于今天的丢弃）。
    public static func evaluate(today: ActionDay, history: [ActionDay], context: TriggerContext) -> TriggerEvaluation {
        let series = DaySeries(today: today, history: history)
        var active: Set<TriggerSource> = []
        var unevaluable: Set<TriggerSource> = []
        var quantities = TriggerQuantities()

        func record(_ source: TriggerSource, _ verdict: Bool?) {
            switch verdict {
            case .some(true): active.insert(source)
            case .some(false): break
            case .none: unevaluable.insert(source)
            }
        }

        // 急性（限制）：窗内已知的红即激活；今天没有引擎输出又没有已知的红时，当夜黄不可知。
        let acuteActive = isAcuteActive(series, revised: context.revisedTransientDays)
        record(.acute, acuteActive ? true : (today.engine == nil ? nil : false))

        // A 的三个来源。
        record(.stepsDrift, stepsDriftActive(series))
        let yearsToday = behaviorYears(today, ageYears: context.ageYears)
        quantities.behaviorTableYears = yearsToday
        record(.behaviorAge, behaviorAgeActive(
            series, threshold: context.thresholds.behaviorAgeYears, ageYears: context.ageYears
        ))
        let microlife = microlifeStatistics(series)
        quantities.microlifeMean7 = microlife.mean7
        quantities.microlifeMedian60 = microlife.median60
        record(.microlifeDip, microlifeDipActive(series, margin: context.thresholds.microlifeMargin))
        quantities.typicalSteps = ActionParameterCalculator.typicalSteps(series)

        // B、C。
        let onsetDeviation = onsetDeviationMinutes(series)
        quantities.onsetDeviationMinutes = onsetDeviation.map(Double.init)
        record(.lateOnset, onsetDeviation.map { $0 > T.lateOnsetThresholdMinutes })
        let debtSeconds = sleepDebtSeconds(today.lastNight)
        quantities.sleepDebtMinutes = debtSeconds.map { $0 / ActionConstants.secondsPerMinute }
        record(.sleepDebt, debtSeconds.map {
            $0 >= T.sleepDebtThresholdMinutes * ActionConstants.secondsPerMinute && !today.labels.contains(.travel)
        })

        // D 的三个来源。
        quantities.lnRMSSDDeviation = today.engine?.lnRMSSDDeviation
        record(.hrvBelowBand, today.engine.flatMap { $0.band == .unavailable ? nil : $0.band == .below })
        record(.hrvDailyDrop, today.engine.flatMap { engine in
            engine.lnRMSSDDeviation.map { engine.kiviniemiTrigger && $0 <= T.hrvDailyDropMaximumDeviation }
        })
        let strainP90 = strainPercentile90(series)
        quantities.strainP90 = strainP90
        record(.consecutiveHardDays, consecutiveHardDaysActive(series, p90: strainP90))

        let daily = TriggerSource.allCases.filter { !$0.isWeekly }
        return TriggerEvaluation(
            sources: daily.filter(active.contains),
            notEvaluable: daily.filter(unevaluable.contains),
            acuteActive: acuteActive,
            countedDay: isCountedDay(today),
            quantities: quantities
        )
    }

    /// Y = 规格 6.6 行为项 HR 表「换算（b = 0.09）」列之和：stepsYears(步数, 年龄) + sleepYears(TST)，**不乘 r·w**（裁定 R-A1）。
    /// ≥ 60 岁的步数节点平移沿用年龄引擎（`MicrolifeConverter.settlementKnots`）。任一缺或非有限为 nil。
    public static func behaviorTableYears(steps: Double?, totalSleepTime: TimeInterval?, ageYears: Double) -> Double? {
        guard let steps, let totalSleepTime, steps.isFinite, totalSleepTime.isFinite, ageYears.isFinite else { return nil }
        return MicrolifeConverter.stepsYears(steps: steps, ageYears: ageYears)
            + MicrolifeConverter.sleepYears(totalSleepTime: totalSleepTime)
    }

    /// 派生触发的计数日（规格 8.1 禁忌）：标签里没有暂停计数的那四个（TRAVEL、TRAINING、EXOGENOUS、TRANSIENT_IMMUNE，
    /// `ContextLabel.pausesActionTriggerCounting`）。LATE、WEEKEND、LUTEAL 不暂停。各触发还各自要求输入齐（见 `behaviorAgeActive` /
    /// `microlifeDipActive`）；非计数日既不推进也不清零。
    public static func isCountedDay(_ day: ActionDay) -> Bool {
        !day.labels.contains { $0.pausesActionTriggerCounting }
    }

    /// 急性激活（R-A16）：当夜 `acuteIsYellow`，或 [t − 6, t] 内有 `cusumIsRed` 且该夜不在 `revised`（R3 改标 TRANSIENT_IMMUNE）。
    /// 今天没有引擎输出时只看窗内已知的红（安全方向：已知的红不因今天缺输出而失效）。
    public static func isAcuteActive(today: ActionDay, history: [ActionDay], revised: Set<Int>) -> Bool {
        isAcuteActive(DaySeries(today: today, history: history), revised: revised)
    }

    // MARK: - 内部（按 DaySeries）

    static func isAcuteActive(_ series: DaySeries, revised: Set<Int>) -> Bool {
        if series.today.engine?.acuteIsYellow == true { return true }
        return series.window(endingToday: T.acuteRedLookbackDays).contains { day in
            day.engine?.cusumIsRed == true && !revised.contains(day.dayIndex)
        }
    }

    /// [t − 6, t] 内某天的行为层有步数下降发现。
    static func stepsDriftActive(_ series: DaySeries) -> Bool {
        series.window(endingToday: T.stepsDriftValidDays).contains { $0.engine?.stepsDecline == true }
    }

    /// 昨夜入睡相对 [t − 60, t − 1] 环形中位的带符号差（分钟）；窗内入睡的夜 < 14 或昨夜无主睡眠为 nil。
    static func onsetDeviationMinutes(_ series: DaySeries) -> Int? {
        guard let tonight = series.today.lastNight else { return nil }
        let onsets = series.days(from: series.t - T.onsetMedianWindowDays, through: series.t - 1)
            .compactMap { $0.lastNight?.localOnsetMinute }
        guard onsets.count >= T.onsetMedianMinimumNights, let median = CircularMinutes.median(onsets) else { return nil }
        return CircularMinutes.signedDifference(tonight.localOnsetMinute, from: median)
    }

    /// `sleepNeeded − totalSleepTime`（秒）；任一缺或非有限为 nil。
    static func sleepDebtSeconds(_ night: SleepNight?) -> TimeInterval? {
        guard let need = night?.sleepNeeded, let slept = night?.totalSleepTime, need.isFinite, slept.isFinite else { return nil }
        return need - slept
    }

    /// {前一白天 strain(s) : s ∈ [t − 59, t]} 的 0.9 分位（= 周期 t − 60 … t − 1 的 strain，TRAINING 的同一窗）；不足 14 个为 nil。
    static func strainPercentile90(_ series: DaySeries) -> Double? {
        let strains = series.window(endingToday: T.strainPercentileWindowDays)
            .compactMap(\.precedingDayStrain)
            .filter(\.isFinite)
        guard strains.count >= T.strainPercentileMinimumCount else { return nil }
        return DeterministicStats.percentile(strains, T.strainPercentile)
    }

    /// 前一白天 strain(t)、strain(t − 1)（共 `consecutiveHardDays` 个）都 ≥ P90；P90 缺、其中某天不在历史里或 strain 缺为 nil。
    static func consecutiveHardDaysActive(_ series: DaySeries, p90: Double?) -> Bool? {
        guard let p90 else { return nil }
        var allHard = true
        for back in 0..<T.consecutiveHardDays {
            guard let strain = series.day(at: series.t - back)?.precedingDayStrain, strain.isFinite else { return nil }
            allHard = allHard && strain >= p90
        }
        return allHard
    }
}
