import AgeEngine
import Foundation

extension ActionConstants {

    /// 动作参数 N / X / M 的常量（规格 8.2 参数列、15「动作 N / M / X」；裁定 R-A7、R-A10）。
    public enum Parameters {

        // MARK: - A 的 N（规格 8.2 A；R-A7）

        /// 冷启动（尚无个人参照）时 N = 25 分钟（规格 8.2 A）。
        public static let walkColdStartMinutes: Int = 25

        /// 打分夜 < 90 时 N 恒为冷启动值：规格 14「第 90 夜个人 β 可进入动作参数」的字面（裁定 R-A7；N 的公式里没有 β，
        /// 90 夜只是「个人参数」的开放点）。
        public static let walkPersonalMinimumScoredNights: Int = 90

        /// 目标步数：< 60 岁 8,000（规格 8.2 A）。
        public static let walkTargetSteps: Double = 8_000

        /// 目标步数：≥ 60 岁 6,000（规格 8.2 A）。与年龄引擎 ≥ 60 岁步数节点平移 −2,000 一致（`AgeParameters.Microlife.Steps.over60Shift`）。
        public static let walkTargetStepsOver60: Double = 6_000

        /// 60 岁分界 = 年龄引擎步数节点平移的年龄下界（同一个「≥ 60 岁」）。
        public static let walkOver60Age: Double = AgeParameters.Microlife.Steps.over60Age

        /// 达标缺口换成分钟：100 步 / 分钟（规格 8.2 A「达标缺口 / 100 步·min⁻¹」）。
        public static let walkStepsPerMinute: Double = 100

        /// N 向上取到 5 分钟的倍数（规格 8.2 A「round_up_5」）。
        public static let walkGranularityMinutes: Double = 5

        /// N 的范围 [15, 45] 分钟（规格 8.2 A、15）；缺口 ≤ 0（典型步数已达标）取下限。
        public static let walkMinutesRange: ClosedRange<Int> = 15...45

        /// 典型步数 = 近 28 天（[t − 27, t]，即周期 t − 28 … t − 1 的白天）非 TRAVEL 日的步数中位数。
        // 裁定值，规格未给「达标缺口」的基准：28 天与规格 6.6 微生命 28 天滚动均值同一尺度（裁定 R-A7）。
        public static let typicalStepsWindowDays: Int = 28

        /// 典型步数最少样本数；不足时 N 取冷启动值。
        // 裁定值，规格未给：窗长的一半（裁定 R-A7）。
        public static let typicalStepsMinimumDays: Int = 14

        // MARK: - B 的 X（规格 8.2 B；R-A10）

        /// X = 60 日睡眠中点中位数 − 个人中位 TST / 2 + 30 分钟（规格 8.2 B）的「+ 30」。
        public static let bedtimeOffsetMinutes: Double = 30

        /// X 的粒度 30 分钟（规格 8.2 B、15）；取最近的格，并列取早（裁定 R-A10）。
        public static let bedtimeGranularityMinutes: Int = 30

        /// 中点与 TST 中位数的窗：[t − 59, t] 的主睡眠（规格 8.2 B「60 日」；含昨夜）。
        public static let bedtimeWindowDays: Int = 60

        /// 窗内主睡眠最少夜数（中点与 TST 各自都要够）；不足时 X 为 nil，B 不可出。
        // 裁定值，规格未给：与 lateOnset 的中位入睡门槛同值（`Triggers.onsetMedianMinimumNights`，R-5-2）。
        public static let bedtimeMinimumNights: Int = Triggers.onsetMedianMinimumNights

        // MARK: - C 的 M（规格 8.2 C；R-A10）

        /// M 先四舍五入到 10 分钟再截断（裁定 R-A10；规格 8.5 示例「多睡 40 分钟」）。
        public static let extraSleepGranularityMinutes: Double = 10

        /// M 的范围 [30, 90] 分钟（规格 8.2 C、15）。
        public static let extraSleepMinutesRange: ClosedRange<Int> = 30...90
    }
}
