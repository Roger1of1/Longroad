import Foundation
import Ingestion
import ModelEngine

/// 周报的时刻与选题（规格 7.4「长期与行为事件不单独推送，合并为每周一条周报（固定星期日晚）…通知正文就是那一条发现」；
/// 阶段 4 Task 12 规则 B）。纯函数，时刻与日历由调用方给。
///
/// - **时刻**：下一个周日 20:00 当地（跨夏令时按当地钟点）；id = `"weekly.<WeekIndex>"`。
/// - **候选**：上次周报送达之后记录的 `finding` 事件——长期层（`exceedsMDC && exceedsMCID`）与行为层；发现所在周期
///   （`DigestCandidate.occurredAt`）早于送达时刻 4 周以上的作废——按周期判龄而不是按记录时刻（阶段 4 收口：首次回填的全量重放
///   此刻才记下 90 天历史里的发现，新用户第一个周日会推出 5–12 周前的发现）。
/// - **过滤**：层不在 readiness 里 → 丢；设备不一致 → 丢睡眠 RHR 长期发现（规格 4.4 / 12）；同 (层, 键, 方向) 56 天内送过 → 丢
///   （`EngineParameters.Reporting.findingDedupDays`）；收紧：长期 L → |Δ| ≥ (1 + 0.5 L) × MCID，行为 L → P ≥ [0.95, 0.975, 0.99][L]。
/// - **优先级**：长期恶化 > 长期好转 > 行为下降 > 周动作。同类按幅度比降序，并列按 `FeatureKey.allCases` 顺序（再并列按记录时刻）。只选一条。
/// - **四要素**：8 周累计；原因 = 同窗（候选窗内，不看去重与收紧）方向相符的步数 / TST 行为发现，没有则空；一件事 = 周动作文本，
///   连同它的动作码（`NotificationFacts.actionID`，阶段 4b Task 16）。
public enum WeeklyDigestPolicy {

    /// `after` 之后（严格）的第一个周日 20:00 当地。
    public static func nextDelivery(after: Date, calendar: Calendar) -> Date {
        let components = DateComponents(
            hour: AppCoreConstants.Weekly.deliveryHour, minute: 0, second: 0, weekday: AppCoreConstants.Weekly.deliveryWeekday
        )
        return calendar.nextDate(after: after, matching: components, matchingPolicy: .nextTime) ?? after
    }

    /// 周报的 id（也是系统本地通知的 identifier）。
    public static func id(weekIndex: Int) -> String {
        AppCoreConstants.Notification.weeklyIDPrefix + String(weekIndex)
    }

    /// `finding` 事件 → 候选。长期层要 MDC 与 MCID 两道门都过、键有 MCID、且不在 `longTermDigestExcludedKeys`（阶段 7 Task 18 的键白名单）；
    /// 行为层要键有实际意义阈。其余跳过。顺序同输入。
    /// 发生时刻取事件的 `cycleStart`，没有（这一版之前落的事件）退回记录时刻——调用方可先按周期号查库补上（`NotificationCoordinator`）。
    public static func candidates(findings: [(event: EngineFindingEvent, recordedAt: Date)]) -> [DigestCandidate] {
        findings.compactMap { finding in
            let occurredAt = finding.event.cycleStart ?? finding.recordedAt
            switch finding.event.layer {
            case .longTerm:
                guard let longTerm = finding.event.longTerm, longTerm.exceedsMDC, longTerm.exceedsMCID,
                      !AppCoreConstants.Weekly.longTermDigestExcludedKeys.contains(longTerm.key),
                      let mcid = EngineParameters.LongTerm.mcid[longTerm.key], mcid > 0 else { return nil }
                return DigestCandidate(
                    layer: .longTerm, featureKey: longTerm.key.rawValue, worsening: !longTerm.isImprovement,
                    magnitudeRatio: abs(longTerm.cumulativeChange) / mcid, probability: nil, recordedAt: finding.recordedAt,
                    occurredAt: occurredAt
                )
            case .behavior:
                guard let behavior = finding.event.behavior, let threshold = practicalThreshold(behavior.key), threshold > 0 else {
                    return nil
                }
                return DigestCandidate(
                    layer: .behavior, featureKey: behavior.key.rawValue, worsening: true,
                    magnitudeRatio: abs(behavior.cumulativeChange) / threshold, probability: behavior.probabilityDeclining,
                    recordedAt: finding.recordedAt, occurredAt: occurredAt
                )
            }
        }
    }

