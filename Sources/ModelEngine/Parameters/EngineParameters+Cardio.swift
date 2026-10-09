import Foundation

extension EngineParameters {

    /// 心肺适能长期通道（阶段 7 Task 18，审计第 12 项，ModelEngine 2.18.0）：Apple 的步行平均心率与一分钟心率恢复，作长期层对象
    ///（局部线性趋势、宽先验），**不进**急性层、年龄、动作 D 与行为层。
    ///
    /// MDC95 单次与 MCID 是**裁定值**（计划 T18 规则；证据弱：Apple 估计的重测变异未发表），进校准清单，规则是用本人数据的差分噪声重估。
    /// 观测噪声 SD 由 MDC95 单次反推：SEM = MDC95 / 2.77（`LongTerm.mdcMultiplier`，规格 15 的 1.96 × √2），即两者同一个口径。
    public enum Cardio {

        /// 两个通道，按 `FeatureKey.allCases` 的顺序（追加在末尾）。
        public static let keys: [FeatureKey] = [.walkingHeartRate, .heartRateRecovery]

        /// 步行平均心率：MDC95 单次 6 bpm、MCID 3 bpm，低为好（计划 T18）。
        public static let walkingHeartRateMDC95: Double = 6
        public static let walkingHeartRateMCID: Double = 3
        /// 心率恢复：MDC95 单次 10 bpm、MCID 3 bpm，高为好（计划 T18）。
        public static let heartRateRecoveryMDC95: Double = 10
        public static let heartRateRecoveryMCID: Double = 3

        /// 观测噪声 SD（bpm）= MDC95 单次 / 2.77：步行心率 ≈ 2.2、心率恢复 ≈ 3.6。
        public static let observationNoiseSD: [FeatureKey: Double] = [
            .walkingHeartRate: walkingHeartRateMDC95 / LongTerm.mdcMultiplier,
            .heartRateRecovery: heartRateRecoveryMDC95 / LongTerm.mdcMultiplier,
        ]

        /// 没有任何观测时的宽先验 (中心, SD)，bpm。裁定值：步行心率成人典型 90–120（Apple 的「步行平均心率」）；一分钟心率恢复典型 15–40。
        public static let walkingHeartRatePrior: (center: Double, sd: Double) = (center: 105, sd: 15)
        public static let heartRateRecoveryPrior: (center: Double, sd: Double) = (center: 25, sd: 10)

        /// 心率恢复的样本门：56 天窗内总样本 ≥ 4（同 VO2 max 的稀疏口径 R-12-1，只在有锻炼的日子有值）。
        /// 步行心率同步速：n / 8 ≥ 4。
        public static let heartRateRecoveryMinimumSampleCount56Days: Int = 4

        /// 高温日：当日 Apple 锻炼记录的最高气温元数据 ≥ 30 °C 时步行心率不入滤波（`FeatureRowBuilder` 置 nil）。与年龄引擎 VO2 max 的
        /// 高温剔除同一个阈（`AgeInputsBuilder` 的 30 °C）。
        public static let heatExclusionCelsius: Double = 30
    }
}
