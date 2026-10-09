import ActionEngine
import Foundation
import Ingestion
import ModelEngine
import Storage
import VitalsCore

/// 周报口（阶段 4b Task 16 规则 E；规格 8.2 W、8.3「周动作每周最多一条」）：`NotificationCoordinator` 每次重算周报时调
/// `weeklyCandidate(deliverAt:weekIndex:)`，把 W 交给 `WeeklyDigestPolicy.select` 当「一件事」。
///
/// 输入：(deliverAt − 28 d, deliverAt] 内（按发现所在周期的开始时刻）长期层 VO2 max / 步速的恶化发现（`finding` 事件）、
/// 近 60 天的 VO2 max 样本里最后一个合格的（`AgeInputsBuilder.qualifiedVO2Samples`）、最新结算那一行的急性状态（R-A16，与日选择
/// 同一判定）与长期层是否启用、按送达时刻算的首个打分日起天数、已送出周报里带 W 的那些（周冷却与措辞轮换；措辞序号按文案对回模板）。
/// 决定按周序号缓存在 App Group（`"action.weeklyCache"`）：HealthKit 读失败（或读库失败）时回退**本周**的缓存，周报内容不因一次锁屏
/// 读失败而翻动；换了周不用上周的缓存（没有就是这周没有 W）。
extension ActionService {

    /// 本周的 W 候选；不给 W 为 nil。串行在结算后的队列里（与 `afterSettlement` 不交错）；排队加计算最多等
    /// `AppCoreConstants.Action.stepTimeout`，超时回退本周缓存——前面的 `afterSettlement` 挂住时，周报（与检测器通知的串行队列）不跟着挂住。
    public func weeklyCandidate(deliverAt: Date, weekIndex: Int) async -> WeeklyActionCandidate? {
        let computed = await withTimeout(seconds: AppCoreConstants.Action.stepTimeout) {
            await self.serially { await self.computeWeeklyCandidate(deliverAt: deliverAt, weekIndex: weekIndex) }
        }
        guard let computed else {
            logger.notice("周动作：超过 \(AppCoreConstants.Action.stepTimeout, privacy: .public) 秒，回退本周缓存")
            return cachedCandidate(weekIndex: weekIndex)
        }
        return computed
    }

    private func computeWeeklyCandidate(deliverAt: Date, weekIndex: Int) async -> WeeklyActionCandidate? {
        let samples: [(date: Date, value: Double)]
        do {
            samples = try await sources.vo2MaxSamples(
                deliverAt.addingTimeInterval(-TimeInterval(AppCoreConstants.Action.vo2LookbackDays) * 86_400), deliverAt
            )
        } catch {
            logger.notice("周动作：VO2 max 读不到，回退本周缓存：\(String(describing: error), privacy: .public)")
            return cachedCandidate(weekIndex: weekIndex)
        }
        do {
            let inputs = try await weeklyInputs(
                deliverAt: deliverAt, weekIndex: weekIndex,
                lastQualifiedVO2At: AgeInputsBuilder.qualifiedVO2Samples(samples, now: deliverAt).last?.date
            )
            let issued = try await issuedWeeklyActions(before: weekIndex)
            let decision = WeeklyActionSelector.decide(inputs, issued: issued)
            defaults.set(try CanonicalJSON.encode(decision), forKey: AppCoreConstants.Action.weeklyCacheDefaultsKey)
            return Self.candidate(decision)
        } catch {
            logger.error("周动作：读库失败，回退本周缓存：\(String(describing: error), privacy: .public)")
            return cachedCandidate(weekIndex: weekIndex)
        }
    }

