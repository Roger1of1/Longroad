import Foundation

// 月经周期的相位、门控与相位偏移（阶段 7 Task 12，规格 5.1 / 7.1；审计第 3 项；缺陷 6、10、12；裁定 R-P7-17…21、R-P7-M1…）。
// 规格没给的数值全部是裁定值，进计划第 9 节校准清单第 56 条。
extension EngineParameters {

    public enum Menstrual {

        // MARK: - 黄体窗（R-P7-17）

        /// 黄体窗长度（夜）：黄体 = [预测下次 − 13, 预测下次)。Bull 2019（npj Digit Med 2:83，61 万周期）黄体期 12.4 ± 2.4 天，
        /// 取整并含排卵夜。周期长度的变化主要来自卵泡期（16.9 ± 5.3 天）→ 从下次往回数，不从本次往后数。证据中–强。
        public static let lutealWindowNights: Int = 13
        /// 超期仍算黄体的夜数：预测的下次开始日及其后 6 夜（超期第 1–7 天）仍是黄体，超期第 8 天起相位未知。
        /// 裁定值，规格未给：黄体期 SD 2.4 天的约 3 倍；再长多半是漏登或无排卵周期（R-P7-17）。
        public static let overdueLutealNights: Int = 7
        /// 最近一次开始距今超过这么多天 → 相位未知（锚点过期，旧口径外推长达 180 天，缺陷 6）。裁定值（R-P7-17）。
        public static let staleAnchorDays: Int = 60

        // MARK: - 周期长度（R-P7-17、R-P7-18；裁定 R-P7-M2）

        /// 算作「一个已登记周期」的相邻起点间隔（天）。越界的间隔多半是漏登一次（≈ 两个周期）或误登，不当作周期长度、也不进变异系数。
        /// 与 `UserProfileBuilder.menstrualCycleLengthRange` 同一区间（20–45：临床「规律周期」21–35 各放宽几天）。
        public static let loggedCycleLengthRange: ClosedRange<Int> = 20...45
        /// 用个人中位周期长所需的最少已登记周期数（R-P7-17：≥ 3 个，否则用档案周期长）；也是宫内节育器规则里「规律」所需的周期数（R-P7-18）。
        public static let minimumLoggedCycles: Int = 3
        /// 个人中位与变异系数只看最近这么多个已登记周期（约半年）。裁定值，规格未给（R-P7-M2）：跟得上周期随年龄与生活的漂移，
        /// 又比 3 个稳；只看不晚于当夜的起点（as-of，R-P7-M1）。
        public static let recentCyclesForStatistics: Int = 6
        /// 宫内节育器规则的「规律」：最近已登记周期长度的变异系数（样本 SD / 均值）< 0.20（R-P7-18）。Q2 未获批时对所有人适用（R-P7-G1）。
        public static let regularCycleMaximumCV: Double = 0.20

        // MARK: - 门控（R-P7-18）

        /// 妊娠与哺乳结束后仍不建周期的天数（12 周）。裁定值，证据弱（R-P7-18）。
        public static let postpartumDays: Int = 84

        // MARK: - 相位偏移（R-P7-19；裁定 R-P7-M5）

        /// 相位偏移（黄体 − 卵泡）的人群先验：睡眠 RHR +2.5 bpm（规格 5.1 +2.7–3.9 的下沿，WHOOP 睡眠 RHR 取整）。
        public static let priorOffsetSleepRHR: Double = 2.5
        /// 皮温 +0.3 °C（规格 5.1 +0.5 °C 为口腔 / 腋下；腕部升温幅度更小：Maijala 2019）。
        public static let priorOffsetSkinTemp: Double = 0.3
        /// 呼吸率 +0.2 rpm（黄体期孕酮刺激通气，幅度小；裁定值）。
        public static let priorOffsetRespiratoryRate: Double = 0.2
        /// ln rMSSD −0.05（Schmalenberger 2019 迷走活动卵泡 → 黄体 d = −0.39；个体内 ln rMSSD SD ≈ 0.13）。
        public static let priorOffsetLnRMSSD: Double = -0.05
        /// 向先验收缩的强度：先验值当作 n₀ = 2 个周期的证据（R-P7-19）。
        public static let offsetPriorCycles: Double = 2
        /// 偏移只用最近这么多个已完成周期（约半年；与 `recentCyclesForStatistics` 同值，R-P7-M5）。
        public static let offsetRecentCycles: Int = 6
        /// 一个已完成周期要对某通道算「黄体中位 − 卵泡中位」，两段各需的最少合格夜数（R-P7-M5）。
        public static let offsetMinimumNightsPerPhase: Int = 3
    }
}
