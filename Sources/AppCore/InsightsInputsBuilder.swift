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
    /// - 跨源静息心率（阶段 7 Task 5 的 `CrossSourceRHRStatus`，裁定 R-P7-22、R-P7-E15）：
    ///   - `.learning` → `crossSourceLearning`（还在学两源之差，不抑制）；`.relearning` 同样是 `crossSourceLearning`（按新的差重学，
    ///     `since` = 重学的第一天）；
    ///   - `.shifted` → `crossSourceShifted`（两源之差变了，RHR 的急性推送被挡），`value` = 最近 14 天的中位差 − 学到的偏移（bpm），
    ///     `since` = 成立的第一天；
    ///   - `.consistent` → 不说；
    ///   - `unusualOffset` → 另加 `crossSourceUnusualOffset`（偏移本身不寻常，只提示、不抑制），`value` = 学到的偏移（bpm）。
    ///   状态里的日期是周期时区的当地日历日（`yyyy-MM-dd`，裁定 R-P7-G10），解不开的日期不填 `since`。
    /// - 报告日之前 `AppCoreConstants.Reports.deviceChangeNoteDays` 天内（含当天）登记过 WHOOP 更换 → `deviceChanged`，`since` = 最近一次
    ///   更换所在的当地日（`calendar` = 周期自己时区的 `Calendar.deterministic`）。
    public static func dataNotes(
        crossSource: CrossSourceRHRStatus?, hardwareChanges: [Date], day: LocalDay, calendar: Calendar
    ) -> [DataNote] {
        var notes: [DataNote] = []
        if let crossSource {
            switch crossSource.state {
            case .learning:
                notes.append(DataNote(kind: .crossSourceLearning))
            case .relearning(let since):
                notes.append(DataNote(kind: .crossSourceLearning, since: localDay(since)))
            case .shifted(let since, let offset, _, let recentMedian):
                notes.append(DataNote(kind: .crossSourceShifted, value: recentMedian - offset, unit: .beatsPerMinute, since: localDay(since)))
            case .consistent:
                break
            }
            if crossSource.unusualOffset {
                notes.append(DataNote(kind: .crossSourceUnusualOffset, value: crossSource.offset, unit: crossSource.offset.map { _ in .beatsPerMinute }))
            }
        }
        let window = day.adding(days: -(AppCoreConstants.Reports.deviceChangeNoteDays - 1))...day
        if let latest = hardwareChanges.map({ LocalDay(date: $0, calendar: calendar) }).filter(window.contains).max() {
            notes.append(DataNote(kind: .deviceChanged, since: latest))
        }
        return notes
    }

    /// `yyyy-MM-dd` → 当地日；格式不对或日期非法为 nil。
    static func localDay(_ text: String) -> LocalDay? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, LocalDay.isValid(year: parts[0], month: parts[1], day: parts[2]) else { return nil }
        return LocalDay(year: parts[0], month: parts[1], day: parts[2])
    }
}
