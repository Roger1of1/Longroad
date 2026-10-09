import Foundation
import VitalsCore

extension EngineParameters {
    /// 按标签的 R0 倍数（阶段 7 Task 15，裁定 R-P7-24）：当夜 R0 集合里的标签取倍数最大的那个作确认层阈值的倍数（仍然不许单独触发）。
    /// T15 之前的五个标签都是 1.5（= `AcuteRules.contextThresholdMultiplier`），所以只带它们的夜与 2.15.0 逐位相同；
    /// ALTITUDE 同 1.5，CLOCK_SHIFT 轻度 1.25（同夜还有 LATE 等则取 1.5）。
    public enum Labels {
        public static let thresholdMultipliers: [ContextLabel: Double] = [
            .travel: AcuteRules.contextThresholdMultiplier,
            .training: AcuteRules.contextThresholdMultiplier,
            .late: AcuteRules.contextThresholdMultiplier,
            .weekend: AcuteRules.contextThresholdMultiplier,
            .luteal: AcuteRules.contextThresholdMultiplier,
            .altitude: AcuteRules.contextThresholdMultiplier,
            .clockShift: 1.25,
        ]

        /// 当夜 R0 标签的倍数：`labels ∩ r0Labels` 里最大的；没有为 nil（不调阈）。表里没有的 R0 标签按 1.5。
        public static func thresholdMultiplier(labels: Set<ContextLabel>, r0Labels: Set<ContextLabel>) -> Double? {
            labels.intersection(r0Labels).map { thresholdMultipliers[$0] ?? AcuteRules.contextThresholdMultiplier }.max()
        }
    }
}
