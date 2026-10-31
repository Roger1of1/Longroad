import Foundation
import ModelEngine
import VitalsCore

/// 准备度解释里「测到的」那一半（计划 Task 20，裁定 R-P7-29）：从夜序列（与图表同一份 `SeriesInputs.Night`，按日升序，最后一个是今天）
/// 算今天每个信号的值与个人范围。范围全部用 `BandCalculator` 或引擎的同一个公开函数，与图表上画的带同一口径；没有范围或没有值的信号不给，
/// 不猜。纯函数。
///
/// | 信号 | 值 | 个人范围 |
/// |---|---|---|
/// | 7 日 HRV | 7 日 ln rMSSD 均值（引擎 `swcRolling7Mean`；显示成毫秒；只有 SDNN 的表是 ln SDNN，标 `.sdnn`，车道 I T38） | 当夜 SWC 带（`BandCalculator.swc28`） |
/// | 睡眠 RHR | 当夜睡眠 RHR | `RollingPersonalRange`：最近 28 行（不含当夜）合格夜的中位 ± max(0.5 × SD, 1 bpm)，≥ 14 个（T16） |
/// | 睡够没有 | 当夜总睡眠（小时） | 睡眠需求 ± 0.5 小时（`BandCalculator.personalNeed`） |
/// | 入睡时刻 | 当夜入睡的钟面分钟（绕范围中心展开） | 近 28 天的环形中位 ± 60 分（`BandCalculator.circularMedian28`） |
/// | 前一天的负荷 | 前一行的 strain | 近 28 行（不含前一行）strain 的中位 m 与第 90 百分位 P90：[2m − P90, P90]（裁定 R-P7-E40） |
/// | 呼吸率、皮温 | 当夜值（皮温减去 60 日趋势） | 急性基线的滞后典型范围（`BandCalculator.laggedTypicalRange`） |
public enum ReadinessInputsBuilder {

    public static func measured(nights: [SeriesInputs.Night], options: BaselineOptions) -> (hrvBand: ClosedRange<Double>?, measured: [ReadinessInputs.Measured]) {
        guard !nights.isEmpty else { return (hrvBand: nil, measured: []) }
        return measured(history: NightHistory(nights: nights), at: nights.count - 1, options: options)
    }

    /// A night sequence prepared once for measuring at any of its nights (31 October 2026): the rows and the SWC band of every
    /// night (`BandCalculator.swc28`). Rebuilding a history of reports used to measure each one on a copy of the nights up to it,
    /// so a two-year history stepped the SWC band about 270,000 times instead of 730 (O(n²), about 1 s on Linux,
    /// docs/research/2026-10-31-two-year-performance.md).
    public struct NightHistory: Sendable {
        public let nights: [SeriesInputs.Night]
        let rows: [FeatureRow]
        let hrvBands: [ClosedRange<Double>?]

        public init(nights: [SeriesInputs.Night]) {
            self.nights = nights
            rows = nights.map(\.row)
            hrvBands = BandCalculator.swc28(nights: nights)
        }
    }

    /// `measured(nights: Array(history.nights[...t]), options:)`, bit for bit: every value and range reads the nights up to `t`
    /// only (the SWC band steps forward and each band depends on the nights before it; the rolling ranges and the acute
    /// baseline look back from `t`, `RobustBaseline.assess`), and the bedtime band reads the 28 days before night `t`'s day.
    public static func measured(
        history: NightHistory, at t: Int, options: BaselineOptions
    ) -> (hrvBand: ClosedRange<Double>?, measured: [ReadinessInputs.Measured]) {
        let nights = history.nights
        let today = nights[t]
        let rows = history.rows
        let row = today.row
        var measured: [ReadinessInputs.Measured] = []

        let hrvBand = history.hrvBands[t]
        if let band = hrvBand, let rolling = today.output?.swcRolling7Mean {
            let week = rows[max(0, t + 1 - EngineParameters.SWC.rollingWindowCycles)...t]
            measured.append(ReadinessInputs.Measured(
                signal: .hrvWeek, value: rolling, range: band, unit: .milliseconds, restWhenHigh: false,
                displayValue: exp(rolling), displayRange: exp(band.lowerBound)...exp(band.upperBound),
                hrvMeasure: week.last { $0.swcHRV != nil }.flatMap(HRVMeasure.of)
            ))
        }

        if let rhr = row.sleepRHR, let range = sleepRHRRange(rows: rows, at: t) {
            measured.append(ReadinessInputs.Measured(signal: .sleepingHeartRate, value: rhr, range: range, unit: .beatsPerMinute, restWhenHigh: true))
        }

        if let seconds = row.totalSleepTime, let need = BandCalculator.personalNeed(needHours: today.sleepNeedHours) {
            measured.append(ReadinessInputs.Measured(signal: .sleepVersusNeed, value: seconds / 3_600, range: need, unit: .hours, restWhenHigh: false))
        }

        if let bedtime = today.bedtimeMinute {
            // Only the days `circularMedian28` reads (the 28 before today's); a later night of the same day still wins.
            let earliest = today.day.adding(days: -InsightsConstants.Series.bedtimeBandDays)
            var minutes: [LocalDay: Double] = [:]
            for night in nights[..<t] where night.day >= earliest && night.day < today.day {
                if let minute = night.bedtimeMinute { minutes[night.day] = minute }
            }
            if let range = BandCalculator.circularMedian28(minutes: minutes, day: today.day) {
                let center = (range.lowerBound + range.upperBound) / 2
                let unwrapped = BandCalculator.unwrapped([bedtime], around: center).first ?? bedtime
                measured.append(ReadinessInputs.Measured(signal: .bedtime, value: unwrapped, range: range, unit: .minuteOfDay, restWhenHigh: true))
            }
        }

        if t >= 1, let load = rows[t - 1].strain, let range = priorLoadRange(rows: rows, before: t - 1) {
            measured.append(ReadinessInputs.Measured(signal: .priorDayLoad, value: load, range: range, unit: nil, restWhenHigh: true))
        }

        if let rate = row.respiratoryRate,
           let range = BandCalculator.laggedTypicalRange(rows: rows, at: t, channel: .respiratoryRate, options: options) {
            measured.append(ReadinessInputs.Measured(signal: .respiratoryRate, value: rate, range: range, unit: .breathsPerMinute, restWhenHigh: true))
        }
        if let skin = row.skinTemp, let trend = BandCalculator.skinTempTrend(rows: rows, at: t),
           let range = BandCalculator.laggedTypicalRange(rows: rows, at: t, channel: .skinTemp, options: options) {
            measured.append(ReadinessInputs.Measured(
                signal: .skinTemperature, value: skin - trend, range: range, unit: .degreesCelsiusDelta, restWhenHigh: true
            ))
        }
        return (hrvBand: hrvBand, measured: measured)
    }

