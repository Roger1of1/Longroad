import Foundation
import Testing
@testable import Experiment

/// 等价判定与四态（阶段 7 计划 Task 9，裁定 R-P7-11、R-P7-B7；缺陷 11）：判定顺序、门与原因、生命周期投票、旧事件解码。
@Suite("等价判定与四态：大概没差别、原因、投票、旧事件（阶段 7 Task 9）")
struct EquivalenceStateTests {
    typealias F = LifecycleFixture

    static func estimate(n: Int = 120, lower: Double, upper: Double) -> FactorEstimate {
        FactorEstimate(
            factor: .walkLength, n: n, estimate: (lower + upper) / 2, standardError: (upper - lower) / 6,
            csLower: lower, csUpper: upper, fixedNLower: lower, fixedNUpper: upper
        )
    }

    static func blockingAttrition() -> AttritionDiagnostics {
        AttritionDiagnostics(
            factor: .readingInterval,
            completionByArm: ArmProportions(high: Proportion(successes: 360, trials: 400), low: Proportion(successes: 280, trials: 400)),
            responseByArm: ArmProportions(high: Proportion(successes: 300, trials: 360), low: Proportion(successes: 230, trials: 280))
        )
    }

    static func state(_ lower: Double, _ upper: Double, n: Int = 120, days: Int = 70,
                      attrition: AttritionDiagnostics? = nil, decaying: Bool = false) -> FactorState {
        ExperimentAnalyzer.state(estimate: estimate(n: n, lower: lower, upper: upper), n: n, days: days, attrition: attrition, decaying: decaying)
    }

    @Test("CS (−0.3, 0.4) 且门过 → probablyNoDifference；两端贴着 ±0.5 不算（开区间）")
    func insideMarginIsEquivalent() {
        #expect(Self.state(-0.3, 0.4) == .probablyNoDifference)
        #expect(Self.state(-0.49, 0.49) == .probablyNoDifference)
        #expect(Self.state(-0.5, 0.2) == .observing(n: 120, needed: 60))
        #expect(Self.state(-0.2, 0.5) == .observing(n: 120, needed: 60))
    }

    @Test("CS (0.1, 0.4) → helps（正向优先）；CS (−0.4, −0.1) → noDifferenceOrHarm；CS (−0.6, 0.2) → observing")
    func orderOfStates() {
        #expect(Self.state(0.1, 0.4) == .helps)
        #expect(Self.state(-0.4, -0.1) == .noDifferenceOrHarm)
        #expect(Self.state(-0.6, 0.2) == .observing(n: 120, needed: 60))
        #expect(Self.state(-0.2, 0.9) == .observing(n: 120, needed: 60))
    }

    @Test("n = 59 → observing(needed 60)，不带原因；日 < 56 → 原因 notEnoughDays")
    func thresholds() {
        #expect(Self.state(-0.1, 0.1, n: 59) == .observing(n: 59, needed: 60))
        #expect(ExperimentAnalyzer.state(estimate: nil, n: 80, days: 70) == .observing(n: 80, needed: 60))
        #expect(Self.state(-0.1, 0.1, days: 55) == .observing(n: 120, needed: 60, reason: .notEnoughDays))
        #expect(Self.state(0.2, 0.8, days: 55) == .observing(n: 120, needed: 60, reason: .notEnoughDays))
    }

    @Test("T8 诊断挡 → observing(reason: attrition)：挡住有帮助、可能反效果与大概没差别")
    func attritionBlocksEveryConclusion() {
        let gate = Self.blockingAttrition()
        #expect(gate.blocksConclusion)
        for (lower, upper) in [(0.1, 0.4), (-0.4, -0.1), (-0.3, 0.3)] {
            #expect(Self.state(lower, upper, attrition: gate) == .observing(n: 120, needed: 60, reason: .attrition))
        }
        // 不挡的门不影响。
        let open = AttritionDiagnostics(
            factor: .readingInterval,
            completionByArm: ArmProportions(high: Proportion(successes: 300, trials: 400), low: Proportion(successes: 300, trials: 400)),
            responseByArm: ArmProportions(high: Proportion(successes: 270, trials: 300), low: Proportion(successes: 270, trials: 300))
        )
        #expect(Self.state(-0.3, 0.3, attrition: open) == .probablyNoDifference)
    }

    @Test("衰减只挡方向性结论（原因 decaying），不挡大概没差别（裁定 R-P7-B7）")
    func decayingBlocksOnlyDirectionalStates() {
        #expect(Self.state(0.1, 0.9, decaying: true) == .observing(n: 120, needed: 60, reason: .decaying))
        #expect(Self.state(-0.9, -0.1, decaying: true) == .observing(n: 120, needed: 60, reason: .decaying))
        #expect(Self.state(-0.3, 0.3, decaying: true) == .probablyNoDifference)
        #expect(Self.state(-0.6, 0.3, decaying: true) == .observing(n: 120, needed: 60))
    }

