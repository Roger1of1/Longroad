import Foundation

extension ExperimentConstants {

    /// 实验生命周期的常量（规格 9.2–9.4；阶段 4 计划 Task 10；核对日期 2026-09-24）。
    ///
    /// 规格没给数值的标 `// 裁定值，规格未给：<理由>`，并列入阶段 4 计划文末「需要真实数据校准的参数清单」。
    public enum Lifecycle {
        /// 连续几次周分析在主结局上给出同号的结论态（都「看起来有帮助」或都「看不出差别或可能反效果」）才定案。
        ///
        /// 置信序列本身任意时刻可停（规格 9.3），单次越界已控制 α；再要求连续两周同号是抗单周抖动：边界附近一周越过、下一周退回的
        /// 情形不定案。中间任一周不满足（还在观察、n 不足、在衰减、反号）即清零重数。
        // 裁定值，规格未给：规格 9.3 只说「任意时刻可看、可停」，没给定案规则；2 = 阶段 4 计划 Task 10 的裁定（校准清单第 19 条）。
        public static let requiredStreak: Int = 2

        /// 一年期限：首个随机化单元起满这么多天仍未定案的因子回到规格 10.5 的节奏表（`FactorMode.tableDefault`），不再随机化。
        /// 规格 9.2「前 12 个月不做任何结局自适应」、9.3「预计一年内只能区分明显有效 vs 无效」：一年看不出差别就按看不出差别处理；
        /// 12 个月之后的自适应（规格 9.4）是第二版的事，不在本版。按秒计（365 × 86,400 s），不经日历：包内不读日历，夏令时的
        /// 一小时对一年的期限无关紧要。
        public static let horizonDays: Int = 365

        /// 一票有效所需的最少合格单元数 = 三态的显示门槛 60（规格 9.3「每族 < 60 合格日一律显示还在观察」）。
        /// 分析给出结论态时本已满足（外加 56 个有单元的日，`Analysis.minimumClaimDays`）；这里再核一遍，防旧版本或手工构造的分析。
        public static let minimumUnits: Int = Analysis.displayThreshold

        /// 一年期限的秒数。
        static var horizon: TimeInterval {
            TimeInterval(horizonDays) * 86_400
        }
    }
}
