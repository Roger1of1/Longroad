import ActionEngine
import Foundation
import Ingestion
import Insights
import VitalsCore

/// 把 app 进程里的状态映射成 `Insights` 的中立事实（阶段 7 Task 19；`Insights` 不依赖 ActionEngine / Ingestion 的服务）。纯函数。
public enum InsightsInputsBuilder {

    /// 今天的一行动作（`actionDecision` 的最后一条，`ActionEventLog.lastDecision`）：动作码、措辞序号、成立的来源、参数（A 的分钟、B 的
    /// 当地钟面分钟、C 的分钟；D、E 没有）。「依据是几个相似的日子」决定里没有记数，暂为 nil（用户需求 P1-9 只在动作证据里记数）。
    public static func actionLine(_ decision: DailyActionDecision) -> ActionLineFact {
        let parameters = decision.parameters
        let parameter = parameters.walkMinutes ?? parameters.bedtimeMinuteOfDay ?? parameters.extraSleepMinutes
        return ActionLineFact(
            actionKey: decision.action.rawValue, variant: decision.variant, sourceKey: decision.chosenSource?.rawValue,
            parameter: parameter.map(Double.init), basisDays: nil
        )
    }

    /// 报告的数据说明（只陈述，不判断），按 `DataNoteKind` 的声明顺序：
    /// - 跨源静息心率偏了（`CrossSourceRHRStatus.isInconsistent`：RHR 的急性推送被挡）→ `crossSourceShifted`。学习期与不寻常的偏移
    ///   是 T5 加的状态，合入后在这里接。
    /// - 报告日之前 `AppCoreConstants.Reports.deviceChangeNoteDays` 天内（含当天）登记过 WHOOP 更换 → `deviceChanged`，`since` = 最近一次
    ///   更换所在的当地日（`calendar` = 周期自己时区的 `Calendar.deterministic`）。
    public static func dataNotes(
        crossSource: CrossSourceRHRStatus?, hardwareChanges: [Date], day: LocalDay, calendar: Calendar
    ) -> [DataNote] {
        var notes: [DataNote] = []
        if crossSource?.isInconsistent == true {
            notes.append(DataNote(kind: .crossSourceShifted))
        }
        let window = day.adding(days: -(AppCoreConstants.Reports.deviceChangeNoteDays - 1))...day
        if let latest = hardwareChanges.map({ LocalDay(date: $0, calendar: calendar) }).filter(window.contains).max() {
            notes.append(DataNote(kind: .deviceChanged, since: latest))
        }
        return notes
    }
}
