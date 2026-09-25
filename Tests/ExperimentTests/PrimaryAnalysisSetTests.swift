import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

/// 主分析集、敏感性分析、有效性门的计数、分析口径的变化（阶段 7 计划 Task 8，裁定 R-P7-9、R-P7-10）。
@Suite("主分析集与有效性门：合格 ∩ 被提示 ∩ 应答、敏感性只报方向、按臂完成率与应答率、口径变化清零连号（阶段 7 Task 8）")
struct PrimaryAnalysisSetTests {
    static let asOf = ExperimentFixture.at(60 * 24 * 400)

    /// 一个手工单元：读段 k 在第 `day` 天、会话 `session`；`prompted` nil = 没有提示决定。
    struct Spec {
        var day = 0
        var session = 1
        var k = 1
        var walkHigh: Bool? = true
        var intervalHigh: Bool? = true
        var prompted: Bool? = true
        var completed: Bool? = true
        var effective: Double = 25
        var truncated = false
        var source: RatingSource? = .segmentPrompt
        var ratingOffset: TimeInterval = 60
        var rating = 4
    }

    static func unit(_ spec: Spec) -> ExperimentUnit {
        let sessionID = ExperimentFixture.sessionID(spec.session)
        let start = ExperimentFixture.start.addingTimeInterval(Double(spec.day) * 86_400 + Double(spec.k) * 1_800)
        let end = start.addingTimeInterval(25 * 60)
        var unit = ExperimentUnit(
            sessionID: sessionID, readingIndex: spec.k, plannedStart: start, plannedEnd: end, assignedReadingMinutes: 25,
            walkBeforeMinutes: spec.k == 0 ? nil : 10, pWalk: spec.k == 0 || spec.walkHigh == nil ? nil : 0.5,
            pInterval: spec.intervalHigh == nil ? nil : 0.5,
            walkBeforeHigh: spec.k == 0 ? nil : spec.walkHigh, intervalHigh: spec.intervalHigh,
            carryWalkHigh: nil, carryIntervalHigh: nil, skipReason: nil, statusTier: .steady,
            cycleID: AnalysisFixture.cycleID(day: spec.day), labelsAtStart: [], isRestDay: false,
            promptDecision: spec.prompted.map {
                PromptDecision(unitID: "\(sessionID.uuidString)#\(spec.k)", walkStart: end, probability: 1, prompted: $0)
            },
            effectiveMinutes: spec.effective, truncatedByTimeout: spec.truncated, readingCompleted: spec.completed
        )
        if let source = spec.source {
            unit.recordRating(spec.rating, source: source, at: end.addingTimeInterval(spec.ratingOffset), delayMinutes: spec.ratingOffset / 60)
        }
        return unit
    }

    static func inputs(_ units: [ExperimentUnit], exogenousDays: Set<Int> = []) -> AnalysisInputs {
        var dayIndex: [String: Int] = [:]
        var labels: [String: Set<ContextLabel>] = [:]
        for unit in units {
            let day = Int(unit.plannedStart.timeIntervalSince(ExperimentFixture.start) / 86_400)
            dayIndex[unit.unitID] = day
            if exogenousDays.contains(day) { labels[unit.cycleID] = [.exogenous] }
        }
        return AnalysisInputs(
            units: units, dayLabels: labels, acuteCandidateCycles: [], nextCycleDeviation: [:], morningDeviation: [:],
            alcoholAnswers: nil, unitDayIndex: dayIndex
        )
    }

    // MARK: - 主分析集

    @Test("主分析集 = 合格 ∩ 被提示 ∩ 应答（表驱动：每一条缺一样就不进，敏感性分析照收合格的任何自评）")
    func primarySetIsEligibleAndPromptedAndAnswered() {
        let window = ExperimentConstants.Prompt.responseWindow
        let cases: [(name: String, spec: Spec, exogenous: Bool, primary: Bool, sensitivity: Bool)] = [
            ("全满足", Spec(), false, true, true),
            ("当日 EXOGENOUS（不合格）", Spec(), true, false, false),
            ("兜底截断（不合格）", Spec(truncated: true), false, false, false),
            ("读段不足 10 分钟（不合格）", Spec(completed: false, effective: 8, source: .sessionEnd, ratingOffset: -60 * 17), false, false, false),
            ("没被抽中提示", Spec(prompted: false), false, false, true),
            ("没有提示决定（旧单元 / 末段）", Spec(prompted: nil), false, false, true),
            ("会话在走动段开始前结束", Spec(completed: false, source: .sessionEnd, ratingOffset: -60), false, false, true),
            ("会话还没结束（完成未写）", Spec(completed: nil), false, false, true),
            ("会话结束弹层的自评（在走动段里）", Spec(source: .sessionEnd), false, false, true),
            ("窗外的分段自评", Spec(ratingOffset: window + 60), false, false, true),
            ("窗口右端（含）", Spec(ratingOffset: window), false, true, true),
            ("没应答", Spec(source: nil), false, false, false),
        ]
        for item in cases {
            let unit = Self.unit(item.spec)
            let inputs = Self.inputs([unit], exogenousDays: item.exogenous ? [0] : [])
            let prepared = ExperimentAnalyzer.prepare(inputs)
            let primary = ExperimentAnalyzer.unitRows(prepared, outcome: .rating)
            let sensitivity = ExperimentAnalyzer.unitRows(prepared, outcome: .ratingSensitivity)
            #expect(primary.count == (item.primary ? 1 : 0), "\(item.name)：主分析集")
            #expect(sensitivity.count == (item.sensitivity ? 1 : 0), "\(item.name)：敏感性")
        }
    }

