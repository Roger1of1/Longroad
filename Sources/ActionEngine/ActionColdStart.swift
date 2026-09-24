import Foundation

/// 冷启动开放（规格 8.4、14）。天数与 `ActiveLayers` 同一钟（首个打分日为 0）。开放只是「这条动作可以出」，来源成立与否另判。
public enum ActionColdStart {

    /// | 动作 | 开放 |
    /// |---|---|
    /// | E | 恒开（0–6 周「只有 E 与急性分支」） |
    /// | A、B、C | `daysSinceFirstScored ≥ 42`（第 6 周；派生触发同日起用） |
    /// | D | `hrvNights ≥ 19`（HRV 基线 ≥ 3 周，约 19 有效夜） |
    /// | W（`vo2Stale`） | `daysSinceFirstScored ≥ 84`（第 12 周） |
    /// | W（`aerobicDecline`） | `longTermActive`（第 27 周长期层启用） |
    ///
    /// W 不指明来源（`source == nil`）时任一开放点到了即开；来源与动作不配（如日源配 W）不开。日动作忽略 `source`。
    public static func isOpen(
        _ action: ActionID, daysSinceFirstScored: Int, hrvNights: Int, longTermActive: Bool, source: TriggerSource?
    ) -> Bool {
        typealias C = ActionConstants.ColdStart
        switch action {
        case .hold:
            return true
        case .walk, .bedtime, .extraSleep:
            return daysSinceFirstScored >= C.dailyActionsOpenDay
        case .easyDay:
            return hrvNights >= C.easyDayMinimumHRVNights
        case .weeklyAerobic:
            let staleOpen = daysSinceFirstScored >= C.vo2StaleOpenDay
            switch source {
            case .none: return staleOpen || longTermActive
            case .vo2Stale: return staleOpen
            case .aerobicDecline: return longTermActive
            case .some: return false
            }
        }
    }
}
