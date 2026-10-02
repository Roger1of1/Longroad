import Foundation

/// 日动作的选择（规格 8.1 禁忌、8.3 选择规则、8.5 文案、10.6 字幕行；阶段 4b 计划 Task 14 规则 A–D）。纯函数：
/// 同一输入逐位同一输出，历史与投放记录给入的顺序无关，不读时钟、不用随机数；每个周期恰好一条决定（含 E）。
///
/// 规则 A（按序）：
/// 1. 候选 = 今天成立的源映射到的动作，每条动作记使它成立的第一个源（`TriggerSource.allCases` 序）。冷启动未开放 → `coldStart`。
/// 2. 急性激活（R-A16）：只留 D；A、B、C → `acuteRestriction`。D 在这里只可能来自它自己的非急性来源（急性不映射动作，R-A4）。
/// 3. 冷却（规格 8.3；只数已投放）：t − 1、t − 2 都投放了同一动作 → `cooldownConsecutive`；[t − 13, t − 1] 内投放 ≥ 5 次 →
///    `cooldownWindow`。对 D 前者即 Javaloyes 的「连续完全休息日 ≤ 2」（R-A6）。
/// 4. 参数：B 的 X、C 的 M 取不到 → `parameterUnavailable`。
/// 5. 优先级 D > A > B > C（R-A2）：取第一个没被挡的，其余 → `lowerPriority`。
/// 6. 都没有 → E：好转日（R-A17）出巩固句，否则空行；急性激活日恒空行。
/// 7. 设备不一致（R-A15）：选择不变，只照抄标记。
///
/// 规则 B（措辞轮换）：variant = [t − 60, t − 1] 内该动作最近一次投放的 variant + 1（模措辞数），没有为 0；E 巩固句按
/// (E, 被巩固的动作) 分别轮换。规则 C（时窗）见 `ActionSubtitle`；规则 D（文案）见 `ActionCopy`——决定只带语言中立的一行
/// （`DailyActionDecision.line`），文字在显示时按语言渲染（阶段 5 copy-en）。
public enum ActionSelector {

    public static func decideDay(_ inputs: DayDecisionInputs) -> DailyActionDecision {
        let today = inputs.today
        let evaluation = TriggerEvaluator.evaluate(today: today, history: inputs.history, context: inputs.context)
        let ledger = issuedByDay(inputs.issued, before: today.dayIndex)

        var blocked: [BlockedCandidate] = []
        var chosen: (action: ActionID, source: TriggerSource, parameters: ActionParameters)?
        for action in ActionConstants.Priority.order {
            guard let source = evaluation.sources.first(where: { $0.action == action }) else { continue }
            if let reason = blockReason(action, source: source, evaluation: evaluation, inputs: inputs, ledger: ledger) {
                blocked.append(BlockedCandidate(action: action, source: source, reason: reason))
                continue
            }
            guard let parameters = parameters(for: action, inputs: inputs) else {
                blocked.append(BlockedCandidate(action: action, source: source, reason: .parameterUnavailable))
                continue
            }
            if chosen == nil {
                chosen = (action, source, parameters)
            } else {
                blocked.append(BlockedCandidate(action: action, source: source, reason: .lowerPriority))
            }
        }

        let action: ActionID
        let parameters: ActionParameters
        let consolidatedAfter: ActionID?
        let variant: Int
        if let chosen {
            action = chosen.action
            parameters = chosen.parameters
            consolidatedAfter = nil
            variant = nextVariant(action, consolidatedAfter: nil, ledger: ledger, today: today.dayIndex)
        } else if let target = consolidationTarget(inputs, evaluation: evaluation) {
            action = .hold
            parameters = .none
            consolidatedAfter = target
            variant = nextVariant(.hold, consolidatedAfter: target, ledger: ledger, today: today.dayIndex)
        } else {
            action = .hold
            parameters = .none
            consolidatedAfter = nil
            variant = 0
        }
        // 语言中立的一行（阶段 5 copy-en）：有一行才有时窗，与原先「有文案才有时窗」同一条件。
        let line = ActionCopy.line(action: action, parameters: parameters, variant: variant, consolidatedAfter: consolidatedAfter)
        let windows = ActionSubtitle.windows(action: action, line: line, decidedAt: inputs.decidedAt, calendar: inputs.calendar)

        return DailyActionDecision(
            cycleID: today.cycleID,
            dayIndex: today.dayIndex,
            decidedAt: inputs.decidedAt,
            action: action,
            chosenSource: chosen?.source,
            parameters: parameters,
            variant: variant,
            consolidatedAfter: consolidatedAfter,
            legacyText: nil,
            morning: windows.morning,
            evening: windows.evening,
            evaluation: evaluation,
            blocked: blocked,
            deviceInconsistent: inputs.deviceInconsistent,
            engineVersion: ActionEngine.version,
            libraryTag: ActionEngine.libraryTag,
            supersedesDecidedAt: nil, maskedBySystemState: nil
        )
    }

