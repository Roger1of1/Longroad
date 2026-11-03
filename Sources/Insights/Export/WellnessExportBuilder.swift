import Foundation
import VitalsCore

/// 给医生 / 教练 / 自己的导出结构（B5；计划 Task 24）。纯函数、确定性；只有数据与键，PDF 渲染不在本阶段。
///
/// - **按受众裁剪**（`InsightsConstants.Export`）：医生不含身体年龄；教练不含周期建模暂停的说明（「不含生殖区间」）；自己全部；
///   用户关闭身体年龄时哪个受众都不含（R-P7-A11）。微生命、行为关联、WHOOP 的 Recovery / Strain 分不在任何受众的导出里。
/// - **按月摘要**：窗里每个日历月、每个指标：中位与四分位（第 7 型）、有值的天数、来源设备。取全部测到的值（离群只标不删，也照样进中位；
///   手表 VO2 的高温样本是剔除的——标出不画，不进）。入睡是环形量：绕当月的环形均值展开后取分位，中位归回 [0, 1440)，四分位与中位同偏移
///  （两端可越出 [0, 1440)，与序列的入睡带同一约定）。
/// - **趋势**：长期层（与 T17 的同比）的发现，自然单位与 90% 区间（`TrendStatement`）。
/// - **片段**：负荷信号提醒、身体不适标签、跨时区出行、高原（T15 的标签合入后自动有），只列发生过的。
/// - **覆盖率**：每个指标有值的天数 / 窗长。**缺的天就是缺**：CSV 里留空，不填补、不校正（`csvRows`）。
/// - **方法说明**（键）：免责句第一（「仅供健康参考，非医疗器械」——全部文案里唯一含「医疗」字样的一句，沿用方法页），其余按需。
/// - **Non-finite values** (TS-5 finding 3, 3 November 2026): the export is `CanonicalJSON`, which refuses NaN and ±∞, so none
///   reaches it. A non-finite daily value is a missing day in the monthly summaries, as in the CSV; a statistic, a coverage or a
///   trend statement that is not finite is left out (the statistic absent, the metric out of the coverage map, the statement out
///   of the trends), each as the schema allows. Exports of finite inputs are byte for byte what they were.
public enum WellnessExportBuilder {

    public static func build(_ inputs: WellnessExportInputs) -> WellnessExport {
        let excludesBodyAge = InsightsConstants.Export.excludesBodyAge(audience: inputs.audience, optedOut: inputs.bodyAgeOptedOut)
        let metrics = InsightsConstants.Export.metrics(excludesBodyAge: excludesBodyAge)
        var monthly: [MetricID: [MonthSummary]] = [:]
        var coverage: [MetricID: Double] = [:]
        for metric in metrics {
            let series = MetricSeriesBuilder.series(metric, inputs: inputs.series, days: inputs.days)
            monthly[metric] = months(series)
            coverage[metric] = series.summary.coverage
        }
        // Non-finite values are dropped (TS-5 finding 3; `months`, `isFinite`, `finiteCoverage`).
        let trends = inputs.trends.filter { metrics.contains($0.metric) && isFinite($0) }
        return WellnessExport(
            generatedAt: inputs.generatedAt, days: inputs.days, audience: inputs.audience, monthly: monthly, trends: trends,
            episodes: episodes(inputs), coverage: finiteCoverage(coverage),
            methodNotes: methodNotes(inputs, trends: trends, excludesBodyAge: excludesBodyAge, monthly: monthly),
            excludesBodyAge: excludesBodyAge
        )
    }

