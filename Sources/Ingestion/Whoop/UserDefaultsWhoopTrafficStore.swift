import Foundation

/// `WhoopTrafficStoring` 的 UserDefaults 实现。值是 `WhoopTrafficState` 的 JSON（`.sortedKeys`）。
/// `@unchecked Sendable` 与 `UserDefaultsRequestBudgetStore` 同一理由（UserDefaults 线程安全但未标注 Sendable）。
public final class UserDefaultsWhoopTrafficStore: WhoopTrafficStoring, @unchecked Sendable {
    /// App Group UserDefaults 里的键。不进加密备份（`AppStateBackup`「不进备份」一节，裁定 R-P5-C2）。
    public static let defaultsKey = "whoop.traffic"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func load() -> WhoopTrafficState? {
        guard let data = defaults.data(forKey: Self.defaultsKey) else { return nil }
        return try? JSONDecoder().decode(WhoopTrafficState.self, from: data)
    }

    public func save(_ state: WhoopTrafficState) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        // 字段都是 JSON 原生标量与日期，编码不会失败；万一失败就不写，保留上次的值（与 `UserDefaultsRequestBudgetStore` 同一处理）。
        guard let data = try? encoder.encode(state) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}
