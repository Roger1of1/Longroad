import Foundation
import Storage
import VitalsCore

/// 判定当日数据质量，供组件降级显示。
///
/// 规格 10.1：绝不显示旧值冒充今日值。
public enum DataQualityAssessor {
    /// 规格 4.4：当日 Apple 心率样本少于此数约等于佩戴 <10 小时。
    public static let minimumHeartSamples = 600

    public static func assess(
        hasScoredRecovery: Bool,
        hasMainSleep: Bool,
        appleHeartSampleCount: Int,
        labels: Set<ContextLabel>
    ) -> DataQuality {
        // 旅行日整体不可评估，优先于其他原因。
        if labels.contains(.travel) { return .unavailable }
        if !hasScoredRecovery { return .partial }
        if !hasMainSleep { return .partial }
        if appleHeartSampleCount < minimumHeartSamples { return .partial }
        return .complete
    }
}
