import Foundation

extension ActionConstants {

    /// 冷启动开放（规格 8.4、14）。天数与 `ActiveLayers` 同一钟：`daysSinceFirstScored = dayIndex − firstScoredDay`，首个打分日为 0。
    public enum ColdStart {

        /// A、B、C 与派生触发：首个打分日起 ≥ 42 天（= 6 × 7；规格 8.4「0–6 周只有 E 与急性分支，6–12 周开放 A、B、C」，
        /// 规格 14「第 6 周：动作 A / B / C；派生触发」）。第 41 天关、第 42 天开。
        public static let dailyActionsOpenDay: Int = 42

        /// D：HRV 基线 ≥ 3 周，约 19 有效夜（规格 8.4）。数有 ln rMSSD 观测的夜（`EngineSlice.hasLnRMSSDObservation`）。
        /// 实际还要 SWC 带或急性层有输出，D 的来源才可能成立。
        public static let easyDayMinimumHRVNights: Int = 19

        /// W 的「VO2 max 超 4 周无合格样本」来源：首个打分日起 ≥ 84 天（= 12 × 7；规格 8.4「第 12 周起」、14「第 12 周周动作 W 候选」）。
        public static let vo2StaleOpenDay: Int = 84

        // W 的长期层来源（规格 8.4「第 27 周起可由长期层变化触发」）直接看 `ActiveLayers.longTerm`（首个打分日起 ≥ 182 天，
        // `EngineParameters.ColdStart.longTermStartWeek`），不另设常量。
    }
}