    @Test("敏感性分析含会话结束自评与窗外自评，只报方向（没有三态、不投票）；主结局的 n 只数主分析集")
    func sensitivityAnalysisReportsDirectionOnly() throws {
        var config = ExperimentSimulator.Configuration(seed: 0x5E45)
        config.walkEffect = 1.0
        let simulation = ExperimentSimulator.run(config, outcomeUnits: 300)
        // 每第三个应答了的单元改成「会话结束的一击」（同一分数）：主分析集少三分之一，敏感性照收。
        var changed = 0
        var units: [ExperimentUnit] = []
        for (index, unit) in simulation.units.enumerated() {
            guard unit.answeredPrompt, index % 3 == 0, let rating = unit.rating else {
                units.append(unit)
                continue
            }
            var copy = AnalysisFixture.replacingWalk(unit, pWalk: unit.pWalk, walkBeforeHigh: unit.walkBeforeHigh)
            copy.rating = nil
            copy.promptAnswered = nil
            copy.recordRating(rating, source: .sessionEnd, at: unit.plannedEnd.addingTimeInterval(120), delayMinutes: 2)
            units.append(copy)
            changed += 1
        }
        #expect(changed > 50)
        var edited = simulation
        edited.units = units
        let analysis = ExperimentAnalyzer.analyze(edited.inputs(), asOf: Self.asOf)
        let rating = try #require(analysis.rating)
        let sensitivity = try #require(analysis.ratingSensitivity)
        #expect(sensitivity.outcome == .ratingSensitivity)
        #expect(sensitivity.n == rating.n + changed + simulation.units.filter { $0.rating != nil && !$0.answeredPrompt && ($0.effectiveMinutes ?? 0) >= 10 }.count)
        #expect(sensitivity.states.isEmpty, "敏感性分析不出态")
        #expect(Set(sensitivity.directions.keys) == Set(ExperimentFactor.allCases))
        #expect(Set(rating.states.keys) == Set(ExperimentFactor.allCases) && rating.directions.isEmpty)
        // 投票只读主结局：敏感性再强也不进生命周期（`ExperimentLifecycle.vote` 的输入是 `analysis.rating`）。
        #expect(ExperimentFactor.allCases.allSatisfy { ExperimentLifecycle.vote(analysis.ratingSensitivity, factor: $0) == 0 })
    }

    @Test("Experiment 1.1.0 在全部单元都被提示且应答的数据上与 1.0.0 的点估计逐位相同（主分析 = 旧口径的全部自评）")
    func identicalToLegacyWhenAllAnswered() throws {
        // 金标准夹具：全部被提示、窗内应答（AnalysisGoldenTests 的数值是 1.0.0 时从 Python 抄的，照样通过）。
        let golden = AnalysisFixture.build(AnalysisGoldenTests.table)
        let goldenAnalysis = ExperimentAnalyzer.analyze(
            golden.inputs(nextCycleDeviation: AnalysisGoldenTests.nextDeviation, morningDeviation: AnalysisGoldenTests.morningDeviation),
            asOf: Self.asOf
        )
        let rating = try #require(goldenAnalysis.rating)
        let legacy = try #require(goldenAnalysis.ratingSensitivity)
        #expect(rating.n == legacy.n && rating.main == legacy.main && rating.interaction == legacy.interaction)
        #expect(rating.recent == legacy.recent && rating.decaying == legacy.decaying && rating.latestUnitStart == legacy.latestUnitStart)

        // 模拟数据：去掉不可能被提示的末段（兜底截断、后面没有走动段），其余单元全部应答 → 两个口径逐位相同。
        var config = ExperimentSimulator.Configuration(seed: 0x11_0000)
        config.walkEffect = 0.4
        var simulation = ExperimentSimulator.run(config, outcomeUnits: 360)
        simulation.units = simulation.units.filter { $0.promptDecision != nil }
        let analysis = ExperimentAnalyzer.analyze(simulation.inputs(), asOf: Self.asOf)
        let simulated = try #require(analysis.rating)
        let simulatedLegacy = try #require(analysis.ratingSensitivity)
        #expect(simulated.n == simulatedLegacy.n && simulated.main == simulatedLegacy.main)
        #expect(analysis.analysisTag == "analysis-v2")
    }

