import Foundation
import VitalsCore

/// 规格 7.3 行为层：非重叠日历周统计量上的贝叶斯斜率检验。纯函数，不看日历「今天」、不产生随机数。
///
/// 流程：`weeklyMeans` / `sleepMidpointSDByWeek` 把每日行聚合成周统计量；`evaluate` 对最近
/// `EngineParameters.Behavior.windowWeeks` 周做 value ~ 截距 + 斜率·周序 + 月份哑变量 的回归，
/// 由斜率的后验 t 分布算 P(朝坏方向)，并要求累计变化同时超过统计 MDC 与实际意义阈。
/// 星期效应不进模型：周均值本身把星期平均掉，但这只在一周 7 天齐全时精确成立；`minimumDaysPerWeek`
/// 允许 4–6 天的周进入回归，这些周的均值保留星期构成偏差，属已知近似（审查发现 7，记入方法页推迟项）。
public enum BehaviorTrendTest {

    // MARK: - 周聚合

    /// 按传入日历的 ISO 周（周一起）分组，每周取该特征非 nil、有限值的均值。每日值经
    /// `FeatureFilter.observationValue(key:row:)` 取（未打分、EXOGENOUS 等掩码与单位由它统一）。
    /// 周归属的日历锚点按特征分（R-1-1 规则 4、R-1-13）：`EngineParameters.Behavior.daytimeFeatureKeys` 用
    /// `sleepEnd`（无主睡眠退回 `cycleStart` 字面值，与 Task 5 `workdayIndicator` 的「退回」同规则）；
    /// 其余特征用 `FeatureRow.nightAnchorDate(calendar:)`（`cycleStart − 12h` 的当地日，不自己算 `cycleStart`
    /// 的日期，R-1-13 地基闸裁定）。有效天 < `minimumDaysPerWeek` 的周丢弃。结果按 `weekIndex` 升序。
    public static func weeklyMeans(rows: [FeatureRow], key: FeatureKey, calendar: Calendar) -> [WeeklyMean] {
        weeklyStatistics(rows[...], channel: .mean(key), calendar: calendar)
    }

    /// 每周睡眠中点的样本 SD（秒）。中点 = sleepOnset + (sleepEnd − sleepOnset)/2，按**该行自己的时区**取日内秒数
    /// （R-13-1），再相对 `midpointAnchorSecondsOfDay`（03:00）折到 [−12h, +12h]（跨午夜不会产生 20 小时的假差）。
    /// 规格 7.3「睡眠中点 SD +30 分钟」。周归属用 `FeatureRow.nightAnchorDate(calendar:)`（夜间特征，R-1-1 规则 4、
    /// R-1-13）。缺 onset/end 或 end ≤ onset 的夜不计入；有效夜 < `minimumDaysPerWeek` 的周丢弃。结果按 `weekIndex` 升序。
    /// 调用方以 `.sleepOnsetShift` 作 key 传给 `evaluate`（`FeatureKey` 没有中点 SD 的 case）。
    public static func sleepMidpointSDByWeek(rows: [FeatureRow], calendar: Calendar) -> [WeeklyMean] {
        weeklyStatistics(rows[...], channel: .sleepMidpointSD, calendar: calendar)
    }

    // MARK: - 行为层入口：只分组最近几个合格周（EngineRunner 第 9 步）

    /// 等于 `Array(周聚合(rows[0..<t]).suffix(windowWeeks))`，逐位相同——`evaluate` 只用最近 `windowWeeks` 个合格周，
    /// 所以这就是它看到的全部输入。平常只分组最近约 8 周的行，不再每周把 `rows[0..<t]` 从头分一遍（重放里是 O(T²/7)）。
    /// 起点由 `truncationStart` 定；它判不准时返回 0，退回全量分组。
    static func latestWeeklyStatistics(
        rows: [FeatureRow], before t: Int, channel: WeeklyChannel, calendar: Calendar
    ) -> [WeeklyMean] {
        let start = truncationStart(rows: rows, before: t, channel: channel, calendar: calendar)
        let weekly = weeklyStatistics(rows[start..<t], channel: channel, calendar: calendar)
        return Array(weekly.suffix(EngineParameters.Behavior.windowWeeks))
    }

