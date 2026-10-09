import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// 把库里的东西组装成周更器的输入（规格 6.3 五指标的观测摘要 + 6.4 校准中的五个计数）。纯函数，不读时钟、不读库。
///
/// 五指标的来源（阶段 3 Task 11 契约）：
/// - **sleepRHR / walkingSpeed**：最新一份带该特征的 `DailyEngineOutput` 的 DLM 水平；posteriorSD = 90% 可信区间半宽 ÷ 1.645
///   （`AgeParameters.Status.levelPosteriorSD`，与状态项同一换算）。**要有观测**（实地核对 1，AgeEngine 3.3.0）：DLM 对从没观测过的
///   特征照样逐日输出水平（就是冷启动先验，每周同一个偏离），不能当成测量。输出里一次观测都没有（`deviationFromLevel` 全 nil）→ 不出现
///   （标灰，不进中心与区间）；有过观测但不够 → `isStale`（标灰、years = 0、不进区间，偏离只作信息）：步速要近 8 周里 ≥4 周有样本
///   （规格 6.3「样本 ≥4 周」，与校准门同一个数 `walkingSpeedWeeks`）；睡眠 RHR 要近 `sleepRHRStaleAfterRows` 行里有观测。
/// - **vo2Max**：近 `vo2MaxWindowDays` 日合格 Apple 样本（有限且在 `AgeParameters.Metric.VO2Max.clampRange` 内）的均值；
///   posteriorSD = 单样本 SD / √n；`isStale` = 近 `AgeParameters.Metric.VO2Max.staleAfterDays` 日无样本；窗内一条都没有则不出现。
///   阶段 7 Task 7（AgeEngine 3.5.0）：高温锻炼后的样本不进均值（`heatExcluded`，留痕、不改样本值），单样本 SD 按人估（`vo2SampleSD`，
///   不足 8 个样本时仍是 `vo2MaxSampleSD` 1.2）——见 `AgeInputsBuilder+VO2.swift`。校准门的计数不看剔除。
///   传入的样本可以是全部历史（`AgeService` 传的就是）：观测只用 60 日窗，校准门另数累计合格条数（「窗内 ≥1 且累计 ≥3」）。
/// - **sleepRegularity**：`SleepRegularityIndex` 从近 `sriWindowDays` 日睡眠算 5 个周值（最近一窗以昨天为末日，逐窗前推 7 天），
///   `smoothed` 取最近 4 个非 nil 周的均值；posteriorSD = 同样这 4 个周值的样本 SD ÷ √4（与均值同一窗）；不足 4 个有效周则不出现。
///   阶段 7 Task 6（AgeEngine 3.4.0）起周值是覆盖感知的（睡眠日栅格、只比两日都覆盖的分钟、可比对 ≥ 4，裁定 R-P7-7）：周界、传入的睡眠与
///   校准门的「SRI 有效周」口径都不变，只是函数语义换了——没戴的夜不再被算成清醒，漏戴较多的周可能 nil（可比对不足）。
/// - **systolicBP**（2026-10-08 接上，规格 4.2「仅当用户有袖带且 30 日内 ≥3 次读数」、6.3 血压行）：近 `systolicWindowDays` 日的收缩压读数
///   ≥ `systolicMinimumReadings` 次 → 均值；posteriorSD = 同窗读数的样本 SD（不低于 `systolicReadingSDFloor`）÷ √n；不够 3 次则不出现
///   （不标灰：血压不是持续测的量，没量就是没有）。读数来自任何来源（`HealthSummarising.systolicBloodPressureSamples`）。
/// - **高血压提示事件**（规格 6.3 末行）：近 `AgeParameters.Hypertension.recentWindowDays` 日内有 Apple Watch 的提示事件 →
///   `hasRecentHypertensionEvent`（不改中心值，区间上界 +2 岁）。
/// 校准偏置：`settings.vo2MaxCalibrationOffset`（设置页填校准值时一次算好）优先；没存但有校准值时按当前 60 日均值临时算——
/// 只是首周过渡，Task 15 设置页要在写入校准值时调 `vo2MaxCalibrationOffset(calibration:samples:now:)` 存下来。
/// 校准门的累计打分夜数与首个打分周期由 `scoredNights(ledger:cycles:recoveries:now:)` 按账本增量算好传入，不再整表建行。
public enum AgeInputsBuilder {
    /// 规格 6.3：VO2 max 取 60 日均值。
    public static let vo2MaxWindowDays = 60
    /// 裁定值，规格未给：单条 Apple VO2 max 估计的观测 SD（简报「posteriorSD = 1.2/√n」）。（2026-09-19）
    /// 阶段 7 Task 7 起是个体 SD 的缺省值与下界（样本不足 8 个时用它；`vo2SampleSD`）。
    public static let vo2MaxSampleSD: Double = 1.2
    /// 规格 6.3 SRI 行：7 天窗后 4 周平滑 → 5 个连续窗覆盖 35 天。
    public static let sriWindowDays = 35
    /// SRI 周窗数（= sriWindowDays / 7）。
    public static let sriWeekCount = 5
    /// 规格 6.5 末条：个体内相关用最近 90 天的日级 d_t。
    public static let correlationWindowDays = 90
    /// 规格 4.2 血压行：收缩压读数的窗（日）。
    public static let systolicWindowDays = 30
    /// 规格 4.2 血压行：窗内至少这么多次读数才进年龄。
    public static let systolicMinimumReadings = 3
    /// 裁定值，规格未给（2026-10-08）：单次读数 SD 的下限（mmHg）。读数恰好都一样时样本 SD 是 0，区间会窄得不真实；取血压的显示 MCID
    /// 5 mmHg（`AgeParameters.Display` 的血压一行）——袖带本身的精度约 ±3 mmHg，日间变异更大。
    public static let systolicReadingSDFloor: Double = 5
    /// 裁定值，规格未给（实地核对 1，2026-09-24）：睡眠 RHR 的 DLM 水平近这么多行（引擎的天）里没有一次观测 → 标灰（`isStale`）。
    /// 与规格 6.4「VO2 max 超过 4 周无合格样本时该项贡献标灰」同一时长；README 设计原则「绝不用旧值冒充今日值」。
    public static let sleepRHRStaleAfterRows = 28
    /// 裁定值，规格未给：周期开始这么多天后，它的 recovery 打分状态视为定稿，记进 `ScoredNightsLedger` 不再重读。
    /// WHOOP 打分在数小时内完成，补拉与重评在数天内；取 60 天（与 VO2 max 窗同长）留足余量。（2026-09-22）
    public static let scoredNightsSettleDays = 60

