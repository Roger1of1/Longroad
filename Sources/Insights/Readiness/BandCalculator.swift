import Foundation
import ModelEngine
import VitalsCore

/// 个人带（第 4.3 节表的「个人带」列，每种 `BandKind` 一个纯函数；计划 Task 23）。能调引擎公开函数的就调（SWC 带用 `SWCBand.step`、
/// 滞后典型范围用 `RobustBaseline.assess`），带与引擎当日判定的同一口径；其余按表的定义算。缺数据就是 nil，不猜。
public enum BandCalculator {

    // MARK: - swc28：SWC 带（HRV，ln）

    /// 每一夜的 SWC 带（ln rMSSD，`center ± halfWidth`）：按 `SWCBand.step` 逐夜推进同一份状态（R-F1：建立后每天以前 28 行重算），
    /// 引擎当夜没有激活带层（冷启动或冷启动重置）时状态清空、不推进；更换 WHOOP 那一行先清空再推进（与 `EngineSnapshot.applyHardwareChange`
    /// 同一口径）。当夜判了 R1 的临时 EXOGENOUS 并进覆盖，as `EngineRunner` step 7 does (`EngineRunner.swcOverrides`; the rows carry
    /// the relabels already): the rows' labels are the ones the engine's later days read (`SeriesInputs`), so an R1 night is out of
    /// its own day's 7-night mean and, unless the next night confirmed it, back in every later window, as in the engine. With the
    /// rows of `SeriesInputsAssembler` this is the band the engine compared, night for night (Insights 1.4.0, engines review E1:
    /// until 1.3.0 the rows kept the provisional label of an R1 night the engine let go, and the band could differ for 28 nights;
    /// `InsightsNightRowsTests`). 返回与 `nights` 等长。
    public static func swc28(nights: [SeriesInputs.Night]) -> [ClosedRange<Double>?] {
        let rows = nights.map(\.row)
        var state = SWCState()
        var bands: [ClosedRange<Double>?] = []
        bands.reserveCapacity(nights.count)
        for (t, night) in nights.enumerated() {
            guard let output = night.output, output.activeLayers.swcBand else {
                state = SWCState()
                bands.append(nil)
                continue
            }
            if night.row.hardwareChanged { state = SWCState() }
            let overrides = EngineRunner.swcOverrides(relabels: [:], at: t, verdict: output.acute)
            _ = SWCBand.step(&state, rows: rows, at: t, labelOverrides: overrides)
            if let center = state.baselineMean, let half = state.bandHalfWidth {
                bands.append((center - half)...(center + half))
            } else {
                bands.append(nil)
            }
        }
        return bands
    }

    // MARK: - laggedTypicalRange：滞后典型范围

    /// 急性通道（睡眠 RHR、呼吸率、皮温）的滞后典型范围：`RobustBaseline.assess` 的滞后中位 ± 2 × MAD（规格 7.1、15；与 R3「回到带内」
    /// 同一个带：半宽 = (2 / 1.4826) × max(1.4826 × MAD, 下限)，下限 = 生产引擎 z 分母的下限——女性皮温 0.3 °C，T11（ModelEngine 2.15.0）起另有
    /// 呼吸率 0.3 rpm、男性皮温 0.2 °C，`AcuteTuning.production.denominatorFloor`，裁定 R-P7-C14）。皮温的带是「相对 60 日趋势的偏离」：中位减去当夜趋势。
    public static func laggedTypicalRange(
        nights: [SeriesInputs.Night], channel: AcuteChannel, options: BaselineOptions
    ) -> [ClosedRange<Double>?] {
        let rows = nights.map(\.row)
        return rows.indices.map { t in laggedTypicalRange(rows: rows, at: t, channel: channel, options: options) }
    }

    /// 同上，只算第 t 夜（准备度解释只要今天那一个，计划 Task 20）。
    public static func laggedTypicalRange(
        rows: [FeatureRow], at t: Int, channel: AcuteChannel, options: BaselineOptions
    ) -> ClosedRange<Double>? {
        guard let assessment = RobustBaseline.assess(rows: rows, at: t, options: options),
              let median = assessment.median[channel], let mad = assessment.mad[channel] else { return nil }
        let half = typicalHalfWidth(mad: mad, floor: AcuteTuning.production.denominatorFloor(for: channel, options: options))
        if channel == .skinTemp {
            guard let trend = skinTempTrend(rows: rows, at: t) else { return nil }
            return (median - trend - half)...(median - trend + half)
        }
        return (median - half)...(median + half)
    }

