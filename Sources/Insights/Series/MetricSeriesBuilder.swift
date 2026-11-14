import Foundation
import ModelEngine
import VitalsCore

/// 图表序列（计划 Task 23，第 4.3 节统一样式契约）：每个指标的日值、7 日线、个人带、离群与基线剔除、来源设备与设备代次、不确定度、标注、
/// 摘要。纯函数、确定性。
///
/// - **缺的天就是 nil，不插值**：窗里每一天一个点，没有值的点只有日期、代次与标注。
/// - **值**按存储单位（`MetricStyle.unit`）；HRV 的值是 ms、另给 `lnValue`，它的 7 日线、带、不确定度都在 ln 上（SWC 带与 DLM 水平本来就在
///   ln 上，对数刻度的轴上直接画；裁定 R-P7-E10）。入睡是当地钟面分钟 [0, 1440)，7 日线是环形均值。皮温是相对 60 日趋势的偏离。
/// - **7 日线**：d−6…d 里有值、不在基线排除之列、不是高温剔除的点 ≥ 3 个才有（稀疏指标：VO2 60 日均、心率恢复 28 日均，≥ 1 个）；
///   周值的指标没有 7 日线。
///   Night metrics never average across a device change: the window stops at the latest hardware change (inclusive, the same
///   floor as the engine's `HardwareChangeFloor` and `SWCBand`), and the HRV line keeps only nights with the measure (ln rMSSD
///   or ln SDNN) of the latest comparable night in the window (LP5 audit gap G7). The line ending on an R1 night leaves that
///   night out, as the engine's 7-night mean does on that day (Insights 1.4.0); later lines count it unless the next night
///   confirmed it (the rows carry the engine's labels for later days, `SeriesInputs`).
/// - **带**：`BandCalculator`（每种 `BandKind` 一个函数）。**不确定度**：HRV、睡眠 RHR、步速取 DLM 水平的 90% 区间；VO2 为 ± 单样本 SD；
///   身体年龄取它的 Δ 区间。
/// - **离群只标不删**：基线排除标签（`excludedLabel`，优先）→ |标准化新息| ≥ 3（`extremeInnovation`）→ |基线 z| ≥ 3（`baselineZ`）；
///   身体不适（`userTagged`）；VO2 与步行心率的高温（`heatExcluded`：标出、不进 7 日线与摘要）。WHOOP 校准夜与标签夜 `excludedFromBaseline`。
///   A night's labels are the engine's for its later days (`SeriesInputs`): an R1 night is a labelled night once the next night
///   confirms it, and an ordinary one when the engine lets it go (Insights 1.4.0).
/// - **来源**：有值的点记样式的来源设备；设备代次 = 这一天及之前这个来源的换设备次数。HealthKit 的数据不在 → Apple 的指标整段没有值。
public enum MetricSeriesBuilder {

    public static func series(_ metric: MetricID, inputs: SeriesInputs, days: ClosedRange<LocalDay>) -> MetricSeries {
        let style = MetricStyleCatalog.style(for: metric, nightSource: inputs.nightSource)
        let annotations = SeriesAnnotator.annotations(for: metric, inputs: inputs, days: days)
        let changes = SeriesAnnotator.deviceChanges(for: metric, inputs: inputs)
        let entries = entries(metric, inputs: inputs)
        let dayCount = LocalDay.days(from: days.lowerBound, to: days.upperBound) + 1
        let points = (0..<max(dayCount, 0)).map { offset -> SeriesPoint in
            let day = days.lowerBound.adding(days: offset)
            let entry = entries[day]
            let rolling = rollingValue(metric, style: style, day: day, entries: entries)
            let epoch = changes.filter { $0 <= day }.count
            let ids = annotations.filter { $0.days.contains(day) }.map(\.id)
            let source = entry?.value == nil ? nil : style.source
            if style.scale == .logarithmic {
                return SeriesPoint.logarithmic(
                    day: day, value: entry?.value, rolling7: rolling, band: entry?.band, uncertainty: entry?.uncertainty,
                    outlier: entry?.outlier, excludedFromBaseline: entry?.excluded ?? false, source: source, deviceEpoch: epoch,
                    annotationIDs: ids, hrvMeasure: entry?.hrvMeasure
                )
            }
            return SeriesPoint(
                day: day, value: entry?.value, rolling7: rolling, lnValue: nil, band: entry?.band, uncertainty: entry?.uncertainty,
                outlier: entry?.outlier, excludedFromBaseline: entry?.excluded ?? false, source: source, deviceEpoch: epoch,
                annotationIDs: ids
            )
        }
        return MetricSeries(
            metric: metric, style: style, days: days, points: points, annotations: annotations,
            summary: SeriesSummarizer.summary(metric: metric, points: points, days: days, deviceChanges: changes)
        )
    }

