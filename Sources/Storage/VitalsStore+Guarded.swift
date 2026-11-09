import Foundation
import SwiftData
import VitalsCore

/// 一个周期里「读几种事件 → 决定 → 写」一次完成（阶段 7 Task 19 风险名单审查：每日报告的粘性要在追加的同一步里对照此刻的报告与上屏记号，
/// 结算行与当天的报告要一次存）。与 `appendEvent(cycleID:kind:at:sameCycleOnly:decide:)` 同一保证：`decide` 在本 actor 上同步执行、
/// 中间没有挂起点，并发的调用方不会基于同一份旧读数各写一条；写入只有一次 `save()`（SQLite 一个事务：要么全落、要么全不落）。
/// `decide` 只做解码、比较与编码（不读时钟、不做 I/O）。
extension VitalsStore {

    /// 一段要追加的事件（同一周期、同一记录时刻）。
    public typealias PendingEvent = (kind: String, detail: Data)

    /// `cycleID` 这一周期里 `kinds` 各自的事件，按记录时刻升序；没有的种类是空数组。D13 (8 November 2026): the store is asked for
    /// those kinds only, not for every event of the cycle (its issued forecasts, sleep histories and every replay's `engineRun`).
    func cycleEvents(cycleID: String, kinds: [String]) throws -> [String: [EventLogSnapshot]] {
        let descriptor = FetchDescriptor<EventLogRecord>(
            predicate: #Predicate { $0.cycleID == cycleID && kinds.contains($0.kind) }, sortBy: [SortDescriptor(\.recordedAt)]
        )
        var result = Dictionary(uniqueKeysWithValues: kinds.map { ($0, [EventLogSnapshot]()) })
        for entry in try modelContext.fetch(descriptor) {
            result[entry.kind, default: []].append(EventLogSnapshot(entry))
        }
        return result
    }

    /// 原子的「读这一周期的 `kinds` → `decide` 给出要追加的事件 → 追加」。返回写下的；`decide` 给空数组就什么都不写。
    @discardableResult
    public func appendEvents(
        cycleID: String, reading kinds: [String], at: Date,
        decide: @Sendable (_ existing: [String: [EventLogSnapshot]]) throws -> [PendingEvent]
    ) throws -> [PendingEvent] {
        let pending = try decide(try cycleEvents(cycleID: cycleID, kinds: kinds))
        guard !pending.isEmpty else { return [] }
        try insertEvents(pending.map { (cycleID: cycleID, kind: $0.kind, detail: $0.detail, at: at) })
        try modelContext.save()
        return pending
    }

    /// Several cycles' "read → decide → append" in one step (D7, 8 November 2026: the report rebuild after an engine, Age or
    /// Insights upgrade, which made one such call, one scan of the event table and one save per outdated cycle). Reads `kinds`
    /// for every cycle in `cycleIDs` (each kind in batches, `events(kind:cycleIDs:)`), hands them to `decide` by cycle and kind
    /// (in recording order; a cycle or kind with no events is missing), and appends what it returns, every event recorded at
    /// `at`, with one `save()`: all or nothing. The same guarantee as above: `decide` runs on this actor with no suspension point,
    /// so no concurrent writer can act on the same readings. Returns what was written, by cycle.
    @discardableResult
    public func appendEvents(
        cycleIDs: Set<String>, reading kinds: [String], at: Date,
        decide: @Sendable (_ existing: [String: [String: [EventLogSnapshot]]]) throws -> [(cycleID: String, events: [PendingEvent])]
    ) throws -> [(cycleID: String, events: [PendingEvent])] {
        var existing: [String: [String: [EventLogSnapshot]]] = [:]
        for kind in kinds {
            for event in try events(kind: kind, cycleIDs: cycleIDs) {
                existing[event.cycleID, default: [:]][kind, default: []].append(event)
            }
        }
        let decided: [(cycleID: String, events: [PendingEvent])] = try decide(existing).filter { !$0.events.isEmpty }
        var entries: [(cycleID: String, kind: String, detail: Data, at: Date)] = []
        for cycle in decided {
            for event in cycle.events {
                entries.append((cycleID: cycle.cycleID, kind: event.kind, detail: event.detail, at: at))
            }
        }
        guard !entries.isEmpty else { return [] }
        try insertEvents(entries)
        try modelContext.save()
        return decided
    }