    /// `rows[0..<t]` 里最近 `windowWeeks` 个合格周（有效天 ≥ `minimumDaysPerWeek`）所需行的起点 s0。
    ///
    /// 从 t−1 往回扫，只对进得了周聚合的行（`channel.sample` 非 nil）取周序号，按周数连续段的行数：一段结束（遇到更早的周）
    /// 时若合格就计一个，凑满 `windowWeeks` 个时，最早那个合格周 w₀ 的第一行就是 s0。截断与全量等价要两条同时成立：
    /// 1. 扫过的 `[s0, t)` 内周序号随下标单调不减——往回扫遇到更**晚**的周（行锚点不按时间排）就返回 0；
    /// 2. `[0, s0)` 里进得了聚合的行都在 w₀ 之前的周——逐行比锚点时刻与 w₀ 的起始时刻（同一日历下周序号随时刻单调，
    ///    锚点 < w₀ 起点 ⇒ 周序号 < w₀），只做 Date 比较、不调日历；有一行不满足就返回 0。
    /// 两条都成立时，`rows[s0..<t]` 分组得到的桶恰是全量分组里周序号 ≥ w₀ 的那些桶（成员与桶内顺序都相同），合格的恰好
    /// `windowWeeks` 个，与全量的 `suffix(windowWeeks)` 逐位相同。历史里凑不满 `windowWeeks` 个合格周也返回 0（本来就要全看）。
    static func truncationStart(rows: [FeatureRow], before t: Int, channel: WeeklyChannel, calendar: Calendar) -> Int {
        let windowWeeks = EngineParameters.Behavior.windowWeeks
        var lookup = WeekLookup(calendar: calendar)
        var runWeek: Int?
        var runCount = 0
        var runStart: Date?
        var qualified = 0
        var index = t - 1
        while index >= 0 {
            defer { index -= 1 }
            let row = rows[index]
            guard channel.sample(of: row) != nil, let week = lookup.weekKey(for: row, channel: channel) else { continue }
            guard let current = runWeek else {
                runWeek = week.index
                runCount = 1
                runStart = lookup.weekStart
                continue
            }
            if week.index == current {
                runCount += 1
                continue
            }
            // 往回扫遇到更晚的周：锚点不单调，截断的前提不成立。
            guard week.index < current else { return 0 }
            if isQualifyingWeek(sampleCount: runCount) {
                qualified += 1
                if qualified == windowWeeks {
                    guard let boundary = runStart,
                          prefixPrecedes(boundary, rows: rows, before: index + 1, channel: channel) else { return 0 }
                    return index + 1
                }
            }
            runWeek = week.index
            runCount = 1
            runStart = lookup.weekStart
        }
        return 0
    }

    /// `rows[0..<end]` 里进得了周聚合的行，锚点时刻都早于 `boundary`（某个周的起始零点）。
    private static func prefixPrecedes(
        _ boundary: Date, rows: [FeatureRow], before end: Int, channel: WeeklyChannel
    ) -> Bool {
        for row in rows[0..<end] where channel.sample(of: row) != nil {
            guard channel.anchorInstant(of: row) < boundary else { return false }
        }
        return true
    }

    /// 周统计量成立的样本数：≥ `minimumDaysPerWeek`，且样本 SD 要 n ≥ 2（两种统计量都要 SD）。
    private static func isQualifyingWeek(sampleCount n: Int) -> Bool {
        n >= EngineParameters.Behavior.minimumDaysPerWeek && n >= 2
    }