    /// 打分夜的增量账本（`AgeService` 存在 `_ageWeekly` 负载里；版本不等或解不开时从 `empty` 整表重建）。
    ///
    /// 校准门的累计打分夜数与首个打分周期只随新周期单调变化，每周整表取全部周期与 recovery 只为这两个数，用得越久越贵。
    /// 账本把开始早于 `settledBefore` 的周期记成定稿：周更只需取 `settledBefore` 之后开始的周期与它们的 recovery。
    ///
    /// 定稿假设不成立的路径（「历史突然变多」）与接线（审查第三步 S1 第 5 条核对后）：
    /// - **备份导入**（`VitalsStore.importEnvelope`，把更早的观测并进已有的库，不碰派生状态行）与规格 11.3 的**首次启动回填
    ///   90 天**（`BackfillService`）：都会把开始早于 `settledBefore` 的周期写进库。账本记下记账时库里「开始早于 `settledBefore` 的周期行数」
    ///   （`observedCyclesBefore`，`AgeService` 在周更时数、存）；下次周更先数一遍，对不上就从 `empty` 整表重建一次
    ///   （`AgeService.verifiedLedger`）。不依赖调用方记得作废。回填另外在完成时作废本周的 `_ageWeekly`（估计连同账本），
    ///   只是让重建提前到回填完成后的第一次结算，而不是等下一个周更（`SettlementBackfillTests` 的端到端测试钉住：同一周重算、
    ///   打分夜从薄历史的计数变成整表计数）。
    /// - **追赶**（`CatchUpPlanner`）碰不到账本：分页追赶从库里最后一个已闭合周期的 `start`（或 now − 90 天、此时库里在窗外的
    ///   周期已离开 app 超过 92 天）起拉，而账本边界 = 上次周更时刻 − 60 天，早于那个已闭合周期（它在上次周更前后就在库里）；
    ///   补拉 recovery 只看近 14 天。
    /// 数行数兜不住的：导入只把某个旧周期的 recovery 换成更新的版本（周期数不变）。只影响首次解除校准中的时点与事件里的计数
    /// （解除后由 `WeeklyAgeUpdater` 锁存），直到下一次 `AgeEngine.version` 升级让 `_ageWeekly` 过期、整表重建。
    /// 账本不看写入时刻（`RawObservation.fetchedAt`），因为 `VitalsStore` 没有按写入时刻取周期的查询。
    public struct ScoredNightsLedger: Sendable, Equatable, Codable {
        /// 开始时刻早于它的周期已记账。
        public let settledBefore: Date
        /// 已记账周期里打分的夜数。
        public let settledScoredNights: Int
        /// 已记账周期里最早的打分周期开始时刻；还没有则 nil。
        public let settledFirstScoredStart: Date?
        /// 记账时库里开始早于 `settledBefore` 的周期行数（`VitalsStore.observationCount(kind: .cycle, before:)`）；
        /// nil = 没数过（纯函数 `scoredNights` 的产出、审查第三步之前存下的账本）。下次周更数出来不相等就整表重建。
        public let observedCyclesBefore: Int?