    // MARK: - 每一天的条目

    /// 一天的值与标记（点的原料）。
    struct Entry: Equatable {
        var value: Double?
        var band: ClosedRange<Double>?
        var uncertainty: ClosedRange<Double>?
        var outlier: OutlierReason?
        var excluded = false
        /// HRV 的值读的是只有 SDNN 的表的 SDNN（车道 I T38 第二部分）。
        var hrvMeasure: HRVMeasure?
        /// The night is the first one on a new device (`FeatureRow.hardwareChanged`); the 7-night line does not reach past it.
        var hardwareChanged = false
        /// An R1 night (`DailyEngineOutput.acute == .exogenousSingleNight`) of a metric whose baseline leaves EXOGENOUS out: the
        /// engine treats it as EXOGENOUS on its own day only (Insights 1.4.0, engines review E1), so the 7-night line ending on
        /// this night leaves it out, as the engine's 7-night mean does, and later lines count it unless the next night confirmed
        /// it (then the row carries the relabel and `excluded` is set).
        var excludedOnItsOwnDay = false

        /// 进 7 日线与摘要（与 `SeriesSummarizer.isComparable` 同一规则）。
        var isComparable: Bool { value != nil && !excluded && outlier != .heatExcluded }
    }

    static func entries(_ metric: MetricID, inputs: SeriesInputs) -> [LocalDay: Entry] {
        switch metric {
        case .hrv, .sleepingHeartRate, .respiratoryRate, .skinTemperature, .bloodOxygen, .sleepDuration, .bedtime:
            nightEntries(metric, inputs: inputs)
        case .steps, .activityEquivalents, .walkingSpeed, .walkingHeartRate, .daytimeRestingHeartRate:
            inputs.appleDataAvailable ? appleEntries(metric, inputs: inputs) : [:]
        case .cardioFitness:
            inputs.appleDataAvailable ? sampleEntries(inputs.vo2Samples, sd: inputs.vo2SampleSD) : [:]
        case .heartRateRecovery:
            inputs.appleDataAvailable ? sampleEntries(inputs.heartRateRecoverySamples, sd: nil) : [:]
        case .sleepRegularity:
            Dictionary(inputs.sleepRegularity.map { weekly in
                (weekly.day, Entry(value: weekly.value, band: BandCalculator.rollingMedian8Weeks(weekly: inputs.sleepRegularity, through: weekly.day)))
            }, uniquingKeysWith: { _, later in later })
        case .bodyAge:
            Dictionary(inputs.bodyAge.map { weekly in
                (weekly.day, Entry(value: weekly.value, band: BandCalculator.onParBand, uncertainty: weekly.interval))
            }, uniquingKeysWith: { _, later in later })
        }
    }

