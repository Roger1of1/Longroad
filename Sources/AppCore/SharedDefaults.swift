import Foundation

/// App Group 的 `UserDefaults` 包装：`UserDefaults` 线程安全（Apple 文档「thread-safe」）但未标注 Sendable，
/// Swift 6 不允许把它直接传进 actor 的同步初始化器（"sending risks causing data races"）。
/// 组合根建一份，交给 `ReloadBudget` 与 `SceneService`（识别状态、HR_base 缓存、degraded 去重账本）共用，
/// 阶段 4 开推送时 `AcuteNotificationGate` 也用它；
/// 与 Task 11 `UserDefaultsRequestBudgetStore` 的 `@unchecked Sendable` 同一理由。
public struct SharedDefaults: @unchecked Sendable {
    public let defaults: UserDefaults

    public init(_ defaults: UserDefaults) {
        self.defaults = defaults
    }

    func data(forKey key: String) -> Data? {
        defaults.data(forKey: key)
    }

    func set(_ data: Data?, forKey key: String) {
        defaults.set(data, forKey: key)
    }
}
