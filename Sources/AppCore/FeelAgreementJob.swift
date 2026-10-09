import Foundation
import Insights
import os
import Storage
import VitalsCore

/// 感觉打卡的一致率报告（裁定 R-P7-40「≥ 60 条后每 4 周出一致率，只记录与报告，不自动改阈值」；R-P7-E9 ③ 留着的节奏常量，
/// 2026-10-08 接上——之前常量没有任何地方用，一致率从没出过）：每 `agreementReportingWeeks` 周一次，库里的打卡累计
/// ≥ `agreementReportingMinimum` 条时按 `FeelCheckInService.stats(through:)` 的口径算一次滚动一致率，落一条 `feelAgreement` 事件
///（`FeelAgreementReport`，在 Insights）。不推送、不改任何阈值；读口 `latest(store:)`（详情层），lr-inspect 第 12 节另按事件读
///（含校准清单第 57 条的门）。累计不够、或可比的早上打卡不到 20 条（`stats` 为 nil）时什么也不落，下一个周期再看。
public struct FeelAgreementJob: WeeklyJob {
    public static let jobID = "feelAgreement"
    /// 一致率报告的事件种类（detail = `FeelAgreementReport`，`CanonicalJSON`）。
    public static let eventKind = FeelAgreementReport.eventKind

    public var id: String { Self.jobID }
    public var everyWeeks: Int { InsightsConstants.CheckIn.agreementReportingWeeks }

    private let store: VitalsStore
    private let now: @Sendable () -> Date
    private static let logger = Logger(subsystem: "com.longroad.app", category: "insights")

    public init(store: VitalsStore, now: @escaping @Sendable () -> Date) {
        self.store = store
        self.now = now
    }

    public func run(weekIndex: Int) async throws {
        let total = try await FeelCheckInService.checkIns(store: store).count
        guard total >= InsightsConstants.CheckIn.agreementReportingMinimum else { return }
        let at = now()
        guard let stats = try await FeelCheckInService.stats(store: store, through: at) else { return }
        let report = FeelAgreementReport(weekIndex: weekIndex, totalCheckIns: total, stats: stats)
        try await store.appendEvent(cycleID: "", kind: Self.eventKind, detail: try CanonicalJSON.encode(report), at: at)
        Self.logger.info("感觉打卡一致率：第 \(weekIndex, privacy: .public) 周，累计 \(total, privacy: .public) 条")
    }

    /// 库里最新的一份一致率报告；没有为 nil，最新一条解不开照抛。
    public static func latest(store: VitalsStore) async throws -> FeelAgreementReport? {
        guard let event = try await store.events(kind: eventKind).last else { return nil }
        return try CanonicalJSON.decode(FeelAgreementReport.self, from: event.detail)
    }
}