    /// The newest event of `kind` of each cycle (the last by recording time, as the full read's order gives it), in recording
    /// order (D7). It first reads only the cycle and the time of every event of the kind (`propertiesToFetch`), so the details of
    /// the older copies (a full replay leaves one `engineRun` of about 10 KB per day per replay) are never loaded; only the chosen
    /// rows' details are read when the snapshots are made.
    public func latestEventPerCycle(kind: String) throws -> [EventLogSnapshot] {
        var descriptor = FetchDescriptor<EventLogRecord>(predicate: #Predicate { $0.kind == kind }, sortBy: [SortDescriptor(\.recordedAt)])
        descriptor.propertiesToFetch = [\.cycleID, \.recordedAt]
        var latest: [String: (order: Int, entry: EventLogRecord)] = [:]
        for (order, entry) in try modelContext.fetch(descriptor).enumerated() {
            latest[entry.cycleID] = (order, entry)
        }
        return latest.values.sorted { $0.order < $1.order }.map { EventLogSnapshot($0.entry) }
    }

    /// 结算行与这一周期的事件**一次存**：读这一周期的 `kinds`、这一周期已有的结算行与最新一行结算 → `decide` 给出要写的结算行与要追加的事件 →
    /// 写结算行（与 `upsertSettlement` 同一规则）、追加事件，一次 `save()`。`decide` 抛错时什么都不写。返回写下的结算行与事件。
    @discardableResult
    public func upsertSettlement(
        cycleID: String, reading kinds: [String], at: Date,
        decide: @Sendable (
            _ existing: [String: [EventLogSnapshot]], _ current: DailySettlementSnapshot?, _ latest: DailySettlementSnapshot?
        ) throws -> (settlement: DailySettlementSnapshot, events: [PendingEvent])
    ) throws -> (settlement: DailySettlementSnapshot, events: [PendingEvent]) {
        let decided = try decide(
            try cycleEvents(cycleID: cycleID, kinds: kinds), try settlement(forCycle: CycleID(cycleID)), try latestSettlement()
        )
        _ = try applySettlement(decided.settlement)
        try insertEvents(decided.events.map { (cycleID: cycleID, kind: $0.kind, detail: $0.detail, at: at) })
        try modelContext.save()
        return decided
    }

    /// 插入事件、不存（`appendEvents(_:)` 与上面两个一步式共用）；失效规则见 `degradationReasonMemo` 的注释。
    /// 记忆在 save 之前清：save 抛错时插入的行仍挂在 context 里、之后的 fetch 看得到，记忆不能比它旧。
    func insertEvents(_ entries: [(cycleID: String, kind: String, detail: Data, at: Date)]) throws {
        for entry in entries {
            modelContext.insert(EventLogRecord(recordedAt: entry.at, cycleID: entry.cycleID, kind: entry.kind, detail: entry.detail))
        }
        if entries.contains(where: { $0.kind == EventLogEntry.nightSourceSwitchKind }) {
            forgetNightSourceTimeline()
        }
        if entries.contains(where: { $0.kind == EventLogEntry.degradedKind }) {
            forgetDegradationReasons()
            // 「需要重新授权」标志行是这个 key 最近一条事件的缓存：加进了这个 key 的事件就让它失效（同一次 save）。
            if entries.contains(where: { Self.isWhoopReauthEvent(kind: $0.kind, detail: $0.detail) }) {
                try forgetWhoopReauthorizationState(in: modelContext)
            }
        }
    }
}
