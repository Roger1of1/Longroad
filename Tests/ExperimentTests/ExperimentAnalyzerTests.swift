import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

@Suite("实验分析（规格 9.3；阶段 4 计划 Task 9）")
struct ExperimentAnalyzerTests {
    static let asOf = ExperimentFixture.at(60 * 24 * 400)

    /// 给模拟里每个有自评的单元补一个确定性的心率结局（覆盖 1），让一份输入同时有三个结局。
    static func withHeartRate(_ simulation: ExperimentSimulator.Simulation) -> ExperimentSimulator.Simulation {
        var copy = simulation
        copy.units = simulation.units.map { unit in
            var unit = unit
            if let rating = unit.rating {
                unit.hrElevationBPM = 1.7 * Double(rating) + (unit.readingIndex % 2 == 0 ? 0.4 : -0.3)
                unit.hrCoverage = 1
            }
            return unit
        }
        return copy
    }

    static func analyze(_ simulation: ExperimentSimulator.Simulation, alcoholAnswers: [String: Bool]? = nil) -> ExperimentAnalysis {
        ExperimentAnalyzer.analyze(simulation.inputs(alcoholAnswers: alcoholAnswers), asOf: asOf)
    }

    /// journal 饮酒答案：`cycles` 里每个周期都答了，`yes` 里的答「是」、其余答「否」。
    static func answers(yes: Set<String>, over cycles: some Sequence<String>) -> [String: Bool] {
        Dictionary(uniqueKeysWithValues: cycles.map { ($0, yes.contains($0)) })
    }

    static func estimate(n: Int = 80, lower: Double, upper: Double) -> FactorEstimate {
        FactorEstimate(
            factor: .walkLength, n: n, estimate: (lower + upper) / 2, standardError: 0.1,
            csLower: lower, csUpper: upper, fixedNLower: lower, fixedNUpper: upper
        )
    }

    // MARK: - 三态

