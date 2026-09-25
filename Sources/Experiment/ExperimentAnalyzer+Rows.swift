import Foundation
import VitalsCore

extension ExperimentAnalyzer {

    /// 分析的单元排序：(plannedStart, sessionID, readingIndex)（阶段 4 计划 Global Constraints「确定性」）。
    static func precedes(_ a: ExperimentUnit, _ b: ExperimentUnit) -> Bool {
        if a.plannedStart != b.plannedStart { return a.plannedStart < b.plannedStart }
        let sessionA = a.sessionID.uuidString
        let sessionB = b.sessionID.uuidString
        if sessionA != sessionB { return sessionA < sessionB }
        return a.readingIndex < b.readingIndex
    }

    /// 排序后逐单元算好与结局无关的事实（全部单元，含不合格的——carry 要查上一单元，不论它是否合格）。
    static func prepare(_ inputs: AnalysisInputs) -> [PreparedUnit] {
        let sorted = inputs.units.sorted(by: precedes)
        var byID: [String: ExperimentUnit] = [:]
        for unit in sorted {
            byID[unit.unitID] = unit
        }
        return sorted.map { unit in
            let cycle = inputs.cycleID(of: unit)
            let labels = inputs.dayLabels[cycle] ?? []
            let verdict = UnitEligibility.evaluate(
                unit: unit, dayLabels: labels, acuteCandidateActive: inputs.acuteCandidateCycles.contains(cycle)
            )
            let previous = unit.readingIndex > 0 ? byID["\(unit.sessionID.uuidString)#\(unit.readingIndex - 1)"] : nil
            var moderators: Set<AnalysisModerator> = []
            if labels.contains(.weekend) { moderators.insert(.weekend) }
            if labels.contains(.training) { moderators.insert(.training) }
            if labels.contains(.late) { moderators.insert(.late) }
            if unit.statusTier == .care || unit.statusTier == .recover { moderators.insert(.lowTier) }
            // journal 的饮酒一问：答「是」取 1、答「否」取 0；导入过 journal 但这个周期没有答案（占位日、导入时段之外）不可知——
            // 不当成「没喝」，alcohol 调节项的拟合不用它（`AnalysisInputs.alcoholAnswers`）。
            var unknownModerators: Set<AnalysisModerator> = []
            if let answers = inputs.alcoholAnswers {
                switch answers[cycle] {
                case true?: moderators.insert(.alcohol)
                case false?: break
                case nil: unknownModerators.insert(.alcohol)
                }
            }
            return PreparedUnit(
                unit: unit,
                cycleID: cycle,
                eligible: verdict.eligible,
                eligibleExceptDuration: verdict.reasons.allSatisfy { $0 == UnitEligibility.Reason.tooShort },
                dayIndex: inputs.unitDayIndex[unit.unitID],
                walk: unit.readingIndex == 0 ? 0 : centered(level: unit.walkBeforeHigh, p: unit.pWalk),
                interval: centered(level: unit.intervalHigh, p: unit.pInterval),
                // carry = 上一单元的处理列值：本单元记下的上一单元水平，减上一单元自己的 p（p 为 nil / 0 / 1 时为 0）。
                carryWalk: previous.map { centered(level: unit.carryWalkHigh, p: $0.pWalk) } ?? 0,
                carryInterval: previous.map { centered(level: unit.carryIntervalHigh, p: $0.pInterval) } ?? 0,
                tier: ExperimentConstants.Analysis.tierCode(unit.statusTier),
                restDay: unit.isRestDay == true ? 1 : 0,
                moderators: moderators,
                unknownModerators: unknownModerators
            )
        }
    }

    /// 中心化处理值 A − p：只在 p ∈ (0, 1)（随机化）且水平已知时非 0；p 为 nil、0、1（不在实验里或已固定赢家）取 0。
    static func centered(level: Bool?, p: Double?) -> Double {
        guard let level, let p, p > 0, p < 1 else { return 0 }
        return (level ? 1 : 0) - p
    }

    /// 单元的结局值：自评 1–5；心率抬升只收覆盖 ≥ 60%（规格 10.5 同一门槛）。远端不是单元级（`distalRows`）。
    ///
    /// 主结局自评只收主分析集（阶段 7 Task 8，`analysis-v2`，裁定 R-P7-9）：被提示（抽中且会话在走动段开始时仍在进行）且那一击是
    /// 来源 `.segmentPrompt` 的窗内应答（`ExperimentUnit.answeredPrompt`）；合格判定照旧在建行时做。会话结束的自评、窗外的分段自评、
    /// 没有提示决定的旧单元只进敏感性分析（`.ratingSensitivity`，即 `analysis-v1` 的口径：任何自评）。
    static func outcomeValue(_ unit: ExperimentUnit, _ kind: OutcomeKind) -> Double? {
        let value: Double?
        switch kind {
        case .rating:
            value = unit.answeredPrompt ? unit.rating.map(Double.init) : nil
        case .ratingSensitivity:
            value = unit.rating.map(Double.init)
        case .heartRate:
            guard let coverage = unit.hrCoverage, coverage >= ExperimentConstants.minimumHRCoverage else { return nil }
            value = unit.hrElevationBPM
        case .distalHRV:
            value = nil
        }
        guard let value, value.isFinite else { return nil }
        return value
    }

