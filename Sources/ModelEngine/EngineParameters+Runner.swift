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
        // 裁定值，规格未给顺序：规格 7.2 的三个慢指标按规格 15 表的出现顺序（2026-09-18）；ln rMSSD 由裁定 R-F2 追加在末尾
        //（2026-09-24，ModelEngine 2.11.0），前三个的相对顺序与输出不变。
        // 阶段 7 Task 18（ModelEngine 2.18.0）：两个心肺通道再追加在末尾，前四个的顺序与输出不变。
        public static let longTermKeys: [FeatureKey] = [.vo2Max, .walkingSpeed, .sleepRHR, .lnRMSSD, .walkingHeartRate, .heartRateRecovery]

        /// AR(1) **校准**的残差序列里剔除的夜：R0 四标签 ∪ {EXOGENOUS, TRANSIENT_IMMUNE}。只管校准，不管运行时喂入。
        // 裁定值：规格 7.1「校准在剔除 R0/R1 标记夜后的残差上做」；TRANSIENT_IMMUNE 是 R3 事后撤销的簇，与 EXOGENOUS 同等剔除。
        // （2026-09-18；R-14-3 把运行时的规则分离到 `cusumExcludedLabels`）
        /// 阶段 7 Task 15：FEELING_UNWELL 也剔除（R-P7-25）；ALTITUDE 与 CLOCK_SHIFT 随 R0 集合进来。
        public static let calibrationExcludedLabels: Set<ContextLabel> =
            AcuteRules.contextLabels.union([.exogenous, .transientImmune, .feelingUnwell])

        /// **运行时**确认层 CUSUM 传 `residual: nil` 的夜：只有 EXOGENOUS（含 R1 判定当夜的临时标签）与 TRANSIENT_IMMUNE。
        /// R0 四标签（TRAVEL / TRAINING / LATE / WEEKEND）夜照常喂真实残差，由 `AcuteStepOutput.thresholdMultiplier`（1.5）放大当夜阈值。
        // 裁定值 R-14-3（2026-09-18）：规格 7.1 R0 原文是「当夜带标签时确认层阈值 h × 1.5，且当夜不允许单独触发」，
        // 「剔除 R0/R1 标记夜」只针对校准；若运行时也传 nil，×1.5 在流水线里不可达，且 WEEKEND / TRAINING 连续夜期间的
        // 真感染 CUSUM 不累积。R-9-1：EXOGENOUS 夜传 nil。
        public static let cusumExcludedLabels: Set<ContextLabel> = [.exogenous, .transientImmune]

        /// 打分夜里观测缺失要记 `<key>.missing` 降级的特征：夜间五键，按 `FeatureKey.allCases` 的顺序（也是降级的记录顺序）。
        /// 未打分或占位行不逐键记，改记一条 `night.unscored`；白天字段（steps / standHours / walkingSpeed）与 vo2Max 的缺失
        /// 是数据不是降级（vo2Max 几乎天天缺，白天字段在进行中周期上天天缺），sleepOnsetShift / totalSleepTime 与主睡眠缺失同源。
        // 裁定值：阶段 3 计划对承接清单第二节的裁定原在 Ingestion `SettlementDegradation.missingEventFeatureKeys` 按字符串过滤，
        // 第二波优化 A 组收进引擎，策略只剩一处。（2026-09-22）
        public static let missingDegradationKeys: [FeatureKey] = [.lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2]
    }
}
