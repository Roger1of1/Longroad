import Foundation
import VitalsCore

/// 规格 5.3：HRV 与睡眠 RHR 模型的三个协变量，加上规格 5.1 的工作日二值项与月经周期相位。
///
/// 纯函数，无状态。时间用周期下标：「第 t 天」= `rows[t]`，历史窗按下标切片，
/// 缺失周期由调用方用 `FeatureRow.missing` 占位保证下标连续（Global Constraints）。
/// 历史窗**不剔除**带标签的夜（R-5-2）：z 化与中位数要的是这个人的典型分布，TRAVEL / TRAINING 夜也是分布的一部分。
public enum CovariateBuilder {

    // MARK: - 汇总

    /// 第 t 行的全部协变量。总是返回（R-5-1）：
    /// - `values` / `columnMeans` / `columnVariances` / `isEstablished`（阶段 7 Task 14，裁定 R-P7-23）：三列的历史统计量
    ///   （strain 与 TST 的 60 日窗、入睡时刻的 28 日窗）任一不足 → 未建立、三个数组为空（2.11.0 的「values 为 nil」）；
    ///   都已建立 → 恒为三列，当夜缺的列（前一周期 strain 缺失或是占位行、当夜 TST 缺失、当夜入睡时刻缺失）
    ///   为 nil，由 `FeatureFilter` 按该列的经验矩边缘化；
    /// - `indicator`：总能算出，取自 `rows[t]`；
    /// - `phase`：取自 `t`（dayIndex 占位）；非女性或无有限正周期长度时 nil。
    ///
    /// `t` 必须是 `rows` 的有效下标；越界是调用方的编程错误（与 R-3-7 同一处理）。
    /// 等于 `regressors(rows:at:profile:anchor: nil)`。
    public static func regressors(rows: [FeatureRow], at t: Int, profile: UserProfile) -> Regressors {
        regressors(rows: rows, at: t, profile: profile, anchor: nil)
    }

    /// 带月经锚点的版本（阶段 3 Task 2）：`anchor` 非 nil 时相位来自锚点——`anchor.phase(at:)` 对这一夜的日历锚点
    /// （`FeatureRow.nightAnchorDate`，R-1-13 规则 4：月经相位是夜间特征，用 cycleStart − 12 h 的当地日）；
    /// 锚点没有覆盖到这一夜（早于第一次经期起点）时为 nil，不退回占位——两种相位零点混在同一序列里没有意义。
    /// `anchor` 为 nil 时沿用 `menstrualPhase(dayIndex:profile:)` 的占位。两条路都只对 `profile.sex == .female` 给相位（R-5-3）。
    public static func regressors(
        rows: [FeatureRow], at t: Int, profile: UserProfile, anchor: MenstrualAnchor?
    ) -> Regressors {
        precondition(rows.indices.contains(t), "CovariateBuilder.regressors: t = \(t) 不在 rows 下标范围内")
        let row = rows[t]
        // 星期与月经相位都按本行时区取当地日，共用这一个日历（每天只构造一次）。
        let calendar = Calendar.deterministic(offset: row.timezoneOffset)
        let phase: Double?
        if let anchor {
            phase = anchoredMenstrualPhase(row: row, profile: profile, anchor: anchor, calendar: calendar)
        } else {
            phase = menstrualPhase(dayIndex: t, profile: profile)
        }
        let indicator = workdayIndicator(row: row, calendar: calendar)
        let frozen = frozenColumns(rows: rows, at: t, profile: profile)
        guard let columns = regressionColumns(rows: rows, at: t, profile: profile) else {
            return Regressors(
                values: [], columnMeans: [], columnVariances: [], isEstablished: false, indicator: indicator, phase: phase,
                frozenColumns: frozen
            )
        }
        return Regressors(
            values: columns.values, columnMeans: columns.means, columnVariances: columns.variances, isEstablished: true,
            indicator: indicator, phase: phase, frozenColumns: frozen
        )
    }