    /// 典型范围的半宽（见上）。
    static func typicalHalfWidth(mad: Double, floor: Double) -> Double {
        typealias B = EngineParameters.Baseline
        return B.typicalRangeMADMultiplier / B.madToSigma * max(B.madToSigma * mad, floor)
    }

    /// 皮温第 t 夜的 60 日趋势（规格 7.1「先做 60 日去趋势」）：`rows[max(0, t−59)...t]` 里基线可用的皮温值（检测器可用、有效标签不含基线的
    /// 排除集、不早于最近一次更换 WHOOP）的中位数，少于 14 个为 nil。Since 8 November 2026 (engines review E10) the engine's own
    /// functions: `RobustBaseline.rollingMedian` with the hardware-change floor `HardwareChangeFloor.index` over the same 60 rows
    /// (the rows' labels are already the effective ones, so no overrides). The same values in the same order as the rule written out
    /// here before, so the same bits (`BandCalculatorReuseTests`; `MetricSeriesTests.skinTrendMatchesEngine` against the engine).
    public static func skinTempTrend(rows: [FeatureRow], at t: Int) -> Double? {
        typealias B = EngineParameters.Baseline
        guard rows.indices.contains(t) else { return nil }
        let floor = HardwareChangeFloor.index(rows: rows, at: t, lookback: B.skinTempDetrendWindowDays - 1)
        return RobustBaseline.rollingMedian(rows: rows, endingAt: t, overrides: [:], floor: floor)
    }

    /// 不在急性通道里的夜间量（SpO₂）：`rows[t−21...t−7]` 里基线可用的值 ≥ 10 个 → 中位 ± 2 × MAD（MAD 为 0 → nil）。
    public static func laggedTypicalRange(nights: [SeriesInputs.Night], value: (FeatureRow) -> Double?) -> [ClosedRange<Double>?] {
        typealias B = EngineParameters.Baseline
        let rows = nights.map(\.row)
        return rows.indices.map { t in
            let start = t - B.lagStartDays
            guard start >= 0 else { return nil }
            let floor = HardwareChangeFloor.index(rows: rows, at: t, lookback: B.lagStartDays)
            // 更换落在 (t−7, t]：窗里没有可用夜（与 `RobustBaseline` 相同）。
            guard max(start, floor) <= t - B.lagEndDays else { return nil }
            let values = (max(start, floor)...(t - B.lagEndDays)).compactMap { i -> Double? in
                RobustBaseline.isBaselineEligible(rows: rows, at: i) ? value(rows[i]) : nil
            }
            return robustRange(values, minimum: B.minimumValidNights)
        }
    }

    /// 白天量（零步心率）的滞后范围：第 d−21…d−7 天（按日历日）≥ 8 个值 → 中位 ± 2 × MAD（裁定 R-P7-52 的窗形）。
    public static func laggedDaytimeRange(values: [LocalDay: Double], day: LocalDay) -> ClosedRange<Double>? {
        typealias S = InsightsConstants.Series
        let window = (S.daytimeLagEndDays...S.daytimeLagStartDays).compactMap { values[day.adding(days: -$0)] }
        return robustRange(window, minimum: S.daytimeMinimumValues)
    }

    /// 中位 ± 2 × MAD；个数不够或 MAD 为 0 为 nil。
    static func robustRange(_ values: [Double], minimum: Int) -> ClosedRange<Double>? {
        guard values.count >= minimum, let median = DeterministicStats.median(values),
              let mad = DeterministicStats.mad(values, center: median), mad > 0 else { return nil }
        let half = typicalHalfWidth(mad: mad, floor: 0)
        return (median - half)...(median + half)
    }

    // MARK: - personalNeed：睡眠需求

    /// WHOOP 睡眠需求 ± 0.5 小时。
    public static func personalNeed(needHours: Double?) -> ClosedRange<Double>? {
        guard let needHours else { return nil }
        let half = InsightsConstants.Series.sleepNeedHalfWidthHours
        return (needHours - half)...(needHours + half)
    }

    // MARK: - rollingMedian8Weeks：周 SRI

    /// 这一周与之前共 8 个周值的中位 ± 5（至少 4 个）。`weekly` 按日升序。
    public static func rollingMedian8Weeks(weekly: [SeriesInputs.Weekly], through day: LocalDay) -> ClosedRange<Double>? {
        typealias S = InsightsConstants.Series
        let window = weekly.filter { $0.day <= day }.suffix(S.sriBandWeeks).map(\.value)
        guard window.count >= S.sriBandMinimum, let median = DeterministicStats.median(window) else { return nil }
        return (median - S.sriBandHalfWidth)...(median + S.sriBandHalfWidth)
    }

