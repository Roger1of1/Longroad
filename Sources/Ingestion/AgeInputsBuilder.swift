import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// 把库里的东西组装成周更器的输入（规格 6.3 五指标的观测摘要 + 6.4 校准中的五个计数）。纯函数，不读时钟、不读库。
///
/// 五指标的来源（阶段 3 Task 11 契约）：
/// - **sleepRHR / walkingSpeed**：最新一份带该特征的 `DailyEngineOutput` 的 DLM 水平；posteriorSD = 90% 可信区间半宽 ÷ 1.645
///   （`AgeParameters.Status.levelIntervalHalfWidthToSD`，与状态项同一换算）；样本数 = 传入输出里该特征有观测的夜数。
/// - **vo2Max**：近 `vo2MaxWindowDays` 日合格 Apple 样本（有限且在 `AgeParameters.Metric.VO2Max.clampRange` 内）的均值；
///   posteriorSD = `vo2MaxSampleSD` / √n；`isStale` = 近 `AgeParameters.Metric.VO2Max.staleAfterDays` 日无样本；窗内一条都没有则不出现。
/// - **sleepRegularity**：`SleepRegularityIndex` 从近 `sriWindowDays` 日睡眠算 5 个周值（最近一窗以昨天为末日，逐窗前推 7 天），
///   `smoothed` 取最近 4 个非 nil 周的均值；posteriorSD = 周间样本 SD ÷ √n；不足 4 个有效周则不出现。
/// - **systolicBP**：阶段 3 不接（nil）。
/// 校准偏置：`settings.vo2MaxCalibrationOffset`（设置页填校准值时一次算好）优先；没存但有校准值时按当前 60 日均值临时算——
/// 只是首周过渡，Task 15 设置页要在写入校准值时调 `vo2MaxCalibrationOffset(calibration:samples:now:)` 存下来。
public enum AgeInputsBuilder {
    /// 规格 6.3：VO2 max 取 60 日均值。
    public static let vo2MaxWindowDays = 60
    /// 裁定值，规格未给：单条 Apple VO2 max 估计的观测 SD（简报「posteriorSD = 1.2/√n」）。（2026-09-19）
    public static let vo2MaxSampleSD: Double = 1.2
    /// 规格 6.3 SRI 行：7 天窗后 4 周平滑 → 5 个连续窗覆盖 35 天。
    public static let sriWindowDays = 35
    /// SRI 周窗数（= sriWindowDays / 7）。
    public static let sriWeekCount = 5
    /// 规格 6.5 末条：个体内相关用最近 90 天的日级 d_t。
    public static let correlationWindowDays = 90

    public static func inputs(
        profile: UserProfile,
        settings: ProfileSettings,
        outputs: [DailyEngineOutput],
        rows: [FeatureRow],
        appleDailies: [AppleDailyRecord],
        vo2MaxSamples: [(date: Date, value: Double)],
        sleeps: [SleepRecord],
        now: Date,
        calendar: Calendar
    ) -> (inputs: AgeInputs, gate: CalibrationGateInputs) {
        var metrics: [AgeMetric: MetricObservation] = [:]
        let ordered = outputs.sorted { $0.dayIndex < $1.dayIndex }

        if let rhr = levelObservation(.sleepRHR, outputs: ordered) { metrics[.sleepRHR] = rhr }
        if let speed = levelObservation(.walkingSpeed, outputs: ordered) { metrics[.walkingSpeed] = speed }

        let vo2 = qualifiedVO2Samples(vo2MaxSamples, now: now)
        if let observation = vo2MaxObservation(vo2, now: now) { metrics[.vo2Max] = observation }

        let weekly = sriWeeklyValues(sleeps: sleeps, now: now, calendar: calendar)
        if let sri = sriObservation(weekly: weekly) { metrics[.sleepRegularity] = sri }

        let offset = settings.vo2MaxCalibrationOffset
            ?? settings.vo2MaxCalibration.flatMap { vo2MaxCalibrationOffset(calibration: $0, samples: vo2, now: now) }

        let inputs = AgeInputs(
            profile: profile,
            metrics: metrics,
            vo2MaxCalibrationOffset: offset,
            sleepRHRReferenceOverride: settings.sleepRHRReferenceOverride,
            hasRecentHypertensionEvent: false
        )
        let gate = CalibrationGateInputs(
            vo2MaxSamples: recentCount(vo2, since: now.addingTimeInterval(-sampleWindow)),
            scoredNights: rows.filter(\.isScored).count,
            sriValidWeeks: weekly.count,
            walkingSpeedWeeks: walkingSpeedWeeks(appleDailies: appleDailies, now: now, calendar: calendar),
            daysSinceFirstScored: daysSinceFirstScored(rows: rows, now: now, calendar: calendar)
        )
        return (inputs, gate)
    }

