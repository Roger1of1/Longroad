import Foundation

extension InsightsConstants {
    /// 行为关联（B6；裁定 R-P7-31，Task 25，校准清单第 72 条）。
    public enum Associations {
        /// 近多少天的日序列。
        public static let windowDays = 120
        /// 行为的「有」「无」两态各至少几天。
        public static let minimumDaysPerState = 5
        /// 一对进回归的总天数至少几天（计划 Task 25「每态 ≥ 5 天且总日 ≥ 30」）。
        public static let minimumTotalDays = 30
        /// Newey–West 标准误的滞后（按日历，空日计间隔）。
        public static let neweyWestLag = 7
        /// Benjamini–Hochberg 的 q：≤ 0.10 为 suggestive，≤ 0.05 为 clear（计划第 4.5 节）。
        public static let suggestiveQ = 0.10
        public static let clearQ = 0.05
        /// 报出的 q 门。计划的 0.10 在回放 AA 表（Mac 分支上的第 20 节，合入后重编为第 28 节）上掷币报出 10.5%（调参）/ 10.6%（留出）的运行，不达预注册的 ≤ 10%；
        /// 按预注册的唯一备选改 0.05 再评：掷币 6.1% / 6.1%、饮酒检出 64% / 64%、中位偏差 −12% / −8%，全部达标，采纳 0.05
        ///（裁定 R-P7-E34）。于是报出的都是 clear，suggestive 这一档在生产里不再出现（契约照留）。
        public static let reportQ = clearQ
        /// φ 系数 > 0.5 的行为说「常一起出现」。
        public static let coOccurrencePhi = 0.5
        /// 自我实验提议的块长（天；SleepBandits 2020：越短越多人做完）。
        public static let proposalBlockDays: ClosedRange<Int> = 2...4
        /// 提议用的块长（计划 Task 25「块长 3 天」）。
        public static let proposalBlockLength = 3
        /// 所需天数 n = 2(z₀.₉₇₅ + z₀.₈)²σ²/δ² 的两个分位（双侧 5%、功效 80%），再乘 1.2 容忍漏天（计划 Task 25）。
        public static let proposalAlphaZ = 1.959963984540054
        public static let proposalPowerZ = 0.8416212335729143
        public static let proposalMissedDayAllowance = 1.2
        /// 区间的水平（95%，契约 `interval95`）。
        public static let intervalLevel = 0.95
        /// 次晨感觉作结局要窗里至少这么多个有打卡的早上（计划 Task 25「≥ 20 条打卡才评」，与一致率的门同一个数）。
        public static let feelMinimumCheckIns = CheckIn.statisticsMinimum

        // MARK: 行为定义（`BehaviorDays`）

        /// 「步数多」「训练特别重」对照的个人窗：之前 60 天（不含当天）。
        public static let personalWindowDays = 60
        /// 步数中位至少要这么多个值。
        // 裁定值，计划未给：与序列的滚动带同一个 14（半个 28 日窗）（裁定 R-P7-E32）。
        public static let personalMinimumDays = 14
        /// 「步数多」= 活动步数 ≥ 个人中位 + 2,000（计划 Task 25）。
        public static let highStepMargin = 2_000.0
        /// 「训练特别重」= 负荷 ≥ 个人第 90 百分位；百分位至少要这么多个值。
        public static let hardTrainingPercentile = 0.9
        // 裁定值，计划未给：第 90 百分位要尾部至少 3 个值才站得住，30 个（裁定 R-P7-E32）。
        public static let hardTrainingMinimumDays = 30
        /// 「晚锻炼」= 锻炼结束到入睡 < 3 小时（计划 Task 25）。
        public static let lateWorkoutHours = 3.0
        /// 「睡得少」= 睡眠时长 < 6 小时（计划 Task 25）。
        public static let shortSleepHours = 6.0

        /// 实际意义门（计划 Task 25 规则「报出」）：|效应| 至少这么大才报，模型单位（HRV 次夜 d_t 为 ln、睡眠 RHR 次夜 d_t 为 bpm、
        /// 次夜睡眠时长为分钟、次晨感觉为 1–5 分）。HRV 0.075 ln = SWC（规格 5.5），与序列摘要、长期层同一个数。
        public static func practicalGate(_ outcome: AssociationOutcome) -> Double {
            switch outcome {
            case .nextNightHRV: 0.075
            case .nextNightSleepingHeartRate: 1.5
            case .nextNightSleepDuration: 20
            case .nextMorningFeel: 0.5
            }
        }
    }
}
