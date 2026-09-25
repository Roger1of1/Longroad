import Foundation
import Insights
import os
import Storage
import VitalsCore

/// `dailyReport` 与 `dailyReportShown` 事件的读写（计划 Task 19，裁定 R-P7-3）。结算编排器（写当天的报告）、`InsightsService`（补齐、
/// 升版重算、详情读口）与场景服务（按报告画、记上屏）共用这一处，口径只有一份。detail 一律 `CanonicalJSON`，解不开的跳过并记日志。
///
/// **顺序**：同一周期多条报告时最后一条为准。「最后」= 事件记录时刻最晚；记录时刻相同（测试里的冻结时钟）时，补齐过的（`versions.action`
/// 非空，`DailyReport.enriched`）排在没补齐的后面——补齐总是在同一份核心报告之后发生。其余相同时保持库给的顺序。
public enum DailyReportLog {

    private static let logger = Logger(subsystem: "com.longroad.app", category: "insights")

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
            if lhs.recordedAt != rhs.recordedAt { return lhs.recordedAt < rhs.recordedAt }
            let lhsEnriched = !lhs.report.versions.action.isEmpty
            let rhsEnriched = !rhs.report.versions.action.isEmpty
            if lhsEnriched != rhsEnriched { return rhsEnriched }
            return lhs.index < rhs.index
        }.map(\.report)
    }

    /// 一个周期的全部报告（顺序同上）。
    public static func reports(store: VitalsStore, cycleID: CycleID) async throws -> [DailyReport] {
        reports(in: try await store.events(kind: DailyReport.eventKind, cycleIDs: [cycleID.rawValue]))
    }

    /// 一个周期此刻有效的报告（最后一条）。
    public static func latest(store: VitalsStore, cycleID: CycleID) async throws -> DailyReport? {
        try await reports(store: store, cycleID: cycleID).last
    }

    /// 这行结算自己的报告：生成不早于结算时刻的最后一条。没有（旧周期、报告核心失败、报告还没落）为 nil——画面此时照旧按结算画
    ///（两边都是结算写的那一档，R-P7-3 的失败隔离）。
    public static func current(store: VitalsStore, settlement: DailySettlementSnapshot) async throws -> DailyReport? {
        try await reports(store: store, cycleID: CycleID(settlement.cycleID)).last { $0.generatedAt >= settlement.settledAt }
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

    /// 这个周期第一次画出档位的时刻（`ReportShown` 事件里最早的记录时刻）；没上过屏为 nil。
    public static func firstShownAt(store: VitalsStore, cycleID: CycleID) async throws -> Date? {
        try await store.events(kind: ReportShown.eventKind, cycleIDs: [cycleID.rawValue]).map(\.recordedAt).min()
    }

    // MARK: - 写

    /// 粘性（`ReportStickiness.resolve`，对照这个周期此刻的全部报告与上屏时刻）之后的那一份；不写。
    public static func resolved(_ report: DailyReport, store: VitalsStore) async throws -> DailyReport {
        let previous = try await reports(store: store, cycleID: report.cycleID)
        let shownAt = try await firstShownAt(store: store, cycleID: report.cycleID)
        return ReportStickiness.resolve(new: report, previous: previous, shownAt: shownAt)
    }

    /// 原样落一条（调用方已经按粘性定好）。`at` = 事件记录时刻。
    public static func append(_ report: DailyReport, at: Date, store: VitalsStore) async throws {
        try await store.appendEvent(
            cycleID: report.cycleID.rawValue, kind: DailyReport.eventKind, detail: try CanonicalJSON.encode(report), at: at
        )
    }

    /// 在库的 actor 里一次完成「取这个周期此刻最后一份 → `transform` → 与它不同才落」（补齐与升版重算用：并发的结算刚落的新报告也算在内，
    /// 不会拿旧的一份去覆盖新的）。`transform` 返回 nil = 不落。返回落下的那一份。
    @discardableResult
    public static func update(
        cycleID: CycleID, at: Date, store: VitalsStore, _ transform: @escaping @Sendable (DailyReport) -> DailyReport?
    ) async throws -> DailyReport? {
        let written = try await store.appendEvent(
            cycleID: cycleID.rawValue, kind: DailyReport.eventKind, at: at, sameCycleOnly: true
        ) { existing in
            guard let latest = reports(in: existing).last, let next = transform(latest), next != latest else { return nil }
            return try CanonicalJSON.encode(next)
        }
        return try written.map { try CanonicalJSON.decode(DailyReport.self, from: $0) }
    }

    /// 记下这个周期的档上过屏（每个周期只记第一次，库的 actor 里原子查重）。返回是否新记了一条。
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
