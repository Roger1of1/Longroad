import Foundation

/// `WhoopTrafficState` 的持久化：BGAppRefreshTask 每次唤醒都是新进程，闸与退避次数不能只放内存。
/// 生产实现 `UserDefaultsWhoopTrafficStore`（App Group 的 UserDefaults）；测试注入内存实现。
public protocol WhoopTrafficStoring: Sendable {
    /// 没存过、或存的内容解不开 → nil（调用方按初值处理）。
    func load() -> WhoopTrafficState?
    func save(_ state: WhoopTrafficState)
}
