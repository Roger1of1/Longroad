import Foundation
import VitalsCore

/// `EngineRunner`（Task 14）里规格**没给数值**、由本任务裁定的常量（R-1-2）。
/// 规格给了数值的（门控夜数、校准预算、长期层节拍、行为层阈值）在 Task 1 / Task 10 / Task 13 的命名空间里，本文件不重复。
extension EngineParameters {
    public enum Runner {
        /// `FeatureDailyOutput.levelInterval` 的可信水平。半宽 = t_{(1+0.90)/2, n_t} · √levelVariance（规格 5.1：水平的后验是 Student-t）。
        // 裁定值，规格未给：契约「引擎快照与每日输出」注释写「90% 可信区间」，与规格 7.2 长期层的 90% 同一水平。（2026-09-18）
        public static let levelIntervalCredibleLevel: Double = 0.90

        /// 冷启动门控的打分夜数、连续缺失重置、校准的「≥56 夜」都看这个特征的滤波器计数。
        // 裁定值，规格未给：规格 7.5「≥56 夜」与 7.1 确认层的主通道都是睡眠 RHR；EXOGENOUS 夜 HRV/RHR 同时置 nil，
        // 两者计数相同，取确认层主通道。（2026-09-18）
        public static let gateFeatureKey: FeatureKey = .sleepRHR

        /// 长期层每 28 天评估的特征及其固定顺序（也是 `DailyEngineOutput.longTermFindings` 的顺序）。
        // 裁定值，规格未给顺序：规格 7.2 的三个慢指标按规格 15 表的出现顺序。（2026-09-18）
        public static let longTermKeys: [FeatureKey] = [.vo2Max, .walkingSpeed, .sleepRHR]

        /// 确认层 CUSUM **不喂残差**、AR(1) 校准时**剔除**的夜：R0 四标签 ∪ {EXOGENOUS, TRANSIENT_IMMUNE}。
        // 裁定值：规格 7.1「校准在剔除 R0/R1 标记夜后的残差上做」；任务书裁定运行时同样不喂（R0 标记夜与 R1 判定夜传 nil）；
        // R-9-1 EXOGENOUS 夜传 nil；TRANSIENT_IMMUNE 是 R3 事后撤销的簇，与 EXOGENOUS 同等剔除。（2026-09-18）
        public static let calibrationExcludedLabels: Set<ContextLabel> =
            AcuteRules.contextLabels.union([.exogenous, .transientImmune])
    }
}
