import Foundation

/// `WhoopRequestBudgetStoring` 的 UserDefaults 实现。值是 `WhoopRequestBudget` 的 JSON（`.sortedKeys`）。
///
/// `UserDefaults` 本身线程安全但未标注 Sendable，这里包一层 `@unchecked Sendable`——与 `ProfileSettings.load(from:)` /
/// `EngineSeed.loadOrCreate(defaults:)` 同一份 defaults，只是让编排器 actor 能持有它。
public final class UserDefaultsRequestBudgetStore: WhoopRequestBudgetStoring, @unchecked Sendable {
    /// App Group UserDefaults 里的键。
    public static let defaultsKey = "whoop.requestBudget"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    public func load() -> WhoopRequestBudget? {
        guard let data = defaults.data(forKey: Self.defaultsKey) else { return nil }
        return try? JSONDecoder().decode(WhoopRequestBudget.self, from: data)
    }

    public func save(_ budget: WhoopRequestBudget) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        // 字段都是 JSON 原生标量，编码不会失败；万一失败就不写，保留上次的值（与 ProfileSettings 同一处理）。
        guard let data = try? encoder.encode(budget) else { return }
        defaults.set(data, forKey: Self.defaultsKey)
    }
}
