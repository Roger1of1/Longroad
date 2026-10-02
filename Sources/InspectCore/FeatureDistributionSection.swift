import Foundation
import ModelEngine
import VitalsCore

/// 第 4 节「各特征的真实分布」：引擎实际看到的观测值（`FeatureFilter.observationValue`，与滤波器同一取值、同一单位）的
/// 均值 / SD / 分位数，对照 `FeatureModelSpecs` 的冷启动先验（warmup 为空时的水平先验：lnRMSSD 是 Natarajan 表 + 训练者上移，
/// 其余是 `EngineParameters.FeatureModel.fallbackPrior`）与观测噪声初值。
///
/// 标记：
/// - 「偏离先验」：|均值 − 先验中心| > `deviationFlagSD` × 先验 SD。先验只管前几夜（之后被数据主导），偏离大说明冷启动那几夜
///   的水平与不确定度对这个人不合适——lnRMSSD 前 14 夜、睡眠 RHR 前 7 夜的经验替换能不能兜住，要看第 3 节冷启动段。
/// - 「噪声 ×r」：一阶差分估计 √(Var(Δx)/2) 与观测噪声初值之比落在 [1/`noiseFlagRatio`, `noiseFlagRatio`] 之外——
///   规格 5.6 在 ≥ 30 夜后按同一式在线重估，差太多意味着前 30 夜的滤波增益偏了。
enum FeatureDistributionSection {

    /// 偏离先验的标记阈值（先验 SD 的倍数）。任务要求 2 SD。
    static let deviationFlagSD: Double = 2
    /// 噪声比的标记阈值。裁定值：2 倍（方差 4 倍）以内视为初值合理。
    static let noiseFlagRatio: Double = 2

    /// 报告里的十个特征与显示精度（顺序即表格顺序；阶段 7 Task 18 加步行平均心率与心率恢复）。
    static let features: [(key: FeatureKey, unit: String, digits: Int)] = [
        (.lnRMSSD, "ln ms", 3),
        (.sleepRHR, "bpm", 1),
        (.respiratoryRate, "rpm", 2),
        (.skinTemp, "°C", 2),
        (.spo2, "%", 1),
        (.totalSleepTime, "分钟", 0),
        (.sleepOnsetShift, "距正午小时", 2),
        (.steps, "步 / 白天", 0),
        (.walkingHeartRate, "bpm", 1),
        (.heartRateRecovery, "bpm", 1),
    ]

    /// 一个特征的一行结果。
    struct Row: Sendable {
        let key: FeatureKey
        let summary: InspectStatistics.Summary?
        /// 先验（中心, SD）；缺档案时 lnRMSSD 为 nil。
        let prior: (center: Double, sd: Double)?
        let noiseSD: Double
        let differenceNoiseSD: Double?
        /// 落在先验中心 ± `deviationFlagSD` × 先验 SD 之外的观测占比；没有先验或没有观测时 nil。
        let outsideFraction: Double?

        /// (均值 − 先验中心) / 先验 SD。
        var deviationInPriorSD: Double? {
            guard let summary, let prior, prior.sd > 0 else { return nil }
            return (summary.mean - prior.center) / prior.sd
        }

        var isDeviant: Bool { abs(deviationInPriorSD ?? 0) > deviationFlagSD }

        var noiseRatio: Double? {
            differenceNoiseSD.map { $0 / noiseSD }
        }

        var isNoiseOff: Bool {
            guard let ratio = noiseRatio, ratio > 0 else { return false }
            return ratio > noiseFlagRatio || ratio < 1 / noiseFlagRatio
        }
    }

    static func rows(_ analysis: InspectAnalysis) -> [Row] {
        features.map { feature in
            let series = analysis.rows.map { FeatureFilter.observationValue(key: feature.key, row: $0) }
            let values = series.compactMap { $0 }
            let prior = prior(for: feature.key, profile: analysis.profile)
            let outside = prior.flatMap { prior -> Double? in
                guard !values.isEmpty else { return nil }
                let outliers = values.filter { abs($0 - prior.center) > deviationFlagSD * prior.sd }.count
                return Double(outliers) / Double(values.count)
            }
            return Row(
                key: feature.key,
                summary: InspectStatistics.summary(values),
                prior: prior,
                noiseSD: EngineParameters.FeatureModel.observationNoiseSD(for: feature.key),
                differenceNoiseSD: InspectStatistics.differenceNoiseSD(series),
                outsideFraction: outside
            )
        }
    }