    /// WHOOP 的夜间指标（类型注释）。
    static func nightEntries(_ metric: MetricID, inputs: SeriesInputs) -> [LocalDay: Entry] {
        let nights = inputs.nights
        let rows = nights.map(\.row)
        let bands: [ClosedRange<Double>?]
        switch metric {
        case .hrv: bands = BandCalculator.swc28(nights: nights)
        case .sleepingHeartRate: bands = BandCalculator.laggedTypicalRange(nights: nights, channel: .sleepRHR, options: inputs.baselineOptions)
        case .respiratoryRate:
            bands = BandCalculator.laggedTypicalRange(nights: nights, channel: .respiratoryRate, options: inputs.baselineOptions)
        case .skinTemperature: bands = BandCalculator.laggedTypicalRange(nights: nights, channel: .skinTemp, options: inputs.baselineOptions)
        case .bloodOxygen: bands = BandCalculator.laggedTypicalRange(nights: nights, value: \.spo2)
        case .sleepDuration: bands = nights.map { BandCalculator.personalNeed(needHours: $0.sleepNeedHours) }
        default: bands = Array(repeating: nil, count: nights.count)
        }
        var bedtimes: [LocalDay: Double] = [:]
        if metric == .bedtime {
            for night in nights { bedtimes[night.day] = night.bedtimeMinute }
        }
        var entries: [LocalDay: Entry] = [:]
        for (index, night) in nights.enumerated() {
            let row = night.row
            var entry = Entry()
            entry.hardwareChanged = row.hardwareChanged
            switch metric {
            case .hrv:
                // 车道 I T38 第二部分：只有 SDNN 的表的夜画 SDNN（与坡度同一个量、同一条带），点上标 `.sdnn`。
                entry.value = row.swcHRV.map(exp)
                entry.hrvMeasure = HRVMeasure.of(row)
            case .sleepingHeartRate: entry.value = row.sleepRHR
            case .respiratoryRate: entry.value = row.respiratoryRate
            case .skinTemperature:
                if let skin = row.skinTemp, let trend = BandCalculator.skinTempTrend(rows: rows, at: index) { entry.value = skin - trend }
            case .bloodOxygen: entry.value = row.spo2
            case .sleepDuration: entry.value = row.totalSleepTime.map { $0 / 3_600 }
            case .bedtime:
                entry.value = night.bedtimeMinute
                entry.band = BandCalculator.circularMedian28(minutes: bedtimes, day: night.day)
            default: break
            }
            if metric != .bedtime { entry.band = bands[index] }
            if let binding = nightBinding(metric) {
                entry.uncertainty = binding.uncertainty ? night.output?.features[binding.key]?.levelInterval : nil
                if entry.value != nil {
                    entry.excluded = !row.isDetectorEligible || !row.labels.isDisjoint(with: binding.excludedLabels)
                    entry.outlier = outlier(row: row, output: night.output, binding: binding)
                    entry.excludedOnItsOwnDay = night.output?.acute == .exogenousSingleNight
                        && binding.excludedLabels.contains(.exogenous)
                }
            }
            if entry.value != nil, inputs.userTagged.contains(where: { $0.contains(night.day) }), metric != .sleepDuration, metric != .bedtime {
                entry.excluded = true
                entry.outlier = entry.outlier ?? .userTagged
            }
            entries[night.day] = entry
        }
        return entries
    }

    /// 夜间指标对应的引擎键、急性通道、排除标签与要不要不确定度。
    struct NightBinding {
        let key: FeatureKey
        let channel: AcuteChannel?
        let excludedLabels: Set<ContextLabel>
        let uncertainty: Bool
    }

    static func nightBinding(_ metric: MetricID) -> NightBinding? {
        let baseline = EngineParameters.Baseline.excludedLabels
        switch metric {
        case .hrv: return NightBinding(key: .lnRMSSD, channel: .lnRMSSD, excludedLabels: EngineParameters.SWC.excludedLabels, uncertainty: true)
        case .sleepingHeartRate: return NightBinding(key: .sleepRHR, channel: .sleepRHR, excludedLabels: baseline, uncertainty: true)
        case .respiratoryRate: return NightBinding(key: .respiratoryRate, channel: .respiratoryRate, excludedLabels: baseline, uncertainty: false)
        case .skinTemperature: return NightBinding(key: .skinTemp, channel: .skinTemp, excludedLabels: baseline, uncertainty: false)
        case .bloodOxygen: return NightBinding(key: .spo2, channel: nil, excludedLabels: baseline, uncertainty: false)
        default: return nil
        }
    }

    /// 基线排除标签 → |标准化新息| ≥ 3 → |基线 z| ≥ 3。
    static func outlier(row: FeatureRow, output: DailyEngineOutput?, binding: NightBinding) -> OutlierReason? {
        if !row.labels.isDisjoint(with: binding.excludedLabels) { return .excludedLabel }
        if let innovation = output?.features[binding.key]?.standardizedInnovation, abs(innovation) >= outlierMagnitude {
            return .extremeInnovation
        }
        if let channel = binding.channel, let z = output?.baselineZ[channel], abs(z) >= outlierMagnitude { return .baselineZ }
        return nil
    }

