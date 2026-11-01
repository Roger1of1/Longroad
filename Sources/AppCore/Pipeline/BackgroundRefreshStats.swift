import Foundation
import Ingestion
import os

/// 后台刷新（BGAppRefreshTask）的运维计数（阶段 5 C 线，诊断包）。
///
/// Since research BG-1 (1 November 2026) every grant is recorded, not only the runs that reach `BackgroundRefreshRunner.run`:
/// the composition root records the grant at the task handler's entry (`AppEnvironment.runBackgroundRefresh`) and the end of
/// the runs it ends itself (`notReady`, `paused`), the runner the end of the others with the hub's result
/// (`BackgroundRefreshResult`: the ending and the steps that lacked time), and the app target the system's expiration handler
/// (`BackgroundTaskGrant`). Each record names its run by the grant's start, so the three may come in any order: a run the
/// expiration handler reaches first is opened by it. A run with no ending is unfinished: still running, or the process was
/// suspended or ended first. Besides the lifetime counts it keeps the latest `AppCoreConstants.Diagnostics.backgroundRunsKept`
/// runs (`recent`, oldest first) and the earliest begin date of the latest request (`recordRequest`), from which each grant
/// measures how late it came.
///
/// 存 App Group UserDefaults（`AppCoreConstants.Diagnostics.backgroundRefreshStatsKey`，JSON）；不进加密备份，Delete All Data
/// clears it with the whole domain. The JSON only grows by keys with defaults: a value written before BG-1 decodes with its
/// counts and an empty window. Writes are serialized within the process (the expiration handler runs on a queue of its own).
public struct BackgroundRefreshStats: Sendable, Equatable, Codable {
    /// Grants (before BG-1: runs that reached the runner).
    public var runs = 0
    public var succeeded = 0
    /// Runs that ended with anything but `succeeded` (`BackgroundRefreshResult.Ending`).
    public var failed = 0
    /// 最近一次开始的当地日（`yyyy-MM-dd`）。
    public var lastRunDay: String?
    /// Runs whose expiration handler the system called.
    public var expired = 0
    /// The earliest begin date of the latest request submitted (`BackgroundRefreshRunner.submitNext`).
    public var requestedEarliestBegin: Date?
    /// The latest runs, oldest first, at most `AppCoreConstants.Diagnostics.backgroundRunsKept`.
    public var recent: [BackgroundRefreshRun] = []

    public init() {}

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        runs = try container.decodeIfPresent(Int.self, forKey: .runs) ?? 0
        succeeded = try container.decodeIfPresent(Int.self, forKey: .succeeded) ?? 0
        failed = try container.decodeIfPresent(Int.self, forKey: .failed) ?? 0
        lastRunDay = try container.decodeIfPresent(String.self, forKey: .lastRunDay)
        expired = try container.decodeIfPresent(Int.self, forKey: .expired) ?? 0
        requestedEarliestBegin = try container.decodeIfPresent(Date.self, forKey: .requestedEarliestBegin)
        recent = try container.decodeIfPresent([BackgroundRefreshRun].self, forKey: .recent) ?? []
    }

    /// 开始了、没记成败的次数（到期取消、进程被回收）。
    public var unfinished: Int { max(0, runs - succeeded - failed) }

    /// 读；没有或解不开为初值。
    public static func load(from defaults: SharedDefaults) -> BackgroundRefreshStats {
        guard let data = defaults.data(forKey: AppCoreConstants.Diagnostics.backgroundRefreshStatsKey),
              let stats = try? JSONDecoder().decode(BackgroundRefreshStats.self, from: data) else { return BackgroundRefreshStats() }
        return stats
    }

    // MARK: - Recording

    /// A request was submitted with `earliestBeginDate`: the next grant measures its delay after it.
    public static func recordRequest(in defaults: SharedDefaults, earliestBeginDate: Date) {
        update(defaults) { $0.requestedEarliestBegin = earliestBeginDate }
    }

    /// The system granted the run that started at `startedAt` (the task handler's entry). Recording the same grant again changes
    /// nothing.
    public static func recordGrant(in defaults: SharedDefaults, startedAt: Date, calendar: Calendar) {
        update(defaults) { _ = $0.runIndex(startedAt: startedAt, calendar: calendar) }
    }

    /// The system's expiration handler fired at `date` for the run granted at `startedAt`; counted once per run.
    public static func recordExpiration(in defaults: SharedDefaults, startedAt: Date, at date: Date, calendar: Calendar) {
        update(defaults) { stats in
            let index = stats.runIndex(startedAt: startedAt, calendar: calendar)
            guard stats.recent[index].expiredAfter == nil else { return }
            stats.recent[index].expiredAfter = max(0, date.timeIntervalSince(startedAt))
            stats.expired += 1
        }
    }

    /// The run granted at `startedAt` ended at `date` with `result`; counted once per run (a later end changes nothing).
    public static func recordFinish(
        in defaults: SharedDefaults, startedAt: Date, at date: Date, result: BackgroundRefreshResult, calendar: Calendar
    ) {
        update(defaults) { stats in
            let index = stats.runIndex(startedAt: startedAt, calendar: calendar)
            guard stats.recent[index].ending == nil else { return }
            stats.recent[index].ending = result.ending.rawValue
            stats.recent[index].secondsUsed = max(0, date.timeIntervalSince(startedAt))
            stats.recent[index].skipped = result.skipped.map(\.rawValue)
            stats.recent[index].pastLimit = result.pastLimit.map(\.rawValue)
            if result.succeeded { stats.succeeded += 1 } else { stats.failed += 1 }
        }
    }

    // MARK: - Private

    /// The index in `recent` of the run granted at `startedAt`, opening it (a new grant: counted, its day and its delay after
    /// the latest request kept, the oldest run dropped past the window) when it is not there.
    private mutating func runIndex(startedAt: Date, calendar: Calendar) -> Int {
        if let index = recent.lastIndex(where: { $0.isGrant(startedAt: startedAt) }) { return index }
        runs += 1
        let day = WhoopRequestBudget.dayKey(for: startedAt, calendar: calendar)
        lastRunDay = day
        let afterRequest = requestedEarliestBegin.map { startedAt.timeIntervalSince($0) }.flatMap { $0 >= 0 ? $0 : nil }
        recent.append(BackgroundRefreshRun(startedAt: startedAt, day: day, afterRequest: afterRequest))
        let kept = AppCoreConstants.Diagnostics.backgroundRunsKept
        if recent.count > kept { recent.removeFirst(recent.count - kept) }
        return recent.count - 1
    }

    /// Serializes the read-modify-write cycles within the process: the runner's actor, the composition root and the expiration
    /// handler's queue all record.
    private static let lock = OSAllocatedUnfairLock()

    private static func update(_ defaults: SharedDefaults, _ body: (inout BackgroundRefreshStats) -> Void) {
        lock.withLockUnchecked {
            var stats = load(from: defaults)
            body(&stats)
            // 字段都是整数、字符串与时刻，编码不会失败；万一失败就不写（诊断计数，不值得打断后台刷新）。
            guard let data = try? JSONEncoder().encode(stats) else { return }
            defaults.set(data, forKey: AppCoreConstants.Diagnostics.backgroundRefreshStatsKey)
        }
    }
}
