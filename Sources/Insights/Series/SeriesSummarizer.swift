import Foundation
import VitalsCore

/// 序列摘要（计划 Task 23）：窗的最后 7 天对之前 28 天。
///
/// - 用哪些点：有值、不在基线排除之列（出行等标签夜、身体不适）、不是高温剔除的——与 7 日线同一批。对数刻度（HRV）用 `lnValue`，
///   24 h 环形（入睡）绕两段合起来的环形均值展开后按直线算。
/// - **同一设备才比较**（用户需求 P1-8）：两段里有换设备日 → 只用最后一次更换当天及之后的点；不够就「数据不够」。
/// - 两段各自 ≥ 4 个点，否则「数据不够」（均值有几个给几个）。
/// - 「更高 / 更低」要 |差| > max(这个指标的门槛, 1.96 × 差的标准误)，标准误 = √(s₁²/n₁ + s₂²/n₂)（两段各自的样本 SD）；否则「变化不够判断」。
/// - **周值**（SRI、身体年龄）：最近一周只有一个值，比的是它与之前四个周值的均值（前段 ≥ 3 个），标准误取 s₂ × √(1 + 1/n₂)（把前段的
///   周间波动当作这一周的噪声；裁定 R-P7-E12）。
/// - `validDays` / `coverage`：整个窗里有值的天数与占比（序列覆盖率 = 有值天数 / 窗长）。纯函数。
public enum SeriesSummarizer {

    public static func summary(
        metric: MetricID, points: [SeriesPoint], days: ClosedRange<LocalDay>, deviceChanges: [LocalDay]
    ) -> SeriesSummary {
        typealias S = InsightsConstants.Series
        let style = MetricStyleCatalog.style(for: metric)
        let windowLength = LocalDay.days(from: days.lowerBound, to: days.upperBound) + 1
        let validDays = points.filter { $0.value != nil }.count
        let coverage = Double(validDays) / Double(max(windowLength, 1))
        let latestStart = days.upperBound.adding(days: -(S.summaryLatestDays - 1))
        let previousStart = latestStart.adding(days: -S.summaryPreviousDays)
        let sameDeviceFrom = deviceChanges.filter { $0 > previousStart && $0 <= days.upperBound }.max() ?? previousStart
        let usable = points.filter { point in
            point.day >= max(previousStart, sameDeviceFrom) && point.day <= days.upperBound && isComparable(point)
        }
        var latest = usable.filter { $0.day >= latestStart }.compactMap { value($0, style: style) }
        var previous = usable.filter { $0.day < latestStart }.compactMap { value($0, style: style) }
        if style.scale == .circular24h, let center = BandCalculator.circularMean(latest + previous) {
            latest = BandCalculator.unwrapped(latest, around: center)
            previous = BandCalculator.unwrapped(previous, around: center)
        }
        let latestMean = DeterministicStats.mean(latest)
        let previousMean = DeterministicStats.mean(previous)
        let weekly = style.cadence == .weekly
        let enough = weekly
            ? latest.count >= 1 && previous.count >= 3
            : latest.count >= S.summaryMinimumDays && previous.count >= S.summaryMinimumDays
        guard enough, let latestMean, let previousMean else {
            return SeriesSummary(
                latestWeekMean: latestMean.map { output($0, style: style) },
                previousFourWeekMean: previousMean.map { output($0, style: style) }, change: nil, verdict: .insufficientData,
                validDays: validDays, coverage: coverage
            )
        }
        let change = latestMean - previousMean
        let standardError: Double
        if weekly {
            standardError = (DeterministicStats.sampleSD(previous) ?? 0) * (1 + 1 / Double(previous.count)).squareRoot()
        } else {
            let latestSD: Double = DeterministicStats.sampleSD(latest) ?? 0
            let previousSD: Double = DeterministicStats.sampleSD(previous) ?? 0
            let latestVariance = latestSD * latestSD / Double(latest.count)
            let previousVariance = previousSD * previousSD / Double(previous.count)
            standardError = (latestVariance + previousVariance).squareRoot()
        }
        let gate = max(S.summaryThreshold(metric), S.summaryZ * standardError)
        let verdict: ChangeVerdict = abs(change) > gate ? (change > 0 ? .higher : .lower) : .notEnoughChangeToCall
        return SeriesSummary(
            latestWeekMean: output(latestMean, style: style), previousFourWeekMean: output(previousMean, style: style), change: change,
            verdict: verdict, validDays: validDays, coverage: coverage
        )
    }

    /// 进 7 日线与摘要的点（类型注释）。
    public static func isComparable(_ point: SeriesPoint) -> Bool {
        point.value != nil && !point.excludedFromBaseline && point.outlier != .heatExcluded
    }

    /// 摘要用的数：对数刻度用 ln。
    static func value(_ point: SeriesPoint, style: MetricStyle) -> Double? {
        style.scale == .logarithmic ? point.lnValue : point.value
    }

    /// 均值的输出形：环形的归回 [0, 1440)，其余原样（对数刻度的均值是 ln）。
    static func output(_ mean: Double, style: MetricStyle) -> Double {
        style.scale == .circular24h ? BandCalculator.wrap(mean) : mean
    }
}