    /// 单元级回归行：合格、有日序号、有该结局的单元，按分析排序。ȳprev 在这里按日算好（行序累加每日的和，日升序累加「此前全部」）。
    static func unitRows(_ prepared: [PreparedUnit], outcome kind: OutcomeKind) -> [AnalysisRow] {
        var picked: [(fact: PreparedUnit, day: Int, outcome: Double)] = []
        for fact in prepared where fact.eligible {
            guard let day = fact.dayIndex, let outcome = outcomeValue(fact.unit, kind) else { continue }
            picked.append((fact, day, outcome))
        }

        // 每日的和与个数（行序累加）。
        var slotOfDay: [Int: Int] = [:]
        var days: [Int] = []
        var sums: [Double] = []
        var counts: [Int] = []
        for item in picked {
            if let slot = slotOfDay[item.day] {
                sums[slot] += item.outcome
                counts[slot] += 1
            } else {
                slotOfDay[item.day] = days.count
                days.append(item.day)
                sums.append(item.outcome)
                counts.append(1)
            }
        }
        // ȳprev(d) = 前一个有结局的日的均值 − 日 d 之前全部结局的均值；最早一日为 0。
        var previousOutcome: [Int: Double] = [:]
        var cumulativeSum: Double = 0
        var cumulativeCount = 0
        var lastSlot: Int?
        for slot in days.indices.sorted(by: { days[$0] < days[$1] }) {
            if let last = lastSlot {
                previousOutcome[days[slot]] = sums[last] / Double(counts[last]) - cumulativeSum / Double(cumulativeCount)
            } else {
                previousOutcome[days[slot]] = 0
            }
            cumulativeSum += sums[slot]
            cumulativeCount += counts[slot]
            lastSlot = slot
        }

        return picked.map { item in
            AnalysisRow(
                dayIndex: item.day,
                outcome: item.outcome,
                walk: item.fact.walk,
                interval: item.fact.interval,
                isFirst: item.fact.unit.readingIndex == 0 ? 1 : 0,
                carryWalk: item.fact.carryWalk,
                carryInterval: item.fact.carryInterval,
                previousOutcome: previousOutcome[item.day] ?? 0,
                tier: item.fact.tier,
                restDay: item.fact.restDay,
                moderators: item.fact.moderators,
                unknownModerators: item.fact.unknownModerators,
                latestStart: item.fact.unit.plannedStart
            )
        }
    }

    /// 远端日级回归行（规格 9.2「当夜 d_t」）：按分析周期（`AnalysisInputs.cycleID(of:)`）把合格单元分组（组序 = 组内首个单元的分析顺序），暴露 = 组内处理列的均值
    ///（不在实验里的单元记 0），结局 = 其后一个周期的 d（没有则该日不进）；当晨 d 缺失取 0；坡度与休息日取组内首个单元；
    /// 日序号取组内最小值。
    static func distalRows(_ prepared: [PreparedUnit], inputs: AnalysisInputs) -> [AnalysisRow] {
        var order: [String] = []
        var groups: [String: [PreparedUnit]] = [:]
        for fact in prepared where fact.eligible && fact.dayIndex != nil {
            let cycle = fact.cycleID
            if groups[cycle] == nil { order.append(cycle) }
            groups[cycle, default: []].append(fact)
        }
        return order.compactMap { cycle in
            guard let members = groups[cycle], let first = members.first, let day = members.compactMap(\.dayIndex).min(),
                  let outcome = inputs.nextCycleDeviation[cycle], outcome.isFinite else { return nil }
            let count = Double(members.count)
            let morning = inputs.morningDeviation[cycle].flatMap { $0.isFinite ? $0 : nil } ?? 0
            return AnalysisRow(
                dayIndex: day,
                outcome: outcome,
                walk: members.reduce(0) { $0 + $1.walk } / count,
                interval: members.reduce(0) { $0 + $1.interval } / count,
                tier: first.tier,
                restDay: first.restDay,
                morningDeviation: morning,
                latestStart: members.map(\.unit.plannedStart).max() ?? .distantPast
            )
        }
    }
}