    /// 锚定周期模型的版本（阶段 7 Task 12，裁定 R-P7-20）：`profile.sex == .female` 时相位 = `cycle.phaseAngle(atNight:)`
    ///（相位未知、门控或没有模型时 nil → 回归 Fourier 该夜 F = 0）；男性 nil（R-5-3）。不走 dayIndex 占位：锚定规则下没有模型就是没有相位。
    /// 协变量列与工作日项与 `regressors(rows:at:profile:anchor:)` 逐位相同。
    public static func regressors(
        rows: [FeatureRow], at t: Int, profile: UserProfile, cycle: CycleModel?
    ) -> Regressors {
        precondition(rows.indices.contains(t), "CovariateBuilder.regressors: t = \(t) 不在 rows 下标范围内")
        let row = rows[t]
        let phase = profile.sex == .female ? cycle?.phaseAngle(atNight: row) : nil
        let indicator = workdayIndicator(row: row, calendar: Calendar.deterministic(offset: row.timezoneOffset))
        let frozen = frozenColumns(rows: rows, at: t, profile: profile)
        guard let columns = regressionColumns(rows: rows, at: t, profile: profile) else {
            return Regressors(
                values: [], columnMeans: [], columnVariances: [], isEstablished: false, indicator: indicator, phase: phase,
                frozenColumns: frozen
            )
        }
        return Regressors(
            values: columns.values, columnMeans: columns.means, columnVariances: columns.variances, isEstablished: true,
            indicator: indicator, phase: phase, frozenColumns: frozen
        )
    }

    // MARK: - z 化

    /// 规格 5.3「60 日个体 z 化」的核心：`(x − mean(history)) / sampleSD(history)`。
    ///
    /// 返回 nil 的情形：`x` 非有限；`history.count < minCount`；样本 SD 不存在（n < 2）、为 0（恒定序列）或为 NaN。
    /// `sd > 0` 一个条件同时挡住除零与 NaN（NaN 与任何数比较都是 false）。
    /// z 与量纲无关，所以 TST 直接用秒做 z 化，不必先换成分钟（Task 6 观测值用分钟的裁定 R-4-7 不影响这里）。
    public static func zScore(_ x: Double, history: ArraySlice<Double>, minCount: Int) -> Double? {
        guard x.isFinite, let moments = zMoments(history: history, minCount: minCount) else { return nil }
        return (x - moments.mean) / moments.sd
    }

    /// z 化的历史统计量（均值、样本 SD）：`history.count ≥ minCount` 且样本 SD > 0 才算「已建立」，否则 nil。
    /// `zScore` 与协变量逐列的「已建立」判定（阶段 7 Task 14）共用这一份，所以同一历史给出逐位相同的 z。
    static func zMoments(history: ArraySlice<Double>, minCount: Int) -> (mean: Double, sd: Double)? {
        guard history.count >= minCount else { return nil }
        // 切片直接传，不拷成数组；均值只算一次交给样本 SD（与各自单算逐位相同：同一串值、同一累加顺序）。
        guard let mean = DeterministicStats.mean(history),
              let sd = DeterministicStats.sampleSD(history, mean: mean),
              sd > 0 else { return nil }
        return (mean, sd)
    }

    // MARK: - 入睡时刻

    /// 规格 5.3：当夜入睡时刻相对 28 日中位入睡时刻的偏移，单位小时，带符号（晚睡为正）。
    ///
    /// 中位数窗 = `rows[max(0, t−28)..<t]`，不含当夜；窗内有效入睡时刻 < 14（R-5-2）或当夜无入睡时刻返回 nil。
    /// 差值在环上折到 [−12, +12] 小时：中位 23:30、当夜 00:30 得 +1.0 而不是 −23.0。
    /// `t` 越界返回 nil。
    public static func bedtimeShiftHours(rows: [FeatureRow], at t: Int) -> Double? {
        guard rows.indices.contains(t), let onset = rows[t].sleepOnset,
              let reference = bedtimeReference(rows: rows, at: t) else { return nil }
        return shiftHours(onset, offset: rows[t].timezoneOffset, median: reference.median)
    }