    // MARK: - rollingMedianIQR28：滚动中位 ± IQR

    /// 当天之前 28 天（d−28…d−1）的有效值 ≥ 14 → 中位 ± IQR（Q3 − Q1，线性插值分位，Hyndman & Fan 第 7 型）。
    /// 「典型范围」用 ± 1 个 IQR（正态下约覆盖 82%）；只取 [Q1, Q3] 会让一半的日子落在带外（裁定 R-P7-E11）。
    public static func rollingMedianIQR28(values: [LocalDay: Double], day: LocalDay) -> ClosedRange<Double>? {
        typealias S = InsightsConstants.Series
        let window = (1...S.rollingIQRDays).compactMap { values[day.adding(days: -$0)] }
        guard window.count >= S.rollingIQRMinimum else { return nil }
        let sorted = window.sorted()
        guard let median = DeterministicStats.medianOfSorted(sorted) else { return nil }
        let iqr = quantile(sorted, 0.75) - quantile(sorted, 0.25)
        return (median - iqr)...(median + iqr)
    }

    /// 已排序数组的第 7 型分位数。
    static func quantile(_ sorted: [Double], _ p: Double) -> Double {
        guard sorted.count > 1 else { return sorted.first ?? 0 }
        let h = Double(sorted.count - 1) * p
        let lower = Int(h.rounded(.down))
        let upper = min(lower + 1, sorted.count - 1)
        return sorted[lower] + (h - Double(lower)) * (sorted[upper] - sorted[lower])
    }

    // MARK: - circularMedian28：入睡

    /// 当天之前 28 天（d−28…d−1）的入睡钟面分钟 ≥ 14 个 → 环形中位 ± 60 分。环形中位 = 绕环形均值展开到 (均值 − 720, 均值 + 720] 后的中位，
    /// 归回 [0, 1440)；带的两端可以越出 [0, 1440)（跨午夜时 lower < 0 或 upper ≥ 1440，UI 取模画）。
    public static func circularMedian28(minutes: [LocalDay: Double], day: LocalDay) -> ClosedRange<Double>? {
        typealias S = InsightsConstants.Series
        let window = (1...S.bedtimeBandDays).compactMap { minutes[day.adding(days: -$0)] }
        guard window.count >= S.bedtimeBandMinimum, let median = circularMedian(window) else { return nil }
        return (median - S.bedtimeBandHalfWidthMinutes)...(median + S.bedtimeBandHalfWidthMinutes)
    }

    /// 钟面分钟的环形均值 [0, 1440)；空或合成向量为零为 nil。
    public static func circularMean(_ minutes: [Double]) -> Double? {
        guard !minutes.isEmpty else { return nil }
        var sine = 0.0
        var cosine = 0.0
        for minute in minutes {
            let angle = minute / minutesPerDay * 2 * Double.pi
            sine += sin(angle)
            cosine += cos(angle)
        }
        guard abs(sine) > 1e-12 || abs(cosine) > 1e-12 else { return nil }
        let angle = atan2(sine, cosine)
        return wrap(angle / (2 * Double.pi) * minutesPerDay)
    }

    /// 环形中位（见 `circularMedian28`）。
    public static func circularMedian(_ minutes: [Double]) -> Double? {
        guard let center = circularMean(minutes) else { return nil }
        return DeterministicStats.median(unwrapped(minutes, around: center)).map(wrap)
    }

    /// 把钟面分钟展开到 (center − 720, center + 720]。
    public static func unwrapped(_ minutes: [Double], around center: Double) -> [Double] {
        minutes.map { minute in
            var value = minute
            while value - center > minutesPerDay / 2 { value -= minutesPerDay }
            while value - center <= -minutesPerDay / 2 { value += minutesPerDay }
            return value
        }
    }

    /// Clock minutes into [0, 1440). A tiny negative remainder (a bedtime median of about −1e-14 from minutes on both sides of
    /// midnight) plus 1440 rounds to 1440 itself, so a result of 1440 or more is 0 (Insights 1.3.0).
    static func wrap(_ minute: Double) -> Double {
        let value = minute.truncatingRemainder(dividingBy: minutesPerDay)
        let wrapped = value < 0 ? value + minutesPerDay : value
        return wrapped >= minutesPerDay ? 0 : wrapped
    }

    static let minutesPerDay = 1_440.0

    // MARK: - onParBand：身体年龄

    /// 与同龄人持平的带 ±4 岁（R-P7-33）。
    public static let onParBand: ClosedRange<Double> =
        -InsightsConstants.Series.bodyAgeOnParYears...InsightsConstants.Series.bodyAgeOnParYears
}