        /// 空账本：什么都没记，下一次周更整表取。
        public static let empty = ScoredNightsLedger(settledBefore: .distantPast, settledScoredNights: 0, settledFirstScoredStart: nil)

        public init(
            settledBefore: Date, settledScoredNights: Int, settledFirstScoredStart: Date?, observedCyclesBefore: Int? = nil
        ) {
            precondition(settledScoredNights >= 0, "settledScoredNights 不能为负")
            self.settledBefore = settledBefore
            self.settledScoredNights = settledScoredNights
            self.settledFirstScoredStart = settledFirstScoredStart
            self.observedCyclesBefore = observedCyclesBefore
        }

        /// 同一本账，记上数过的行数。
        public func counting(observedCyclesBefore count: Int) -> ScoredNightsLedger {
            ScoredNightsLedger(
                settledBefore: settledBefore, settledScoredNights: settledScoredNights,
                settledFirstScoredStart: settledFirstScoredStart, observedCyclesBefore: count
            )
        }
    }

    /// 账本之后开始的周期（`start ≥ ledger.settledBefore`；更早的忽略）逐个判打分，加上账本得累计打分夜数与首个打分周期开始时刻；
    /// 开始早于 `now − scoredNightsSettleDays` 的周期并进新账本（`settledBefore` 只前移）。
    /// 打分与引擎行同一口径（`FeatureRow.isScored`：recovery 存在且已打分）；空账本 + 全部周期 = 旧的整表 `rows.filter(\.isScored)`。
    public static func scoredNights(
        ledger: ScoredNightsLedger,
        cycles: [CycleRecord],
        recoveries: [CycleID: RecoveryRecord],
        now: Date
    ) -> (count: Int, firstScoredCycleStart: Date?, ledger: ScoredNightsLedger) {
        let settleBefore = max(ledger.settledBefore, now.addingTimeInterval(-TimeInterval(scoredNightsSettleDays) * 86_400))
        var count = ledger.settledScoredNights
        var first = ledger.settledFirstScoredStart
        var settledCount = ledger.settledScoredNights
        var settledFirst = ledger.settledFirstScoredStart
        for cycle in cycles where cycle.start >= ledger.settledBefore {
            let row = FeatureRow(cycle: cycle, mainSleep: nil, recovery: recoveries[cycle.cycleID], labels: [])
            guard row.isScored else { continue }
            count += 1
            first = min(first ?? cycle.start, cycle.start)
            if cycle.start < settleBefore {
                settledCount += 1
                settledFirst = min(settledFirst ?? cycle.start, cycle.start)
            }
        }
        let next = ScoredNightsLedger(settledBefore: settleBefore, settledScoredNights: settledCount, settledFirstScoredStart: settledFirst)
        return (count, first, next)
    }