    /// 周聚合本体（`weeklyMeans` / `sleepMidpointSDByWeek` / `latestWeeklyStatistics` 共用）。
    /// 行按下标顺序进桶，桶按周序号升序输出；周归属走 `WeekLookup` 的区间缓存（与逐行 `weekKey` 逐位相同）。
    static func weeklyStatistics(
        _ rows: ArraySlice<FeatureRow>, channel: WeeklyChannel, calendar: Calendar
    ) -> [WeeklyMean] {
        var lookup = WeekLookup(calendar: calendar)
        var buckets: [Int: WeekBucket] = [:]
        for row in rows {
            guard let value = channel.sample(of: row), let week = lookup.weekKey(for: row, channel: channel) else { continue }
            buckets[week.index, default: WeekBucket(month: week.month)].values.append(value)
        }
        // 字典无序：先按周序号排序再遍历，保证结果确定
        return buckets.keys.sorted().compactMap { index -> WeeklyMean? in
            guard let bucket = buckets[index] else { return nil }
            let n = bucket.values.count
            guard n >= EngineParameters.Behavior.minimumDaysPerWeek else { return nil }
            switch channel {
            case .mean:
                guard let mean = DeterministicStats.mean(bucket.values),
                      let sd = DeterministicStats.sampleSD(bucket.values) else { return nil }
                return WeeklyMean(
                    weekIndex: index, value: mean, sampleCount: n, month: bucket.month,
                    standardError: sd / Double(n).squareRoot()
                )
            case .sleepMidpointSD:
                guard let sd = DeterministicStats.sampleSD(bucket.values) else { return nil }
                // 样本 SD 的标准误 ≈ s / √(2(n−1))（正态近似）
                let standardError = sd / (2 * Double(n - 1)).squareRoot()
                return WeeklyMean(weekIndex: index, value: sd, sampleCount: n, month: bucket.month, standardError: standardError)
            }
        }
    }

    // MARK: - 斜率检验

    /// 规格 7.3：≥4 个独立周，P(斜率朝坏方向) > 0.95，且 |累计变化| > max(MDC, 实际意义阈)。
    ///
    /// 模型：value_t = a + b·t + Σ_m c_m·[month_t == m]，t = 0…n−1 是窗内周序（被丢弃的周会被压缩，斜率单位是
    /// 「每个保留下来的周」）。月份哑变量只对窗内出现的月份加（最早周的月份为参照），且只在残差自由度
    /// n − p ≥ `minimumResidualDegreesOfFreedom` 时加（R-13-1）。
    /// 先验为参考先验（β 平坦、σ² ∝ 1/σ²，R-13-1）：后验 b | y ~ t_{n−p}(b̂, s²·(XᵀX)⁻¹_bb)，s² = RSS/(n−p)
    /// （Gelman 等 BDA3 §14.2），与 OLS t 检验一致。
    /// 累计变化 = b̂·(n − 1)。MDC = `LongTerm.mdcMultiplier` × 窗内各周 `standardError` 的均值（R-13-2）。
    /// `practicalThreshold` 只取幅值，方向由 `isDeclineAdverse(for:)` 决定。
    /// 返回 nil：周数 < `minimumWeeks`、weekIndex 重复、任一统计量非有限、设计矩阵不可分解、或任一门未过。
    public static func evaluate(key: FeatureKey, weekly: [WeeklyMean], practicalThreshold: Double) -> BehaviorFinding? {
        let sorted = weekly.sorted { $0.weekIndex < $1.weekIndex }
        guard zip(sorted, sorted.dropFirst()).allSatisfy({ $0.weekIndex < $1.weekIndex }) else { return nil }
        let window = Array(sorted.suffix(EngineParameters.Behavior.windowWeeks))
        let n = window.count
        guard n >= EngineParameters.Behavior.minimumWeeks,
              window.allSatisfy({ $0.value.isFinite && $0.standardError.isFinite }) else { return nil }

        let dummyMonths = monthDummies(for: window)
        let p = 2 + dummyMonths.count
        // 设计矩阵 X（n×p，行优先）：[1, t, d_1 … d_m]
        var design: [Double] = []
        design.reserveCapacity(n * p)
        for (t, week) in window.enumerated() {
            design.append(1)
            design.append(Double(t))
            for month in dummyMonths {
                design.append(week.month == month ? 1 : 0)
            }
        }
        guard let posterior = slopePosterior(design: design, rows: n, columns: p, y: window.map(\.value)),
              posterior.slope.isFinite, posterior.scale.isFinite else { return nil }

        let declineIsAdverse = isDeclineAdverse(for: key)
        let probability: Double
        if posterior.scale > 0 {
            // P(b < 0) = T_df(−b̂/scale)；P(b > 0) = T_df(b̂/scale)
            let standardized = posterior.slope / posterior.scale
            probability = DeterministicStats.studentTCDF(
                declineIsAdverse ? -standardized : standardized, df: posterior.degreesOfFreedom
            )
        } else if posterior.slope == 0 {
            probability = 0.5
        } else {
            // 残差恰为零的退化情形（只会出现在合成数据）：后验集中在 b̂ 上
            probability = (posterior.slope < 0) == declineIsAdverse ? 1 : 0
        }
        guard probability.isFinite else { return nil }

        let cumulative = posterior.slope * Double(n - 1)
        guard let sem = DeterministicStats.mean(window.map(\.standardError)) else { return nil }
        let mdc = EngineParameters.LongTerm.mdcMultiplier * sem
        let threshold = max(mdc, abs(practicalThreshold))
        guard probability > EngineParameters.Behavior.probabilityThreshold, abs(cumulative) > threshold else { return nil }

        return BehaviorFinding(
            key: key, slopePerWeek: posterior.slope, probabilityDeclining: probability,
            cumulativeChange: cumulative, weeks: n
        )
    }