    /// 选这周的一条；没有发现也没有周动作时 nil（调用方取消本周 id）。
    /// - `delivered`：已送出的通知（去重只看周报）。
    /// - `since`：上次周报的送达时刻；从没送过传 `.distantPast`。
    /// 候选窗 = 记录时刻在 [since, deliverAt] 内、且发现所在周期距送达不超过 4 周（`occurredAt`，见类型注释「候选」）。
    public static func select(
        candidates: [DigestCandidate], delivered: [NotificationRecord], guards: NotificationGuards, since: Date,
        weeklyAction: WeeklyActionCandidate?, deliverAt: Date, weekIndex: Int
    ) -> NotificationRecord? {
        let inWindow = Self.window(candidates, since: since, deliverAt: deliverAt)
        let id = id(weekIndex: weekIndex)
        guard let chosen = rankedEligible(candidates: candidates, delivered: delivered, guards: guards, since: since, deliverAt: deliverAt)
            .first else {
            guard let weeklyAction else { return nil }
            // 只有周动作：不是检测器的发现，层记在行为层（规格 7.3「只供动作引擎与周通知」）。它的反馈改落 `actionFeedback`、
            // 不进检测器 PPV（阶段 4b Task 16，裁定 R-A18；`NotificationCoordinator.recordFeedback` 按 `actionID` 认）。
            return NotificationRecord(
                id: id, kind: .weekly, cycleID: nil, dayIndex: nil, deliverAt: deliverAt, channel: .push,
                facts: NotificationFacts(
                    layer: .behavior, featureKey: nil, worsening: nil, consecutiveNights: nil, windowWeeks: nil, cause: nil,
                    action: nil, actionID: weeklyAction.actionID, actionVariant: weeklyAction.variant
                )
            )
        }
        return NotificationRecord(
            id: id, kind: .weekly, cycleID: nil, dayIndex: nil, deliverAt: deliverAt, channel: .push,
            facts: NotificationFacts(
                layer: chosen.layer, featureKey: chosen.featureKey, worsening: chosen.worsening, consecutiveNights: nil,
                windowWeeks: AppCoreConstants.Weekly.windowWeeks, cause: covariate(for: chosen, in: inWindow),
                action: nil, actionID: weeklyAction?.actionID, actionVariant: weeklyAction?.variant
            )
        )
    }

    /// 候选窗里过了全部过滤的候选，按选题的全序排好（`select` 选的就是第一条）。阶段 7 Task 24：周报 v2 的第二句要推送那条之外「同窗、
    /// 去重同推送」的其余发现，与 `select` 共用这一处，不另写一份过滤与排序（选题结果逐位不变，R-P7-30）。
    public static func rankedEligible(
        candidates: [DigestCandidate], delivered: [NotificationRecord], guards: NotificationGuards, since: Date, deliverAt: Date
    ) -> [DigestCandidate] {
        let sentWeekly = delivered.filter { $0.kind == .weekly && $0.deliverAt < deliverAt }
        return window(candidates, since: since, deliverAt: deliverAt).filter { candidate in
            guards.readiness.contains(candidate.layer)
                && !(guards.deviceInconsistent && candidate.layer == .longTerm && candidate.featureKey == FeatureKey.sleepRHR.rawValue)
                && !isDuplicate(candidate, sentWeekly: sentWeekly, deliverAt: deliverAt)
                && passesTightening(candidate, guards: guards)
        }.sorted(by: precedes)
    }

    // MARK: - 私有

    private static let secondsPerDay: TimeInterval = 86_400