    public static func inputs(
        profile: UserProfile,
        settings: ProfileSettings,
        outputs: [DailyEngineOutput],
        scoredNights: Int,
        firstScoredCycleStart: Date?,
        appleDailies: [AppleDailyRecord],
        vo2MaxSamples: [(date: Date, value: Double)],
        sleeps: [SleepRecord],
        workouts: [WorkoutRecord] = [],
        systolicSamples: [(date: Date, value: Double)] = [],
        hypertensionEvents: [Date] = [],
        now: Date,
        calendar: Calendar
    ) -> (inputs: AgeInputs, gate: CalibrationGateInputs) {
        var metrics: [AgeMetric: MetricObservation] = [:]
        let ordered = outputs.sorted { $0.dayIndex < $1.dayIndex }
        let speedWeeks = walkingSpeedWeeks(appleDailies: appleDailies, now: now, calendar: calendar)

        if let rhr = observedLevel(.sleepRHR, outputs: ordered, isSufficient: hasRecentObservation(.sleepRHR, outputs: ordered)) {
            metrics[.sleepRHR] = rhr
        }
        let speedSufficient = speedWeeks >= AgeParameters.Display.CalibrationExit.walkingSpeedWeeks
        if let speed = observedLevel(.walkingSpeed, outputs: ordered, isSufficient: speedSufficient) {
            metrics[.walkingSpeed] = speed
        }

        let vo2 = qualifiedVO2Samples(vo2MaxSamples, now: now)
        // 阶段 7 Task 7：高温剔除只动均值的样本集；个体 SD 用剔除后的近 180 天样本。
        let evidence = vo2Evidence(samples: vo2MaxSamples, workouts: workouts, now: now)
        let vo2ForMean = removingExcluded(vo2, exclusions: evidence.exclusions)
        if let observation = vo2MaxObservation(vo2ForMean, now: now, sampleSD: evidence.sampleSD) { metrics[.vo2Max] = observation }

        let weekly = sriWeeklyValues(sleeps: sleeps, now: now, calendar: calendar)
        if let sri = sriObservation(weekly: weekly) { metrics[.sleepRegularity] = sri }

        if let systolic = systolicObservation(systolicSamples, now: now) { metrics[.systolicBP] = systolic }

        let offset = settings.vo2MaxCalibrationOffset
            ?? settings.vo2MaxCalibration.flatMap { vo2MaxCalibrationOffset(calibration: $0, samples: vo2ForMean, now: now) }

        let inputs = AgeInputs(
            profile: profile,
            metrics: metrics,
            vo2MaxCalibrationOffset: offset,
            sleepRHRReferenceOverride: settings.sleepRHRReferenceOverride,
            hasRecentHypertensionEvent: hasRecentHypertensionEvent(hypertensionEvents, now: now)
        )
        let gate = CalibrationGateInputs(
            vo2MaxSamples: recentCount(vo2, since: now.addingTimeInterval(-sampleWindow)),
            vo2MaxSamplesTotal: cumulativeVO2SampleCount(vo2MaxSamples, now: now),
            scoredNights: scoredNights,
            sriValidWeeks: weekly.count,
            walkingSpeedWeeks: speedWeeks,
            daysSinceFirstScored: daysSinceFirstScored(firstScoredCycleStart: firstScoredCycleStart, now: now, calendar: calendar)
        )
        return (inputs, gate)
    }

    /// 规格 6.3：校准偏置 = 实验室值 − 同期 Apple 60 日均值。窗内没有样本 → nil（没有均值可减）。
    public static func vo2MaxCalibrationOffset(calibration: Double, samples: [(date: Date, value: Double)], now: Date) -> Double? {
        let qualified = qualifiedVO2Samples(samples, now: now)
        guard calibration.isFinite, let mean = DeterministicStats.mean(qualified.map(\.value)) else { return nil }
        return calibration - mean
    }