    /// 窗内入睡时刻的**环形**中位数，表示为本地日内秒数 [0, 86400)。窗内没有入睡时刻返回 nil。
    ///
    /// 每行的入睡时刻用该行自己的 `timezoneOffset` 换成本地日内秒数（旅行周的行各用各的时区，不套用某一行的时区）。
    /// 线性中位数对跨午夜的入睡时刻会出错（23:30 与 00:30 会给 12:00），所以先在环上找**最大空档**
    /// （入睡时刻聚在夜里，最大空档就是白天），从空档处剪开、把空档之前的样本加一天展开成线段，
    /// 再取线性中位数，最后归一回 [0, 86400)。全程只有加减法与比较，输入是整数秒时输出精确到 0.5 秒，
    /// 重放逐位相同。并列的最大空档取排序后最靠前的那个（严格 `>` 比较），与遍历顺序无关。
    /// 本方法不做最少样本数把关（LATE 标签与 bedtimeShift 各自决定门槛）。
    public static func medianSleepOnsetSecondsOfDay(rows: ArraySlice<FeatureRow>) -> TimeInterval? {
        let sorted: [TimeInterval] = rows.compactMap { row in
            row.sleepOnset.map { Calendar.localSecondsOfDay($0, offset: row.timezoneOffset) }
        }.sorted()
        guard !sorted.isEmpty else { return nil }
        let count = sorted.count
        let day = EngineParameters.Covariates.secondsPerDay

        // 最大空档在 sorted[cutAfter] 与它的环形后继之间；cutAfter == count − 1 时空档跨午夜回到 sorted[0]。
        var cutAfter = count - 1
        var largestGap: TimeInterval = -1
        for index in 0..<count {
            let successor = index == count - 1 ? sorted[0] + day : sorted[index + 1]
            let gap = successor - sorted[index]
            if gap > largestGap {
                largestGap = gap
                cutAfter = index
            }
        }

        // 从空档之后开始沿环展开；绕回到数组开头的样本加一天。
        let start = (cutAfter + 1) % count
        let unwrapped: [TimeInterval] = (0..<count).map { offset in
            let position = start + offset
            return position < count ? sorted[position] : sorted[position - count] + day
        }
        guard let median = DeterministicStats.median(unwrapped) else { return nil }
        return normalizedSecondsOfDay(median)
    }

    // MARK: - 工作日与相位

    /// 规格 5.1 行为特征的二值项：这个周期锚定的本地日是工作日返回 1，否则 0。
    ///
    /// 阶段 4 Task 3（ModelEngine 2.4.0）：`row.isWorkday` 非 nil 时直接取它（Ingestion 按居住地假日表判：法定假日为 0、
    /// 调休上班的周六为 1）；nil 时是旧规则——锚点日为周一至周五返回 1，与 2.3.0 逐位相同。
    ///
    /// 日历锚点固定为 `FeatureRow.nightAnchorDate(calendar:)`（R-1-13，地基闸裁定）：`cycleStart`
    /// 往回移 12 小时后认定的当地日历日。`cycleStart` 是入睡时刻，直接取其当地日会把凌晨入睡的夜
    /// 系统性错记到下一天；四个带二值项的特征（`steps`、`standHours`、`sleepOnsetShift`、`totalSleepTime`）
    /// 共用同一个 `indicator`，一律走这一个锚点，不许各自再算 `cycleStart` 的星期。
    /// 规格 5.2 的 WEEKEND 标签与它同源（同一张假日表），但看的是锚点日的**次日**是否休息（供急性层调阈值）。
    public static func workdayIndicator(row: FeatureRow) -> Double {
        workdayIndicator(row: row, calendar: Calendar.deterministic(offset: row.timezoneOffset))
    }