    /// 周选择的输入（见类型注释）。
    private func weeklyInputs(deliverAt: Date, weekIndex: Int, lastQualifiedVO2At: Date?) async throws -> WeeklyActionInputs {
        let lookback = TimeInterval(ActionConstants.Weekly.aerobicDeclineLookbackDays) * 86_400
        // 急性激活看最新一行的 [t − 6, t]：从此刻（送达之前）往回两周足够，再留一周给最新结算落后的日子。
        let history = try await loadHistory(
            since: min(now(), deliverAt).addingTimeInterval(-TimeInterval(ActionConstants.Triggers.acuteRedLookbackDays + 7) * 86_400)
        )
        let latest = history.days.last
        let acute = latest.map { TriggerEvaluator.isAcuteActive(today: $0, history: history.days, revised: history.revisedTransientDays) }
            ?? false
        let first = history.firstScoredDayIndex
        var daysSinceFirstScored = 0
        if let latest, let first, let start = history.cycleStart(latest.cycleID) {
            let ahead = Int((deliverAt.timeIntervalSince(start) / 86_400).rounded(.down))
            daysSinceFirstScored = max(0, latest.dayIndex + max(0, ahead) - first)
        }
        let longTermActive = history.engineRuns.last?.activeLayers.longTerm ?? false

        // (deliverAt − 28 d, deliverAt] 内（按发现所在周期）的有氧恶化；记录时刻不早于发现所在周期，所以从窗口起点起读。
        let windowStart = deliverAt.addingTimeInterval(-lookback)
        var declined = Set<FeatureKey>()
        // 同一条发现被细化过时只看最后一版（R-P5-C6）：细化成「改善」的不再算恶化。
        let events = try await store.events(kind: EngineService.findingEventKind, from: windowStart, to: .distantFuture)
        for latest in LatestFindings.reduce(events, decoder: Self.engineRunDecoder) {
            let finding = latest.event
            guard finding.layer == .longTerm, let longTerm = finding.longTerm, !longTerm.isImprovement,
                  ActionConstants.Triggers.aerobicDeclineKeys.contains(longTerm.key),
                  // 阶段 7 Task 27：心肺通道只在进了周报之后才是 W 的来源（与周报同一个排除集）。
                  !AppCoreConstants.Weekly.longTermDigestExcludedKeys.contains(longTerm.key) else { continue }
            let occurredAt = finding.cycleStart ?? latest.recordedAt
            if occurredAt > windowStart && occurredAt <= deliverAt { declined.insert(longTerm.key) }
        }
        return WeeklyActionInputs(
            weekIndex: weekIndex, deliverAt: deliverAt, daysSinceFirstScored: daysSinceFirstScored, longTermActive: longTermActive,
            aerobicDeclines: FeatureKey.allCases.filter(declined.contains), lastQualifiedVO2At: lastQualifiedVO2At, acuteActive: acute
        )
    }

    /// 本周之前已送出的 W（周冷却与轮换只数这些，R-A12）。措辞序号取记录的 `actionVariant`；这一版之前的记录只记了文字，按文字对回
    /// W 的模板（中英文都试，`NotificationFacts.weeklyActionVariant`，裁定 R-P5-A5 取代 R-A21）；对不上（模板改过）按 0。
    private func issuedWeeklyActions(before weekIndex: Int) async throws -> [IssuedWeeklyAction] {
        try await NotificationCoordinator.sentRecords(store: store)
            .filter(Self.carriesWeeklyAction)
            .map { record in
                IssuedWeeklyAction(weekIndex: self.weekIndex(of: record), variant: record.facts.weeklyActionVariant ?? 0)
            }
            .filter { $0.weekIndex < weekIndex }
    }

    /// 本周的缓存（周序号对得上才用）→ 候选。
    private func cachedCandidate(weekIndex: Int) -> WeeklyActionCandidate? {
        guard let data = defaults.data(forKey: AppCoreConstants.Action.weeklyCacheDefaultsKey),
              let cached = try? CanonicalJSON.decode(WeeklyActionDecision.self, from: data),
              cached.weekIndex == weekIndex else { return nil }
        return Self.candidate(cached)
    }

    /// 周决定 → 周报候选（`actionID` = "W"，带措辞序号）；不给 W 为 nil。
    static func candidate(_ decision: WeeklyActionDecision) -> WeeklyActionCandidate? {
        guard let action = decision.action else { return nil }
        return WeeklyActionCandidate(actionID: action.rawValue, variant: decision.variant)
    }
}