    /// 状态项的 ρ：≥42 对时用自身估计（|r| 钳 [0, 0.9]），否则规格默认 0.5。
    public static func intraIndividualCorrelation(outputs: [DailyEngineOutput]) -> Double {
        StatusItem.intraIndividualCorrelation(outputs: outputs) ?? AgeParameters.Status.defaultIntraCorrelation
    }

    // MARK: - 私有

    private static var sampleWindow: TimeInterval {
        TimeInterval(AgeParameters.Display.CalibrationExit.sampleWindowDays) * 86_400
    }

    /// DLM 水平进年龄的观测摘要（类型注释「要有观测」）：`outputs`（按 dayIndex 升序）里该特征一次观测都没有 → nil；
    /// 有过但 `isSufficient` 为 false → `isStale`；否则照 `levelObservation`。
    static func observedLevel(_ key: FeatureKey, outputs: [DailyEngineOutput], isSufficient: Bool) -> MetricObservation? {
        guard outputs.contains(where: { $0.features[key]?.deviationFromLevel != nil }),
              let level = levelObservation(key, outputs: outputs) else { return nil }
        guard !isSufficient else { return level }
        return MetricObservation(value: level.value, posteriorSD: level.posteriorSD, isStale: true)
    }

    /// 最新一行往回 `sleepRHRStaleAfterRows` 行（含最新一行）里有该特征的观测。`outputs` 按 dayIndex 升序。
    static func hasRecentObservation(_ key: FeatureKey, outputs: [DailyEngineOutput]) -> Bool {
        guard let latest = outputs.last?.dayIndex,
              let observed = outputs.last(where: { $0.features[key]?.deviationFromLevel != nil })?.dayIndex else { return false }
        return latest - observed < sleepRHRStaleAfterRows
    }

    /// 最新一份带该特征的输出的水平与水平后验 SD（`AgeParameters.Status.levelPosteriorSD`，负数或非有限按 0）。
    static func levelObservation(_ key: FeatureKey, outputs: [DailyEngineOutput]) -> MetricObservation? {
        guard let latest = outputs.last(where: { $0.features[key] != nil }),
              let feature = latest.features[key], feature.level.isFinite else { return nil }
        let sd = max(0, AgeParameters.Status.levelPosteriorSD(levelInterval: feature.levelInterval))
        return MetricObservation(value: feature.level, posteriorSD: sd.isFinite ? sd : 0)
    }

    /// 窗内（`now` 前 60 天，含两端）、有限、在可信范围内的样本，按时刻升序。
    /// 阶段 4b Task 16 提为 `public`：动作引擎的 W（VO2 max 超 4 周无合格样本、W 的采纳要窗内合格样本）用同一合格口径，不另写。
    public static func qualifiedVO2Samples(_ samples: [(date: Date, value: Double)], now: Date) -> [(date: Date, value: Double)] {
        let windowStart = now.addingTimeInterval(-TimeInterval(vo2MaxWindowDays) * 86_400)
        let range = AgeParameters.Metric.VO2Max.clampRange
        return samples
            .filter { $0.date >= windowStart && $0.date <= now && $0.value.isFinite && range.contains($0.value) }
            .sorted { $0.date < $1.date }
    }

    /// 校准门的 VO2 max 累计条数：传入样本里不晚于 `now`、有限且在可信范围内的条数（不限 60 日窗）。
    static func cumulativeVO2SampleCount(_ samples: [(date: Date, value: Double)], now: Date) -> Int {
        let range = AgeParameters.Metric.VO2Max.clampRange
        return samples.filter { $0.date <= now && $0.value.isFinite && range.contains($0.value) }.count
    }

    static func vo2MaxObservation(
        _ qualified: [(date: Date, value: Double)], now: Date, sampleSD: Double = vo2MaxSampleSD
    ) -> MetricObservation? {
        guard let mean = DeterministicStats.mean(qualified.map(\.value)) else { return nil }
        let staleStart = now.addingTimeInterval(-TimeInterval(AgeParameters.Metric.VO2Max.staleAfterDays) * 86_400)
        return MetricObservation(
            value: mean,
            posteriorSD: sampleSD / Double(qualified.count).squareRoot(),
            isStale: recentCount(qualified, since: staleStart) == 0
        )
    }