    /// 该特征「下降」是否为坏方向。规格 7.3 的两个通道：步数下降为坏，睡眠中点 SD（key `.sleepOnsetShift`）上升为坏；
    /// 其余键按生理意义补全（供未来通道与文案），switch 穷举 `FeatureKey`（R-13-2）。
    public static func isDeclineAdverse(for key: FeatureKey) -> Bool {
        switch key {
        case .steps, .standHours, .walkingSpeed, .vo2Max, .lnRMSSD, .totalSleepTime, .spo2:
            true
        case .sleepRHR, .respiratoryRate, .skinTemp, .sleepOnsetShift:
            false
        }
    }

    // MARK: - 内部（@testable 可见）

    struct WeekKey: Equatable {
        let index: Int
        let month: Int
    }

    /// 周聚合的两种通道：某特征的周均值（`weeklyMeans`），或睡眠中点的周样本 SD（`sleepMidpointSDByWeek`）。
    enum WeeklyChannel: Equatable {
        case mean(FeatureKey)
        case sleepMidpointSD

        /// 该行进入周聚合的样本值；nil = 不进（观测缺失或非有限；中点缺 onset/end 或 end ≤ onset）。
        func sample(of row: FeatureRow) -> Double? {
            switch self {
            case .mean(let key):
                guard let value = FeatureFilter.observationValue(key: key, row: row), value.isFinite else { return nil }
                return value
            case .sleepMidpointSD:
                return BehaviorTrendTest.foldedSleepMidpoint(row: row)
            }
        }

        /// 周归属用夜间锚点（`nightAnchorDate`）还是起床时刻（`calendarAnchor` 的白天分支）。
        var usesNightAnchor: Bool {
            switch self {
            case .mean(let key): !EngineParameters.Behavior.daytimeFeatureKeys.contains(key)
            case .sleepMidpointSD: true
            }
        }

        /// 判周归属用的时刻：白天特征就是日历锚点本身；夜间特征是取当地零点之前的 `cycleStart − 12h`。
        /// 周界落在当地零点，所以它与 `nightAnchorDate`（它所在当地日的零点）总在同一周。
        func anchorInstant(of row: FeatureRow) -> Date {
            usesNightAnchor ? row.nightAnchorInstant : (row.sleepEnd ?? row.cycleStart)
        }
    }

    /// 周归属的单元素区间缓存：记住上一次算出的 ISO 周区间 [start, end) 与它的 `WeekKey`，锚点时刻落在区间里的行
    /// 不再调日历；没落进去才按 `weekKey(of: 日历锚点)` 原式重算并换区间。区间由 `dateInterval(of: .weekOfYear)`
    /// 给出，同一区间内所有时刻的 (yearForWeekOfYear, weekOfYear) 与周一的月份都相同，所以与逐行 `weekKey` 逐位相同。
    /// 区间的起止是当地零点：夜间锚点用 `cycleStart − 12h` 判归属，与取零点后的 `nightAnchorDate` 判定等价。
    struct WeekLookup {
        let calendar: Calendar
        private var span: (start: Date, end: Date, key: WeekKey)?

