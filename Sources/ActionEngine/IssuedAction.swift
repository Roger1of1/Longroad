import Foundation

/// 一次**已投放**的日动作（有非空字幕时窗的 A–D 与 E 巩固句）：冷却与措辞轮换只数这些（规格 8.3 反习惯化）。
/// 由 `DailyActionDecision.issued` 给出；逐日生产路径把近 `ActionConstants.decisionLookbackDays` 天的记录交回选择器。
public struct IssuedAction: Sendable, Equatable, Codable {
    /// 周期的引擎行下标。
    public let dayIndex: Int
    public let action: ActionID
    /// 用的是第几种措辞（E 巩固句是被巩固动作那组句子里的序号）。
    public let variant: Int
    /// E 巩固句时 = 被巩固的动作；其余 nil。
    public let consolidatedAfter: ActionID?

    public init(dayIndex: Int, action: ActionID, variant: Int, consolidatedAfter: ActionID?) {
        self.dayIndex = dayIndex
        self.action = action
        self.variant = variant
        self.consolidatedAfter = consolidatedAfter
    }
}