    @Test("分析端到端：零效应、足够多的单元 → 两个因子都到「大概没差别」；有效性门挡下的因子带原因 attrition")
    func analyzerEmitsFourStates() throws {
        let simulation = ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0xE9_0001), outcomeUnits: 900)
        let rating = try #require(ExperimentAnalyzer.analyze(simulation.inputs(), asOf: ExperimentFixture.at(60 * 24 * 400)).rating)
        #expect(rating.states[.readingInterval] == .probablyNoDifference)
        #expect(rating.states[.walkLength] == .probablyNoDifference)

        var stopping = ExperimentSimulator.Configuration(seed: 0xE9_0002)
        stopping.stopHazardPerMinute = 0.02
        stopping.longReadingHazardMultiplier = 1.5
        let stopped = ExperimentSimulator.run(stopping, days: 300)
        let analysis = ExperimentAnalyzer.analyze(stopped.inputs(), asOf: ExperimentFixture.at(60 * 24 * 400))
        #expect(try #require(analysis.attrition[.readingInterval]).blocksConclusion)
        let interval = try #require(analysis.rating?.states[.readingInterval])
        guard case .observing(_, _, .attrition?) = interval else {
            Issue.record("间隔因子应停在「还在观察（attrition）」，实际 \(interval)")
            return
        }
    }

    // MARK: - 生命周期

    @Test("生命周期：probablyNoDifference 连续两周 → fixedLow；与「可能反效果」同号累计；衰减也照投 −1")
    func equivalenceVotesForLowLevel() {
        let twice = F.advance(.initial, weeks: [[.walkLength: F.equivalent()], [.walkLength: F.equivalent()]])
        #expect(twice.mode(for: .walkLength) == .fixedLow)
        #expect(twice.concludedAt[.walkLength] == F.weekStart(F.firstWeek + 1))

        let mixed = F.advance(.initial, weeks: [[.readingInterval: F.harm()], [.readingInterval: F.equivalent()]])
        #expect(mixed.mode(for: .readingInterval) == .fixedLow, "两种负向态都投 −1，同号累计")

        let decaying = F.advance(.initial, weeks: [[.walkLength: F.equivalent(decaying: true)], [.walkLength: F.equivalent(decaying: true)]])
        #expect(decaying.mode(for: .walkLength) == .fixedLow)
        // 方向性结论在衰减时照旧不投票（旧规则）。
        let helpsDecaying = F.advance(.initial, weeks: [[.walkLength: F.helps(decaying: true)], [.walkLength: F.helps(decaying: true)]])
        #expect(helpsDecaying.mode(for: .walkLength) == .randomized)

        // 与「有帮助」反号：从 +1 重数。
        let flip = F.advance(.initial, weeks: [[.walkLength: F.helps()], [.walkLength: F.equivalent()]])
        #expect(flip.streak[.walkLength] == -1 && flip.mode(for: .walkLength) == .randomized)
        #expect(ExperimentLifecycle.vote(F.analysis([.walkLength: F.equivalent(n: 59)], week: F.firstWeek).rating, factor: .walkLength) == 0)
    }

    // MARK: - 编码

    @Test("旧 experimentAnalysis 事件（三态、observing 没有 reason 键）解码；新态与原因往返，reason 为 nil 时不出键")
    func legacyStatesDecode() throws {
        let legacy = Data(#"{"helps":{}}"#.utf8)
        #expect(try ExperimentCodec.decode(FactorState.self, from: legacy) == .helps)
        let legacyObserving = Data(#"{"observing":{"n":12,"needed":60}}"#.utf8)
        #expect(try ExperimentCodec.decode(FactorState.self, from: legacyObserving) == .observing(n: 12, needed: 60))
        #expect(try String(decoding: ExperimentCodec.encode(FactorState.observing(n: 12, needed: 60)), as: UTF8.self) == #"{"observing":{"n":12,"needed":60}}"#)

        let states: [FactorState] = [
            .probablyNoDifference, .noDifferenceOrHarm, .helps,
            .observing(n: 80, needed: 60, reason: .attrition), .observing(n: 90, needed: 60, reason: .decaying),
            .observing(n: 100, needed: 60, reason: .notEnoughDays),
        ]
        for state in states {
            #expect(try ExperimentCodec.decode(FactorState.self, from: ExperimentCodec.encode(state)) == state)
        }
        #expect(try String(decoding: ExperimentCodec.encode(FactorState.observing(n: 80, needed: 60, reason: .attrition)), as: UTF8.self)
            == #"{"observing":{"n":80,"needed":60,"reason":"attrition"}}"#)

        // 整份分析：1.0.0 时代的 rating.states（只有三态、没有 reason）照样解得开。
        let analysis = LifecycleFixture.analysis([.walkLength: F.helps(), .readingInterval: F.observing()], week: F.firstWeek)
        let data = try ExperimentCodec.encode(analysis)
        #expect(try ExperimentCodec.decode(ExperimentAnalysis.self, from: data) == analysis)
    }
}