        init(calendar: Calendar) {
            self.calendar = calendar
        }

        /// 最近一次 `weekKey(for:channel:)` 所在周的起始时刻；该周的区间取不到时为 nil。
        var weekStart: Date? { span?.start }

        mutating func weekKey(for row: FeatureRow, channel: WeeklyChannel) -> WeekKey? {
            let instant = channel.anchorInstant(of: row)
            if let span, instant >= span.start, instant < span.end {
                return span.key
            }
            let date = channel.usesNightAnchor ? row.nightAnchorDate(calendar: calendar) : instant
            guard let index = BehaviorTrendTest.isoWeekIndex(of: date, calendar: calendar) else {
                span = nil
                return nil
            }
            let interval = calendar.dateInterval(of: .weekOfYear, for: date)
            let key = WeekKey(index: index, month: calendar.component(.month, from: interval?.start ?? date))
            span = interval.map { (start: $0.start, end: $0.end, key: key) }
            return key
        }
    }

    struct SlopePosterior: Equatable {
        let slope: Double
        let scale: Double
        let degreesOfFreedom: Double
    }

    /// 周归属的日历锚点（R-1-1 规则 4、R-1-13）：白天特征用起床时刻，无主睡眠退回 `cycleStart` 字面值
    /// （与 `calendarTimezoneDecidesWeek` 锁定的行为一致：这个退回分支不经 `nightAnchorDate`，因为它测的是
    /// 「传入日历决定周」而不是「夜间锚点」）；其余（夜间）特征用 `row.nightAnchorDate(calendar:)`，
    /// 不自己用 `calendar.dateComponents` 直接算 `cycleStart` 的日期（R-1-13）。
    static func calendarAnchor(for key: FeatureKey, row: FeatureRow, calendar: Calendar) -> Date {
        if EngineParameters.Behavior.daytimeFeatureKeys.contains(key) {
            return row.sleepEnd ?? row.cycleStart
        }
        return row.nightAnchorDate(calendar: calendar)
    }

    /// ISO 周序号 = yearForWeekOfYear × 100 + weekOfYear（`Calendar.deterministic` 钉了周一起、首周 ≥4 天，R-2-1）。
    /// 周分组（`weekKey`）与 `EngineRunner` 第 9 步的「新周」判定共用这一个公式，改周规则只改这里。
    /// 同一个固定偏移日历下它随时刻单调不减（年×100 保持 (年, 周) 的字典序）。
    static func isoWeekIndex(of date: Date, calendar: Calendar) -> Int? {
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        guard let year = components.yearForWeekOfYear, let week = components.weekOfYear else { return nil }
        return year * 100 + week
    }

    /// 某时刻所在的 ISO 周序号与该周第一天（周一）的月份。
    /// `dateInterval(of: .weekOfYear)` 对 gregorian 日历不会为 nil；万一为 nil 就退回该时刻自己的月份。
    static func weekKey(of date: Date, calendar: Calendar) -> WeekKey? {
        guard let index = isoWeekIndex(of: date, calendar: calendar) else { return nil }
        let firstDay = calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? date
        return WeekKey(index: index, month: calendar.component(.month, from: firstDay))
    }

    /// 睡眠中点相对 03:00 锚点的折返偏移（秒），范围 [−43200, +43200]（`LocalClock.foldToHalfDay`）。缺 onset/end 或 end ≤ onset 返回 nil。
    static func foldedSleepMidpoint(row: FeatureRow) -> TimeInterval? {
        guard let onset = row.sleepOnset, let end = row.sleepEnd, end > onset else { return nil }
        let midpoint = onset.addingTimeInterval(end.timeIntervalSince(onset) / 2)
        let seconds = Calendar.localSecondsOfDay(midpoint, offset: row.timezoneOffset)
        return LocalClock.foldToHalfDay(seconds - EngineParameters.Behavior.midpointAnchorSecondsOfDay)
    }

