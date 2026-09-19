import Foundation

/// `FocusEffect.reloadWidget` 的原因，对应 Task 12 `ReloadBudget.Reason` 的 `sessionStart` / `sessionEnd`（不受预算限制但计数）。
public enum FocusReloadReason: String, Sendable, Equatable, Hashable, Codable {
    case sessionStart
    case sessionEnd
}
