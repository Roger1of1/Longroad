import Foundation

/// `sceneReload` 事件的 `detail`（阶段 3 计划「事件种类新增」；简报「事件 sceneReload 记原因」）。
public struct SceneReloadEvent: Sendable, Equatable, Codable {
    public let reason: String
    public let at: Date
    /// 放行后当日各原因的计数。
    public let countsToday: [String: Int]

    public init(reason: String, at: Date, countsToday: [String: Int]) {
        self.reason = reason
        self.at = at
        self.countsToday = countsToday
    }
}