    /// 窗内出现的月份按首次出现顺序，去掉最早周的月份（参照）后就是哑变量列表；
    /// 若加入后残差自由度不足 `minimumResidualDegreesOfFreedom`，返回空（不加月份项）。
    static func monthDummies(for window: [WeeklyMean]) -> [Int] {
        var months: [Int] = []
        for week in window where !months.contains(week.month) {
            months.append(week.month)
        }
        let dummies = Array(months.dropFirst())
        let residualDF = window.count - 2 - dummies.count
        return residualDF >= EngineParameters.Behavior.minimumResidualDegreesOfFreedom ? dummies : []
    }

    /// 参考先验下的线性回归后验（Gelman 等 BDA3 §14.2）：
    /// β̂ = (XᵀX)⁻¹Xᵀy，s² = Σ(y − Xβ̂)²/(n − p)，β_j | y ~ t_{n−p}(β̂_j, s²·(XᵀX)⁻¹_jj)。
    /// 只返回第 1 列（斜率）的边际。XᵀX 用 Cholesky 求解，不显式求逆；RSS 由残差直接平方求和（不做 yᵀy − β̂ᵀXᵀy 的抵消）。
    /// n ≤ p、维度不符或 XᵀX 非正定返回 nil。
    static func slopePosterior(design x: [Double], rows n: Int, columns p: Int, y: [Double]) -> SlopePosterior? {
        guard p >= 2, n > p, x.count == n * p, y.count == n else { return nil }
        var gram = [Double](repeating: 0, count: p * p)
        var rhs = [Double](repeating: 0, count: p)
        for r in 0..<n {
            for i in 0..<p {
                let xi = x[r * p + i]
                rhs[i] += xi * y[r]
                for j in 0..<p {
                    gram[i * p + j] += xi * x[r * p + j]
                }
            }
        }
        guard let beta = choleskySolve(gram, dimension: p, rhs) else { return nil }
        var unit = [Double](repeating: 0, count: p)
        unit[1] = 1
        guard let inverseColumn = choleskySolve(gram, dimension: p, unit) else { return nil }

        var residualSumOfSquares = 0.0
        for r in 0..<n {
            var fitted = 0.0
            for i in 0..<p {
                fitted += x[r * p + i] * beta[i]
            }
            let residual = y[r] - fitted
            residualSumOfSquares += residual * residual
        }
        let degreesOfFreedom = Double(n - p)
        let variance = max(0, residualSumOfSquares / degreesOfFreedom * inverseColumn[1])
        return SlopePosterior(slope: beta[1], scale: variance.squareRoot(), degreesOfFreedom: degreesOfFreedom)
    }

    /// 对称正定矩阵的 Cholesky 分解求解 A x = b。A 行优先扁平 p×p。非正定（对角主元 ≤ 0）返回 nil。
    static func choleskySolve(_ a: [Double], dimension p: Int, _ b: [Double]) -> [Double]? {
        var lower = [Double](repeating: 0, count: p * p)
        for i in 0..<p {
            for j in 0...i {
                var sum = a[i * p + j]
                for k in 0..<j {
                    sum -= lower[i * p + k] * lower[j * p + k]
                }
                if i == j {
                    guard sum > 0 else { return nil }
                    lower[i * p + i] = sum.squareRoot()
                } else {
                    lower[i * p + j] = sum / lower[j * p + j]
                }
            }
        }
        // 前代：L z = b
        var z = [Double](repeating: 0, count: p)
        for i in 0..<p {
            var sum = b[i]
            for k in 0..<i {
                sum -= lower[i * p + k] * z[k]
            }
            z[i] = sum / lower[i * p + i]
        }
        // 回代：Lᵀ x = z
        var solution = [Double](repeating: 0, count: p)
        for i in stride(from: p - 1, through: 0, by: -1) {
            var sum = z[i]
            for k in (i + 1)..<p {
                sum -= lower[k * p + i] * solution[k]
            }
            solution[i] = sum / lower[i * p + i]
        }
        return solution
    }

    // MARK: - 私有

    private struct WeekBucket {
        let month: Int
        var values: [Double] = []
    }
}
