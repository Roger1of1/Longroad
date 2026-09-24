import Foundation

extension ActionConstants {

    /// 周动作 W 的冷却与措辞轮换（规格 8.3「周动作每周最多一条」；裁定 R-A12）。只数**实际送出**的周报里带 W 的那些
    ///（Task 16 从 `notificationSent` 取）；窗按周序号 `weekIndex`。
    public enum Weekly {

        /// W 连续 ≤ 2 周：上两周（w − 1、w − 2）都发了 → 本周挡（`cooldownConsecutive`）。
        // 裁定值，规格未给周冷却：VO2 max 长期没有样本的人会每周收到 W（裁定 R-A12）。与日冷却的「连续 ≤ 2」同一规则。
        public static let maxConsecutiveWeeks: Int = 2

        /// 「8 周内」：含本周的 8 个周序号 [w − 7, w]；数的是本周之前 [w − 7, w − 1] 已发的次数。
        // 裁定值，规格未给：与日冷却同比例（5 / 14 ≈ 3 / 8，裁定 R-A12）。进校准清单第 31 条。
        public static let windowWeeks: Int = 8

        /// 「≤ 3 次」：[w − 7, w − 1] 内已发 3 次 → 本周第 4 次挡（`cooldownWindow`）。
        // 裁定值，规格未给：同上（裁定 R-A12）。
        public static let maxPerWindow: Int = 3

        /// 措辞轮换的回看：[w − 8, w − 1] 内最近一次送出的 W 的 variant + 1（模措辞数），窗内没有为 0。
        // 裁定值，规格未给：与日动作的 60 天回看同一尺度（8 周 = 56 天）；有界才能让生产路径只读近几周的送出记录。
        public static let variantLookbackWeeks: Int = 8

        /// W 的长期层来源读 (deliverAt − 28 d, deliverAt] 内的恶化发现（`WeeklyActionInputs.aerobicDeclines`，由 Task 16 组装）。
        /// = 周报候选超过 4 周即作废（`AppCoreConstants.Weekly.candidateMaxAgeDays`，本包看不见 AppCore，Task 16 钉相等）。
        public static let aerobicDeclineLookbackDays: Int = 28
    }
}
