import Foundation
import SceneEngine
import VitalsCore

/// HR_base 的三级回退（规格 10.4「白天基线」）：过去 14 天白天窗内步数 = 0 的桶的心率中位数；**不足 14 天**（有心率的当地日
/// 不满 14 个）用 7 天窗；不足 7 天用 WHOOP 睡眠 RHR + 8 bpm；连 RHR 都没有 → nil。每一级还要静止桶 ≥
/// `SceneConstants.Activity.Baseline.windowMinimumBuckets`（Task 7 裁定），不够也退下一级。
/// 「白天窗」= 不落在任何睡眠记录（含小睡）区间内的桶。纯函数。
public enum HeartRateBaselineResolver {
    public enum Source: String, Sendable, Equatable, Codable {
        case fourteenDays
        case sevenDays
        case sleepRestingHeartRate
    }

    public struct Resolution: Sendable, Equatable, Codable {
        public let value: Double
        public let source: Source

        public init(value: Double, source: Source) {
            self.value = value
            self.source = source
        }
    }

    /// - `buckets`：到 `now` 为止至少 14 天的 5 分钟桶（更早的忽略）。
    /// - `sleeps`：同一窗口的睡眠记录，用来剔除睡眠中的桶。
    /// - `sleepRestingHeartRate`：最近一次 SCORED recovery 的睡眠 RHR。
    /// - `calendar`：数「有心率的当地日」用。
    public static func resolve(
        buckets: [ActivityBucket], sleeps: [SleepRecord], now: Date, sleepRestingHeartRate: Double?, calendar: Calendar
    ) -> Resolution? {
        let intervals = sleeps.map { ($0.start, $0.end) }
        let daytime = buckets.filter { bucket in
            !intervals.contains { bucket.start >= $0.0 && bucket.start < $0.1 }
        }
        let fourteen = daytime.filter { $0.start >= now.addingTimeInterval(-Double(AppCoreConstants.Intraday.baselineWindowDays) * 86_400) }
        if coveredDays(fourteen, calendar: calendar) >= AppCoreConstants.Intraday.baselineWindowDays,
           let value = ActivityRecognizer.baseline(buckets: fourteen) {
            return Resolution(value: value, source: .fourteenDays)
        }
        let seven = fourteen.filter { $0.start >= now.addingTimeInterval(-Double(AppCoreConstants.Intraday.baselineFallbackWindowDays) * 86_400) }
        if coveredDays(seven, calendar: calendar) >= AppCoreConstants.Intraday.baselineFallbackWindowDays,
           let value = ActivityRecognizer.baseline(buckets: seven) {
            return Resolution(value: value, source: .sevenDays)
        }
        if let rhr = sleepRestingHeartRate, rhr.isFinite {
            return Resolution(value: rhr + SceneConstants.Activity.Baseline.rhrFallbackOffset, source: .sleepRestingHeartRate)
        }
        return nil
    }

    /// 有心率样本的当地日数。
    static func coveredDays(_ buckets: [ActivityBucket], calendar: Calendar) -> Int {
        Set(buckets.filter { $0.heartRate != nil }.map { calendar.startOfDay(for: $0.start) }).count
    }
}