    /// 同上，日历由调用方传入（`regressors` 每天只建一个）。`calendar` 必须是 `Calendar.deterministic(offset: row.timezoneOffset)`。
    static func workdayIndicator(row: FeatureRow, calendar: Calendar) -> Double {
        if let isWorkday = row.isWorkday { return isWorkday ? 1 : 0 }
        let anchor = row.nightAnchorDate(calendar: calendar)
        // Gregorian：1 = 周日，2 = 周一，…，6 = 周五，7 = 周六
        let weekday = calendar.component(.weekday, from: anchor)
        return (2...6).contains(weekday) ? 1 : 0
    }

    /// 规格 5.1 月经周期相位（弧度，[0, 2π)）：`2π · (dayIndex mod L) / L`，`L = profile.menstrualCycleLengthDays`。
    ///
    /// 只对 `profile.sex == .female` 给相位（R-5-3）。
    /// **占位实现**：阶段 2 没有月经记录的真实锚点，相位 0 对应 dayIndex 0（周期下标，不是日历日），
    /// 只保证周期长度正确；阶段 3 接 HealthKit `menstrualFlow` 后改为以最近一次经期首日为相位 0 重新锚定
    /// （计划末尾「推迟项」）。`L` 为 nil、非有限或 ≤ 0，或 `dayIndex < 0` 时返回 nil。
    /// Task 4 `FeatureModelSpecs` 对 `L` 为 nil、0 与负数不加 Fourier 块，与这里一致；`L` 非有限的画像 Task 4 目前
    /// 仍会加块（契约修订 4 已请 Task 4 把守卫对齐为 `isFinite && > 0`），在此之前由 Task 17 构建画像时挡住。
    public static func menstrualPhase(dayIndex: Int, profile: UserProfile) -> Double? {
        guard profile.sex == .female,
              let length = profile.menstrualCycleLengthDays,
              length.isFinite, length > 0, dayIndex >= 0 else { return nil }
        let position = Double(dayIndex).truncatingRemainder(dividingBy: length)
        return (2 * Double.pi) * (position / length)
    }

    /// 锚点相位（阶段 3 Task 2）：`profile.sex == .female` 时 `anchor.phase(at: row.nightAnchorDate(calendar:))`，
    /// 日历用 `Calendar.deterministic(offset: row.timezoneOffset)`；男性档案 nil（R-5-3）。
    public static func anchoredMenstrualPhase(row: FeatureRow, profile: UserProfile, anchor: MenstrualAnchor) -> Double? {
        guard profile.sex == .female else { return nil }
        return anchoredMenstrualPhase(
            row: row, profile: profile, anchor: anchor, calendar: Calendar.deterministic(offset: row.timezoneOffset)
        )
    }

    /// 同上，日历由调用方传入。`calendar` 必须是 `Calendar.deterministic(offset: row.timezoneOffset)`。
    static func anchoredMenstrualPhase(
        row: FeatureRow, profile: UserProfile, anchor: MenstrualAnchor, calendar: Calendar
    ) -> Double? {
        guard profile.sex == .female else { return nil }
        return anchor.phase(at: row.nightAnchorDate(calendar: calendar))
    }

    // MARK: - 私有

