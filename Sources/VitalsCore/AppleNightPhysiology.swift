import Foundation

/// 主睡眠区间内 Apple Watch 样本 → 一夜的生理汇总（阶段 7 车道 I）。纯函数，读取方（`HealthKitSource`）只负责按区间与来源取样本。
///
/// 口径都是「不冒充」：没有足够的样本就是 nil，不从别的量推；SDNN 与 RMSSD 分开（构念不同，裁定 R-P7-I12）。
public enum AppleNightPhysiology {

    /// 睡眠 RHR 至少要这么多个 5 分钟心率桶（≈ 1 小时有心率）。裁定值（R-P7-I13，校准清单第 78 条）。
    public static let minimumHeartBuckets = 12
    /// 睡眠 RHR 取最低这一比例的桶的均值（至少 1 个桶，向上取整）。裁定值（R-P7-I13）：旧表夜里心率采样稀，
    /// 「最低的 5 分钟」会退化成单个样本；最低 10% 的均值更稳，又仍是睡眠期的低点（与 WHOOP 的睡眠构念同类）。
    public static let lowestBucketFraction = 0.10

    /// 睡眠 RHR（bpm，保留一位小数）。`bucketMeans` = 主睡眠区间内每个 5 分钟桶的平均心率；非有限或非正的桶不计。
    /// 保留一位小数：同一夜重读时浮点末位的抖动不应让内容比较判成「来源更新」而白白重放引擎。
    public static func sleepRestingHeartRate(bucketMeans: [Double]) -> Double? {
        let valid = bucketMeans.filter { $0.isFinite && $0 > 0 }.sorted()
        guard valid.count >= minimumHeartBuckets else { return nil }
        let count = max(1, Int((Double(valid.count) * lowestBucketFraction).rounded(.up)))
        guard let mean = DeterministicStats.mean(valid.prefix(count)) else { return nil }
        return roundedToTenth(mean)
    }

    /// 一夜的 HRV（毫秒）：区间内样本的中位（SDNN 与 RMSSD 各自调用，不混）。非有限或非正的样本不计；没有样本为 nil。
    public static func hrvMilliseconds(samples: [Double]) -> Double? {
        DeterministicStats.median(samples.filter { $0.isFinite && $0 > 0 })
    }

    /// 睡眠呼吸率（次 / 分）：区间内样本的中位。
    public static func respiratoryRate(samples: [Double]) -> Double? {
        DeterministicStats.median(samples.filter { $0.isFinite && $0 > 0 })
    }

    /// SpO2（百分数）：区间内样本的中位。HealthKit 以 0–1 的比例给出，这里换成百分数；超出 (0, 1] 的样本不计。
    public static func spo2Percentage(fractions: [Double]) -> Double? {
        DeterministicStats.median(fractions.filter { $0.isFinite && $0 > 0 && $0 <= 1 }).map { $0 * 100 }
    }

    /// 睡眠腕温（°C，绝对值）：手表每夜写一个值；多于一个时取中位。
    public static func wristTemperature(samples: [Double]) -> Double? {
        DeterministicStats.median(samples.filter(\.isFinite))
    }

    static func roundedToTenth(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }
}