    // MARK: - 规则 A 第 1–4 步

    /// 候选 `action` 被挡的第一个原因（冷启动 → 急性 → 连续冷却 → 窗冷却）；没被挡为 nil。参数与优先级另判。
    private static func blockReason(
        _ action: ActionID, source: TriggerSource, evaluation: TriggerEvaluation, inputs: DayDecisionInputs,
        ledger: [Int: IssuedAction]
    ) -> BlockReason? {
        let context = inputs.context
        let open = ActionColdStart.isOpen(
            action, daysSinceFirstScored: context.daysSinceFirstScored, hrvNights: context.hrvNights,
            longTermActive: inputs.today.engine?.activeLayers.longTerm ?? false, source: source
        )
        if !open { return .coldStart }
        if evaluation.acuteActive && action != .easyDay { return .acuteRestriction }

        typealias C = ActionConstants.Cooldown
        let t = inputs.today.dayIndex
        if (1...C.maxConsecutiveDays).allSatisfy({ ledger[t - $0]?.action == action }) { return .cooldownConsecutive }
        let inWindow = ((t - C.windowDays + 1)..<t).filter { ledger[$0]?.action == action }.count
        if inWindow >= C.maxPerWindow { return .cooldownWindow }
        return nil
    }

    /// 选中时的参数；B 的 X、C 的 M 取不到为 nil（`parameterUnavailable`）。
    private static func parameters(for action: ActionID, inputs: DayDecisionInputs) -> ActionParameters? {
        let today = inputs.today
        switch action {
        case .walk:
            return ActionParameters(walkMinutes: ActionParameterCalculator.walkMinutes(
                today: today, history: inputs.history, ageYears: inputs.context.ageYears, scoredNights: inputs.context.scoredNights
            ))
        case .bedtime:
            return ActionParameterCalculator.bedtime(today: today, history: inputs.history)
                .map { ActionParameters(bedtimeMinuteOfDay: $0) }
        case .extraSleep:
            return today.lastNight.flatMap(ActionParameterCalculator.extraSleep).map { m in
                ActionParameters(
                    extraSleepMinutes: m,
                    extraSleepBedtimeMinuteOfDay: ActionParameterCalculator.extraSleepBedtime(today: today, history: inputs.history, minutes: m)
                )
            }
        case .easyDay, .hold, .weeklyAerobic:
            return ActionParameters.none
        }
    }

    // MARK: - 规则 A 第 6 步：E 巩固句（R-A17）

    /// 好转日时被巩固的动作：昨天（下标 t − 1）投放了 X ∈ {A, B, C, D}、X 已判采纳、今天 X 的来源全都判得出且不成立、今天非急性。
    /// 「不成立」不含「不可评估」：判不出今天的睡眠欠账，就说不了「昨晚睡够了」。
    private static func consolidationTarget(_ inputs: DayDecisionInputs, evaluation: TriggerEvaluation) -> ActionID? {
        guard !evaluation.acuteActive,
              let yesterday = inputs.yesterdayDecision,
              yesterday.dayIndex == inputs.today.dayIndex - 1,
              yesterday.isIssued,
              ActionCopy.consolidationCount(after: yesterday.action) > 0,
              inputs.yesterdayAdoption == .adopted else { return nil }
        let sources = TriggerSource.allCases.filter { $0.action == yesterday.action }
        let settled = sources.allSatisfy { !evaluation.sources.contains($0) && !evaluation.notEvaluable.contains($0) }
        return settled ? yesterday.action : nil
    }

    // MARK: - 规则 B：措辞轮换

    /// [t − 60, t − 1] 内同一 (动作, 被巩固的动作) 最近一次投放的 variant + 1，模措辞数；没有为 0。
    private static func nextVariant(
        _ action: ActionID, consolidatedAfter: ActionID?, ledger: [Int: IssuedAction], today t: Int
    ) -> Int {
        let count = consolidatedAfter.map(ActionCopy.consolidationCount) ?? ActionCopy.variantCount(action)
        guard count > 0 else { return 0 }
        for index in stride(from: t - 1, through: t - ActionConstants.Cooldown.variantLookbackDays, by: -1) {
            guard let record = ledger[index], record.action == action, record.consolidatedAfter == consolidatedAfter else { continue }
            return ((record.variant + 1) % count + count) % count
        }
        return 0
    }

    // MARK: - 投放记录

    /// 严格早于 `t` 的投放记录按 `dayIndex` 索引；同一下标取数组里最后一个。
    static func issuedByDay(_ issued: [IssuedAction], before t: Int) -> [Int: IssuedAction] {
        var ledger: [Int: IssuedAction] = [:]
        for record in issued where record.dayIndex < t {
            ledger[record.dayIndex] = record
        }
        return ledger
    }
}
