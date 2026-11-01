import Foundation
import Insights
import os
import Storage
import VitalsCore

/// `dailyReport` 与 `dailyReportShown` 事件的读写（计划 Task 19，裁定 R-P7-3）。结算编排器（写当天的报告）、`InsightsService`（补齐、
/// 升版重算、详情读口）、打卡与场景服务（按报告画、记上屏）共用这一处，口径只有一份。detail 一律 `CanonicalJSON`，解不开的跳过并记日志。
///
/// **顺序**（风险名单审查第 4 条）：同一周期多条报告时最后一条为准；「最后」按报告自己的**生成时刻**（容差 1 ms 内算同时），同时的补齐过的
///（`versions.action` 非空，`DailyReport.enriched`）排在没补齐的后面，再按事件记录时刻、库给的顺序——不取决于写入方选的记录时刻。
///
/// **写**都在库的 actor 里一步完成（读这一周期此刻的报告与上屏记号 → 决定 → 写，`VitalsStore.appendEvents(cycleID:reading:at:decide:)`）：
/// 粘性对照的是此刻的报告与记号，补齐改的是此刻最新的那份，并发的结算刚落的新报告也算在内。
public enum DailyReportLog {

    private static let logger = Logger(subsystem: "com.longroad.app", category: "insights")

    /// 报告要读的两种事件。
    public static let kinds = [DailyReport.eventKind, ReportShown.eventKind]

    // MARK: - 读

    /// 一个周期的报告事件 → 报告，按「最后一条为准」的顺序（见类型注释）。
    public static func reports(in events: [EventLogSnapshot]) -> [DailyReport] {
        let decoded = events.enumerated().compactMap { index, event -> (index: Int, recordedAt: Date, report: DailyReport)? in
            do {
                return (index, event.recordedAt, try CanonicalJSON.decode(DailyReport.self, from: event.detail))
            } catch {
                logger.error("dailyReport 事件解不开，跳过：\(String(describing: error), privacy: .public)")
                return nil
            }
        }
        return decoded.sorted { lhs, rhs in
            let generated = lhs.report.generatedAt.timeIntervalSince1970 - rhs.report.generatedAt.timeIntervalSince1970
            if abs(generated) > ReportStickiness.generatedAtTolerance { return generated < 0 }
            let lhsEnriched = !lhs.report.versions.action.isEmpty
            let rhsEnriched = !rhs.report.versions.action.isEmpty
            if lhsEnriched != rhsEnriched { return rhsEnriched }
            if lhs.recordedAt != rhs.recordedAt { return lhs.recordedAt < rhs.recordedAt }
            return lhs.index < rhs.index
        }.map(\.report)
    }

    /// 上屏记号里最早的一条（每个周期只该有一条）；没有或解不开为 nil。
    public static func shownMark(in events: [EventLogSnapshot]) -> ReportShown? {
        events.sorted { $0.recordedAt < $1.recordedAt }.lazy.compactMap { try? CanonicalJSON.decode(ReportShown.self, from: $0.detail) }.first
    }

    /// 一个周期的全部报告（顺序同上）。
    public static func reports(store: VitalsStore, cycleID: CycleID) async throws -> [DailyReport] {
        reports(in: try await store.events(kind: DailyReport.eventKind, cycleIDs: [cycleID.rawValue]))
    }

    /// 一个周期此刻有效的报告（最后一条）。
    public static func latest(store: VitalsStore, cycleID: CycleID) async throws -> DailyReport? {
        try await reports(store: store, cycleID: cycleID).last
    }

    /// 这行结算自己的报告：生成不早于结算时刻（容差 1 ms，按 1970 起的秒比较——生成时刻经 `CanonicalJSON` 往返会差最后一位）的最后一条。
    /// 没有（旧周期、报告核心没建成）为 nil——画面此时照旧按结算画（两边都是结算写的那一档，R-P7-3 的失败隔离）。
    public static func current(store: VitalsStore, settlement: DailySettlementSnapshot) async throws -> DailyReport? {
        let floor = settlement.settledAt.timeIntervalSince1970 - ReportStickiness.generatedAtTolerance
        return try await reports(store: store, cycleID: CycleID(settlement.cycleID)).last { $0.generatedAt.timeIntervalSince1970 >= floor }
    }

