import Foundation
import ModelEngine

/// 周报第二句「有意义的趋势」的一条发现（语言中立；AppCore 从 `finding` 事件映射，阶段 7 Task 24）。
///
/// - `key`：发现的身份，与周日推送的去重同一口径——(层, 指标, 方向)：`"<层>.<FeatureKey>.<worsening|improving>"`（`key(layer:feature:worsening:)`）。
///   周报的 `pushedFindingKey` 就是它；第二句的不变式按它认（R-P7-30）。
/// - 幅度一律为正、自然单位（`magnitude` 配 `unit`），方向在 `direction`（只有 `higher` / `lower`）——周报只说走高 / 走低，不说变好变差
///  （与推送里 HRV 的「走低 / 走高」同一处理，更温和；用户需求第十条）。夜间 HRV 的 ln 差换成百分比：100 · |e^Δ − 1|（对数刻度上的差就是比值，
///   「约低 8%」比「低 0.08 ln」读得懂；裁定 R-P7-E22）。行为层的作息波动（睡眠中点周内 SD，秒）记在规律性下、单位小时，方向「更低」=
///   波动变大（渲染层说成分钟）。
/// - `weeks`：持续多久——长期层是累计窗 8 周，行为层是参与回归的周数。
///
/// 满 52 周后的同比与 T17 换的长期层推断从同一个口子进来：AppCore 把它们也映射成 `DigestFinding` 交给周报（`WeeklyDigestInputs.otherFindings`），
/// 周报的选句与不变式不用改。
public struct DigestFinding: Sendable, Equatable, Codable {
    public let key: String
    public let metric: MetricID
    public let direction: ChangeVerdict
    public let magnitude: Double
    public let unit: MetricUnit
    public let weeks: Int

    public init(key: String, metric: MetricID, direction: ChangeVerdict, magnitude: Double, unit: MetricUnit, weeks: Int) {
        self.key = key
        self.metric = metric
        self.direction = direction
        self.magnitude = magnitude
        self.unit = unit
        self.weeks = weeks
    }

    /// 这条发现作为周报一句的判定。
    public var verdict: DigestVerdict {
        .changed(metric: metric, direction: direction, magnitude: magnitude, unit: unit, weeks: weeks)
    }

    /// 发现的身份（见类型注释）。`layer` 是 `NotificationLayer.rawValue`（`longTerm` / `behavior`）。
    public static func key(layer: String, feature: FeatureKey, worsening: Bool) -> String {
        "\(layer).\(feature.rawValue).\(worsening ? "worsening" : "improving")"
    }

    /// 长期层的一条发现；特征不是数据产品的指标时 nil。
    public static func longTerm(_ finding: LongTermFinding) -> DigestFinding? {
        guard let (metric, magnitude, unit) = natural(feature: finding.key, change: finding.cumulativeChange) else { return nil }
        return DigestFinding(
            key: key(layer: layerLongTerm, feature: finding.key, worsening: !finding.isImprovement), metric: metric,
            direction: direction(feature: finding.key, change: finding.cumulativeChange), magnitude: magnitude, unit: unit,
            weeks: EngineParameters.LongTerm.cumulativeWindowDays / 7
        )
    }

    /// 行为层的一条发现（只报坏方向，规格 7.3）；特征不是数据产品的指标时 nil。
    public static func behavior(_ finding: BehaviorFinding) -> DigestFinding? {
        guard let (metric, magnitude, unit) = natural(feature: finding.key, change: finding.cumulativeChange) else { return nil }
        return DigestFinding(
            key: key(layer: layerBehavior, feature: finding.key, worsening: true), metric: metric,
            direction: direction(feature: finding.key, change: finding.cumulativeChange), magnitude: magnitude, unit: unit,
            weeks: finding.weeks
        )
    }

    /// `NotificationLayer` 的两个 rawValue（Insights 不依赖 AppCore；AppCore 的测试对拍两处相等）。
    public static let layerLongTerm = "longTerm"
    public static let layerBehavior = "behavior"

    /// 特征 → 数据产品的指标、自然单位的幅度（正）与单位。
    static func natural(feature: FeatureKey, change: Double) -> (MetricID, Double, MetricUnit)? {
        guard change.isFinite else { return nil }
        switch feature {
        case .lnRMSSD: return (.hrv, percent(lnChange: change), .percent)
        case .sleepRHR: return (.sleepingHeartRate, abs(change), .beatsPerMinute)
        case .respiratoryRate: return (.respiratoryRate, abs(change), .breathsPerMinute)
        case .skinTemp: return (.skinTemperature, abs(change), .degreesCelsiusDelta)
        case .spo2: return (.bloodOxygen, abs(change), .percent)
        case .vo2Max: return (.cardioFitness, abs(change), .mlPerKgPerMin)
        case .walkingSpeed: return (.walkingSpeed, abs(change), .metersPerSecond)
        case .steps: return (.steps, abs(change), .steps)
        // 睡眠中点周内 SD（秒）：规律性一栏，单位小时（渲染成分钟）。
        case .sleepOnsetShift: return (.sleepRegularity, abs(change) / 3_600, .hours)
        case .totalSleepTime: return (.sleepDuration, abs(change) / 3_600, .hours)
        case .standHours: return nil
        // 阶段 7 Task 18：两个心肺通道（bpm）。
        case .walkingHeartRate: return (.walkingHeartRate, abs(change), .beatsPerMinute)
        case .heartRateRecovery: return (.heartRateRecovery, abs(change), .beatsPerMinute)
        }
    }

    /// 方向：作息波动（SD）变大 = 规律性更低；其余按变化的符号。
    static func direction(feature: FeatureKey, change: Double) -> ChangeVerdict {
        if feature == .sleepOnsetShift { return change > 0 ? .lower : .higher }
        return change > 0 ? .higher : .lower
    }

    /// ln 差 → 百分比的幅度 100 · |e^Δ − 1|。
    public static func percent(lnChange: Double) -> Double {
        abs(exp(lnChange) - 1) * 100
    }
}