    /// 记下的与标签（R-P7-29：只陈述真的记下或标上的，按 `ContributorSignal` 的声明顺序）：
    /// - `latestCheckIn`：这份报告醒来那天最后一条有效打卡（`FeelCheckInRules`），感觉在低档（1、2，`FeelAgreementClassifier.band`）→ 打卡；
    /// - `userMarkedUnwell`：报告的「身体不适」标记（`OffSignalSummary.userMarkedUnwell`）；
    /// - `loggedAlcohol` / `loggedLateCaffeine`：导入的 journal 在**前一个周期**（昨天白天到入睡）答了「是」——没导入、没答、答「否」都不出现；
    /// - `labels`：当夜的有效标签，TRAVEL → 出行；ALTITUDE → 高原、CLOCK_SHIFT → 时钟拨动（阶段 7 Task 15）。
    public static func logged(
        latestCheckIn: FeelCheckIn?, userMarkedUnwell: Bool, loggedAlcohol: Bool, loggedLateCaffeine: Bool, labels: Set<ContextLabel>
    ) -> [ContributorSignal] {
        var signals: [ContributorSignal] = []
        if let checkIn = latestCheckIn, FeelAgreementClassifier.band(feel: checkIn.feel) == .low { signals.append(.feelCheckIn) }
        if userMarkedUnwell { signals.append(.feelingUnwellTag) }
        if loggedAlcohol { signals.append(.loggedAlcohol) }
        if loggedLateCaffeine { signals.append(.loggedLateCaffeine) }
        if labels.contains(.travel) { signals.append(.travel) }
        if labels.contains(.altitude) { signals.append(.altitude) }
        if labels.contains(.clockShift) { signals.append(.clockShift) }
        return signals
    }

    /// 睡眠 RHR 的个人范围（T16，`EngineParameters.SleepRHRRange`）：最近 28 行（不含当夜）里检测器可用、有效标签不含剔除集的夜。
    static func sleepRHRRange(rows: [FeatureRow], at t: Int) -> ClosedRange<Double>? {
        typealias P = EngineParameters.SleepRHRRange
        let window = rows[max(0, t - P.windowCycles)..<t].map { row -> Double? in
            row.isDetectorEligible && row.labels.isDisjoint(with: P.excludedLabels) ? row.sleepRHR : nil
        }
        return RollingPersonalRange.range(
            values: window, halfWidthSDMultiplier: P.halfWidthSDMultiplier, floor: P.minimumHalfWidth, minimumCount: P.minimumCount
        )?.range
    }

    /// 前一天负荷的范围（裁定 R-P7-E40）：`rows[s−28..<s]` 的 strain（有值的）≥ 14 个 → 中位 m、第 90 百分位（第 7 型）P90，
    /// 范围 [2m − P90, P90]——偏离 ≥ 1 ⇔ 负荷 ≥ 个人 P90（计划「前一白天负荷 vs P90」）。Apple 夜没有 strain（T33b 之前），不给。
    /// P90 = 中位（负荷全一样）时半宽为 0，排序时不参与。
    static func priorLoadRange(rows: [FeatureRow], before s: Int) -> ClosedRange<Double>? {
        let values = rows[max(0, s - InsightsConstants.Readiness.priorLoadWindowCycles)..<s].compactMap(\.strain).sorted()
        guard values.count >= InsightsConstants.Readiness.priorLoadMinimumCount else { return nil }
        let median = BandCalculator.quantile(values, 0.5)
        let p90 = BandCalculator.quantile(values, 0.9)
        return (2 * median - p90)...p90
    }
}