    /// 离群的门：标准化新息裁在 ±3（引擎的裁剪），基线 z 同一个 3。
    static let outlierMagnitude = 3.0

    /// Apple 的白天指标（类型注释）。步速的不确定度取前一夜（起床日 − 1 的那个周期）输出里步速 DLM 水平的区间。
    static func appleEntries(_ metric: MetricID, inputs: SeriesInputs) -> [LocalDay: Entry] {
        var values: [LocalDay: Double] = [:]
        var hot: Set<LocalDay> = []
        for day in inputs.appleDays {
            let value: Double? = switch metric {
            case .steps: day.steps
            case .activityEquivalents: day.activityEquivalents
            case .walkingSpeed: day.walkingSpeed
            case .walkingHeartRate: day.walkingHeartRate
            case .daytimeRestingHeartRate: day.zeroStepHeartRate
            default: nil
            }
            if let value { values[day.day] = value }
            if day.isHot { hot.insert(day.day) }
        }
        let outputs = Dictionary(inputs.nights.map { ($0.day, $0.output) }, uniquingKeysWith: { _, later in later })
        var entries: [LocalDay: Entry] = [:]
        for (day, value) in values {
            var entry = Entry(value: value)
            entry.band = metric == .daytimeRestingHeartRate
                ? BandCalculator.laggedDaytimeRange(values: values, day: day)
                : BandCalculator.rollingMedianIQR28(values: values, day: day)
            if metric == .walkingSpeed {
                entry.uncertainty = outputs[day.adding(days: -1)]??.features[.walkingSpeed]?.levelInterval
            }
            if metric == .walkingHeartRate, hot.contains(day) { entry.outlier = .heatExcluded }
            entries[day] = entry
        }
        return entries
    }

    /// 稀疏样本：同一天多个取均值；不确定度 ± `sd`（给了才有）；剔除的样本（任一剔除）标出、不进平滑线。
    static func sampleEntries(_ samples: [SeriesInputs.Sample], sd: Double?) -> [LocalDay: Entry] {
        var byDay: [LocalDay: [SeriesInputs.Sample]] = [:]
        for sample in samples { byDay[sample.day, default: []].append(sample) }
        var entries: [LocalDay: Entry] = [:]
        for (day, list) in byDay {
            guard let mean = DeterministicStats.mean(list.map(\.value)) else { continue }
            entries[day] = Entry(
                value: mean, band: nil, uncertainty: sd.map { (mean - $0)...(mean + $0) }, outlier: list.lazy.compactMap(\.excluded).first
            )
        }
        return entries
    }

    // MARK: - 平滑线

    /// 7 日线（或稀疏指标的 60 / 28 日均线）；周值没有。HRV 在 ln 上，入睡取环形均值。
    static func rollingValue(_ metric: MetricID, style: MetricStyle, day: LocalDay, entries: [LocalDay: Entry]) -> Double? {
        typealias S = InsightsConstants.Series
        let span: Int
        let minimum: Int
        switch style.cadence {
        case .weekly: return nil
        case .sparse:
            span = metric == .cardioFitness ? S.vo2RollingDays : S.heartRateRecoveryRollingDays
            minimum = S.sparseRollingMinimum
        case .nightly, .daily:
            span = S.rolling7Days
            minimum = S.rolling7MinimumDays
        }
        var window: [Entry] = []
        for offset in 0..<span {
            guard let entry = entries[day.adding(days: -offset)] else { continue }
            // The day's own R1 night is out of its own line (`Entry.excludedOnItsOwnDay`, Insights 1.4.0).
            if entry.isComparable, offset > 0 || !entry.excludedOnItsOwnDay { window.append(entry) }
            if entry.hardwareChanged { break }
        }
        // Most recent first, so `first` carries the measure the line is drawn in; only HRV entries carry one.
        let measure = window.first?.hrvMeasure
        let values = window.compactMap { entry -> Double? in entry.hrvMeasure == measure ? entry.value : nil }
        guard values.count >= minimum else { return nil }
        switch style.scale {
        case .logarithmic: return DeterministicStats.mean(values.map(log))
        case .circular24h: return BandCalculator.circularMean(values)
        case .linear: return DeterministicStats.mean(values)
        }
    }
}
