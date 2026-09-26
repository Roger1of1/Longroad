import ActionEngine
import Experiment
import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import VitalsCore

extension InsightsService {

    // MARK: - 周报 v2（阶段 7 Task 24，裁定 R-P7-30）

    /// 第 `weekIndex` 周此刻有效的周报（这一周最后一条 `weeklyDigest` 事件）；没有或读不到为 nil。
    public func weeklyDigest(weekIndex: Int) async -> WeeklyDigest? {
        do {
            return try await Self.digests(store: store).last { $0.weekIndex == weekIndex }
        } catch {
            logger.error("读周报失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 组装第 `weekIndex` 周（周一…周日，`calendar` 的周界）的周报并落 `weeklyDigest` 事件（与这一周最后一条相同就不落，幂等）。
    /// 周任务（`WeeklyDigestJob`）在下一周的第一次结算成功后调它：那时周日 20:00 的推送已确认送达（触发中枢先跑检测器通知、后跑周任务），
    /// 这一周的实验周分析也刚跑完（作业按注册顺序）。
    ///
    /// - 推送选中的那条 = 这一周的 `notificationSent`（id `weekly.<周序号>`）的 (层, 指标, 方向)；它的幅度取候选窗里同一身份的发现。
    /// - 其余发现：同一候选窗、同一去重与收紧（`WeeklyDigestPolicy.rankedEligible`，条件按此刻读——与周日那一刻只差其间收到的反馈）。
    /// - 实验：这一周的周分析（截止 = 下一周的周一 00:00 的那一份）与生命周期状态（`DigestExperimentFacts`）。
    /// - 建议里的「试一试」：这一周的行为关联（`behaviorAssociations` 事件，周任务排在周报之前；Task 25）。
    /// 读库失败照抛（周任务不记本周，下次结算补跑）。
    @discardableResult
    public func assembleWeeklyDigest(weekIndex: Int, calendar: Calendar) async throws -> WeeklyDigest {
        guard let start = ExperimentAnalysisJob.weekStart(weekIndex, calendar: calendar),
              let next = ExperimentAnalysisJob.weekStart(weekIndex + 1, calendar: calendar) else {
            throw ExperimentAnalysisJob.WeekStartUnavailable(weekIndex: weekIndex)
        }
        let first = LocalDay(date: start, calendar: calendar)
        let days = first...first.adding(days: 6)
        let deliverAt = WeeklyDigestPolicy.nextDelivery(after: start, calendar: calendar)
        let series = try await seriesInputs(
            days: days.upperBound.adding(days: -(InsightsConstants.Digest.windowDays - 1))...days.upperBound
        )
        let sent = try await NotificationCoordinator.sentRecords(store: store)
        let pushedRecord = sent.last { $0.id == WeeklyDigestPolicy.id(weekIndex: weekIndex) && $0.kind == .weekly }
        let findings = try await rankedDigestFindings(sent: sent, deliverAt: deliverAt)
        let pushed = pushedRecord.flatMap { record in
            Self.pushedKey(record).flatMap { key in findings.ranked.first { $0.key == key } ?? findings.dated.last { $0.key == key } }
        }
        let inputs = WeeklyDigestInputs(
            weekIndex: weekIndex, days: days, series: series, pushed: pushed,
            otherFindings: findings.ranked.filter { $0.key != pushed?.key },
            weeklyAction: pushedRecord.flatMap(Self.weeklyAction), experiments: try await experimentFacts(cutoff: next),
            associations: try await Self.associationRuns(store: store).last { $0.weekIndex == weekIndex }?.associations ?? []
        )
        let digest = WeeklyDigestBuilder.build(inputs)
        let detail = try CanonicalJSON.encode(digest)
        let cycleID = try await store.latestSettlement()?.cycleID ?? ""
        try await store.appendEvent(cycleID: cycleID, kind: WeeklyDigest.eventKind, at: now(), sameCycleOnly: false) { existing in
            let latest = existing.last { (try? CanonicalJSON.decode(WeeklyDigest.self, from: $0.detail))?.weekIndex == weekIndex }
            return latest?.detail == detail ? nil : detail
        }
        return digest
    }

    /// 全部周报（解不开的跳过），按记录时刻升序。
    static func digests(store: VitalsStore) async throws -> [WeeklyDigest] {
        try await store.events(kind: WeeklyDigest.eventKind).compactMap { try? CanonicalJSON.decode(WeeklyDigest.self, from: $0.detail) }
    }

    /// 推送那条发现的身份；只推了周动作（没有特征）为 nil。
    static func pushedKey(_ record: NotificationRecord) -> String? {
        guard let raw = record.facts.featureKey, let feature = FeatureKey(rawValue: raw) else { return nil }
        return DigestFinding.key(layer: record.facts.layer.rawValue, feature: feature, worsening: record.facts.worsening ?? true)
    }

    /// 推送带的周动作 W（认不得措辞序号时记 −1：渲染时说「在周日的通知里」，不猜文字）。
    static func weeklyAction(_ record: NotificationRecord) -> SuggestionFact? {
        guard record.facts.actionID == ActionID.weeklyAerobic.rawValue else { return nil }
        return .weeklyAction(actionKey: ActionID.weeklyAerobic.rawValue, variant: record.facts.weeklyActionVariant ?? -1)
    }

    /// 周报候选窗里的发现：`ranked` = 过了推送全部过滤的、按选题全序排好并按身份去重；`dated` = 窗里全部（按记录时刻，推送那条找不到时兜底）。
    private func rankedDigestFindings(
        sent: [NotificationRecord], deliverAt: Date
    ) async throws -> (ranked: [DigestFinding], dated: [DigestFinding]) {
        let since = sent.filter { $0.kind == .weekly && $0.deliverAt < deliverAt }.map(\.deliverAt).max() ?? .distantPast
        let earliest = max(since, deliverAt.addingTimeInterval(-TimeInterval(AppCoreConstants.Weekly.candidateMaxAgeDays) * 86_400))
        let events = try await store.events(kind: EngineService.findingEventKind, from: earliest, to: deliverAt.addingTimeInterval(1))
        let dated = try await NotificationCoordinator.datedFindings(events, store: store).filter { $0.recordedAt <= deliverAt }
        let pairs = dated.compactMap { finding -> (candidate: DigestCandidate, finding: DigestFinding)? in
            guard let candidate = WeeklyDigestPolicy.candidates(findings: [finding]).first, let mapped = Self.digestFinding(finding.event) else {
                return nil
            }
            return (candidate, mapped)
        }
        let guards = await NotificationCoordinator.guards(
            store: store, defaults: preferences, crossSource: await sources.crossSource(), appInForeground: false
        )
        let ranked = WeeklyDigestPolicy.rankedEligible(
            candidates: pairs.map(\.candidate), delivered: sent, guards: guards, since: since, deliverAt: deliverAt
        )
        var seen: Set<String> = []
        let findings = ranked.compactMap { candidate in pairs.first { $0.candidate == candidate }?.finding }.filter { seen.insert($0.key).inserted }
        return (findings, pairs.map(\.finding))
    }

    /// `finding` 事件 → 周报的发现。
    static func digestFinding(_ event: EngineFindingEvent) -> DigestFinding? {
        switch event.layer {
        case .longTerm: event.longTerm.flatMap(DigestFinding.longTerm)
        case .behavior: event.behavior.flatMap(DigestFinding.behavior)
        }
    }

    /// 实验关闭、没有周分析时空（`DigestExperimentFacts`）。`cutoff` = 本周分析的截止（下一周的周一 00:00）：取截止不晚于它的最后一份。
    private func experimentFacts(cutoff: Date) async throws -> [ExperimentStatusFact] {
        let enabled = AppPreferences.load(from: preferences).experimentEnabled
        guard enabled else { return [] }
        let analysis = try await store.events(kind: AppCoreConstants.ExperimentData.analysisEventKind)
            .compactMap { try? ExperimentCodec.decode(ExperimentAnalysis.self, from: $0.detail) }
            .last { $0.asOf <= cutoff }
        return DigestExperimentFacts.facts(
            analysis: analysis, lifecycle: ExperimentLifecycleState.load(from: preferences), enabled: enabled, cutoff: cutoff
        )
    }
}
