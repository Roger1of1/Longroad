import Foundation
import FocusSession
import VitalsCore

/// 会话开始时的实验计划（规格 9.2；阶段 4 计划 Task 7「规则」）：纯函数，同一输入逐位同一计划。
///
/// - 第 i 对 = (读段：间隔因子的值, 走动：走动因子的值)。每个因子按模式取值：随机 → `ArmRandomizer` 抽（p = 0.5）；
///   固定赢家 → 高 / 低水平；回表 → 表节奏里该因子的分钟数。一次抽满 `pairsPerSession` 对，与「每个读段开始时抽」等价
///  （各段独立、p 固定、不看结局）。
/// - **The first stretch is not drawn** (`rhythm-2x2-v2`, 25 December 2026, D-UI-25): the focus button says how long it will be ("Focus 40
///   min") before it is pressed, so pair 0's reading has the day's own length, `ExperimentContext.fallbackRhythm`'s. While the interval factor
///   is drawn, that unit's level and p are nil, as for a factor back on the table: its treatment column is 0, and so is the next unit's
///   carry-over of it. The walk after it and every later stretch are drawn as they were in v1, the same draw for the same pair. A press
///   hands over the minutes the button showed (`ExperimentContext.firstReadingMinutes`): they hold even when the day's hill has been
///   settled since, whatever the factor's mode, and that stretch then has no level.
/// - 跳过（`skipReason(for:)` 非 nil）：整对都用 `explicitRhythm ?? userOverride ?? tableRhythm`，单元照出、带原因，p 与水平全为 nil。
/// - 单元 k 的起止取 `plannedSegments(kind:start:rhythms:)` 的第 k 个读段；W_k 取第 k − 1 对的走动，I_k 取第 k 对的读段；
///   carry = 上一单元的 (W, I)。段表超出预抽对数的部分复用最后一对的节奏，不是独立抽样：那些位置的 p 与水平记 nil。
/// - 提示决定（阶段 7 Task 8，裁定 R-P7-9）：读段 k 后面有发通知的走动段 k（段表里紧跟它、且在通知上限内）时，按
///   `SegmentPromptPolicy.decide` 在走动段 k 的开始抽一次（与臂独立的提示流）；自评关掉时 π 记 0（裁定 R-P7-B2）。跳过随机化的
///   会话照样有提示决定（提示与实验与否无关，分段自评也喂精神预报标签）；后面没有走动段的末段没有（裁定 R-P7-B1）。
public enum ExperimentPlanner {