    /// CSV 的行：窗里每天一行，每个导出的指标一列（存储单位；HRV 为 ms），缺值为 nil（写出来是空格子）。
    public static func csvRows(_ inputs: WellnessExportInputs) -> [ExportCSVRow] {
        let metrics = csvMetrics(inputs)
        var values: [MetricID: [LocalDay: Double]] = [:]
        for metric in metrics {
            let points = MetricSeriesBuilder.series(metric, inputs: inputs.series, days: inputs.days).points
            values[metric] = Dictionary(
                points.compactMap { point in point.value.flatMap { point.outlier == .heatExcluded ? nil : (point.day, $0) } },
                uniquingKeysWith: { _, later in later }
            )
        }
        let count = LocalDay.days(from: inputs.days.lowerBound, to: inputs.days.upperBound) + 1
        return (0..<max(count, 0)).map { offset in
            let day = inputs.days.lowerBound.adding(days: offset)
            return ExportCSVRow(day: day, values: Dictionary(uniqueKeysWithValues: metrics.map { ($0, values[$0]?[day]) }))
        }
    }

    /// CSV 的列（按 `MetricID` 顺序）。
    public static func csvMetrics(_ inputs: WellnessExportInputs) -> [MetricID] {
        InsightsConstants.Export.metrics(
            excludesBodyAge: InsightsConstants.Export.excludesBodyAge(audience: inputs.audience, optedOut: inputs.bodyAgeOptedOut)
        )
    }

    // MARK: - 按月

    /// A non-finite daily value (NaN, ±∞) is a missing day here, as in the CSV (`ExportCSV.text` leaves its cell empty): it is not
    /// counted in `validDays` and not summarized. A statistic that still comes out non-finite (an overflow of the interpolation
    /// between finite values near the largest double) is left absent, as for a month without a value: the export is
    /// `CanonicalJSON`, which refuses a non-finite number, so one such value would otherwise stop the whole export (TS-5 finding
    /// 3, approved by Roger on 3 November 2026). Finite values give exactly the summaries they gave before.
    static func months(_ series: MetricSeries) -> [MonthSummary] {
        var byMonth: [(year: Int, month: Int, values: [Double])] = []
        for point in series.points {
            let value = point.outlier == .heatExcluded ? nil : point.value.flatMap(finite)
            if let last = byMonth.last, last.year == point.day.year, last.month == point.day.month {
                if let value { byMonth[byMonth.count - 1].values.append(value) }
            } else {
                byMonth.append((point.day.year, point.day.month, value.map { [$0] } ?? []))
            }
        }
        return byMonth.map { month in
            let (median, lower, upper) = quartiles(month.values, circular: series.style.scale == .circular24h)
            return MonthSummary(
                year: month.year, month: month.month, median: median.flatMap(finite), lowerQuartile: lower.flatMap(finite),
                upperQuartile: upper.flatMap(finite), validDays: month.values.count, sources: month.values.isEmpty ? [] : [series.style.source]
            )
        }
    }

    // MARK: - Non-finite values (TS-5 finding 3)

    /// The value when it is finite; nil for NaN and ±∞, which `CanonicalJSON` cannot write.
    static func finite(_ value: Double) -> Double? {
        value.isFinite ? value : nil
    }

    /// Whether every number of a trend statement is finite. A statement with a non-finite change or interval end is left out of
    /// the export: its schema requires both, as numbers, so there is no member to leave absent. `TrendStatement.longTerm`
    /// already returns nil for a finding with a non-finite input; its conversion to a percent can still overflow.
    static func isFinite(_ trend: TrendStatement) -> Bool {
        trend.change.isFinite && trend.interval90.lowerBound.isFinite && trend.interval90.upperBound.isFinite
    }

    /// The coverage map without its non-finite values (a metric whose coverage is not finite is left out of the map, as a metric
    /// that is not exported). The builder's coverage is a count of days over the window's length, so it is always finite today;
    /// the guard keeps the export writable whatever a later coverage rule computes.
    static func finiteCoverage(_ coverage: [MetricID: Double]) -> [MetricID: Double] {
        coverage.filter { $0.value.isFinite }
    }

