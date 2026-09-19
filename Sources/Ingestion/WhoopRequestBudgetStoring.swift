import Foundation

/// `WhoopRequestBudget` 的持久化：BGAppRefreshTask 每次唤醒都是新进程，计数不能只放内存。
/// 生产实现 `UserDefaultsRequestBudgetStore`（App Group 的 UserDefaults）；测试注入内存实现或临时 suite。
public protocol WhoopRequestBudgetStoring: Sendable {
    /// 没存过、或存的内容解不开 → nil（调用方按当日空计数处理）。
    func load() -> WhoopRequestBudget?
    func save(_ budget: WhoopRequestBudget)
}
