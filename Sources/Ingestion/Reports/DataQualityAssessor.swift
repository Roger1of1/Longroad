import Foundation
import Storage
import VitalsCore

/// 判定当日数据质量，供组件降级显示。
///
/// 规格 10.1：绝不显示旧值冒充今日值。
public enum DataQualityAssessor {
    /// 规格 4.4 + 阶段 2 计划 R-16-1：上一周期白天窗口内有 Apple Watch 心率样本的 5 分钟桶
    /// 少于此数 ≈ 佩戴 <10 小时（120 × 5 分钟 = 10 小时；桶长见 `HealthKitSource.heartRateBucketLength`）。
    /// 规格 4.4 原来的「<600 条」与 4.5「每 5 秒一条」矛盾（600 条只有 50 分钟），已改为桶数。
    public static let minimumHeartBuckets = 120

    /// - `appleHeartBuckets`：`AppleDailyRecord.heartSampleCount`。nil 表示「读不到」（未授权、
    ///   没有手表来源、查询失败、没有昨天），与「读到了 0 个桶」分开传。两者都判 `.partial`，
    ///   但调用方对 nil 要另落一条 `degraded` 事件说明原因；这里不再接受把错误压成 0 的写法。
    public static func assess(
        hasScoredRecovery: Bool,
        hasMainSleep: Bool,
        appleHeartBuckets: Int?,
        labels: Set<ContextLabel>
    ) -> DataQuality {
        // 旅行日整体不可评估，优先于其他原因。
        if labels.contains(.travel) { return .unavailable }
        if !hasScoredRecovery { return .partial }
        if !hasMainSleep { return .partial }
        guard let appleHeartBuckets else { return .partial }
        if appleHeartBuckets < minimumHeartBuckets { return .partial }
        return .complete
    }
}