    /// 夜间设备为 Apple Watch 时（阶段 7 车道 I T33a）没有 strain 列：只有 z(TST_t)、bedtimeShift_t 两列，已建立只看这两列的历史。
    /// 三列的值与经验矩（阶段 7 Task 14，裁定 R-P7-23）。任一列的历史统计量未建立（strain 或 TST 的 60 日窗 < 14 个有效值或样本 SD
    /// 为 0、28 日窗入睡时刻 < 14）返回 nil——与 2.11.0 同样整条不入滤波（冷启动，规格 5.6）。已建立时恒返回三列，当夜缺的列为 nil、
    /// 不用 0 填：z(strain_{t−1}) 缺于 t = 0 或前一周期 strain 缺（含占位行）；z(TST_t) 缺于当夜 TST 缺；bedtimeShift_t 缺于当夜
    /// 入睡时刻缺。齐全的列与 2.11.0 的 z 与偏移逐位相同（同一历史、同一 `zMoments` / 同一环形中位与折叠）。
    ///
    /// 车道 I T33b（裁定 R-P7-I24）：Apple 档案 `appleLoad` 为 L1 时第一列回来，是 strain 槽里的白天负荷（`FeatureRowBuilder` 填的活动能量）。
    /// 它不决定整条建立与否（只看后两列，同 T33a）：负荷的 60 日窗没建立时这一列取 0 且算已知（经验方差记 0，不边缘化），
    /// β 当夜不折扣（`frozenColumns`）；建立之后与 WHOOP 的 strain 列同一算式（当夜缺 → nil，边缘化）。
    private static func regressionColumns(
        rows: [FeatureRow], at t: Int, profile: UserProfile
    ) -> (values: [Double?], means: [Double], variances: [Double])? {
        let window = EngineParameters.Covariates.zScoreWindowCycles
        let minimum = EngineParameters.Covariates.zScoreMinimumCount

        // 规格 5.3：z(Strain_{t−1})。当夜的劳损协变量是前一周期白天的 strain，
        // 统一走 Task 1 的单一事实来源 `precedingDaytimeStrain`（R-1-1）。
        // 历史窗 rows[t−60..<t] 同样是前 60 个周期的 strain，所以这个值本身也在窗内。Apple Watch 没有这一列（T33a），L1 时是负荷列（T33b）。
        let strainMoments: (mean: Double, sd: Double)?
        let loadColumn: Bool
        switch profile.nightSource {
        case .whoop:
            let strainHistory = history(rows, before: t, window: window, \.strain)
            guard let moments = zMoments(history: strainHistory[...], minCount: minimum) else { return nil }
            strainMoments = moments
            loadColumn = false
        case .appleWatch:
            loadColumn = profile.appleLoad.addsRegressionColumn
            strainMoments = loadColumn ? loadMoments(rows: rows, at: t) : nil
        }
        // 规格 5.3：z(TST_t)。当夜主睡眠时长对前 60 个周期 z 化；当夜不在窗内。
        let sleepHistory = history(rows, before: t, window: window, \.totalSleepTime)
        guard let sleepMoments = zMoments(history: sleepHistory[...], minCount: minimum) else { return nil }
        // 规格 5.3：bedtimeShift_t，小时，带符号；参照 = 28 日环形中位入睡时刻。
        guard let bedtime = bedtimeReference(rows: rows, at: t) else { return nil }

        let sleepZ = rows[t].totalSleepTime
            .flatMap { $0.isFinite ? ($0 - sleepMoments.mean) / sleepMoments.sd : nil }
        let shift = rows[t].sleepOnset.map { shiftHours($0, offset: rows[t].timezoneOffset, median: bedtime.median) }

        // 经验矩：z 化的列按定义是均值 0、样本方差 1（历史窗用的正是自己的均值与样本 SD）；入睡偏移取窗内每个入睡时刻对同一中位的
        // 偏移——当夜 bedtimeShift 的参照分布——的均值与样本方差。
        let deviations = bedtime.window.compactMap { row in
            row.sleepOnset.map { shiftHours($0, offset: row.timezoneOffset, median: bedtime.median) }
        }
        guard let shiftMean = DeterministicStats.mean(deviations),
              let shiftVariance = sampleVariance(deviations, mean: shiftMean) else { return nil }
        guard let strainMoments else {
            // Apple L1、负荷列未建立：取 0 且算已知（β 当夜不折扣，见 `frozenColumns`）。
            if loadColumn {
                return (values: [0, sleepZ, shift], means: [0, 0, shiftMean], variances: [0, 1, shiftVariance])
            }
            return (values: [sleepZ, shift], means: [0, shiftMean], variances: [1, shiftVariance])
        }
        let strainZ = FeatureRow.precedingDaytimeStrain(rows: rows, at: t)
            .flatMap { $0.isFinite ? ($0 - strainMoments.mean) / strainMoments.sd : nil }
        return (
            values: [strainZ, sleepZ, shift],
            means: [0, 0, shiftMean],
            variances: [1, 1, shiftVariance]
        )
    }