    /// 中位与四分位（第 7 型）；空为 nil。环形量见类型注释。
    static func quartiles(_ values: [Double], circular: Bool) -> (Double?, Double?, Double?) {
        guard !values.isEmpty else { return (nil, nil, nil) }
        typealias E = InsightsConstants.Export
        guard circular else {
            let sorted = values.sorted()
            return (DeterministicStats.medianOfSorted(sorted), BandCalculator.quantile(sorted, E.lowerQuartile),
                    BandCalculator.quantile(sorted, E.upperQuartile))
        }
        guard let center = BandCalculator.circularMean(values) else { return (nil, nil, nil) }
        let sorted = BandCalculator.unwrapped(values, around: center).sorted()
        guard let median = DeterministicStats.medianOfSorted(sorted) else { return (nil, nil, nil) }
        let wrapped = BandCalculator.wrap(median)
        let shift = wrapped - median
        return (wrapped, BandCalculator.quantile(sorted, E.lowerQuartile) + shift, BandCalculator.quantile(sorted, E.upperQuartile) + shift)
    }

    // MARK: - 片段

    static func episodes(_ inputs: WellnessExportInputs) -> [EpisodeSummary] {
        var result: [EpisodeSummary] = []
        let alerts = inputs.loadAlertDays.filter { inputs.days.contains($0) }
        if !alerts.isEmpty {
            result.append(EpisodeSummary(kind: .loadAlert, count: alerts.count, days: Set(alerts).count))
        }
        if let unwell = segments(inputs.series.userTagged, within: inputs.days) {
            result.append(EpisodeSummary(kind: .feelingUnwell, count: unwell.count, days: unwell.days))
        }
        if let travel = segments(SeriesAnnotator.labelSegments(inputs.series.nights, label: .travel), within: inputs.days) {
            result.append(EpisodeSummary(kind: .travel, count: travel.count, days: travel.days))
        }
        // 高原是 T15 的标签（`ALTITUDE`）：合入之前这个 rawValue 解不出标签，这一类不出现；合入后不用改这里。
        if let altitudeLabel = ContextLabel(rawValue: altitudeLabelRawValue),
           let altitude = segments(SeriesAnnotator.labelSegments(inputs.series.nights, label: altitudeLabel), within: inputs.days) {
            result.append(EpisodeSummary(kind: .altitude, count: altitude.count, days: altitude.days))
        }
        return result
    }

    /// 计划第 2 节的 `ContextLabel.altitude` 的 rawValue。
    static let altitudeLabelRawValue = "ALTITUDE"

    /// 与窗相交的段：段数与窗内的天数（段重叠的天只算一次）；没有为 nil。
    static func segments(_ segments: [ClosedRange<LocalDay>], within days: ClosedRange<LocalDay>) -> (count: Int, days: Int)? {
        let overlapping = segments.filter { $0.overlaps(days) }
        guard !overlapping.isEmpty else { return nil }
        var covered: Set<LocalDay> = []
        for segment in overlapping {
            var day = max(segment.lowerBound, days.lowerBound)
            while day <= min(segment.upperBound, days.upperBound) {
                covered.insert(day)
                day = day.adding(days: 1)
            }
        }
        return (overlapping.count, covered.count)
    }

    // MARK: - 方法说明

    static func methodNotes(
        _ inputs: WellnessExportInputs, trends: [TrendStatement], excludesBodyAge: Bool, monthly: [MetricID: [MonthSummary]]
    ) -> [String] {
        var notes = [ReportCopy.exportDisclaimerKey, "export.note.summaries", "export.note.noFilling", "export.note.devices"]
        if monthly[.hrv]?.contains(where: { $0.validDays > 0 }) == true { notes.append("export.note.hrvScale") }
        if !trends.isEmpty { notes.append("export.note.trends") }
        if monthly[.cardioFitness]?.contains(where: { $0.validDays > 0 }) == true { notes.append("export.note.cardioDirectionOnly") }
        if excludesBodyAge { notes.append("export.note.bodyAgeExcluded") }
        if InsightsConstants.Export.includesCyclePause(inputs.audience), inputs.series.reproductivePauses.contains(where: { $0.overlaps(inputs.days) }) {
            notes.append("export.note.cyclePaused")
        }
        return notes
    }
}
