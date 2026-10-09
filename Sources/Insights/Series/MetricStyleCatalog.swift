import Foundation
import VitalsCore

/// 统一样式契约（第 4.3 节表，逐项；`MetricStyleCatalogTests` 钉住）。一张表管全部指标：每个指标一种图表风格、每个数带来源设备（R-P7-39）。
///
/// 表里没写死、这里取的值（裁定值，随 T23 复核）：步数与活动当量的来源记 Apple Watch（HealthKit 已合并手表与手机）；皮温「0 ± 2 × 刻度」、
/// SpO₂「辅助通道滞后范围」、白天零步心率「滞后范围」三者都是滞后典型范围 `laggedTypicalRange`；显示小数位按各自量纲的有效精度。
public enum MetricStyleCatalog {

    /// 按夜间来源（阶段 7 车道 I T35）：只戴 Apple Watch 时，表里记 WHOOP 的夜间指标改记 Apple Watch（数来自手表的夜）；其余一格不改。
    /// WHOOP 来源与 `style(for:)` 相同。
    public static func style(for metric: MetricID, nightSource: NightSource) -> MetricStyle {
        let style = style(for: metric)
        guard nightSource == .appleWatch, style.source == .whoop else { return style }
        return MetricStyle(
            metric: style.metric, source: .appleWatch, unit: style.unit, scale: style.scale, cadence: style.cadence, band: style.band,
            displayFractionDigits: style.displayFractionDigits, higherIsBetter: style.higherIsBetter, directionOnly: style.directionOnly
        )
    }

    public static func style(for metric: MetricID) -> MetricStyle {
        switch metric {
        case .hrv:
            MetricStyle(metric: metric, source: .whoop, unit: .milliseconds, scale: .logarithmic, cadence: .nightly, band: .swc28,
                        displayFractionDigits: 0, higherIsBetter: true, directionOnly: false)
        case .sleepingHeartRate:
            MetricStyle(metric: metric, source: .whoop, unit: .beatsPerMinute, scale: .linear, cadence: .nightly, band: .laggedTypicalRange,
                        displayFractionDigits: 0, higherIsBetter: false, directionOnly: false)
        case .respiratoryRate:
            MetricStyle(metric: metric, source: .whoop, unit: .breathsPerMinute, scale: .linear, cadence: .nightly, band: .laggedTypicalRange,
                        displayFractionDigits: 1, higherIsBetter: nil, directionOnly: false)
        case .skinTemperature:
            MetricStyle(metric: metric, source: .whoop, unit: .degreesCelsiusDelta, scale: .linear, cadence: .nightly,
                        band: .laggedTypicalRange, displayFractionDigits: 1, higherIsBetter: nil, directionOnly: false)
        case .bloodOxygen:
            MetricStyle(metric: metric, source: .whoop, unit: .percent, scale: .linear, cadence: .nightly, band: .laggedTypicalRange,
                        displayFractionDigits: 1, higherIsBetter: nil, directionOnly: false)
        case .sleepDuration:
            MetricStyle(metric: metric, source: .whoop, unit: .hours, scale: .linear, cadence: .nightly, band: .personalNeed,
                        displayFractionDigits: 1, higherIsBetter: nil, directionOnly: false)
        case .sleepRegularity:
            MetricStyle(metric: metric, source: .whoop, unit: .sriPoints, scale: .linear, cadence: .weekly, band: .rollingMedian8Weeks,
                        displayFractionDigits: 0, higherIsBetter: true, directionOnly: false)
        case .bedtime:
            MetricStyle(metric: metric, source: .whoop, unit: .minuteOfDay, scale: .circular24h, cadence: .nightly, band: .circularMedian28,
                        displayFractionDigits: 0, higherIsBetter: nil, directionOnly: false)
        case .steps:
            MetricStyle(metric: metric, source: .appleWatch, unit: .steps, scale: .linear, cadence: .daily, band: .rollingMedianIQR28,
                        displayFractionDigits: 0, higherIsBetter: true, directionOnly: false)
        case .activityEquivalents:
            MetricStyle(metric: metric, source: .appleWatch, unit: .stepEquivalents, scale: .linear, cadence: .daily,
                        band: .rollingMedianIQR28, displayFractionDigits: 0, higherIsBetter: true, directionOnly: false)
        case .cardioFitness:
            MetricStyle(metric: metric, source: .appleWatch, unit: .mlPerKgPerMin, scale: .linear, cadence: .sparse, band: .none,
                        displayFractionDigits: 1, higherIsBetter: true, directionOnly: true)
        case .walkingSpeed:
            MetricStyle(metric: metric, source: .iPhone, unit: .metersPerSecond, scale: .linear, cadence: .daily, band: .rollingMedianIQR28,
                        displayFractionDigits: 2, higherIsBetter: true, directionOnly: false)
        case .walkingHeartRate:
            MetricStyle(metric: metric, source: .appleWatch, unit: .beatsPerMinute, scale: .linear, cadence: .daily, band: .rollingMedianIQR28,
                        displayFractionDigits: 0, higherIsBetter: false, directionOnly: false)
        case .heartRateRecovery:
            MetricStyle(metric: metric, source: .appleWatch, unit: .beatsPerMinute, scale: .linear, cadence: .sparse, band: .none,
                        displayFractionDigits: 0, higherIsBetter: true, directionOnly: false)
        case .daytimeRestingHeartRate:
            MetricStyle(metric: metric, source: .appleWatch, unit: .beatsPerMinute, scale: .linear, cadence: .daily,
                        band: .laggedTypicalRange, displayFractionDigits: 0, higherIsBetter: nil, directionOnly: false)
        case .bodyAge:
            MetricStyle(metric: metric, source: .derived, unit: .years, scale: .linear, cadence: .weekly, band: .onParBand,
                        displayFractionDigits: 0, higherIsBetter: nil, directionOnly: false)
        }
    }

    /// 全部指标的样式，按 `MetricID.allCases` 顺序。
    public static var all: [MetricStyle] {
        MetricID.allCases.map(style(for:))
    }
}