    /// 收缩压的观测（类型注释 systolicBP）：近 `systolicWindowDays` 日、不晚于 `now` 的有限读数 ≥ `systolicMinimumReadings` 次 → 均值，
    /// posteriorSD = max(样本 SD, `systolicReadingSDFloor`) ÷ √n；不够为 nil。截断由 AgeEngine 按 `SystolicBP.clampRange` 做。
    static func systolicObservation(_ samples: [(date: Date, value: Double)], now: Date) -> MetricObservation? {
        let start = now.addingTimeInterval(-TimeInterval(systolicWindowDays) * 86_400)
        let readings = samples.filter { $0.date >= start && $0.date <= now && $0.value.isFinite }.map(\.value)
        guard readings.count >= systolicMinimumReadings, let mean = DeterministicStats.mean(readings) else { return nil }
        let spread = max(DeterministicStats.sampleSD(readings) ?? 0, systolicReadingSDFloor)
        return MetricObservation(value: mean, posteriorSD: spread / Double(readings.count).squareRoot())
    }

    /// 规格 6.3：近 `AgeParameters.Hypertension.recentWindowDays` 日内（不晚于 `now`）有一次提示事件。
    static func hasRecentHypertensionEvent(_ events: [Date], now: Date) -> Bool {
        let start = now.addingTimeInterval(-TimeInterval(AgeParameters.Hypertension.recentWindowDays) * 86_400)
        return events.contains { $0 >= start && $0 <= now }
    }

    static func recentCount(_ samples: [(date: Date, value: Double)], since: Date) -> Int {
        samples.filter { $0.date >= since }.count
    }

    /// 5 个周窗的非 nil 周值，按时间升序。最近一窗以昨天（`now` 前一当地日）为末日。
    static func sriWeeklyValues(sleeps: [SleepRecord], now: Date, calendar: Calendar) -> [Double] {
        var values: [Double] = []
        for week in stride(from: sriWeekCount - 1, through: 0, by: -1) {
            guard let ending = calendar.date(byAdding: .day, value: -1 - 7 * week, to: now) else { continue }
            if let value = SleepRegularityIndex.weekly(sleeps: sleeps, weekEnding: ending, calendar: calendar) {
                values.append(value)
            }
        }
        return values
    }

    /// 平滑 SRI 与它的标准误：均值与 SD / √n 用同一窗——`SleepRegularityIndex.smoothed` 取的最近 `smoothingWeeks` 个周值
    ///（周值最多 5 个，只把均值那 4 个算进 SE；否则最老一周的离散会凭空进统计半宽，反过来也会低估）。
    static func sriObservation(weekly: [Double]) -> MetricObservation? {
        guard let smoothed = SleepRegularityIndex.smoothed(weekly: weekly) else { return nil }
        let recent = Array(weekly.suffix(AgeParameters.Microlife.SRI.smoothingWeeks))
        let standardError = (DeterministicStats.sampleSD(recent) ?? 0) / Double(recent.count).squareRoot()
        return MetricObservation(value: smoothed, posteriorSD: standardError)
    }

    /// 近 8 周里至少有一条步速样本的周数（按 `WeekIndex` 分组）。
    static func walkingSpeedWeeks(appleDailies: [AppleDailyRecord], now: Date, calendar: Calendar) -> Int {
        let windowStart = now.addingTimeInterval(-sampleWindow)
        let weeks = appleDailies
            .filter { $0.walkingSpeed != nil && $0.windowStart >= windowStart && $0.windowStart <= now }
            .map { WeekIndex.index(of: $0.windowStart, calendar: calendar) }
        return Set(weeks).count
    }

    /// 首个打分周期开始的当地日到 `now` 当地日的整天数；没有打分周期为 0。
    static func daysSinceFirstScored(firstScoredCycleStart: Date?, now: Date, calendar: Calendar) -> Int {
        guard let firstScoredCycleStart else { return 0 }
        let start = calendar.startOfDay(for: firstScoredCycleStart)
        let today = calendar.startOfDay(for: now)
        return max(0, calendar.dateComponents([.day], from: start, to: today).day ?? 0)
    }
}
