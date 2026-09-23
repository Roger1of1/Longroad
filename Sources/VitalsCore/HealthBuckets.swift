import Foundation

/// 日间数据的统一桶粒度（规格 4.2 / 4.5：日间心率派生量按 **5 分钟桶**聚合；10.3 / 10.4 / 10.5 沿用）。
///
/// HealthKitSource（查询栅格、R-16-1 的佩戴桶数）、SceneEngine（活动识别桶、天气时刻表栅格）、FocusSession（成本四量的
/// 心率桶）与 AppCore（日内桶栅格对齐）都引用这一个值，不各自写 `5 * 60`：几处必须是同一个栅格，改一处漏一处会让
/// 识别状态的 `lastProcessedBucketStart` 跨着两套栅格比较、成本的覆盖率按错的桶数算。
public enum HealthBuckets {
    /// 5 分钟（秒）。
    public static let length: TimeInterval = 5 * 60
}