    /// Apple 档案的负荷列（strain 槽）在 `rows[t−60..<t]` 上的 z 化统计量；没建立为 nil（车道 I T33b）。
    private static func loadMoments(rows: [FeatureRow], at t: Int) -> (mean: Double, sd: Double)? {
        let loads = history(rows, before: t, window: EngineParameters.Covariates.zScoreWindowCycles, \.strain)
        return zMoments(history: loads[...], minCount: EngineParameters.Covariates.zScoreMinimumCount)
    }

    /// 当夜 β 不折扣的回归列（车道 I T33b，裁定 R-P7-I24）：Apple 档案 L1、负荷列的 60 日窗没建立时是第 0 列；其余为空。
    private static func frozenColumns(rows: [FeatureRow], at t: Int, profile: UserProfile) -> [Int] {
        guard profile.nightSource == .appleWatch, profile.appleLoad.addsRegressionColumn,
              loadMoments(rows: rows, at: t) == nil else { return [] }
        return [0]
    }

    /// 28 日窗（`rows[max(0, t−28)..<t]`，不含当夜）与窗内入睡时刻的环形中位（本地日内秒数）；有效入睡时刻 < 14（R-5-2）为 nil。
    /// `bedtimeShiftHours` 与第三列的经验矩共用。
    private static func bedtimeReference(rows: [FeatureRow], at t: Int) -> (window: ArraySlice<FeatureRow>, median: TimeInterval)? {
        let windowStart = max(0, t - EngineParameters.Covariates.bedtimeMedianWindowCycles)
        let window = rows[windowStart..<t]
        let validCount = window.reduce(0) { $0 + ($1.sleepOnset == nil ? 0 : 1) }
        guard validCount >= EngineParameters.Covariates.bedtimeMedianMinimumCount,
              let median = medianSleepOnsetSecondsOfDay(rows: window) else { return nil }
        return (window, median)
    }

    /// 入睡时刻相对中位的偏移，小时，在环上折到 [−12, +12]（与 2.11.0 的 `bedtimeShiftHours` 同一算式）。
    private static func shiftHours(_ onset: Date, offset: TimeInterval, median: TimeInterval) -> Double {
        let current = Calendar.localSecondsOfDay(onset, offset: offset)
        return LocalClock.foldToHalfDay(current - median) / EngineParameters.Covariates.secondsPerHour
    }

    /// 样本方差（分母 n − 1），平方和从 0 起按迭代顺序累加；n < 2 为 nil。不开方再平方（那样多一次舍入）。
    private static func sampleVariance(_ xs: [Double], mean m: Double) -> Double? {
        guard xs.count >= 2 else { return nil }
        return xs.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(xs.count - 1)
    }

    /// `rows[max(0, t−window)..<t]` 里某个可选字段的非 nil 值，保持周期顺序。不看标签（R-5-2）。
    private static func history(
        _ rows: [FeatureRow], before t: Int, window: Int, _ keyPath: KeyPath<FeatureRow, Double?>
    ) -> [Double] {
        let start = max(0, t - window)
        return rows[start..<t].compactMap { $0[keyPath: keyPath] }
    }

    /// 归一到 [0, 86400)。
    private static func normalizedSecondsOfDay(_ seconds: TimeInterval) -> TimeInterval {
        let remainder = seconds.truncatingRemainder(dividingBy: EngineParameters.Covariates.secondsPerDay)
        return remainder < 0 ? remainder + EngineParameters.Covariates.secondsPerDay : remainder
    }
}