    @Test("三态：n < 60 恒为 observing")
    func observingBelowThreshold() throws {
        // 纯函数：置信序列已排除 0，但 n = 59 < 60。
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(n: 59, lower: 0.5, upper: 1.5), n: 59, days: 200) == .observing(n: 59, needed: 60))
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(n: 12, lower: -1.5, upper: -0.5), n: 12, days: 200) == .observing(n: 12, needed: 60))
        #expect(ExperimentAnalyzer.state(estimate: nil, n: 0, days: 0) == .observing(n: 0, needed: 60))

        // 端到端：巨大效应、不到 60 个单元。
        var config = ExperimentSimulator.Configuration(seed: 0x0B5E)
        config.walkEffect = 2.5
        config.intervalEffect = 2.5
        let simulation = ExperimentSimulator.run(config, outcomeUnits: 50)
        let rating = try #require(Self.analyze(simulation).rating)
        let interval = try #require(rating.main[.readingInterval])
        #expect(interval.n < 60)
        #expect(interval.csLower > 0)                                  // 置信序列其实已排除 0
        for factor in ExperimentFactor.allCases {
            let n = rating.main[factor]?.n ?? 0
            #expect(rating.states[factor] == .observing(n: n, needed: 60))
        }
    }

    @Test("三态与方向：回归里有单元的日 < 56 时不下结论（簇太少时滞后 7 天的 Newey–West 不可信）")
    func observingWithTooFewDays() throws {
        let clear = Self.estimate(n: 200, lower: 0.5, upper: 1.5)
        #expect(ExperimentAnalyzer.state(estimate: clear, n: 200, days: 55) == .observing(n: 200, needed: 60, reason: .notEnoughDays))
        #expect(ExperimentAnalyzer.state(estimate: clear, n: 200, days: 56) == .helps)
        #expect(ExperimentAnalyzer.direction(estimate: clear, n: 200, days: 55) == .unclear)
        #expect(ExperimentAnalyzer.direction(estimate: clear, n: 200, days: 56) == .higher)
        #expect(ExperimentAnalyzer.direction(estimate: clear, n: 59, days: 100) == .unclear)

        // 端到端：每天一场、每场 4 段，40 天就有约 160 个单元（n 远超 60），效应巨大，但只有 40 个日：自评还在观察、心率方向不明。
        var config = ExperimentSimulator.Configuration(seed: 0xFE3D)
        config.walkEffect = 2
        config.intervalEffect = 2
        config.sessionProbability = 1
        config.readingsPerSession = 4...4
        let simulation = Self.withHeartRate(ExperimentSimulator.run(config, days: 40))
        let analysis = Self.analyze(simulation)
        let rating = try #require(analysis.rating)
        let interval = try #require(rating.main[.readingInterval])
        #expect(interval.n >= 100 && interval.csLower > 0)
        #expect(rating.states[.readingInterval] == .observing(n: interval.n, needed: 60, reason: .notEnoughDays))
        #expect(try #require(analysis.heartRate).directions[.readingInterval] == .unclear)
        // 同一配置跑满 60 天：簇够了，照常下结论。
        let longer = Self.analyze(Self.withHeartRate(ExperimentSimulator.run(config, days: 60)))
        #expect(try #require(longer.rating).states[.readingInterval] == .helps)
        #expect(try #require(longer.heartRate).directions[.readingInterval] == .higher)
    }

    @Test("三态：下界 > 0 → helps；上界 < 0 → noDifferenceOrHarm")
    func threeStates() throws {
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(lower: 0.01, upper: 0.9), n: 80, days: 70) == .helps)
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(lower: -0.9, upper: -0.01), n: 80, days: 70) == .noDifferenceOrHarm)
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(lower: 0, upper: 0.9), n: 80, days: 70) == .observing(n: 80, needed: 60))
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(lower: -0.9, upper: 0), n: 80, days: 70) == .observing(n: 80, needed: 60))
        // 阶段 7 Task 9：整个落在 ±0.5 内是「大概没差别」（见 EquivalenceStateTests）；跨 0 且伸出 ±0.5 仍是还在观察。
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(lower: -0.2, upper: 0.3), n: 80, days: 70) == .probablyNoDifference)
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(lower: -0.2, upper: 0.6), n: 80, days: 70) == .observing(n: 80, needed: 60))
        #expect(ExperimentAnalyzer.state(estimate: nil, n: 80, days: 70) == .observing(n: 80, needed: 60))
        #expect(ExperimentAnalyzer.state(estimate: Self.estimate(n: 60, lower: 0.2, upper: 0.9), n: 60, days: 70) == .helps)

        // 端到端：走动 +1.2、间隔 −1.2（潜变量上），约 400 个单元。
        var config = ExperimentSimulator.Configuration(seed: 0x57A7E)
        config.walkEffect = 1.2
        config.intervalEffect = -1.2
        let rating = try #require(Self.analyze(ExperimentSimulator.run(config, outcomeUnits: 400)).rating)
        #expect(rating.states[.walkLength] == .helps)
        #expect(rating.states[.readingInterval] == .noDifferenceOrHarm)
        #expect(try #require(rating.main[.walkLength]).csLower > 0)
        #expect(try #require(rating.main[.readingInterval]).csUpper < 0)
    }

    // MARK: - 处理列

    @Test("固定因子（p = 1）的单元对该因子系数无贡献")
    func fixedFactorContributesNothing() throws {
        var config = ExperimentSimulator.Configuration(seed: 0xF1C5)
        config.walkEffect = 0.4
        config.alternateFactorModes = [.walkLength: .fixedHigh]         // 奇数场会话走动固定为 10 分钟
        let simulation = ExperimentSimulator.run(config, outcomeUnits: 240)
        let fixedUnits = simulation.units.filter { $0.pWalk == 1 }
        #expect(!fixedUnits.isEmpty)
        #expect(fixedUnits.allSatisfy { $0.walkBeforeHigh == true })

        let analysis = Self.analyze(simulation)
        let rating = try #require(analysis.rating)
        let randomizedRated = simulation.units.filter {
            $0.pWalk == 0.5 && $0.readingIndex >= 1 && $0.answeredPrompt && ($0.effectiveMinutes ?? 0) >= 10
        }
        #expect(try #require(rating.main[.walkLength]).n == randomizedRated.count)

        // p = 1 的单元改记为「不在实验里」（p、水平 nil）：分析逐位相同——固定单元的走动列与 carry 列本来就是 0。
        var stripped = simulation
        stripped.units = simulation.units.map { $0.pWalk == 1 ? AnalysisFixture.replacingWalk($0, pWalk: nil, walkBeforeHigh: nil) : $0 }
        #expect(Self.analyze(stripped) == analysis)
        // 建行时它们的走动列为 0。
        let rows = ExperimentAnalyzer.unitRows(ExperimentAnalyzer.prepare(simulation.inputs()), outcome: .rating)
        let prepared = ExperimentAnalyzer.prepare(simulation.inputs()).filter { $0.unit.pWalk == 1 }
        #expect(prepared.allSatisfy { $0.walk == 0 })
        #expect(rows.count == rating.n)
    }

    @Test("第一读段：isFirst = 1 且走动列为 0（单元里即便误写了走动的 p 与水平）")
    func firstReadingRow() throws {
        let built = AnalysisFixture.build([
            AnalysisFixture.row(0, 1, 0, nil, nil, 0.5, 1, .steady, false, 3, nil, nil),
            AnalysisFixture.row(0, 1, 1, 0.5, 1, 0.5, 0, .steady, false, 4, nil, nil),
        ])
        // 第一段误写成「走动随机、高水平」：分析仍按 k = 0 处理。
        var units = built.units
        units[0] = AnalysisFixture.replacingWalk(units[0], pWalk: 0.5, walkBeforeHigh: true)
        let inputs = AnalysisInputs(
            units: units, dayLabels: [:], acuteCandidateCycles: [], nextCycleDeviation: [:], morningDeviation: [:],
            alcoholAnswers: nil, unitDayIndex: built.dayIndex
        )
        let rows = ExperimentAnalyzer.unitRows(ExperimentAnalyzer.prepare(inputs), outcome: .rating)
        #expect(rows.count == 2)
        #expect(rows[0].isFirst == 1 && rows[0].walk == 0 && rows[0].interval == 0.5)
        #expect(rows[1].isFirst == 0 && rows[1].walk == 0.5 && rows[1].interval == -0.5)
        // 第二段的 carry = 第一段的处理列值：间隔 +0.5；走动 0（k = 0 没有走动）。
        #expect(rows[1].carryInterval == 0.5 && rows[1].carryWalk == 0)
    }

    @Test("ȳprev 只用严格更早的日")
    func previousOutcomeUsesStrictlyEarlierDays() throws {
        // 日 0：2、4（均值 3）；日 1：5、3（均值 4）；日 2：无自评；日 3：1、5。
        let rows: [AnalysisFixture.Row] = [
            AnalysisFixture.row(0, 1, 0, nil, nil, 0.5, 1, .steady, false, 2, nil, nil),
            AnalysisFixture.row(0, 1, 1, 0.5, 0, 0.5, 0, .steady, false, 4, nil, nil),
            AnalysisFixture.row(1, 2, 0, nil, nil, 0.5, 0, .steady, false, 5, nil, nil),
            AnalysisFixture.row(1, 2, 1, 0.5, 1, 0.5, 1, .steady, false, 3, nil, nil),
            AnalysisFixture.row(2, 3, 0, nil, nil, 0.5, 1, .steady, false, nil, nil, nil),
            AnalysisFixture.row(3, 4, 0, nil, nil, 0.5, 0, .steady, false, 1, nil, nil),
            AnalysisFixture.row(3, 4, 1, 0.5, 1, 0.5, 1, .steady, false, 5, nil, nil),
        ]
        func previous(_ table: [AnalysisFixture.Row]) -> [Double] {
            let built = AnalysisFixture.build(table)
            return ExperimentAnalyzer.unitRows(ExperimentAnalyzer.prepare(built.inputs()), outcome: .rating).map(\.previousOutcome)
        }
        // 日 0：没有更早的日 → 0；日 1：前一日均值 3 − 此前全部均值 3 = 0；日 3：前一个有结局的日是日 1（日 2 无结局），4 − 3.5。
        #expect(previous(rows) == [0, 0, 0, 0, 0.5, 0.5])
        // 改当日与更晚的结局不影响任何一行的 ȳprev（它是处理前变量）。
        var later = rows
        later[6].rating = 1
        later[5].rating = 5
        #expect(previous(later) == [0, 0, 0, 0, 0.5, 0.5])
        var sameDay = rows
        sameDay[3].rating = 1                      // 日 1 变成 5、1（均值 3）→ 只影响日 3
        #expect(previous(sameDay) == [0, 0, 0, 0, 0, 0])
    }

    @Test("不合格单元（EXOGENOUS 日、急性候选日、兜底截断）不进分析")
    func ineligibleUnitsExcluded() throws {
        var config = ExperimentSimulator.Configuration(seed: 0xE11)
        config.walkEffect = 0.5
        config.sessionProbability = 0.6                                   // 多留空日给插入的不合格会话
        let base = Self.withHeartRate(ExperimentSimulator.run(config, outcomeUnits: 180))
        let occupied = Set(base.dayIndex.values)
        let freeDays = (0..<base.days).filter { !occupied.contains($0) }
        #expect(freeDays.count >= 2)

        // 三场极端结局的会话：一场在 EXOGENOUS 日、一场在急性候选日（都在原本的空日），一场兜底截断（在已有会话的日）。
        var extended = base
        var acute: Set<String> = []
        let placements: [(day: Int, kind: AnalysisFixture.Exclusion)] = [
            (freeDays[0], .exogenous), (freeDays[1], .acute), (occupied.sorted()[3], .truncated),
        ]
        for (index, placement) in placements.enumerated() {
            let cycle = ExperimentSimulator.cycleID(day: placement.day)
            let context = ExperimentFixture.context(tier: .go, dayLabels: [])
            let start = ExperimentFixture.start.addingTimeInterval(Double(placement.day) * 86_400 + 6 * 3_600)
            let plan = ExperimentPlanner.plan(sessionID: ExperimentFixture.sessionID(90_000 + index), start: start, context: context)
            for planned in plan.units.prefix(3) {
                var unit = ExperimentUnit(
                    sessionID: planned.sessionID, readingIndex: planned.readingIndex, plannedStart: planned.plannedStart,
                    plannedEnd: planned.plannedEnd, assignedReadingMinutes: planned.assignedReadingMinutes,
                    walkBeforeMinutes: planned.walkBeforeMinutes, pWalk: planned.pWalk, pInterval: planned.pInterval,
                    walkBeforeHigh: planned.walkBeforeHigh, intervalHigh: planned.intervalHigh, carryWalkHigh: planned.carryWalkHigh,
                    carryIntervalHigh: planned.carryIntervalHigh, skipReason: nil, statusTier: .go, cycleID: cycle,
                    labelsAtStart: [], isRestDay: false, promptDecision: planned.promptDecision, effectiveMinutes: 25,
                    truncatedByTimeout: placement.kind == .truncated, hrElevationBPM: 99, hrCoverage: 1, readingCompleted: true
                )
                // 被提示且窗内应答（阶段 7 主分析集）：排除它们的只能是合格判定。
                let walkStart = try #require(planned.promptDecision).walkStart
                unit.recordRating(planned.walkBeforeHigh == true ? 5 : 1, source: .segmentPrompt, at: walkStart.addingTimeInterval(60), delayMinutes: 1)
                #expect(unit.answeredPrompt)
                extended.units.append(unit)
                extended.dayIndex[unit.unitID] = placement.day
            }
            switch placement.kind {
            case .exogenous:
                extended.dayLabels[cycle, default: []].insert(.exogenous)
                extended.nextCycleDeviation[cycle] = 5
            case .acute:
                acute.insert(cycle)
                extended.nextCycleDeviation[cycle] = -5
            case .truncated:
                break
            }
        }

        let before = ExperimentAnalyzer.analyze(base.inputs(), asOf: Self.asOf)
        let after = ExperimentAnalyzer.analyze(extended.inputs(acuteCandidateCycles: acute), asOf: Self.asOf)
        #expect(after.totalUnits == before.totalUnits + 9)
        #expect(after.eligibleUnits == before.eligibleUnits)
        #expect(after.rating == before.rating)
        #expect(after.heartRate == before.heartRate)
        #expect(after.distal == before.distal)
        #expect(after.moderators == before.moderators)
        // 灵敏度：把 EXOGENOUS 与急性判定撤掉，这些单元就会改变分析。
        var relabeled = extended
        relabeled.dayLabels[ExperimentSimulator.cycleID(day: freeDays[0])] = []
        #expect(ExperimentAnalyzer.analyze(relabeled.inputs(), asOf: Self.asOf).rating != before.rating)
    }

    @Test("缺日序号的单元不进任何回归（不崩、不猜）")
    func missingDayIndexSkipsUnit() throws {
        let simulation = ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0xDA1), outcomeUnits: 80)
        let victim = try #require(simulation.units.last { $0.rating != nil })
        var missing = simulation
        missing.dayIndex[victim.unitID] = nil
        var removed = simulation
        removed.units.removeAll { $0.unitID == victim.unitID }
        let a = Self.analyze(missing)
        let b = Self.analyze(removed)
        #expect(a.rating == b.rating)
        #expect(a.eligibleUnits == b.eligibleUnits + 1)
    }

    // MARK: - 非平稳

    @Test("非平稳：近 28 天反号 → decaying；近 28 天单元 < 15 不判")
    func nonStationarity() throws {
        #expect(ExperimentAnalyzer.isDecaying(full: 1, recent: -0.1))
        #expect(ExperimentAnalyzer.isDecaying(full: 1, recent: 0.49))
        #expect(!ExperimentAnalyzer.isDecaying(full: 1, recent: 0.5))
        #expect(!ExperimentAnalyzer.isDecaying(full: -1, recent: -0.6))
        #expect(ExperimentAnalyzer.isDecaying(full: -1, recent: 0.2))

        // 120 天：走动效应前 92 天 +1、最后 28 天 −1；间隔效应全程 +1.5。
        var config = ExperimentSimulator.Configuration(seed: 0xDECA7)
        config.walkEffect = 1
        config.lateWalkEffect = (fromDay: 92, effect: -1)
        config.intervalEffect = 1.5
        let reversed = try #require(Self.analyze(ExperimentSimulator.run(config, days: 120)).rating)
        #expect(try #require(reversed.main[.walkLength]).estimate > 0)
        #expect(try #require(reversed.recent[.walkLength]).estimate < 0)
        #expect(reversed.decaying[.walkLength] == true)
        #expect(reversed.decaying[.readingInterval] == false)
        #expect(try #require(reversed.recent[.readingInterval]).factor == .readingInterval)

        // 跨度够（0–55 日 + 第 85 日），但近 28 天（58–85 日）只有第 85 日的一场会话：< 15 个单元，不判。
        var sparse = config
        sparse.sessionDays = Set(0...55).union([85])
        let sparseRating = try #require(Self.analyze(ExperimentSimulator.run(sparse, days: 86)).rating)
        #expect(sparseRating.recent.isEmpty)
        #expect(sparseRating.decaying.isEmpty)

        // 单元够多但首末跨度 < 56 天：不判。
        var short = config
        short.sessionProbability = 1
        let shortRating = try #require(Self.analyze(ExperimentSimulator.run(short, days: 50)).rating)
        #expect(shortRating.n >= 100)
        #expect(shortRating.recent.isEmpty && shortRating.decaying.isEmpty)
    }

    // MARK: - 次要结局

    @Test("心率：覆盖 < 60% 的单元不进心率分析；方向按 CS 定号")
    func heartRateOutcome() throws {
        var config = ExperimentSimulator.Configuration(seed: 0x4EA7)
        config.outcome = .heartRate
        config.walkEffect = 3
        config.intervalEffect = -3
        let simulation = ExperimentSimulator.run(config, outcomeUnits: 260)
        // 每 7 个有心率的单元挑一个改成覆盖 0.59、抬升 500 bpm；对照组把它们的心率结局删掉。
        var lowCoverage = simulation
        var dropped = simulation
        var touched = 0
        for index in simulation.units.indices where simulation.units[index].hrElevationBPM != nil && index % 7 == 0 {
            lowCoverage.units[index].hrCoverage = 0.59
            lowCoverage.units[index].hrElevationBPM = 500
            dropped.units[index].hrElevationBPM = nil
            dropped.units[index].hrCoverage = nil
            touched += 1
        }
        #expect(touched > 20)
        let analysis = Self.analyze(lowCoverage)
        let heartRate = try #require(analysis.heartRate)
        #expect(heartRate == Self.analyze(dropped).heartRate)
        #expect(heartRate.n == lowCoverage.units.filter { ($0.hrCoverage ?? 0) >= 0.6 && $0.hrElevationBPM != nil }.count)
        #expect(heartRate.directions == [.walkLength: .higher, .readingInterval: .lower])
        #expect(heartRate.states.isEmpty)
        #expect(analysis.rating == nil)                                    // 模拟没写自评
    }

    @Test("远端：按日聚合暴露，以次个周期的 d 为结局")
    func distalOutcome() throws {
        var simulation = ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0xD157), outcomeUnits: 200)
        // 在测试里独立算每个周期的暴露：合格单元（有效 ≥ 10 分钟）的 (W − p) 均值，不在实验里的记 0。
        func centered(_ level: Bool?, _ p: Double?) -> Double {
            guard let level, let p, p > 0, p < 1 else { return 0 }
            return (level ? 1 : 0) - p
        }
        var groups: [String: [ExperimentUnit]] = [:]
        for unit in simulation.units where (unit.effectiveMinutes ?? 0) >= 10 {
            groups[unit.cycleID, default: []].append(unit)
        }
        var mornings: [String: Double] = [:]
        var next: [String: Double] = [:]
        for (cycle, units) in groups {
            let walk = units.map { $0.readingIndex == 0 ? 0 : centered($0.walkBeforeHigh, $0.pWalk) }.reduce(0, +) / Double(units.count)
            let interval = units.map { centered($0.intervalHigh, $0.pInterval) }.reduce(0, +) / Double(units.count)
            let first = try #require(units.min { $0.plannedStart < $1.plannedStart })
            let morning = simulation.morningDeviation[cycle] ?? 0
            mornings[cycle] = morning
            // 次个周期的 d 精确是日级暴露的线性函数；当晨 d 另取不同的值（若误把当晨 d 当结局，恢复不出系数）。
            next[cycle] = 0.2 * walk - 0.1 * interval + 0.05 * morning
                + 0.01 * ExperimentConstants.Analysis.tierCode(first.statusTier) + 0.02 * (first.isRestDay == true ? 1 : 0)
        }
        simulation.morningDeviation = mornings
        simulation.nextCycleDeviation = next
        let distal = try #require(Self.analyze(simulation).distal)
        #expect(distal.n == groups.count)                                  // 一日一行，不是一单元一行
        #expect(distal.status == .fitted)
        #expect(isApproximatelyEqual(try #require(distal.main[.walkLength]).estimate, 0.2, tolerance: 1e-9))
        #expect(isApproximatelyEqual(try #require(distal.main[.readingInterval]).estimate, -0.1, tolerance: 1e-9))
        #expect(distal.interaction == nil)

        // 次夜没有值的日不进远端分析。
        let removedCycles = Array(next.keys.sorted().prefix(5))
        for cycle in removedCycles {
            simulation.nextCycleDeviation[cycle] = nil
        }
        #expect(try #require(Self.analyze(simulation).distal).n == groups.count - 5)
    }

    @Test("周期键按单元的分析周期（unitCycleID）查：单元计划时记下的 cycleID 只作审计（阶段 4 收口 M1）")
    func cycleKeysFollowUnitCycleMapping() throws {
        var simulation = Self.withHeartRate(ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0xC1C1), outcomeUnits: 200))
        // 让每一种周期键都有分量：每 5 个周期一个 EXOGENOUS（排除）、每 7 个一个急性候选、每 3 个一个饮酒。
        let cycles = Set(simulation.units.map(\.cycleID)).sorted()
        for (offset, cycle) in cycles.enumerated() where offset % 5 == 0 {
            simulation.dayLabels[cycle, default: []].insert(.exogenous)
        }
        let acute = Set(cycles.enumerated().filter { $0.offset % 7 == 3 }.map(\.element))
        let alcohol = Set(cycles.enumerated().filter { $0.offset % 3 == 1 }.map(\.element))
        let truth = simulation.inputs(acuteCandidateCycles: acute, alcoholAnswers: Self.answers(yes: alcohol, over: cycles))
        let expected = ExperimentAnalyzer.analyze(truth, asOf: Self.asOf)

        // 单元记下的周期全是「前一天的」（结算前开的会话），分析周期由 unitCycleID 给回真的：分析逐位相同。
        func previous(_ cycle: String) throws -> String {
            let day = try #require(Int(cycle.dropFirst("sim-".count)))
            return ExperimentSimulator.cycleID(day: day - 1)
        }
        let stale = try simulation.units.map { try Self.replacingCycleID($0, with: try previous($0.cycleID)) }
        let mapping = Dictionary(uniqueKeysWithValues: simulation.units.map { ($0.unitID, $0.cycleID) })
        func inputs(units: [ExperimentUnit], unitCycleID: [String: String]) -> AnalysisInputs {
            AnalysisInputs(
                units: units, unitCycleID: unitCycleID, dayLabels: truth.dayLabels, acuteCandidateCycles: truth.acuteCandidateCycles,
                nextCycleDeviation: truth.nextCycleDeviation, morningDeviation: truth.morningDeviation,
                alcoholAnswers: truth.alcoholAnswers, unitDayIndex: truth.unitDayIndex
            )
        }
        #expect(ExperimentAnalyzer.analyze(inputs(units: stale, unitCycleID: mapping), asOf: Self.asOf) == expected)
        // 没有映射：退回记下的（错一天的）周期，结果不同。
        let unmapped = ExperimentAnalyzer.analyze(inputs(units: stale, unitCycleID: [:]), asOf: Self.asOf)
        #expect(unmapped != expected)
        #expect(unmapped.eligibleUnits != expected.eligibleUnits)
    }

    /// 只换 `cycleID` 的副本（其余字段逐位不变；单元的计划字段是 `let`，经编码改键）。
    static func replacingCycleID(_ unit: ExperimentUnit, with cycleID: String) throws -> ExperimentUnit {
        var object = try #require(try JSONSerialization.jsonObject(with: ExperimentCodec.encodeUnit(unit)) as? [String: Any])
        object["cycleID"] = cycleID
        let replaced = try ExperimentCodec.decodeUnit(JSONSerialization.data(withJSONObject: object))
        #expect(replaced.cycleID == cycleID && replaced.unitID == unit.unitID)
        return replaced
    }

    // MARK: - 调节

    /// The walk's length fixed in every other session, so that its n runs at half of the reading length's. (Under `rhythm-2x2-v1` the
    /// reading length was ahead by itself: it counted first stretches, which have no walk before them.)
    static func walkSettledEveryOtherSession(seed: UInt64) -> ExperimentSimulator.Configuration {
        var config = ExperimentSimulator.Configuration(seed: seed)
        config.alternateFactorModes = [.walkLength: .fixedHigh]
        return config
    }

    @Test("调节：n < 150 不出；journal 未导入时无 alcohol")
    func moderators() throws {
        // One factor over the threshold, the other not: 250 units, a third of them first stretches (in neither factor since
        // `rhythm-2x2-v2`), and the walk settled in every other session. The reading length has about 165, the walk about half of them.
        let simulation = ExperimentSimulator.run(Self.walkSettledEveryOtherSession(seed: 0x30D), outcomeUnits: 250)
        let analysis = Self.analyze(simulation)
        let rating = try #require(analysis.rating)
        let walkN = try #require(rating.main[.walkLength]).n
        let intervalN = try #require(rating.main[.readingInterval]).n
        #expect(walkN < 150 && intervalN >= 150)
        #expect(!analysis.moderators.isEmpty)
        #expect(analysis.moderators.allSatisfy { $0.factor == .readingInterval })
        #expect(analysis.moderators.map(\.moderator) == ["WEEKEND", "TRAINING", "LATE", "lowTier"])
        for estimate in analysis.moderators {
            #expect(estimate.lower < estimate.estimate && estimate.estimate < estimate.upper)
            #expect(estimate.n > 0 && estimate.n < intervalN)
        }

        // 导入过 journal：alcohol 出现在末尾。
        let everyDay = (0..<simulation.days).map { ExperimentSimulator.cycleID(day: $0) }
        let alcohol = Self.answers(yes: Set((0..<simulation.days).filter { $0 % 3 == 0 }.map { ExperimentSimulator.cycleID(day: $0) }), over: everyDay)
        let withJournal = Self.analyze(simulation, alcoholAnswers: alcohol)
        #expect(withJournal.moderators.map(\.moderator) == ["WEEKEND", "TRAINING", "LATE", "lowTier", "alcohol"])
        #expect(withJournal.rating == rating)                               // 调节不改主分析

        // 两个因子都 < 150：不出。
        let small = Self.analyze(ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0x30E), outcomeUnits: 120), alcoholAnswers: alcohol)
        #expect(small.moderators.isEmpty)
    }

    @Test("调节：journal 没覆盖的单元（占位日、导入时段之外）不进 alcohol 一项的拟合、不按「没喝」计；主分析与其余调节项逐位不变")
    func alcoholModeratorSkipsUnansweredUnits() throws {
        let simulation = ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0x30F), outcomeUnits: 400)
        let cutoff = simulation.days * 2 / 3
        // 导入时段只到 2/3 处；其中每 11 天有一个没有答案的日（没戴 WHOOP 的占位日，journal 配不到周期）。
        let covered = (0..<cutoff).filter { $0 % 11 != 5 }
        let answers = Dictionary(uniqueKeysWithValues: covered.map { (ExperimentSimulator.cycleID(day: $0), $0 % 3 == 0) })
        let partial = Self.analyze(simulation, alcoholAnswers: answers)
        let without = Self.analyze(simulation)
        #expect(partial.rating == without.rating, "主效应逐位不变")
        #expect(partial.moderators.filter { $0.moderator != "alcohol" } == without.moderators)
        let alcohol = partial.moderators.filter { $0.moderator == "alcohol" }
        #expect(alcohol.map(\.factor) == [.walkLength, .readingInterval], "答了的单元里两个因子都 ≥ 150")

        // 不可知的单元确实不在拟合里：每个单元的 alcohol 要么 1（答是）、要么 0（答否）、要么不可知（没答案），三者互斥。
        let prepared = ExperimentAnalyzer.prepare(simulation.inputs(alcoholAnswers: answers))
        for fact in prepared {
            let answer = answers[fact.cycleID]
            #expect(fact.moderators.contains(.alcohol) == (answer == true))
            #expect(fact.unknownModerators == (answer == nil ? [.alcohol] : []))
        }

        // 旧口径（没答案按「没喝」）：参照组混进了不知道的日子，估计不同。
        var asNo = answers
        for day in 0..<simulation.days where asNo[ExperimentSimulator.cycleID(day: day)] == nil {
            asNo[ExperimentSimulator.cycleID(day: day)] = false
        }
        let legacy = Self.analyze(simulation, alcoholAnswers: asNo)
        #expect(legacy.rating == partial.rating)
        #expect(legacy.moderators.filter { $0.moderator == "alcohol" } != alcohol)

        // 导入时段之后的单元换了自评：主效应随之变了，alcohol 一项逐位不变——它们不在这一项的拟合里，
        // 拟合里的行的 ȳprev 只看更早的日。
        var perturbed = simulation
        perturbed.units = simulation.units.map { unit in
            guard let day = simulation.dayIndex[unit.unitID], day >= cutoff, let rating = unit.rating else { return unit }
            var flipped = unit
            flipped.rating = 6 - rating
            return flipped
        }
        let moved = Self.analyze(perturbed, alcoholAnswers: answers)
        #expect(moved.rating != partial.rating)
        #expect(moved.moderators.filter { $0.moderator == "alcohol" } == alcohol)
    }

    /// 按给的顺序挑一组 `count` 之和恰为 `target` 的项（0/1 子集和；同一和先到先得，所以偏向靠前的项）；凑不出为 nil。
    static func subset(
        summingTo target: Int, from items: [(day: Int, cycle: String, count: Int)]
    ) -> [(day: Int, cycle: String, count: Int)]? {
        // reached[和] = (达到它的项, 前一个和)；每一项只以处理它之前已有的和为底，所以沿前驱回溯时每项至多用一次。
        var reached: [Int: (item: Int, previous: Int)] = [0: (-1, 0)]
        for (index, item) in items.enumerated() {
            for sum in reached.keys.sorted(by: >) where sum + item.count <= target && reached[sum + item.count] == nil {
                reached[sum + item.count] = (index, sum)
            }
        }
        var picked: [(day: Int, cycle: String, count: Int)] = []
        var sum = target
        while sum > 0 {
            guard let step = reached[sum], step.item >= 0 else { return nil }
            picked.append(items[step.item])
            sum = step.previous
        }
        return picked.reversed()
    }

    @Test("调节门槛 n ≥ 150 按「只收有答案的单元」之后的拟合判：有答案的行里间隔因子恰 150 → 出 alcohol 一项，149 → 不出（主拟合里 n 远大于 150）")
    func alcoholModeratorThresholdCountsAnsweredRowsOnly() throws {
        let simulation = ExperimentSimulator.run(Self.walkSettledEveryOtherSession(seed: 0x310), outcomeUnits: 400)
        let main = try #require(Self.analyze(simulation).rating)
        let mainN = try #require(main.main[.readingInterval]).n
        #expect(mainN > 200, "全程拟合里间隔因子远超门槛：门槛若按它判，149 那一份也会出")

        // 进自评拟合的行（合格、有日序号、有自评，与 `unitRows` 同一筛法）里各处理列非 0 的，按分析周期计。
        var intervalRows: [String: Int] = [:]
        var walkRows: [String: Int] = [:]
        for fact in ExperimentAnalyzer.prepare(simulation.inputs())
        where fact.eligible && fact.dayIndex != nil && ExperimentAnalyzer.outcomeValue(fact.unit, .rating) != nil {
            if fact.interval != 0 { intervalRows[fact.cycleID, default: 0] += 1 }
            if fact.walk != 0 { walkRows[fact.cycleID, default: 0] += 1 }
        }
        // 挑有答案的周期，让间隔因子的行恰好凑到 150；149 那一份是它去掉一个只有一行的周期（没有这样的周期就另凑一份 149）。
        let threshold = ExperimentAnalyzer.moderatorThreshold
        #expect(threshold == 150)
        let items = (0..<simulation.days).compactMap { day -> (day: Int, cycle: String, count: Int)? in
            let cycle = ExperimentSimulator.cycleID(day: day)
            guard let count = intervalRows[cycle], count > 0 else { return nil }
            return (day, cycle, count)
        }
        let answered = try #require(Self.subset(summingTo: threshold, from: items))
        let below: [(day: Int, cycle: String, count: Int)]
        if let single = answered.last(where: { $0.count == 1 }) {
            below = answered.filter { $0.cycle != single.cycle }
        } else {
            below = try #require(Self.subset(summingTo: threshold - 1, from: items))
        }
        #expect(answered.reduce(0) { $0 + $1.count } == threshold && below.reduce(0) { $0 + $1.count } == threshold - 1)
        for picked in [answered, below] {
            let walkKnown = picked.reduce(0) { $0 + (walkRows[$1.cycle] ?? 0) }
            #expect(walkKnown < threshold, "走动因子在有答案的行里不够 150：两份里都不出，只看间隔因子")
        }
        func answers(_ picked: [(day: Int, cycle: String, count: Int)]) -> [String: Bool] {
            Dictionary(uniqueKeysWithValues: picked.map { ($0.cycle, $0.day % 3 == 0) })
        }
        let at150 = Self.analyze(simulation, alcoholAnswers: answers(answered))
        let at149 = Self.analyze(simulation, alcoholAnswers: answers(below))

        let alcohol150 = at150.moderators.filter { $0.moderator == "alcohol" }
        #expect(alcohol150.map(\.factor) == [.readingInterval])
        #expect(at149.moderators.filter { $0.moderator == "alcohol" }.isEmpty)
        // 其余调节项不看饮酒答案：两份逐位相同；主分析也不变。
        #expect(at150.moderators.filter { $0.moderator != "alcohol" } == at149.moderators.filter { $0.moderator != "alcohol" })
        #expect(at150.rating == main && at149.rating == main)
    }

    // MARK: - 确定性与编码

    static func richSimulation() -> ExperimentSimulator.Simulation {
        var config = ExperimentSimulator.Configuration(seed: 0x5EED)
        config.walkEffect = 0.6
        config.intervalEffect = -0.2
        return withHeartRate(ExperimentSimulator.run(config, days: 110))
    }

    /// 裁定 R4-10-1 的数据截止：生命周期按它判「这一周有没有新合格单元」。口径与处理列的 n 相同。
    @Test("数据截止：每个因子取处理列非 0、合格且有该结局的行里最晚的单元起点")
    func latestUnitStartPerFactor() throws {
        let h = 0.5
        let built = AnalysisFixture.build([
            AnalysisFixture.row(0, 1, 0, nil, nil, h, 1, .steady, false, 3, 4.0, 0.9),
            AnalysisFixture.row(0, 1, 1, h, 1, h, 0, .steady, false, 4, 5.0, 0.9),
            // 日 2：只有 k = 0（走动列为 0）——间隔有新行，走动没有。
            AnalysisFixture.row(2, 2, 0, nil, nil, h, 0, .steady, false, 2, 3.0, 0.9),
            // 日 3：EXOGENOUS，不合格，不算。
            AnalysisFixture.row(3, 3, 0, nil, nil, h, 1, .steady, false, 5, 9.0, 0.9, .exogenous),
            AnalysisFixture.row(3, 3, 1, h, 1, h, 1, .steady, false, 5, 9.0, 0.9, .exogenous),
            // 日 4：k = 1 没自评（不进自评回归），心率覆盖足（进心率回归）。
            AnalysisFixture.row(4, 4, 0, nil, nil, nil, nil, .steady, false, 3, 2.0, 0.9),
            AnalysisFixture.row(4, 4, 1, h, 0, h, 1, .steady, false, nil, 6.0, 0.9),
        ])
        let start = { (day: Int, k: Int) in ExperimentFixture.start.addingTimeInterval(Double(day) * 86_400 + Double(k) * 1_800) }
        let analysis = ExperimentAnalyzer.analyze(built.inputs(), asOf: ExperimentFixture.at(60 * 24 * 10))
        let rating = try #require(analysis.rating)
        #expect(rating.latestUnitStart == [.walkLength: start(0, 1), .readingInterval: start(2, 0)])
        let heartRate = try #require(analysis.heartRate)
        #expect(heartRate.latestUnitStart == [.walkLength: start(4, 1), .readingInterval: start(4, 1)])

        // 没有任何处理列非 0 的行：缺键（不是 distantPast）。
        let skipped = AnalysisFixture.build([
            AnalysisFixture.row(0, 1, 0, nil, nil, nil, nil, .steady, false, 3, nil, nil),
            AnalysisFixture.row(0, 1, 1, nil, nil, nil, nil, .steady, false, 4, nil, nil),
        ])
        let empty = try #require(ExperimentAnalyzer.analyze(skipped.inputs(), asOf: ExperimentFixture.start).rating)
        #expect(empty.latestUnitStart.isEmpty)

        // 早于这个字段的事件（JSON 里没有 latestUnitStart）照样解得开，缺键取空。
        var json = try #require(try JSONSerialization.jsonObject(with: ExperimentCodec.encode(rating)) as? [String: Any])
        #expect(json["latestUnitStart"] != nil)
        json["latestUnitStart"] = nil
        let legacy = try ExperimentCodec.decode(OutcomeAnalysis.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.latestUnitStart.isEmpty && legacy.main == rating.main && legacy.states == rating.states)
    }

    @Test("单元顺序打乱，分析结果逐位相同")
    func orderInvariance() throws {
        let simulation = Self.richSimulation()
        let analysis = Self.analyze(simulation)
        // 前提：这份输入把分析的每个部分都走到了。
        let rating = try #require(analysis.rating)
        #expect(!rating.recent.isEmpty && !analysis.moderators.isEmpty && analysis.heartRate != nil && analysis.distal != nil)
        var rng = SimulationRNG(seed: 0x5AFF1E)
        for _ in 0..<3 {
            var shuffled = simulation
            shuffled.units = rng.shuffled(simulation.units)
            #expect(Self.analyze(shuffled) == analysis)
        }
        #expect(Self.analyze(simulation) == analysis)
    }

    @Test("ExperimentAnalysis Codable 往返 ==")
    func codableRoundTrip() throws {
        let analysis = Self.analyze(Self.richSimulation())
        let data = try ExperimentCodec.encode(analysis)
        #expect(try ExperimentCodec.decode(ExperimentAnalysis.self, from: data) == analysis)
        #expect(try ExperimentCodec.encode(analysis) == data)               // 逐字节稳定

        // 三态的每个分支、交互缺席、空结局也往返。
        let estimate = Self.estimate(lower: 0.1, upper: 0.7)
        let synthetic = ExperimentAnalysis(
            asOf: Self.asOf, totalUnits: 3, eligibleUnits: 2,
            rating: OutcomeAnalysis(
                outcome: .rating, n: 2, main: [.walkLength: estimate], interaction: nil,
                states: [.walkLength: .helps, .readingInterval: .noDifferenceOrHarm], directions: [:],
                recent: [:], decaying: [.walkLength: false], droppedColumns: ["tier"], status: .fitted
            ),
            heartRate: OutcomeAnalysis(
                outcome: .heartRate, n: 1, main: [:], interaction: nil,
                states: [:], directions: [.walkLength: .unclear, .readingInterval: .lower],
                recent: [:], decaying: [:], droppedColumns: [], status: .insufficientData
            ),
            distal: nil,
            moderators: [ModeratorEstimate(moderator: "WEEKEND", factor: .readingInterval, estimate: 0.1, lower: -0.2, upper: 0.4, n: 40)]
        )
        let syntheticData = try ExperimentCodec.encode(synthetic)
        #expect(try ExperimentCodec.decode(ExperimentAnalysis.self, from: syntheticData) == synthetic)
        let observing = OutcomeAnalysis(
            outcome: .rating, n: 0, main: [:], interaction: nil, states: [.walkLength: .observing(n: 12, needed: 60)],
            directions: [:], recent: [:], decaying: [:], droppedColumns: [], status: .singular
        )
        #expect(try ExperimentCodec.decode(OutcomeAnalysis.self, from: ExperimentCodec.encode(observing)) == observing)
    }
}