    // MARK: - 有效性门

    @Test("诊断：完成率与应答率按臂正确计数（只数在实验里、有提示决定、除过短外合格、读段开始了的单元）")
    func attritionCountsByArm() throws {
        var specs: [Spec] = []
        // 间隔高臂：4 个开始的读段，3 个读到走动段开始，其中 2 个窗内应答。
        specs.append(Spec(day: 0, session: 1, k: 1, intervalHigh: true))
        specs.append(Spec(day: 0, session: 1, k: 2, intervalHigh: true))
        specs.append(Spec(day: 0, session: 1, k: 3, intervalHigh: true, source: .sessionEnd))
        specs.append(Spec(day: 0, session: 1, k: 4, intervalHigh: true, completed: false, effective: 12, source: .sessionEnd, ratingOffset: -60 * 13))
        // 间隔低臂：3 个开始的读段，1 个读到，没应答；一个不足 10 分钟也算开始（过短本身就是没读完）。
        specs.append(Spec(day: 1, session: 2, k: 1, intervalHigh: false, source: nil))
        specs.append(Spec(day: 1, session: 2, k: 2, intervalHigh: false, completed: false, effective: 20, source: nil))
        specs.append(Spec(day: 1, session: 2, k: 3, intervalHigh: false, completed: false, effective: 4, source: nil))
        // 不数：读段没开始、不在实验里、没有提示决定、兜底截断、EXOGENOUS 日。
        specs.append(Spec(day: 1, session: 2, k: 4, intervalHigh: false, completed: false, effective: 0, source: nil))
        specs.append(Spec(day: 2, session: 3, k: 1, walkHigh: nil, intervalHigh: nil))
        specs.append(Spec(day: 2, session: 3, k: 2, intervalHigh: false, prompted: nil))
        specs.append(Spec(day: 3, session: 4, k: 1, intervalHigh: true, truncated: true))
        specs.append(Spec(day: 4, session: 5, k: 1, intervalHigh: false))
        let diagnostics = ExperimentAnalyzer.analyze(Self.inputs(specs.map(Self.unit), exogenousDays: [4]), asOf: Self.asOf).attrition
        let interval = try #require(diagnostics[.readingInterval])
        #expect(interval.completionByArm.high == Proportion(successes: 3, trials: 4))
        #expect(interval.completionByArm.low == Proportion(successes: 1, trials: 3))
        #expect(interval.responseByArm.high == Proportion(successes: 2, trials: 3))
        #expect(interval.responseByArm.low == Proportion(successes: 0, trials: 1))
        #expect(!interval.blocksConclusion, "这么少的单元置信序列必含 0")
        #expect(Set(diagnostics.keys) == Set(ExperimentFactor.allCases))
        // 走动因子：臂都是高（Spec 缺省 walkHigh = true），低臂没有单元 → 差的置信序列是整段 [−1, 1]，不挡。
        let walk = try #require(diagnostics[.walkLength])
        #expect(walk.completionByArm.low.trials == 0 && walk.completionDifferenceCS == -1...1 && !walk.blocksConclusion)
    }

    @Test("诊断：差 0.2 且 n 足够 → blocksConclusion；同样的差、n 太小不挡；差不到 0.10 即使置信序列排除 0 也不挡；应答率之差同样能挡")
    func attritionGateBlocksOnLargeDifference() {
        func pair(_ high: (Int, Int), _ low: (Int, Int)) -> ArmProportions {
            ArmProportions(high: Proportion(successes: high.0, trials: high.1), low: Proportion(successes: low.0, trials: low.1))
        }
        let big = pair((360, 400), (280, 400))                 // 0.90 对 0.70
        #expect(big.difference.map { abs($0 - 0.2) < 1e-12 } == true)
        #expect(!big.differenceConfidenceSequence.contains(0) && big.differs)
        let small = pair((9, 10), (7, 10))
        #expect(small.differenceConfidenceSequence.contains(0) && !small.differs)
        let slight = pair((15_000, 20_000), (14_000, 20_000))  // 0.75 对 0.70：置信序列排除 0，但 |差| = 0.05 ≤ 0.10
        #expect(!slight.differenceConfidenceSequence.contains(0) && !slight.differs)
        // 退化比例（全完成对全没完成）：Agresti–Caffo 调整后小样本仍含 0。
        #expect(!pair((3, 3), (0, 3)).differs)

        let even = pair((300, 400), (300, 400))
        #expect(AttritionDiagnostics(factor: .readingInterval, completionByArm: big, responseByArm: even).blocksConclusion)
        #expect(AttritionDiagnostics(factor: .readingInterval, completionByArm: even, responseByArm: big).blocksConclusion)
        #expect(!AttritionDiagnostics(factor: .readingInterval, completionByArm: even, responseByArm: even).blocksConclusion)
    }

