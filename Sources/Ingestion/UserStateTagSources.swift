import Foundation
import ModelEngine
import Storage
import VitalsCore

/// FEELING_UNWELL 的标签从哪来（阶段 7 Task 15，裁定 R-P7-25）：用户在 app 里标的（`userStateTag` 事件按顺序折叠，`UserStateTagLedger`）
/// 加上导入的 WHOOP journal 里「生病」答了「是」的周期。`EngineService` 建行前读一次；`UserStateTagService`（AppCore）的读口只给前一种。
public enum UserStateTagSources {

    /// 导入的 journal：「生病」答「是」的周期（与 T20 / T21 / T25 同一对齐，`JournalAlignment`）各给一条 `importedJournal` 标签，
    /// 覆盖这个周期的夜与下一夜——WHOOP 的答案挂在那一天的周期上，周期 c 的白天夹在夜 c 与夜 c + 1 之间（实现时定，计划只写「同一标签」）。
    /// 开始日 = 周期 c 的夜锚点日（`cycleStart − 12 h` 的当地日，与 `FeatureRow.nightAnchorDate` 同一口径、按周期自己的偏移），结束日 = 次日；
    /// id = `journal.<周期号>`，`createdAt` = 周期开始——同一份库读出同一组标签（引擎拿它与上次用的比）。
    public static func importedJournal(tags: [ExportEnvelope.JournalTag], cycles: [CycleRecord]) -> [UserStateTag] {
        let answers = JournalAlignment.answers(.sick, tags: tags, cycles: cycles)
        guard answers.values.contains(true) else { return [] }
        var calendars = DeterministicCalendarCache()
        var result: [String: UserStateTag] = [:]
        for cycle in cycles where answers[cycle.cycleID.rawValue] == true {
            let calendar = calendars.calendar(offset: cycle.timezoneOffset)
            let firstDay = calendar.startOfDay(for: cycle.start.addingTimeInterval(-12 * 3600))
            let lastDay = calendar.date(byAdding: .day, value: 1, to: firstDay) ?? firstDay.addingTimeInterval(86_400)
            let id = "journal.\(cycle.cycleID.rawValue)"
            result[id] = UserStateTag(
                id: id, kind: .feelingUnwell, firstDay: firstDay, lastDay: lastDay, createdAt: cycle.start, source: .importedJournal
            )
        }
        return UserStateTagLedger.sorted(Array(result.values))
    }

    /// 用户在 app 里标的：`userStateTag` 事件按记录时刻升序折叠；解不开的事件跳过。
    public static func userTags(store: VitalsStore) async throws -> [UserStateTag] {
        let changes = try await store.events(kind: UserStateTagChange.eventKind).compactMap {
            try? CanonicalJSON.decode(UserStateTagChange.self, from: $0.detail)
        }
        return UserStateTagLedger.tags(from: changes)
    }

    /// 库里全部身体不适标签：用户标的 + 导入的 journal，按 (开始日, id) 升序。
    public static func all(store: VitalsStore, cycles: [CycleRecord]) async throws -> [UserStateTag] {
        let journal = try await store.journalTags(from: .distantPast, to: .distantFuture)
        return UserStateTagLedger.sorted(try await userTags(store: store) + importedJournal(tags: journal, cycles: cycles))
    }
}
