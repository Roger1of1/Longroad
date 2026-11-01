import Foundation
import HealthKitSource
import os
import Storage
import VitalsCore
import WhoopClient

/// 只戴 Apple Watch 的档案的「夜间来源」（阶段 7 车道 I Task 32，裁定 R-P7-I9）：按 WHOOP 的形状回答结算与回填要的周期 / 睡眠 / 恢复，
/// 于是 `SettlementCoordinator`、`BackfillService`、`EngineService`、年龄与报告一行不改。
///
/// 每次读取先把 HealthKit 里这一窗的 Apple 夜读出来、按内容幂等落为 `appleNight` 原始观测，再从库里**全部** Apple 夜重新合成
///（`AppleNightAssembler`：周期首尾相接与校准夜要看整段历史）；合成结果留在内存里，供同一次结算接着问的 `recovery` / `sleeps` 用。
///
/// - 日常（`recentCycles`）每次重读最近 72 小时：手表晚同步、Apple 事后修订分期都落在最近几夜；给结算的是最新的两个周期，
///   与 WHOOP `/v2/cycle?limit=2` 同一形状（进行中的一个 + 刚闭合的上一个）。
/// - 回填与追赶（`cyclePage` 等、`cycles(start:end:)`）按请求的窗读；同一个窗在本实例里只从 HealthKit 读一次（有限历史放开时作废，
///   `historyAccessWidened()`），同一批的睡眠与恢复页从已合成的结果里取。
/// - 没有分页（HealthKit 在本机，没有限流）：每页一次给完，`nextToken` 恒 nil；锻炼恒空（Apple 锻炼用时现查，不落库）。
/// - WHOOP 专有的请求预算、流量闸与重新授权在 Apple 来源下不接（组合根不传）。The settlement does not count these reads against
///   the in-memory budget either (`countsAgainstRequestBudget`, 29 October 2026).
/// - **Nights deleted in Apple Health** (29 October 2026): after a read whose coverage vouches for it
///   (`AppleNightRead.Coverage`: inside the onsets it saw, the limited-history bound applied; ended before the samples it
///   read; no night the samples formed has its cycle ID, so a night still in progress is never one; and, since 31 October
///   2026, HealthKit still holds the Watch's heart rate at both ends of it, so a night restored from a backup that this
///   HealthKit never held is never one), a stored night the read did not return is removed with what the settlement stored
///   from it (`VitalsStore.removeAppleNights`). A failed read throws before this, and a read without coverage (no Apple
///   Watch sleep source, which is also what HealthKit answers when sleep access is off) removes nothing. The night before
///   each removed one is restamped, so its cycle (closed by the next night now, or open again) is newer than the stored
///   one; the daily pages carry such a cycle until the store has it (`recentCycles()`, `ReclosedCycles`), the settlement
///   stores it `.replaced` after its day, and the engine replays from it (`SettlementCoordinator`'s replay signal).
public actor AppleNightlyReader: WhoopReading, WhoopBackfillReading {

    /// 日常读取往回重读的窗。
    public static let recentWindow: TimeInterval = 72 * 3_600

    private let health: any AppleNightFetching
    private let store: VitalsStore
    private let now: @Sendable () -> Date
    private let logger = Logger(subsystem: "com.longroad.app", category: "apple-night")
    private var assembled = AssembledNights.empty
    /// 本实例已经从 HealthKit 读过的回填窗（开始 → 结束）。
    private var readWindows: [Range<Date>] = []

    public init(health: any AppleNightFetching, store: VitalsStore, now: @escaping @Sendable () -> Date) {
        self.health = health
        self.store = store
        self.now = now
    }

    // MARK: - WhoopReading（日常结算与追赶）

    /// The page also carries each earlier cycle the store holds closed at another start or end than the nights now give
    /// (31 October 2026), above all the cycle a removal restamped (type comment; `reclosedSinceStored`). It is found by asking
    /// the store on every call, not remembered from the removal, so it stays in the page until a settlement has stored it:
    /// through a settlement that throws after this read, a relaunch, or a removal by the backfill's own reader. Not while the
    /// cycle before the latest two is missing from the store or stored open, and only from the current Apple segment of the
    /// night-source timeline (1 November 2026, `ReclosedCycles`: the catch-up's gap, and a months-old cycle settled after a
    /// switch back). The settlement selects by start (`CycleSelection`), so an older cycle only adds a `.replaced` history
    /// change; it stores it after its day (`SettlementCoordinator.storeEarlierCycles`).
    public func recentCycles() async throws -> [CycleRecord] {
        let current = now()
        try await read(from: current.addingTimeInterval(-Self.recentWindow), to: current, force: true)
        return try await reclosedSinceStored() + assembled.cycles.suffix(2)
    }

    public func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        assembled.recoveries[cycleID]
    }

    public func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        assembled.sleeps.filter { Self.contains($0.start, from: start, to: end) }
    }

    public func cycles(start: Date, end: Date?) async throws -> [CycleRecord] {
        try await read(from: start, to: end ?? now(), force: false)
        return assembled.cycles.filter { Self.contains($0.start, from: start, to: end) }
    }

    public func workouts(start: Date, end: Date?) async throws -> [WhoopWorkoutRecord] { [] }

    /// HealthKit on the device, not WHOOP requests: the settlement does not count these reads against WHOOP's daily budget.
    public nonisolated var countsAgainstRequestBudget: Bool { false }

    // MARK: - WhoopBackfillReading（首次回填）

    public func cyclePage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<CycleRecord> {
        try await read(from: start, to: end, force: false)
        return WhoopPage(records: assembled.cycles.filter { Self.contains($0.start, from: start, to: end) }, nextToken: nil)
    }

    public func sleepPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<SleepRecord> {
        try await read(from: start, to: end, force: false)
        return WhoopPage(records: assembled.sleeps.filter { Self.contains($0.start, from: start, to: end) }, nextToken: nil)
    }

    public func recoveryPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<RecoveryRecord> {
        try await read(from: start, to: end, force: false)
        let cycles = Set(assembled.cycles.filter { Self.contains($0.start, from: start, to: end) }.map(\.cycleID))
        let records = assembled.recoveries.keys.sorted { $0.rawValue < $1.rawValue }
            .filter { cycles.contains($0) }
            .compactMap { assembled.recoveries[$0] }
        return WhoopPage(records: records, nextToken: nil)
    }

    public func workoutPage(start: Date, end: Date, nextToken: String?) async throws -> WhoopPage<WhoopWorkoutRecord> {
        WhoopPage(records: [], nextToken: nil)
    }

    /// 有限历史放开（`WhoopBackfillReading.historyAccessWidened()`）：之前读过的窗是按界读的（`HealthKitSource.appleNights` 起点挪到界后），
    /// 全部作废，回填从头再来时重读 HealthKit。
    public func historyAccessWidened() async -> Bool {
        readWindows = []
        return true
    }

    // MARK: - 内部

    /// 读 HealthKit 的 `[from, to)` → 按内容幂等落库 → 从库里全部 Apple 夜重新合成。`force == false` 且这个窗已读过时跳过 HealthKit、
    /// 只在还没合成过时从库合成一次。
    private func read(from: Date, to: Date, force: Bool) async throws {
        let covered = readWindows.contains { $0.lowerBound <= from && to <= $0.upperBound }
        if !force && covered && !assembled.cycles.isEmpty { return }
        if !force && covered {
            assembled = try await assembleStored()
            return
        }
        let current = now()
        let upper = min(to, current)
        if from < upper {
            let read = try await health.appleNightRead(from: from, to: upper, now: current)
            for night in read.nights {
                _ = try await store.ingest(appleNight: night, fetchedAt: current)
            }
            if let coverage = read.coverage {
                try await removeDeletedNights(coverage, at: current)
            }
            if !force { readWindows.append(from..<upper) }
        }
        assembled = try await assembleStored()
    }

    /// The stored nights this read shows deleted in Apple Health leave the store (type comment, "Nights deleted in Apple
    /// Health"); the cycles of the nights before them are restamped, and the daily pages carry them until they are stored
    /// (`recentCycles()`).
    private func removeDeletedNights(_ coverage: AppleNightRead.Coverage, at current: Date) async throws {
        let deleted = try await store.appleNights(from: coverage.onsetsFrom, to: coverage.onsetsTo).filter(coverage.showsDeleted)
        guard !deleted.isEmpty else { return }
        let restamped = try await store.removeAppleNights(Set(deleted.map(\.cycleID)), restampingPredecessorsAt: current)
        logger.notice(
            "Removed \(deleted.count, privacy: .public) Apple night(s) no longer in Apple Health; \(restamped.count, privacy: .public) earlier cycle(s) restamped"
        )
    }

    /// The earlier assembled cycles the daily page carries (`recentCycles()`): those re-closed since the store had them, within
    /// the bounds `ReclosedCycles` explains. Asked of the store's cycles from the first candidate's start on.
    private func reclosedSinceStored() async throws -> [CycleRecord] {
        let candidates = ReclosedCycles.candidates(assembled.cycles, timeline: try await store.nightSourceTimeline())
        guard let first = candidates.first else { return [] }
        return ReclosedCycles.select(candidates, stored: try await store.cycles(from: first.start, to: .distantFuture))
    }

    /// 库里全部 Apple 夜合成一遍；换过夜间来源时校准夜从每次换到 Apple 的那一刻起重新数（T32 缺口 ②）。周期与睡眠照旧全给——
    /// 落库是原始观测，哪些算数由读的一侧按时间线定（`VitalsStore.cycles`；结算只认生效来源的周期，`SettlementCoordinator`）。
    /// Within a `nightAssembly` signpost interval (research BG-1, `IngestionSignposts.store`): it reads and decodes every stored
    /// Apple night, on every settlement.
    private func assembleStored() async throws -> AssembledNights {
        let signposter = IngestionSignposts.store
        let interval = signposter.beginInterval("nightAssembly", id: signposter.makeSignpostID())
        defer { signposter.endInterval("nightAssembly", interval) }
        let restarts = try await store.nightSourceTimeline().starts(of: .appleWatch)
        return AppleNightAssembler.assemble(
            try await store.appleNights(from: .distantPast, to: .distantFuture), calibrationRestarts: restarts
        )
    }

    private static func contains(_ date: Date, from: Date, to: Date?) -> Bool {
        date >= from && (to.map { date < $0 } ?? true)
    }
}
