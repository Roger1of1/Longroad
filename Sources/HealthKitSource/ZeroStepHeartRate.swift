import Foundation
import VitalsCore

/// 白天零步心率的日聚合（阶段 7 Task 4，规格 4.2 的白天心率佐证、审计第 11 项；只落库，T13 才消费）。
///
/// 白天窗 `[window.lowerBound, window.upperBound)` 切成与佩戴时长代理同一套 5 分钟桶（`HealthKitSource.heartRateBucketLength`，
/// 两张桶表都锚在窗起点）。**零步桶** = 有 Apple Watch 心率均值、且同一个桶里没有步数样本或步数和为 0 的桶；取这些桶心率均值的中位数。
///
/// 「没有步数样本」也算零步（裁定 R-P7-G2）：HealthKit 的累计统计对没有样本的桶给 nil 而不是 0，手表在戴（这个桶有心率）却一步
/// 没走时就是这样——手表与 iPhone 不写 0 步的样本。只认「和为 0」会让零步桶在真机上几乎永远凑不够。这与 `SceneEngine` 的
/// `ActivityRecognizer.baseline`（只认 `steps == 0`）口径不同，那边是活动识别的白天基线，不在本任务里改；两者的真机取值由
/// `docs/field-validation.md` 第 5d 项核对。
public enum ZeroStepHeartRate {
    /// 零步桶少于这么多个（24 个 = 2 小时）→ 中位数为 nil，桶数照记。
    /// 裁定值，规格未给：与活动识别白天基线的样本门槛 `SceneConstants.Activity.Baseline.windowMinimumBuckets` 同一个数（计划 Task 4
    /// 规则原文；校准清单第 75 条：只在手表常开省电模式、桶数普遍偏少时才议 12）。
    public static let minimumBuckets = 24

    /// 纯函数。`heartRate` / `steps` 是 `HealthQuerying.bucketStatistics` 的两张表（桶起点 → 心率均值 / 步数和，只含有样本的桶）；
    /// 按同一栅格归位（`HealthKitSource.assembleBuckets`：起点亚秒抖动向下取整），窗外的桶不计。
    /// 返回零步桶心率的中位数（桶数 < `minimumBuckets` 为 nil）与零步桶个数。
    public static func aggregate(
        heartRate: [Date: Double], steps: [Date: Double], window: Range<Date>,
        bucketLength: TimeInterval = HealthKitSource.heartRateBucketLength
    ) -> (heartRate: Double?, bucketCount: Int) {
        let buckets = HealthKitSource.assembleBuckets(
            from: window.lowerBound, to: window.upperBound, bucketLength: bucketLength, steps: steps, heartRate: heartRate
        )
        let resting = buckets.compactMap { bucket -> Double? in
            guard let heartRate = bucket.heartRate, heartRate.isFinite, (bucket.steps ?? 0) == 0 else { return nil }
            return heartRate
        }
        guard resting.count >= minimumBuckets else { return (nil, resting.count) }
        return (DeterministicStats.median(resting), resting.count)
    }
}
