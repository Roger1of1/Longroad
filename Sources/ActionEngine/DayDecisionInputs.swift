import Foundation

/// 一天的决定输入（Task 16 的 `ActionInputsBuilder` 组装；回放由 `ActionSelector.replay` 逐日组装）。
///
/// 历史与投放记录都只需覆盖 [t − L, t − 1]（L = `ActionConstants.decisionLookbackDays`）；给多了不影响结果，乱序也不影响
///（按 `dayIndex` 去重排序，同一下标取数组里最后一个）。
public struct DayDecisionInputs: Sendable, Equatable {
    public let today: ActionDay
    /// 严格早于今天的日子，至少覆盖 [t − L, t − 1]（不足给多少算多少）。
    public let history: [ActionDay]
    /// 严格早于今天的已投放记录，至少覆盖 [t − L, t − 1]。
    public let issued: [IssuedAction]
    /// 周期 t − 1 的决定（R-A17 的「昨天」）；下标不是 t − 1 的视为没有。
    public let yesterdayDecision: DailyActionDecision?
    /// 昨天那条决定的采纳（Task 15 判定）。
    public let yesterdayAdoption: AdoptionOutcome?
    public let context: TriggerContext
    /// 设备不一致（规格 4.4）：照抄进决定，不改选择（R-A15）。
    public let deviceInconsistent: Bool
    /// 决定时刻（调用方的时钟；包内不读时钟）。
    public let decidedAt: Date
    /// 当地 12:00 / 20:00 / 次日 04:00 用它（居住地或当前所在地的日历，由调用方定）。
    public let calendar: Calendar

    public init(
        today: ActionDay,
        history: [ActionDay],
        issued: [IssuedAction],
        yesterdayDecision: DailyActionDecision?,
        yesterdayAdoption: AdoptionOutcome?,
        context: TriggerContext,
        deviceInconsistent: Bool,
        decidedAt: Date,
        calendar: Calendar
    ) {
        self.today = today
        self.history = history
        self.issued = issued
        self.yesterdayDecision = yesterdayDecision
        self.yesterdayAdoption = yesterdayAdoption
        self.context = context
        self.deviceInconsistent = deviceInconsistent
        self.decidedAt = decidedAt
        self.calendar = calendar
    }
}
