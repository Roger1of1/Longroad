import Foundation

/// 派生触发（规格 8.1 触发 2、3）的健康期校准（规格 8.1「派生触发的健康期触发率目标 ≤ 1 次 / 30 天，用用户自身前 60 天数据回放
/// 校准」；阶段 4b 计划 Task 15 规则 B，裁定 R-A13）。纯函数：同一输入逐位同一输出，`days` 给入的顺序无关。
///
/// - **时机**：首个打分日已知 ∧ 今天 ≥ 首个打分日 + 60 ∧（状态所依据的首个打分日不是它（没校准过，或重新冷启动），或状态不作数——
///   R-A25 之前的口径两个触发都 `insufficientData`，`TriggerCalibrationState.isBinding`）。只校准一次：滚动重校会让绝对阈值跟着变差的行为
///   上调，正好在最该提醒时变哑。
/// - **窗**：只用 dayIndex ∈ [first, first + 59] 的 `ActionDay`（之前、之后的数据都不影响结果）；阈值只用来判「成立」，
///   冷启动的第 42 天门**不**用（要的是这 60 天里触发会有多频繁）。
/// - **计数日**（各触发分别数）：有 `ActionDay`（Task 16 给窗内每一行，没有结算的回填日也给，裁定 R-A25）、不带暂停标签（`TriggerEvaluator.isCountedDay`）、非急性激活
///  （`isAcuteActive`，R-A16；激活期 A 本来就出不来，不属于「健康期」）、该触发的输入齐（触发 2 要 Y，触发 3 要可评估的微生命）
///   且判得出。非计数日既不进分母、也不断开一段（从序列里跳过）。
/// - **率** = 上升沿 × 30 / 计数日；网格升序（由灵敏到严格）上取满足率 ≤ 1 的**最小**值；全超 → 最严值、`cappedAtStrictest`；
///   计数日 < 30 → 规格值、`insufficientData`。两个触发独立。
public enum TriggerCalibrator {

    private typealias C = ActionConstants.Calibration

    /// 这次结算要不要先校准（Task 16：到期那次结算先校准再决定，当天就用新阈值）。
    public static func isDue(state: TriggerCalibrationState, firstScoredDayIndex: Int?, todayDayIndex: Int) -> Bool {
        guard let first = firstScoredDayIndex else { return false }
        return todayDayIndex >= first + C.windowDays && (state.firstScoredDayIndex != first || !state.isBinding)
    }

    /// 在首 60 天上回放两个派生触发、选阈值。`revised`：被 R3 改标 TRANSIENT_IMMUNE 的下标（这些夜的红不算急性激活）；
    /// `ageYears`：Y 的步数当量用的年龄（与 `TriggerContext.ageYears` 同一值）。
    public static func calibrate(
        days: [ActionDay], firstScoredDayIndex first: Int, ageYears: Double, revised: Set<Int>
    ) -> (state: TriggerCalibrationState, run: TriggerCalibrationRun) {
        let window = first...(first + C.windowDays - 1)
        var byIndex: [Int: ActionDay] = [:]
        for day in days where window.contains(day.dayIndex) {
            byIndex[day.dayIndex] = day
        }
        let ordered = byIndex.keys.sorted().compactMap { byIndex[$0] }

        // 每个网格值一条「计数日上是否成立」的序列。
        var behaviorAge = C.behaviorAgeGrid.map { _ in [Bool]() }
        var microlifeDip = C.microlifeMarginGrid.map { _ in [Bool]() }
        for today in ordered {
            let series = DaySeries(today: today, history: ordered)
            if TriggerEvaluator.isAcuteActive(series, revised: revised) { continue }
            if let flags = behaviorAgeFlags(series, ageYears: ageYears) {
                for (index, flag) in flags.enumerated() { behaviorAge[index].append(flag) }
            }
            if let flags = microlifeDipFlags(series) {
                for (index, flag) in flags.enumerated() { microlifeDip[index].append(flag) }
            }
        }

        let behaviorPoints = zip(C.behaviorAgeGrid, behaviorAge).map {
            GridPoint(source: .behaviorAge, value: $0, episodes: episodes($1), countedDays: $1.count)
        }
        let microlifePoints = zip(C.microlifeMarginGrid, microlifeDip).map {
            GridPoint(source: .microlifeDip, value: $0, episodes: episodes($1), countedDays: $1.count)
        }
        let theta = choose(behaviorPoints, spec: TriggerThresholds.spec.behaviorAgeYears)
        let margin = choose(microlifePoints, spec: TriggerThresholds.spec.microlifeMargin)
        let chosen = TriggerThresholds(behaviorAgeYears: theta.value, microlifeMargin: margin.value)
        let outcomes: [TriggerSource: CalibrationOutcome] = [.behaviorAge: theta.outcome, .microlifeDip: margin.outcome]
        return (
            TriggerCalibrationState(firstScoredDayIndex: first, thresholds: chosen, outcomes: outcomes),
            TriggerCalibrationRun(
                firstScoredDayIndex: first, window: window, grid: behaviorPoints + microlifePoints, chosen: chosen, outcomes: outcomes
            )
        )
    }

    /// 计数日上的上升沿数：非计数日与急性激活日跳过（不断开一段）。第一天就成立也算一次。
    public static func episodes(_ activeOnCountedDays: [Bool]) -> Int {
        var count = 0
        var previous = false
        for active in activeOnCountedDays {
            if active && !previous { count += 1 }
            previous = active
        }
        return count
    }

    // MARK: - 内部

    /// 触发 2 在今天、各网格值上是否成立；今天不是它的可评估计数日（暂停、Y 缺）为 nil。可评估与否与阈值无关。
    static func behaviorAgeFlags(_ series: DaySeries, ageYears: Double) -> [Bool]? {
        guard TriggerEvaluator.isCountedDay(series.today),
              TriggerEvaluator.behaviorYears(series.today, ageYears: ageYears) != nil else { return nil }
        var flags: [Bool] = []
        for threshold in C.behaviorAgeGrid {
            guard let active = TriggerEvaluator.behaviorAgeActive(series, threshold: threshold, ageYears: ageYears) else { return nil }
            flags.append(active)
        }
        return flags
    }

    /// 触发 3 在今天、各网格值上是否成立；今天不是它的可评估计数日（暂停、微生命不可评估）或样本不足（7 日 < 5、60 日 < 28）为 nil。
    static func microlifeDipFlags(_ series: DaySeries) -> [Bool]? {
        guard TriggerEvaluator.countedMicrolives(series.today) != nil else { return nil }
        var flags: [Bool] = []
        for margin in C.microlifeMarginGrid {
            guard let active = TriggerEvaluator.microlifeDipActive(series, margin: margin) else { return nil }
            flags.append(active)
        }
        return flags
    }

    /// 满足目标的最小网格值（`points` 按网格升序）；都不满足取最严值；可评估计数日不足保持规格值。
    static func choose(_ points: [GridPoint], spec: Double) -> (value: Double, outcome: CalibrationOutcome) {
        guard let strictest = points.last, strictest.countedDays >= C.minimumCountedDays else { return (spec, .insufficientData) }
        if let passing = points.first(where: \.meetsTarget) { return (passing.value, .calibrated) }
        return (strictest.value, .cappedAtStrictest)
    }
}