    // MARK: - 口径与编码

    @Test("分析口径变化 → 连号与计票截止清零、定案与起点保留；同一口径照常累计")
    func analysisTagChangeResetsStreaks() {
        typealias F = LifecycleFixture
        var legacy = ExperimentLifecycleState.initial
        legacy.startedAt = F.weekStart(F.firstWeek)
        legacy.modes = [.readingInterval: .fixedHigh]
        legacy.concludedAt = [.readingInterval: F.weekStart(F.firstWeek + 3)]
        legacy.streak = [.walkLength: -1]
        legacy.votedThrough = [.walkLength: F.latestUnit(week: F.firstWeek + 4)]
        legacy.lastAnalyzedWeek = F.firstWeek + 4
        #expect(legacy.analysisTag == nil, "阶段 7 之前存的状态没有口径")

        let week = F.firstWeek + 5
        let next = ExperimentLifecycle.advance(legacy, analysis: F.analysis([.walkLength: F.harm()], week: week), weekIndex: week, now: F.weekStart(week))
        #expect(next.streak[.walkLength] == -1, "旧口径的 −1 清零后，本周（新口径）的 −1 从头计")
        #expect(next.mode(for: .walkLength) == .randomized)
        #expect(next.modes[.readingInterval] == .fixedHigh && next.concludedAt == legacy.concludedAt && next.startedAt == legacy.startedAt)
        #expect(next.analysisTag == Experiment.analysisTag)
        #expect(next.votedThrough[.walkLength] == F.latestUnit(week: week))

        // 同一口径：下一周再 −1 → 连续两周 → 固定少动。
        let after = ExperimentLifecycle.advance(next, analysis: F.analysis([.walkLength: F.harm()], week: week + 1), weekIndex: week + 1, now: F.weekStart(week + 1))
        #expect(after.mode(for: .walkLength) == .fixedLow)

        // 口径不变时（已在新口径下）不清零：同一旧状态若已记新口径，本周直接凑满两周。
        var sameTag = legacy
        sameTag.analysisTag = Experiment.analysisTag
        let concluded = ExperimentLifecycle.advance(sameTag, analysis: F.analysis([.walkLength: F.harm()], week: week), weekIndex: week, now: F.weekStart(week))
        #expect(concluded.mode(for: .walkLength) == .fixedLow)
    }

    @Test("旧 experimentAnalysis 事件（没有口径、门、敏感性三个键）解码：口径 analysis-v1、门为空、敏感性 nil；新事件往返")
    func legacyAnalysisDecodes() throws {
        let analysis = ExperimentAnalyzer.analyze(
            ExperimentSimulator.run(ExperimentSimulator.Configuration(seed: 0xA11), outcomeUnits: 120).inputs(), asOf: Self.asOf
        )
        #expect(!analysis.attrition.isEmpty && analysis.ratingSensitivity != nil)
        let data = try ExperimentCodec.encode(analysis)
        #expect(try ExperimentCodec.decode(ExperimentAnalysis.self, from: data) == analysis)
        #expect(try ExperimentCodec.encode(analysis) == data, "规范编码逐字节相同")
        let text = try #require(String(data: data, encoding: .utf8))
        #expect(text.contains("\"analysisTag\":\"analysis-v2\"") && text.contains("\"attrition\":{\"readingInterval\":"))

        var legacy = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in ["analysisTag", "attrition", "ratingSensitivity"] {
            legacy.removeValue(forKey: key)
        }
        let decoded = try ExperimentCodec.decode(ExperimentAnalysis.self, from: JSONSerialization.data(withJSONObject: legacy))
        #expect(decoded.analysisTag == ExperimentAnalysis.legacyAnalysisTag && decoded.analysisTag == "analysis-v1")
        #expect(decoded.attrition.isEmpty && decoded.ratingSensitivity == nil)
        #expect(decoded.rating == analysis.rating && decoded.moderators == analysis.moderators)
    }
}
