import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

/// 走动段开始的一键自评提示（阶段 7 计划 Task 8，裁定 R-P7-9、R-P7-10；审计第 6 项、缺陷 2）：提示决定与臂独立（MCAR）、
/// 提示时刻 = 走动段开始、会话在读段中结束的单元不被提示、应答窗与来源、首击为准、旧单元解码。
@Suite("走动段开始的提示：与臂无关、提示时刻、完成与应答（阶段 7 Task 8）")
struct SegmentPromptTests {
    private static let modeSets: [[ExperimentFactor: FactorMode]] = [
        [:],
        [.walkLength: .fixedHigh, .readingInterval: .fixedHigh],
        [.walkLength: .fixedLow, .readingInterval: .fixedLow],
        [.walkLength: .fixedHigh, .readingInterval: .fixedLow],
        [.walkLength: .fixedLow, .readingInterval: .fixedHigh],
    ]

    private static func plan(_ counter: Int, modes: [ExperimentFactor: FactorMode], promptsEnabled: Bool = true) -> SessionPlan {
        let context = ExperimentContext(
            enabled: true, seed: ExperimentFixture.seed, kind: .reading, statusTier: .steady, acuteCandidateActive: false,
            userOverride: nil, explicitRhythm: nil, tableRhythm: Rhythm.standard(for: .steady), factorModes: modes,
            cycleID: ExperimentFixture.cycleID, dayLabels: [], isRestDay: false, segmentPromptsEnabled: promptsEnabled
        )
        return ExperimentPlanner.plan(sessionID: ExperimentFixture.sessionID(counter), start: ExperimentFixture.start, context: context)
    }

    // MARK: - 与臂无关

