import Foundation
import ModelEngine

extension InsightsConstants {
    /// 图表序列（B7；计划 Task 23，校准清单第 70 条）。
    public enum Series {
        /// 7 日线至少要几个有值的日（计划第 4.3 节 HRV 行「7 日 ln 均值（≥ 3 夜）」；Task 23 对每夜 / 每日的指标一律用它）。
        public static let rolling7MinimumDays = 3
        /// 7 日线的窗长（含当天）。
        public static let rolling7Days = 7
        /// 稀疏指标的平滑线：VO2 max 60 日均（年龄引擎的口径，窗内 ≥ 1 条），一分钟心率恢复 28 日均（第 4.3 节表）。
        public static let vo2RollingDays = 60
        public static let heartRateRecoveryRollingDays = 28
        public static let sparseRollingMinimum = 1

        // MARK: 个人带（`BandCalculator`）

        // 滞后典型范围 = 滞后中位 ± 2 × MAD（规格 7.1、15 的「个人典型范围」，`EngineParameters.Baseline.typicalRangeMADMultiplier`；与急性层
        // R3「回到带内」同一个带，皮温的女性刻度下限一并照用）。第 4.3 节表写的「± 2 × 刻度」是 T11 换刻度之后的说法（裁定 R-P7-E11）。

        /// 滚动中位 ± IQR：取当天之前的这么多天，有效值至少这么多个（第 4.3 节表、Task 23 规则）。
        public static let rollingIQRDays = 28
        public static let rollingIQRMinimum = 14
        /// 白天零步心率的滞后范围：第 d−21…d−7 天，≥ 8 个值（裁定 R-P7-52，与实验室 X 表同一窗形；T13 加下限）。
        public static let daytimeLagStartDays = 21
        public static let daytimeLagEndDays = 7
        public static let daytimeMinimumValues = 8
        /// 睡眠需求带：WHOOP 睡眠需求 ± 0.5 小时（第 4.3 节表）。
        public static let sleepNeedHalfWidthHours = 0.5
        /// 入睡带：28 日环形中位 ± 60 分（LATE 口径），28 日窗至少这么多夜。
        public static let bedtimeBandDays = 28
        public static let bedtimeBandHalfWidthMinutes = 60.0
        public static let bedtimeBandMinimum = 14
        /// 规律性带：近 8 周的周 SRI 中位 ± 5 分（MCID），至少 4 周。
        public static let sriBandWeeks = 8
        public static let sriBandHalfWidth = 5.0
        public static let sriBandMinimum = 4
        /// 身体年龄的持平带 ±4 岁（裁定 R-P7-33：|显示 Δ| ≤ 4 为「与同龄人持平」）。
        public static let bodyAgeOnParYears = 4.0

        // MARK: 摘要（`SeriesSummarizer`）

        /// 最近一周对前四周。
        public static let summaryLatestDays = 7
        public static let summaryPreviousDays = 28
        /// 两段各自至少这么多个有值的日，否则「数据不够」（计划 Task 23「有效天 < 4 → 数据不够」）。
        public static let summaryMinimumDays = 4
        /// 变化要大过 1.96 × 差的标准误（两段各自 SD / √n）。
        public static let summaryZ = 1.96

        /// 摘要的实际意义门槛（「更高 / 更低」要 |差| 大过它与噪声两者）。计划 Task 23 给了 HRV 0.075 ln、睡眠 RHR 2 bpm、TST 0.5 h、
        /// 步数 1,000、SRI 5，其余取各自 MCID；规格没有 MCID 的几项是裁定值（裁定 R-P7-E12，校准清单第 70 条）。
        public static func summaryThreshold(_ metric: MetricID) -> Double {
            typealias LongTerm = EngineParameters.LongTerm
            switch metric {
            case .hrv: return LongTerm.mcid[.lnRMSSD] ?? 0.075
            case .sleepingHeartRate: return LongTerm.mcid[.sleepRHR] ?? 2
            // 裁定值：夜间呼吸率的个体日间 SD 约 0.5 rpm（规格 7.1「健康人夜间 SD 仅 0.51」），一个 SD。
            case .respiratoryRate: return 0.5
            // 裁定值：皮温刻度下限 0.3 °C（女性皮温下限、黄体期约 +0.3），同一档。
            case .skinTemperature: return 0.3
            // 裁定值：SpO₂ 一个百分点（实测夜间噪声约 2 点的一半，按周均算已在噪声之外）。
            case .bloodOxygen: return 1
            case .sleepDuration: return 0.5
            case .sleepRegularity: return 5
            // 裁定值：入睡 30 分（行为层睡眠中点 SD 的实际意义阈，`EngineParameters.Behavior.sleepMidpointSDPracticalThreshold`）。
            case .bedtime: return EngineParameters.Behavior.sleepMidpointSDPracticalThreshold / 60
            case .steps, .activityEquivalents: return EngineParameters.Behavior.stepsPracticalThreshold
            case .cardioFitness: return LongTerm.mcid[.vo2Max] ?? 1
            case .walkingSpeed: return LongTerm.mcid[.walkingSpeed] ?? 0.05
            // 计划 Task 18 的心肺通道 MCID（3 bpm，证据弱，校准清单第 64 条）。
            case .walkingHeartRate, .heartRateRecovery: return 3
            // 裁定值：白天零步心率与睡眠 RHR 同一个 2 bpm。
            case .daytimeRestingHeartRate: return LongTerm.mcid[.sleepRHR] ?? 2
            // 裁定值：身体年龄的显示是整数岁，一岁。
            case .bodyAge: return 1
            }
        }
    }
}
