import Foundation

extension ActionConstants {

    /// 日动作的反习惯化（规格 8.3「同一动作连续 ≤ 2 天，14 天内 ≤ 5 次，每条动作 ≥ 2 种等价措辞轮换」）。
    /// 只数**已投放**的决定（`IssuedAction`：有非空时窗的 A–D 与 E 巩固句）；窗一律按 `dayIndex`，不按条数。
    public enum Cooldown {

        /// 同一动作连续 ≤ 2 天：昨天与前天（t − 1、t − 2）都投放了同一动作 → 今天挡（`cooldownConsecutive`）。
        /// 对 D 它同时是规格 8.2 D 参数列「连续完全休息日 ≤ 2（Javaloyes 2019）」（裁定 R-A6）。
        public static let maxConsecutiveDays: Int = 2

        /// 「14 天内」：含今天的 14 个下标 [t − 13, t]；数的是今天之前 [t − 13, t − 1] 已投放的次数。
        public static let windowDays: Int = 14

        /// 「≤ 5 次」：[t − 13, t − 1] 内已投放 5 次 → 今天第 6 次挡（`cooldownWindow`）。
        public static let maxPerWindow: Int = 5

        /// 措辞轮换的回看：variant = [t − 60, t − 1] 内该动作最近一次投放的 variant + 1（模措辞数），窗内没投放过为 0。
        /// E 巩固句按 (E, 被巩固的动作) 分别找。
        // 裁定值，规格未给：规格 8.3 只说「轮换」。回看要有界，逐日生产路径只给定长的历史就能与回放逐位相同；
        // 60 天与规格 8.2 B 的 60 日窗、`ActionConstants.decisionLookbackDays` 同一尺度。
        public static let variantLookbackDays: Int = 60
    }
}