    @Test("提示决定与臂无关：同一会话号与读段号，换臂（五种因子模式、段表时刻随之变）决定不变；π = 0.5 时也不变")
    func decisionIgnoresArms() throws {
        for counter in 0..<200 {
            let plans = Self.modeSets.map { Self.plan(counter, modes: $0) }
            let promptable = try #require(plans.map { $0.units.filter { $0.promptDecision != nil }.count }.min())
            #expect(promptable >= 3)
            for k in 0..<promptable {
                let decisions = try plans.map { try #require($0.units[k].promptDecision) }
                #expect(Set(decisions.map(\.prompted)) == [true], "π = 1：每个读段都提示，任何臂")
                #expect(Set(decisions.map(\.probability)) == [ExperimentConstants.Prompt.probability])
                #expect(decisions.allSatisfy { $0.unitID == "\(ExperimentFixture.sessionID(counter).uuidString)#\(k)" })
            }
            // π = 0.5：决定只看 (种子, 会话, 读段)；换臂只挪提示时刻，抽签结果不变。
            for k in 0..<promptable {
                let draws = plans.map { plan in
                    SegmentPromptPolicy.decide(
                        sessionID: ExperimentFixture.sessionID(counter), readingIndex: k,
                        walkStart: plan.units[k].plannedEnd, seed: ExperimentFixture.seed, probability: 0.5
                    ).prompted
                }
                #expect(Set(draws).count == 1)
            }
        }
    }

    @Test("π = 1：每个读段都 prompted；π = 0.5：10⁴ 个读段的比例 ≈ 0.5（±3 SE）；π = 0 恒不提示")
    func promptProbability() {
        var prompted = 0
        var always = true
        var never = true
        let n = 10_000
        for index in 0..<n {
            let session = ExperimentFixture.sessionID(index / 5)
            let k = index % 5
            let walkStart = ExperimentFixture.at(Double(k) * 55 + 50)
            always = always && SegmentPromptPolicy.decide(sessionID: session, readingIndex: k, walkStart: walkStart, seed: ExperimentFixture.seed).prompted
            never = never && !SegmentPromptPolicy.decide(
                sessionID: session, readingIndex: k, walkStart: walkStart, seed: ExperimentFixture.seed, probability: 0
            ).prompted
            if SegmentPromptPolicy.decide(sessionID: session, readingIndex: k, walkStart: walkStart, seed: ExperimentFixture.seed, probability: 0.5).prompted {
                prompted += 1
            }
        }
        #expect(always && never)
        let rate = Double(prompted) / Double(n)
        #expect(abs(rate - 0.5) <= 3 * (0.25 / Double(n)).squareRoot(), "比例 \(rate)")
    }

    @Test("提示流与臂流独立：同一读段的提示均匀数与该段各臂均匀数的相关 ≈ 0（|r| ≤ 3/√N）；π = 0.5 时按臂的提示率之差 ≈ 0")
    func promptStreamIndependentOfArmStream() {
        let n = 10_000
        var prompt: [Double] = []
        var ownInterval: [Double] = []
        var walkBefore: [Double] = []
        var walkAfter: [Double] = []
        var promptedByArm = (high: (x: 0, n: 0), low: (x: 0, n: 0))
        for index in 0..<n {
            let session = ExperimentFixture.sessionID(index / 5)
            let k = index % 5 + 1
            let u = ArmRandomizer.promptUniform(seed: ExperimentFixture.seed, sessionID: session, readingIndex: k)
            prompt.append(u)
            ownInterval.append(ArmRandomizer.uniform(seed: ExperimentFixture.seed, sessionID: session, pairIndex: k, factor: .readingInterval))
            walkBefore.append(ArmRandomizer.uniform(seed: ExperimentFixture.seed, sessionID: session, pairIndex: k - 1, factor: .walkLength))
            walkAfter.append(ArmRandomizer.uniform(seed: ExperimentFixture.seed, sessionID: session, pairIndex: k, factor: .walkLength))
            let high = ArmRandomizer.isHigh(
                seed: ExperimentFixture.seed, sessionID: session, pairIndex: k, factor: .readingInterval, p: ExperimentConstants.probability
            )
            let prompted = u < 0.5
            if high {
                promptedByArm.high.n += 1
                if prompted { promptedByArm.high.x += 1 }
            } else {
                promptedByArm.low.n += 1
                if prompted { promptedByArm.low.x += 1 }
            }
        }
        let bound = 3 / Double(n).squareRoot()
        for arm in [ownInterval, walkBefore, walkAfter] {
            let r = Self.correlation(prompt, arm)
            #expect(abs(r) <= bound, "r = \(r)")
        }
        let highRate = Double(promptedByArm.high.x) / Double(promptedByArm.high.n)
        let lowRate = Double(promptedByArm.low.x) / Double(promptedByArm.low.n)
        let se = (0.25 / Double(promptedByArm.high.n) + 0.25 / Double(promptedByArm.low.n)).squareRoot()
        #expect(abs(highRate - lowRate) <= 3 * se)
        // 提示流的计数器位与臂流不相交（最高位）。
        #expect(ArmRandomizer.promptStreamBit == 1 << 63)
    }

    private static func correlation(_ x: [Double], _ y: [Double]) -> Double {
        let n = Double(x.count)
        let mx = x.reduce(0, +) / n
        let my = y.reduce(0, +) / n
        var sxy = 0.0
        var sxx = 0.0
        var syy = 0.0
        for (a, b) in zip(x, y) {
            sxy += (a - mx) * (b - my)
            sxx += (a - mx) * (a - mx)
            syy += (b - my) * (b - my)
        }
        return sxy / (sxx * syy).squareRoot()
    }

    // MARK: - 提示时刻

    @Test("提示时刻 = 走动段开始 = 读段计划终点 = 走动通知时刻；兜底截断、后面没有走动段的末段没有提示决定")
    func promptTimeIsWalkStart() throws {
        for modes in Self.modeSets {
            let plan = Self.plan(7, modes: modes)
            let session = FocusSessionState(
                id: ExperimentFixture.sessionID(7), kind: .reading, start: ExperimentFixture.start, rhythm: plan.rhythms[0],
                statusTier: .steady,
                plannedSegments: FocusSessionMachine.plannedSegments(kind: .reading, start: ExperimentFixture.start, rhythms: plan.rhythms)
            )
            let decisions = plan.units.compactMap(\.promptDecision)
            #expect(decisions.map(\.walkStart) == FocusSessionMachine.transitionTimes(session))
            for unit in plan.units {
                if let decision = unit.promptDecision {
                    #expect(decision.walkStart == unit.plannedEnd)
                }
            }
        }
        // 表节奏 25/10（急性候选日跳过随机化）：读段在 0、35、…、175 分钟开始，末段 175–180 止于兜底，后面没有走动段。
        let skipped = ExperimentPlanner.plan(
            sessionID: ExperimentFixture.sessionID, start: ExperimentFixture.start,
            context: ExperimentFixture.context(tier: .recover, acute: true)
        )
        #expect(skipped.units.count == 6)
        #expect(skipped.units.prefix(5).allSatisfy { $0.promptDecision?.prompted == true }, "跳过随机化的会话照样提示")
        #expect(skipped.units[5].promptDecision == nil)
    }

    @Test("自评在设置里关掉：提示决定照写、π 记 0、不提示")
    func promptsDisabledRecordZeroProbability() {
        let plan = Self.plan(3, modes: [:], promptsEnabled: false)
        let decisions = plan.units.compactMap(\.promptDecision)
        #expect(!decisions.isEmpty)
        #expect(decisions.allSatisfy { $0.probability == 0 && !$0.prompted })
        #expect(plan.units.map(\.promptDecision?.walkStart) == Self.plan(3, modes: [:]).units.map(\.promptDecision?.walkStart))
    }

    // MARK: - 完成

    @Test("会话在读段中结束 → 该单元没被提示（readingCompleted = false）；之前的读段已完成；恰在走动段开始时结束不算完成")
    func sessionEndingMidReadingIsNotPrompted() throws {
        // 固定 50/10：读 0–50 走 –60 读 –110 走 –120 读 –170 走 –180。
        let rhythms = Array(repeating: Rhythm(readingMinutes: 50, walkingMinutes: 10), count: ExperimentConstants.pairsPerSession)
        let plan = Self.plan(11, modes: [.walkLength: .fixedHigh, .readingInterval: .fixedLow])
        #expect(plan.rhythms == rhythms)
        var session = FocusSessionState(
            id: ExperimentFixture.sessionID(11), kind: .reading, start: ExperimentFixture.start, rhythm: rhythms[0], statusTier: .steady,
            plannedSegments: FocusSessionMachine.plannedSegments(kind: .reading, start: ExperimentFixture.start, rhythms: rhythms)
        )
        FocusSessionMachine.end(&session, at: ExperimentFixture.at(70), reason: .user)
        let ended = plan.units.map { unit in
            var copy = unit
            copy.recordSessionEnd(session)
            return copy
        }
        #expect(ended.map(\.readingCompleted) == [true, false, false])
        #expect(ended.map(\.wasPrompted) == [true, false, false])
        #expect(ended.map(\.effectiveMinutes) == [50, 10, 0])

        var exact = FocusSessionState(
            id: ExperimentFixture.sessionID(11), kind: .reading, start: ExperimentFixture.start, rhythm: rhythms[0], statusTier: .steady,
            plannedSegments: session.plannedSegments
        )
        FocusSessionMachine.end(&exact, at: ExperimentFixture.at(50), reason: .user)
        var first = plan.units[0]
        first.recordSessionEnd(exact)
        #expect(first.readingCompleted == false, "截止严格晚于走动段开始才算读到")
    }

    // MARK: - 应答

    private static func promptedUnit(prompted: Bool = true, decision: Bool = true) -> ExperimentUnit {
        let base = ExperimentFixture.finishedUnit()
        return ExperimentUnit(
            sessionID: base.sessionID, readingIndex: base.readingIndex, plannedStart: base.plannedStart, plannedEnd: base.plannedEnd,
            assignedReadingMinutes: base.assignedReadingMinutes, walkBeforeMinutes: base.walkBeforeMinutes, pWalk: base.pWalk,
            pInterval: base.pInterval, walkBeforeHigh: base.walkBeforeHigh, intervalHigh: base.intervalHigh,
            carryWalkHigh: base.carryWalkHigh, carryIntervalHigh: base.carryIntervalHigh, skipReason: nil, statusTier: .steady,
            cycleID: base.cycleID, labelsAtStart: [], isRestDay: false,
            promptDecision: decision
                ? PromptDecision(unitID: base.unitID, walkStart: base.plannedEnd, probability: prompted ? 1 : 0, prompted: prompted)
                : nil,
            effectiveMinutes: 25, truncatedByTimeout: false, readingCompleted: true
        )
    }

    @Test("应答：走动段开始后 30 分钟内（两端含）的 .segmentPrompt 才算；窗外、早于走动段、会话结束的一击都不算；没被抽中的记 nil")
    func responseWindowAndSource() {
        let walkStart = Self.promptedUnit().plannedEnd
        let window = ExperimentConstants.Prompt.responseWindow
        let cases: [(source: RatingSource, offset: TimeInterval, answered: Bool)] = [
            (.segmentPrompt, 0, true),
            (.segmentPrompt, 60, true),
            (.segmentPrompt, window, true),
            (.segmentPrompt, window + 1, false),
            (.segmentPrompt, -1, false),
            (.sessionEnd, 60, false),
        ]
        for item in cases {
            var unit = Self.promptedUnit()
            let wrote = unit.recordRating(4, source: item.source, at: walkStart.addingTimeInterval(item.offset), delayMinutes: 0)
            #expect(wrote)
            #expect(unit.promptAnswered == item.answered, "\(item.source) @ +\(item.offset) s")
            #expect(unit.answeredPrompt == item.answered)
            #expect((ExperimentAnalyzer.outcomeValue(unit, .rating) != nil) == item.answered, "主结局只收窗内应答")
            #expect(ExperimentAnalyzer.outcomeValue(unit, .ratingSensitivity) == 4, "敏感性分析收任何自评")
        }
        var unpicked = Self.promptedUnit(prompted: false)
        unpicked.recordRating(3, source: .segmentPrompt, at: walkStart.addingTimeInterval(60), delayMinutes: 1)
        #expect(unpicked.promptAnswered == nil && !unpicked.answeredPrompt)
        var undecided = Self.promptedUnit(decision: false)
        undecided.recordRating(3, source: .segmentPrompt, at: walkStart.addingTimeInterval(60), delayMinutes: 1)
        #expect(undecided.promptAnswered == nil && !undecided.answeredPrompt)
        // 被抽中、窗内应答，但会话在走动段开始前已结束（提示没发到）：不进主分析集。
        var notReached = Self.promptedUnit()
        notReached.readingCompleted = false
        notReached.recordRating(3, source: .segmentPrompt, at: walkStart.addingTimeInterval(60), delayMinutes: 1)
        #expect(notReached.promptAnswered == true && !notReached.wasPrompted && !notReached.answeredPrompt)
    }

    @Test("首击为准（沿用）：已有自评时第二击什么也不写")
    func firstTapWins() {
        var unit = Self.promptedUnit()
        let walkStart = unit.plannedEnd
        let wroteFirst = unit.recordRating(2, source: .sessionEnd, at: walkStart.addingTimeInterval(30), delayMinutes: 0.5)
        #expect(wroteFirst)
        let first = unit
        let wroteSecond = unit.recordRating(5, source: .segmentPrompt, at: walkStart.addingTimeInterval(60), delayMinutes: 1)
        #expect(!wroteSecond)
        #expect(unit == first)
        #expect(unit.rating == 2 && unit.ratingSource == .sessionEnd && unit.promptAnswered == false)
    }

    // MARK: - 编码

    @Test("旧 ExperimentUnit JSON（没有提示决定、完成、应答三个键）解码：新字段 nil、其余不变；新字段往返且 nil 时不出键")
    func legacyUnitDecodes() throws {
        let plan = Self.plan(5, modes: [:])
        var unit = try #require(plan.units.first)
        #expect(unit.promptDecision != nil)
        unit.readingCompleted = true
        unit.recordRating(4, source: .segmentPrompt, at: unit.plannedEnd.addingTimeInterval(90), delayMinutes: 1.5)
        let data = try ExperimentCodec.encodeUnit(unit)
        #expect(try ExperimentCodec.decodeUnit(data) == unit)
        let text = try #require(String(data: data, encoding: .utf8))
        #expect(text.contains("\"promptAnswered\":true") && text.contains("\"readingCompleted\":true") && text.contains("\"promptDecision\":{"))

        var legacy = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        for key in ["promptDecision", "readingCompleted", "promptAnswered"] {
            legacy.removeValue(forKey: key)
        }
        let decoded = try ExperimentCodec.decodeUnit(JSONSerialization.data(withJSONObject: legacy))
        #expect(decoded.promptDecision == nil && decoded.readingCompleted == nil && decoded.promptAnswered == nil)
        #expect(decoded.unitID == unit.unitID && decoded.rating == 4 && decoded.ratingSource == .segmentPrompt)
        #expect(!decoded.answeredPrompt, "旧单元不可能被提示，不进主分析集")
        let rewritten = try #require(String(data: ExperimentCodec.encodeUnit(decoded), encoding: .utf8))
        #expect(!rewritten.contains("promptDecision") && !rewritten.contains("promptAnswered") && !rewritten.contains("readingCompleted"))
    }
}
