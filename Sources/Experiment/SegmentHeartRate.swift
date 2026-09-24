import Foundation
import FocusSession
import VitalsCore

/// 段级心率结局（规格 9.2 近端次要结局「下一读段的心率成本（第 10.5 节"高多少"这一量）」）。
///
/// 与 `FocusCostCalculator` 的「高多少」同口径，只是窗口从整场换成一个读段：
/// 窗 = [segment.start, min(segment.end, sessionEnd))；窗内桶 = 起点落在窗内的 5 分钟心率桶；
/// 抬升 = 有心率桶的均值 − HR_base（没有有心率的桶为 nil，不是 0）；覆盖 = 有心率桶 / 窗内全部桶（窗内无桶为 0）。
/// 调用方传完整栅格（`HealthKitSource.heartRateBuckets` 按区间起点铺满，无样本的桶 `meanHR == nil`），覆盖率才有意义。
public enum SegmentHeartRate {
    /// 均值按桶起点升序累加（与输入顺序无关，逐位可重放）。`baseline` 非有限时抬升为 nil。
    public static func outcome(segment: Segment, sessionEnd: Date, buckets: [HeartRateBucket], baseline: Double) -> (elevationBPM: Double?, coverage: Double) {
        let windowEnd = min(segment.end, sessionEnd)
        let inWindow = buckets
            .filter { $0.start >= segment.start && $0.start < windowEnd }
            .sorted { $0.start < $1.start }
        guard !inWindow.isEmpty else { return (nil, 0) }
        let observed = inWindow.compactMap { bucket -> Double? in
            guard let hr = bucket.meanHR, hr.isFinite else { return nil }
            return hr
        }
        let coverage = Double(observed.count) / Double(inWindow.count)
        let elevation = baseline.isFinite ? DeterministicStats.mean(observed).map { $0 - baseline } : nil
        return (elevation, coverage)
    }
}