    /// 规格 6.3：校准偏置 = 实验室值 − 同期 Apple 60 日均值。窗内没有样本 → nil（没有均值可减）。
    public static func vo2MaxCalibrationOffset(calibration: Double, samples: [(date: Date, value: Double)], now: Date) -> Double? {
        let qualified = qualifiedVO2Samples(samples, now: now)
        guard !qualified.isEmpty, calibration.isFinite else { return nil }
        return calibration - mean(qualified.map(\.value))
    }

    /// 状态项的 ρ：≥42 对时用自身估计（|r| 钳 [0, 0.9]），否则规格默认 0.5。
    public static func intraIndividualCorrelation(outputs: [DailyEngineOutput]) -> Double {
        StatusItem.intraIndividualCorrelation(outputs: outputs) ?? AgeParameters.Status.defaultIntraCorrelation
    }

    // MARK: - 私有

    private static var sampleWindow: TimeInterval {
        TimeInterval(AgeParameters.Display.CalibrationExit.sampleWindowDays) * 86_400
    }

    /// 最新一份带该特征的输出的水平；样本数 = 有观测（`deviationFromLevel` 非 nil）的夜数。
    static func levelObservation(_ key: FeatureKey, outputs: [DailyEngineOutput]) -> MetricObservation? {
        guard let latest = outputs.last(where: { $0.features[key] != nil }),
              let feature = latest.features[key], feature.level.isFinite else { return nil }
        let halfWidth = (feature.levelInterval.upperBound - feature.levelInterval.lowerBound) / 2
        let sd = max(0, halfWidth / AgeParameters.Status.levelIntervalHalfWidthToSD)
        let observed = outputs.filter { $0.features[key]?.deviationFromLevel != nil }.count
        return MetricObservation(value: feature.level, posteriorSD: sd.isFinite ? sd : 0, sampleCount: observed)
    }

    /// 窗内、有限、在可信范围内的样本，按时刻升序。
    static func qualifiedVO2Samples(_ samples: [(date: Date, value: Double)], now: Date) -> [(date: Date, value: Double)] {
        let windowStart = now.addingTimeInterval(-TimeInterval(vo2MaxWindowDays) * 86_400)
        let range = AgeParameters.Metric.VO2Max.clampRange
        return samples
            .filter { $0.date >= windowStart && $0.date <= now && $0.value.isFinite && range.contains($0.value) }
            .sorted { $0.date < $1.date }
    }

    static func vo2MaxObservation(_ qualified: [(date: Date, value: Double)], now: Date) -> MetricObservation? {
        guard !qualified.isEmpty else { return nil }
        let staleStart = now.addingTimeInterval(-TimeInterval(AgeParameters.Metric.VO2Max.staleAfterDays) * 86_400)
        let n = qualified.count
        return MetricObservation(
            value: mean(qualified.map(\.value)),
            posteriorSD: vo2MaxSampleSD / Double(n).squareRoot(),
            sampleCount: n,
            isStale: recentCount(qualified, since: staleStart) == 0
        )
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

    static func sriObservation(weekly: [Double]) -> MetricObservation? {
        guard let smoothed = SleepRegularityIndex.smoothed(weekly: weekly) else { return nil }
        let n = weekly.count
        return MetricObservation(value: smoothed, posteriorSD: sampleSD(weekly) / Double(n).squareRoot(), sampleCount: n)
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
    static func daysSinceFirstScored(rows: [FeatureRow], now: Date, calendar: Calendar) -> Int {
        guard let first = rows.filter(\.isScored).min(by: { $0.cycleStart < $1.cycleStart }) else { return 0 }
        let start = calendar.startOfDay(for: first.cycleStart)
        let today = calendar.startOfDay(for: now)
        return max(0, calendar.dateComponents([.day], from: start, to: today).day ?? 0)
    }

    static func mean(_ values: [Double]) -> Double {
        values.reduce(0, +) / Double(values.count)
    }

    /// 样本标准差（n − 1）；n < 2 → 0。
    static func sampleSD(_ values: [Double]) -> Double {
        guard values.count >= 2 else { return 0 }
        let m = mean(values)
        let sum = values.reduce(0) { $0 + ($1 - m) * ($1 - m) }
        return (sum / Double(values.count - 1)).squareRoot()
    }
}
