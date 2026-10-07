import AppCore
import Foundation
import Storage

/// 加密备份导入成功之后给本人看的结果（阶段 6 Task 8）：表的四个计数（`ImportSummary`），与 App Group 那一段恢复了几项设置与个人参数
///（`AppStateRestore.restoredCount`）。旧备份（加这一段之前导出的）不含设置，`restoredSettings` 为 nil，视图如实说「这份备份不含设置」。
public struct ImportReport: Sendable, Equatable {
    public let summary: ImportSummary
    /// 恢复了几项设置与个人参数；nil = 旧备份（不含这一段）。
    public let restoredSettings: Int?

    public init(summary: ImportSummary, appState: AppStateRestore?) {
        self.summary = summary
        restoredSettings = appState?.restoredCount
    }
}