    /// 冷启动水平先验。有档案时取 `FeatureModelSpecs.prior(for:profile:warmup: [])` 的第一分量（水平）与其方差；
    /// 没有档案时 lnRMSSD 无从查表（nil），其余键与档案无关，直接取 `fallbackPrior`。
    static func prior(for key: FeatureKey, profile: UserProfile?) -> (center: Double, sd: Double)? {
        if let profile {
            let state = FeatureModelSpecs.prior(for: key, profile: profile, warmup: [])
            guard let center = state.mean.first, let variance = state.covariance.first else { return nil }
            return (center, variance.squareRoot())
        }
        guard key != .lnRMSSD else { return nil }
        return EngineParameters.FeatureModel.fallbackPrior(for: key)
    }

    static func render(_ analysis: InspectAnalysis) -> String {
        let rows = rows(analysis)
        var lines = ["## 4. 各特征的真实分布", ""]
        lines.append(
            "取值与单位同引擎滤波器（`FeatureFilter.observationValue`）：recovery 四项只取已打分夜，TST 以分钟、入睡以距正午小时计。"
                + "先验 = 冷启动水平先验（warmup 为空）；噪声初值 = `EngineParameters.FeatureModel.observationNoiseSD`；"
                + "差分噪声 = √(Var(Δx)/2)，只用相邻两夜都有值的配对。"
        )
        lines.append("")
        var table = MarkdownTable([
            "特征", "单位", "n", "均值", "SD", "P5", "P25", "P50", "P75", "P95", "先验中心 ± SD", "均值偏离（先验 SD）", "±2 SD 外", "噪声初值", "差分噪声", "标记",
        ])
        for (feature, row) in zip(features, rows) {
            let digits = feature.digits
            let summary = row.summary
            var flags: [String] = []
            if row.isDeviant { flags.append("⚠ 偏离先验 > \(InspectFormat.number(deviationFlagSD, 0)) SD") }
            if row.isNoiseOff, let ratio = row.noiseRatio { flags.append("噪声 ×\(InspectFormat.number(ratio, 2))") }
            table.append([
                feature.key.rawValue,
                feature.unit,
                String(summary?.count ?? 0),
                summary.map { InspectFormat.number($0.mean, digits) } ?? "—",
                InspectFormat.optional(summary?.sd, digits),
                InspectFormat.optional(summary?.p5, digits),
                InspectFormat.optional(summary?.p25, digits),
                InspectFormat.optional(summary?.median, digits),
                InspectFormat.optional(summary?.p75, digits),
                InspectFormat.optional(summary?.p95, digits),
                row.prior.map { "\(InspectFormat.number($0.center, digits)) ± \(InspectFormat.number($0.sd, max(digits, 2)))" } ?? "—（缺档案）",
                row.deviationInPriorSD.map { InspectFormat.signed($0, 2) } ?? "—",
                row.outsideFraction.map(InspectFormat.percent) ?? "—",
                InspectFormat.number(row.noiseSD, max(digits, 2)),
                InspectFormat.optional(row.differenceNoiseSD, max(digits, 2)),
                flags.joined(separator: "；"),
            ])
        }
        lines.append(table.render())
        lines.append("")
        if let hrv = rows.first(where: { $0.key == .lnRMSSD })?.summary {
            lines.append(
                "- lnRMSSD 均值 \(InspectFormat.number(hrv.mean, 3)) ≈ rMSSD \(InspectFormat.number(exp(hrv.mean), 0)) ms"
                    + "（P5–P95：\(InspectFormat.number(exp(hrv.p5), 0))–\(InspectFormat.number(exp(hrv.p95), 0)) ms）。"
            )
        }
        if let onset = rows.first(where: { $0.key == .sleepOnsetShift })?.summary {
            lines.append(
                "- 入睡均值 \(onsetClock(onset.mean))（P5–P95：\(onsetClock(onset.p5))–\(onsetClock(onset.p95))）。"
            )
        }
        let deviant = rows.filter(\.isDeviant).map(\.key.rawValue)
        lines.append(
            deviant.isEmpty
                ? "- 没有特征偏离冷启动先验 > \(InspectFormat.number(deviationFlagSD, 0)) SD。"
                : "- 偏离冷启动先验 > \(InspectFormat.number(deviationFlagSD, 0)) SD：\(deviant.joined(separator: "、"))。"
        )
        return lines.joined(separator: "\n")
    }

    /// 距正午小时 → 当地钟点（11.5 → 23:30，12.5 → 00:30）。
    static func onsetClock(_ hoursFromNoon: Double) -> String {
        let minutes = Int(((hoursFromNoon + 12) * 60).rounded())
        let wrapped = ((minutes % 1_440) + 1_440) % 1_440
        return "\(InspectFormat.padded(wrapped / 60, 2)):\(InspectFormat.padded(wrapped % 60, 2))"
    }
}
