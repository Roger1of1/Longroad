import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// VO2 max 样本的高温剔除与个体单样本 SD（阶段 7 Task 7，AgeEngine 3.5.0 随版号让 `_ageWeekly` 过期重算；裁定 R-P7-34，缺陷 16）。纯函数。
///
/// - **高温剔除**：Apple 的 VO2 max 估计来自户外走跑时的心率–速度关系，热环境里同样速度心率更高 → 估计偏低（Arngrímsson 2004：35 °C 下
///   VO2max −4%；对可穿戴估计是推断，弱）。锻炼气温 ≥ 30 °C、且样本时刻落在该锻炼结束前后 2 小时内 → 这条样本不进 60 日均值与个体 SD，
///   记一条 `VO2Exclusion`（原因、样本时刻、锻炼结束、气温）。**不校正**：样本值一个字不改（永不改数据），只是不进样本集；没有气温元数据的保留。
/// - **个体单样本 SD**：近 180 天、剔除之后的合格样本按时刻排序，相邻差 d_i 的 1.4826 × MAD / √2（MAD 以 d 的中位为中心：稳健的
///   「单次测量噪声」，差分消掉慢变化）；样本 ≥ 8 个才用，夹 [1.2, 3.0]；不足时 1.2（阶段 3 的裁定值）。只影响区间（后验 SD = SD / √n），不改中心。
/// - 校准门的计数不看剔除（「窗内 ≥ 1 且累计 ≥ 3」数的是合格估计，剔除只影响均值的样本集，计划 Task 7「VO2 剔除只影响 60 日均值的样本集」）。
extension AgeInputsBuilder {

    /// 高温阈值：锻炼气温 ≥ 30 °C（`WorkoutRecord.weatherTemperatureCelsius`，HealthKit 换算的 °C）。
    public static let vo2HeatThresholdCelsius: Double = 30
    /// 样本时刻落在锻炼结束前后这么久以内才算「这次锻炼的估计」。裁定值，计划 Task 7 给的 ± 2 h：Apple 在锻炼结束后几分钟到一小时内写入估计。
    public static let vo2HeatWindow: TimeInterval = 2 * 3_600
    /// 个体 SD 的回看窗（天）。
    public static let vo2SampleSDWindowDays = 180
    /// 个体 SD 至少要这么多个样本（7 个相邻差）。
    public static let vo2SampleSDMinimumSamples = 8
    /// 个体 SD 的夹取范围：下界 = 阶段 3 的 1.2（不比原来窄），上界 3.0（Lambe 2025 一致性界宽，单样本噪声再大也不让区间爆掉）。
    public static let vo2SampleSDRange: ClosedRange<Double> = 1.2...3.0
    /// 正态一致性常数（MAD → SD）。
    static let madToSD: Double = 1.4826

    /// 一条被剔除的 VO2 max 样本（留痕；进 `ageWeekly` 事件）。
    public struct VO2Exclusion: Sendable, Equatable, Codable {
        public enum Reason: String, Sendable, Codable {
            /// 锻炼气温 ≥ 30 °C。
            case heat
        }

        public let reason: Reason
        public let sampleDate: Date
        public let workoutEnd: Date
        public let temperatureCelsius: Double

        public init(reason: Reason, sampleDate: Date, workoutEnd: Date, temperatureCelsius: Double) {
            self.reason = reason
            self.sampleDate = sampleDate
            self.workoutEnd = workoutEnd
            self.temperatureCelsius = temperatureCelsius
        }
    }

    /// 一次周更的 VO2 证据：剔除、个体 SD 与它用了多少样本。
    public struct VO2Evidence: Sendable, Equatable, Codable {
        /// 近 180 天合格样本里被剔除的（按样本时刻升序）。
        public let exclusions: [VO2Exclusion]
        /// 近 180 天合格样本的条数（剔除之前）。
        public let consideredSamples: Int
        /// 单样本 SD（已夹取；样本不足为 1.2）。
        public let sampleSD: Double
        /// 个体 SD 用了的样本数（剔除之后）；< 8 时 `sampleSD` 是缺省 1.2。
        public let sdSamples: Int

