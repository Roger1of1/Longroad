import Foundation

/// 四档状态（规格 6.5「四档状态文字」，参考 Apple Readiness 的 Recover / Pace Yourself / Ready / Go For It）。
///
/// 由 7 日滚动 ln rMSSD 相对 SWC 带的位置与急性层状态决定（`AgeEngine.StatusItem.tier`），
/// 决定小人的坡度与精神头（SceneEngine），画面不另作提示（规格 7.4）。
///
/// 放在 VitalsCore 是因为 AgeEngine（产出）与 SceneEngine（消费）都要用，而 widget 进程不链接 AgeEngine
///（阶段 3 计划附录 B 第 2 条）。`rawValue` 与 `DailySettlement.statusTier` 同编码（0 = 最低档），不要重排。
public enum StatusTier: Int, Sendable, Equatable, Hashable, Codable, CaseIterable {
    /// 最低档：急性层黄灯或确认层红灯，或 7 日均值落在带下（规格 6.5「急性层 R2 激活时固定为最低档」）。
    case recover = 0
    /// 7 日 ln rMSSD 均值低于 SWC 带下沿（`BandPosition.below`）。
    case care = 1
    /// 带内（`BandPosition.within`）。
    case steady = 2
    /// 高于带上沿（`BandPosition.above`）。
    case go = 3
}