    public static func plan(sessionID: UUID, start: Date, context: ExperimentContext) -> SessionPlan {
        let pairs = ExperimentConstants.pairsPerSession
        let skip = skipReason(for: context)
        guard context.kind == .reading else {
            return SessionPlan(rhythms: Array(repeating: context.fallbackRhythm, count: pairs), units: [], experimentTag: nil)
        }

        // 逐对逐因子的取值；跳过时整对用兜底节奏、不在实验里。
        let walks = (0..<pairs).map { pair in
            skip == nil
                ? assignment(.walkLength, pair: pair, sessionID: sessionID, context: context, tableMinutes: context.tableRhythm.walkingMinutes)
                : Assignment(high: nil, probability: nil, minutes: context.fallbackRhythm.walkingMinutes)
        }
        var intervals = (0..<pairs).map { pair in
            skip == nil
                ? assignment(.readingInterval, pair: pair, sessionID: sessionID, context: context, tableMinutes: context.tableRhythm.readingMinutes)
                : Assignment(high: nil, probability: nil, minutes: context.fallbackRhythm.readingMinutes)
        }
        if let said = context.firstReadingMinutes, said != intervals[0].minutes {
            intervals[0] = Assignment(high: nil, probability: nil, minutes: said)
        }
        let rhythms = (0..<pairs).map { Rhythm(readingMinutes: intervals[$0].minutes, walkingMinutes: walks[$0].minutes) }

        let segments = FocusSessionMachine.plannedSegments(kind: .reading, start: start, rhythms: rhythms)
        let readings = segments.filter { $0.kind == .reading }
        let walkSegments = segments.filter { $0.kind == .walking }
        let promptProbability = context.segmentPromptsEnabled ? ExperimentConstants.Prompt.probability : 0
        let labels = context.dayLabels.map(\.rawValue).sorted()
        var units: [ExperimentUnit] = []
        units.reserveCapacity(readings.count)
        for (k, segment) in readings.enumerated() {
            // 读段 k 属于第 k 对；它前面的走动段属于第 k − 1 对。超出预抽对数的位置复用最后一对的节奏、不在实验里。
            let own: Assignment? = k < pairs ? intervals[k] : nil
            let before: Assignment? = (k >= 1 && k - 1 < pairs) ? walks[k - 1] : nil
            let previous = units.last
            // 段表读走交替：走动段 k 紧跟读段 k，起点 = 读段 k 的计划终点（「起身走走」通知的时刻）。
            let prompt: PromptDecision? = k < walkSegments.count && k < ExperimentConstants.Prompt.maximumPromptedWalks
                ? SegmentPromptPolicy.decide(
                    sessionID: sessionID, readingIndex: k, walkStart: walkSegments[k].start, seed: context.seed, probability: promptProbability
                )
                : nil
            units.append(ExperimentUnit(
                sessionID: sessionID,
                readingIndex: k,
                plannedStart: segment.start,
                plannedEnd: segment.end,
                assignedReadingMinutes: rhythms[min(k, pairs - 1)].readingMinutes,
                walkBeforeMinutes: k == 0 ? nil : rhythms[min(k - 1, pairs - 1)].walkingMinutes,
                pWalk: before?.probability,
                pInterval: own?.probability,
                walkBeforeHigh: before?.high,
                intervalHigh: own?.high,
                carryWalkHigh: previous?.walkBeforeHigh,
                carryIntervalHigh: previous?.intervalHigh,
                skipReason: skip,
                statusTier: context.statusTier,
                cycleID: context.cycleID,
                labelsAtStart: labels,
                isRestDay: context.isRestDay,
                timezoneOffset: context.timezoneOffset,
                promptDecision: prompt
            ))
        }

        let randomized = skip == nil && ExperimentFactor.allCases.contains { context.mode(for: $0) == .randomized }
        return SessionPlan(rhythms: rhythms, units: units, experimentTag: randomized ? Experiment.protocolTag : nil)
    }

    /// 本场不随机化的原因；nil = 按因子模式规划。多条同时成立时取优先的一条：关闭 → 运动 → 急性候选 → 显式节奏 → 用户覆盖。
    /// 后两条的先后与节奏的取用顺序（显式 > 覆盖）一致：记下的是实际采用的那个节奏的来源。
    public static func skipReason(for context: ExperimentContext) -> SkipReason? {
        if !context.enabled { return .disabled }
        if context.kind == .exercise { return .exerciseSession }
        if context.acuteCandidateActive { return .acuteCandidate }
        if context.explicitRhythm != nil { return .explicitRhythm }
        if context.userOverride != nil { return .userOverride }
        return nil
    }

    // MARK: - 逐因子取值

    /// 一对里一个因子的取值：水平（不在实验里为 nil）、P(high)（记法见 `FactorMode.probability`）、分钟数。
    struct Assignment: Sendable, Equatable {
        let high: Bool?
        let probability: Double?
        let minutes: Int
    }

    private static func assignment(
        _ factor: ExperimentFactor, pair: Int, sessionID: UUID, context: ExperimentContext, tableMinutes: Int
    ) -> Assignment {
        let mode = context.mode(for: factor)
        switch mode {
        case .randomized where factor == .readingInterval && pair == 0:
            // The stretch the focus button names: the day's own length (the type's note).
            return Assignment(high: nil, probability: nil, minutes: tableMinutes)
        case .randomized:
            let p = ExperimentConstants.probability
            let high = ArmRandomizer.isHigh(seed: context.seed, sessionID: sessionID, pairIndex: pair, factor: factor, p: p)
            return Assignment(high: high, probability: mode.probability, minutes: factor.minutes(high: high))
        case .fixedHigh:
            return Assignment(high: true, probability: mode.probability, minutes: factor.minutes(high: true))
        case .fixedLow:
            return Assignment(high: false, probability: mode.probability, minutes: factor.minutes(high: false))
        case .tableDefault:
            return Assignment(high: nil, probability: mode.probability, minutes: tableMinutes)
        }
    }
}