        public init(exclusions: [VO2Exclusion], consideredSamples: Int, sampleSD: Double, sdSamples: Int) {
            self.exclusions = exclusions
            self.consideredSamples = consideredSamples
            self.sampleSD = sampleSD
            self.sdSamples = sdSamples
        }
    }

    /// 高温锻炼后的样本：每条样本找它前后 2 小时内结束的锻炼里气温最高的那次，≥ 30 °C 即剔除。没有气温元数据的锻炼不参与。
    /// 结果按样本时刻升序；输入顺序无关。
    public static func heatExcluded(samples: [(date: Date, value: Double)], workouts: [WorkoutRecord]) -> [VO2Exclusion] {
        let hot = workouts.compactMap { workout -> (end: Date, temperature: Double)? in
            guard let temperature = workout.weatherTemperatureCelsius, temperature.isFinite,
                  temperature >= vo2HeatThresholdCelsius else { return nil }
            return (workout.end, temperature)
        }
        guard !hot.isEmpty else { return [] }
        var exclusions: [VO2Exclusion] = []
        for sample in samples.sorted(by: { $0.date < $1.date }) {
            let matches = hot.filter { abs(sample.date.timeIntervalSince($0.end)) <= vo2HeatWindow }
            guard let hottest = matches.max(by: { ($0.temperature, $1.end) < ($1.temperature, $0.end) }) else { continue }
            exclusions.append(VO2Exclusion(reason: .heat, sampleDate: sample.date, workoutEnd: hottest.end, temperatureCelsius: hottest.temperature))
        }
        return exclusions
    }

    /// 个体单样本 SD：按时刻排序的相邻差的 1.4826 × MAD / √2，样本 < 8 → 1.2，夹 [1.2, 3.0]。
    public static func vo2SampleSD(samples: [(date: Date, value: Double)]) -> Double {
        let values = samples.sorted { $0.date < $1.date }.map(\.value).filter(\.isFinite)
        guard values.count >= vo2SampleSDMinimumSamples else { return vo2MaxSampleSD }
        let differences = zip(values.dropFirst(), values).map { $0 - $1 }
        guard let center = DeterministicStats.median(differences),
              let mad = DeterministicStats.median(differences.map { abs($0 - center) }) else { return vo2MaxSampleSD }
        let sd = madToSD * mad / 2.0.squareRoot()
        return min(max(sd, vo2SampleSDRange.lowerBound), vo2SampleSDRange.upperBound)
    }

    /// 一次周更的 VO2 证据：近 180 天合格样本（有限、在可信范围内、不晚于 `now`）→ 高温剔除 → 剔除后的样本估个体 SD。
    public static func vo2Evidence(samples: [(date: Date, value: Double)], workouts: [WorkoutRecord], now: Date) -> VO2Evidence {
        let considered = sdWindowSamples(samples, now: now)
        let exclusions = heatExcluded(samples: considered, workouts: workouts)
        let kept = removingExcluded(considered, exclusions: exclusions)
        return VO2Evidence(
            exclusions: exclusions, consideredSamples: considered.count, sampleSD: vo2SampleSD(samples: kept), sdSamples: kept.count
        )
    }

    // MARK: - 内部

    /// 近 180 天（含两端）、有限、在可信范围内的样本，按时刻升序。
    public static func sdWindowSamples(_ samples: [(date: Date, value: Double)], now: Date) -> [(date: Date, value: Double)] {
        let windowStart = now.addingTimeInterval(-TimeInterval(vo2SampleSDWindowDays) * 86_400)
        let range = AgeParameters.Metric.VO2Max.clampRange
        return samples
            .filter { $0.date >= windowStart && $0.date <= now && $0.value.isFinite && range.contains($0.value) }
            .sorted { $0.date < $1.date }
    }

    /// 去掉被剔除的样本（按样本时刻认；同一时刻多条同时去掉）。样本值不动。
    static func removingExcluded(
        _ samples: [(date: Date, value: Double)], exclusions: [VO2Exclusion]
    ) -> [(date: Date, value: Double)] {
        guard !exclusions.isEmpty else { return samples }
        let excluded = Set(exclusions.map(\.sampleDate))
        return samples.filter { !excluded.contains($0.date) }
    }
}
