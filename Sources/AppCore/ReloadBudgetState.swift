import Foundation

/// `ReloadBudget` 的持久化状态（App Group UserDefaults，JSON）。当地日切换时整份重置。
struct ReloadBudgetState: Sendable, Equatable, Codable {
    /// 当地日键（`yyyy-MM-dd`，按注入日历）。
    var dayKey: String
    /// 各原因当日已放行的次数，键是 `ReloadBudget.Reason.rawValue`。
    var counts: [String: Int]
    /// 最近一次放行的姿态 / 位置 reload 时刻（10 分钟间隔的锚点）。
    var lastPostureReloadAt: Date?

    init(dayKey: String, counts: [String: Int] = [:], lastPostureReloadAt: Date? = nil) {
        self.dayKey = dayKey
        self.counts = counts
        self.lastPostureReloadAt = lastPostureReloadAt
    }
}