    /// 全部周期各自此刻有效的报告，按当地日、周期号升序。
    public static func latestReports(store: VitalsStore) async throws -> [DailyReport] {
        var byCycle: [String: [EventLogSnapshot]] = [:]
        for event in try await store.events(kind: DailyReport.eventKind) {
            byCycle[event.cycleID, default: []].append(event)
        }
        return byCycle.keys.sorted().compactMap { reports(in: byCycle[$0] ?? []).last }
            .sorted { ($0.day, $0.cycleID.rawValue) < ($1.day, $1.cycleID.rawValue) }
    }

    /// 这个周期的上屏记号；没上过屏为 nil。
    public static func shownMark(store: VitalsStore, cycleID: CycleID) async throws -> ReportShown? {
        shownMark(in: try await store.events(kind: ReportShown.eventKind, cycleIDs: [cycleID.rawValue]))
    }

    // MARK: - 写

    /// 纯函数：按这一周期此刻的报告与上屏记号粘住（`ReportStickiness.resolve`）。给库的一步用（结算、升版重算）。
    public static func resolved(_ report: DailyReport, existing: [String: [EventLogSnapshot]]) -> DailyReport {
        ReportStickiness.resolve(
            new: report, previous: reports(in: existing[DailyReport.eventKind] ?? []),
            shown: shownMark(in: existing[ReportShown.eventKind] ?? [])
        )
    }

    /// 原样落一条（测试用；生产的写都走下面的一步式）。`at` = 事件记录时刻。
    public static func append(_ report: DailyReport, at: Date, store: VitalsStore) async throws {
        try await store.appendEvent(
            cycleID: report.cycleID.rawValue, kind: DailyReport.eventKind, detail: try CanonicalJSON.encode(report), at: at
        )
    }

    /// 一步：取这一周期此刻最新的一份（与记号）→ `transform` → 与它不同才落。`transform` 拿到的就是库里此刻最新的那份：补齐与打卡
    /// 改的永远是最新的报告，不会拿旧的一份覆盖刚落的新核心（风险名单审查第 4 条）。返回 nil = 不落。返回落下的那一份。
    @discardableResult
    public static func update(
        cycleID: CycleID, at: Date, store: VitalsStore,
        _ transform: @escaping @Sendable (_ latest: DailyReport, _ previous: [DailyReport], _ shown: ReportShown?) -> DailyReport?
    ) async throws -> DailyReport? {
        let written = try await store.appendEvents(cycleID: cycleID.rawValue, reading: kinds, at: at) { existing in
            let previous = reports(in: existing[DailyReport.eventKind] ?? [])
            guard let latest = previous.last,
                  let next = transform(latest, previous, shownMark(in: existing[ReportShown.eventKind] ?? [])),
                  next != latest else { return [] }
            return [(DailyReport.eventKind, try CanonicalJSON.encode(next))]
        }
        return try written.first.map { try CanonicalJSON.decode(DailyReport.self, from: $0.detail) }
    }

    /// 同上，只换结算之后才有的几样（`DailyReport.enriched`）。
    @discardableResult
    public static func update(
        cycleID: CycleID, at: Date, store: VitalsStore, _ transform: @escaping @Sendable (DailyReport) -> DailyReport?
    ) async throws -> DailyReport? {
        try await update(cycleID: cycleID, at: at, store: store) { latest, _, _ in transform(latest) }
    }

    /// 记下这个周期的档上过屏（每个周期只记第一次，库的 actor 里原子查重）。返回是否新记了一条。
    /// Since EV-1 (1 November 2026) the scene writes the mark through `IssuedReadinessLog.markShown`, which writes this same mark
    /// together with the cycle's issued-readiness record; this one writes the mark alone (tests, and the form before EV-1).
    @discardableResult
    public static func markShown(_ report: DailyReport, at: Date, store: VitalsStore) async throws -> Bool {
        guard let tier = report.displayTier else { return false }
        let detail = try CanonicalJSON.encode(ReportShown(reportGeneratedAt: report.generatedAt, displayTier: tier))
        let written = try await store.appendEvent(
            cycleID: report.cycleID.rawValue, kind: ReportShown.eventKind, at: at, sameCycleOnly: true
        ) { existing in existing.isEmpty ? detail : nil }
        return written != nil
    }
}