    /// 候选窗：记录时刻在 [since, deliverAt] 内、且发现所在周期距送达不超过 4 周。
    private static func window(_ candidates: [DigestCandidate], since: Date, deliverAt: Date) -> [DigestCandidate] {
        let maxAge = TimeInterval(AppCoreConstants.Weekly.candidateMaxAgeDays) * secondsPerDay
        return candidates.filter {
            $0.recordedAt >= since && $0.recordedAt <= deliverAt && deliverAt.timeIntervalSince($0.occurredAt) <= maxAge
        }
    }

    /// 行为层各通道的实际意义阈（规格 7.3、15）：步数 1,000 步/日；睡眠中点 SD 30 分钟（秒，`sleepOnsetShift` 是它的键，R-13-1）。
    private static func practicalThreshold(_ key: FeatureKey) -> Double? {
        switch key {
        case .steps: EngineParameters.Behavior.stepsPracticalThreshold
        case .sleepOnsetShift: EngineParameters.Behavior.sleepMidpointSDPracticalThreshold
        case .lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2, .vo2Max, .walkingSpeed, .standHours, .totalSleepTime,
             .walkingHeartRate, .heartRateRecovery: nil
        }
    }

    /// 同 (层, 键, 方向) 的周报在 56 天内送过。周报都在周日 20:00，两次之差是整周数 ± 夏令时的 1 小时，四舍五入成天再比。
    private static func isDuplicate(_ candidate: DigestCandidate, sentWeekly: [NotificationRecord], deliverAt: Date) -> Bool {
        sentWeekly.contains { record in
            record.facts.layer == candidate.layer
                && record.facts.featureKey == candidate.featureKey
                && record.facts.worsening == candidate.worsening
                && Int((deliverAt.timeIntervalSince(record.deliverAt) / secondsPerDay).rounded()) <= EngineParameters.Reporting.findingDedupDays
        }
    }

    private static func passesTightening(_ candidate: DigestCandidate, guards: NotificationGuards) -> Bool {
        let level = guards.level(candidate.layer)
        switch candidate.layer {
        case .longTerm:
            return candidate.magnitudeRatio >= 1 + AppCoreConstants.Notification.Tightening.longTermMCIDStep * Double(level)
        case .behavior:
            let floors = AppCoreConstants.Notification.Tightening.behaviorProbabilityByLevel
            return (candidate.probability ?? 0) >= floors[min(level, floors.count - 1)]
        case .acute:
            return false
        }
    }

    /// 类别：长期恶化 0、长期好转 1、行为 2（周动作在所有发现之后，见 `select`）。
    private static func category(_ candidate: DigestCandidate) -> Int {
        switch candidate.layer {
        case .longTerm: candidate.worsening ? 0 : 1
        case .behavior, .acute: 2
        }
    }

    private static func keyOrder(_ rawValue: String) -> Int {
        FeatureKey(rawValue: rawValue).flatMap { FeatureKey.allCases.firstIndex(of: $0) } ?? Int.max
    }

    /// 严格全序：类别 → 幅度比降序 → `FeatureKey` 顺序 → 记录时刻。
    private static func precedes(_ lhs: DigestCandidate, _ rhs: DigestCandidate) -> Bool {
        let (lc, rc) = (category(lhs), category(rhs))
        if lc != rc { return lc < rc }
        if lhs.magnitudeRatio != rhs.magnitudeRatio { return lhs.magnitudeRatio > rhs.magnitudeRatio }
        let (lk, rk) = (keyOrder(lhs.featureKey), keyOrder(rhs.featureKey))
        if lk != rk { return lk < rk }
        return lhs.recordedAt < rhs.recordedAt
    }

    /// 同窗里方向相符的步数 / TST 行为发现（不是选中的这一条自己），按 `FeatureKey` 顺序取第一个；没有则 nil。
    private static func covariate(for chosen: DigestCandidate, in window: [DigestCandidate]) -> CauseHint? {
        for key in AppCoreConstants.Weekly.covariateKeys.sorted(by: { keyOrder($0.rawValue) < keyOrder($1.rawValue) }) {
            let named = window.contains {
                $0.layer == .behavior && $0.featureKey == key.rawValue && $0.featureKey != chosen.featureKey
                    && $0.worsening == chosen.worsening
            }
            if named { return .covariate(key.rawValue) }
        }
        return nil
    }
}
