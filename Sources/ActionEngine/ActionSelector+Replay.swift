import Foundation

extension ActionSelector {

    /// 从头逐日决定（Mac 工具在真实历史上回放、测试对拍生产路径用）：按 `dayIndex` 升序（同一下标取数组里最后一个），
    /// 第 k 天的历史 = 前 k − 1 天的 `ActionDay`，投放记录 = 前 k − 1 天决定的 `issued`，昨天的决定 = 下标 t − 1 的那条
    ///（缺结算时没有），它的采纳由调用方按决定给（`adoption`）。与逐日调用 `decideDay`、每天只给
    /// [t − `ActionConstants.decisionLookbackDays`, t − 1] 的生产路径逐位相同（测试钉住）。
    ///
    /// 生产里的决定是「首次显示过的」（Task 16 的粘性），输入事后变了两者会不同；这里只保证输入不变时相同。
    /// 回放也没有「系统状态句占着字幕」的概念：生产里上不了屏、一直没被替代的决定不算投放（裁定 R-A26 修订，`isIssued`），
    /// 之后几天的冷却与措辞轮换不数它；这里的决定恒上得了屏。所以逐位相同只对没有这种决定的历史成立（与粘性同一类前提）。
    public static func replay(
        days: [ActionDay],
        decidedAt: (ActionDay) -> Date,
        context: (ActionDay) -> TriggerContext,
        adoption: (DailyActionDecision) -> AdoptionOutcome?,
        deviceInconsistent: (ActionDay) -> Bool,
        calendar: Calendar
    ) -> [DailyActionDecision] {
        var byIndex: [Int: ActionDay] = [:]
        for day in days {
            byIndex[day.dayIndex] = day
        }

        var history: [ActionDay] = []
        var issued: [IssuedAction] = []
        var decisions: [DailyActionDecision] = []
        for index in byIndex.keys.sorted() {
            guard let today = byIndex[index] else { continue }
            let yesterday = decisions.last.flatMap { $0.dayIndex == index - 1 ? $0 : nil }
            let decision = decideDay(DayDecisionInputs(
                today: today,
                history: history,
                issued: issued,
                yesterdayDecision: yesterday,
                yesterdayAdoption: yesterday.flatMap(adoption),
                context: context(today),
                deviceInconsistent: deviceInconsistent(today),
                decidedAt: decidedAt(today),
                calendar: calendar
            ))
            decisions.append(decision)
            if let record = decision.issued { issued.append(record) }
            history.append(today)
        }
        return decisions
    }
}
