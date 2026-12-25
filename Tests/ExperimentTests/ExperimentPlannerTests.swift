import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

@Suite("会话计划：每对节奏、读段单元、不随机化的情形（规格 9.2）")
struct ExperimentPlannerTests {
    private func plan(_ context: ExperimentContext, sessionID: UUID = ExperimentFixture.sessionID) -> SessionPlan {
        ExperimentPlanner.plan(sessionID: sessionID, start: ExperimentFixture.start, context: context)
    }

    private func segments(_ plan: SessionPlan) -> [Segment] {
        FocusSessionMachine.plannedSegments(kind: .reading, start: ExperimentFixture.start, rhythms: plan.rhythms)
    }

    private func draw(_ pair: Int, _ factor: ExperimentFactor, sessionID: UUID = ExperimentFixture.sessionID) -> Bool {
        ArmRandomizer.isHigh(seed: ExperimentFixture.seed, sessionID: sessionID, pairIndex: pair, factor: factor, p: ExperimentConstants.probability)
    }

    @Test("计划：读书会话按每对节奏预排，段表与 plannedSegments(rhythms:) 一致")
    func readingPlanFollowsPairRhythms() throws {
        let context = ExperimentFixture.context()
        let result = plan(context)
        #expect(result.rhythms.count == ExperimentConstants.pairsPerSession)
        #expect(result.experimentTag == Experiment.protocolTag)
        // 第 i 对 = (读段：间隔因子的抽样, 走动：走动因子的抽样); the first pair's reading is the day's own length (`rhythm-2x2-v2`).
        for (pair, rhythm) in result.rhythms.enumerated() {
            #expect(rhythm.readingMinutes == (pair == 0 ? 40 : draw(pair, .readingInterval) ? 25 : 50))
            #expect(rhythm.walkingMinutes == (draw(pair, .walkLength) ? 10 : 5))
        }
        // 单元 = 段表里的读段，逐个对上起止。
        let readings = segments(result).filter { $0.kind == .reading }
        #expect(!readings.isEmpty)
        #expect(result.units.count == readings.count)
        for (k, unit) in result.units.enumerated() {
            #expect(unit.sessionID == ExperimentFixture.sessionID)
            #expect(unit.readingIndex == k)
            #expect(unit.unitID == "6F0C5B1E-0000-4000-8000-00000000A001#\(k)")
            #expect(unit.plannedStart == readings[k].start)
            #expect(unit.plannedEnd == readings[k].end)
            #expect(unit.assignedReadingMinutes == result.rhythms[k].readingMinutes)
            #expect(unit.pInterval == (k == 0 ? nil : 0.5))
            #expect(unit.intervalHigh == (k == 0 ? nil : draw(k, .readingInterval)))
            #expect(unit.pWalk == (k == 0 ? nil : 0.5))
            #expect(unit.skipReason == nil)
            #expect(unit.statusTier == .steady)
            #expect(unit.cycleID == ExperimentFixture.cycleID)
            #expect(unit.labelsAtStart == ["LATE", "WEEKEND"])
            #expect(unit.isRestDay == true)
            #expect(unit.effectiveMinutes == nil && unit.rating == nil && unit.hrElevationBPM == nil)
        }
        // 可重放：同一输入逐位同一计划；换一个种子计划跟着变（6 对 × 2 因子全同的概率 2⁻¹²）。
        #expect(plan(context) == result)
        #expect(plan(ExperimentFixture.context(seed: ExperimentFixture.seed ^ 0xFFFF)) != result)
    }

    /// What the focus button promises ("Focus 40 min", D-UI-25; `docs/plans/2026-12-25-focus-first-stretch.md`): its minutes come from
    /// `PersonalRhythm.resolve`, the first stretch from the planner, and the two are one length on every day and in every state of the
    /// comparison. 64 sessions, so that a draw could not agree by chance.
    @Test("The first stretch has the day's own length, the one the button names: every tier, every mode of both factors, own times, comparison off")
    func firstStretchIsTheDaysOwnLength() throws {
        let tiers: [StatusTier?] = [.go, .steady, .care, .recover, nil]
        let own = Rhythm(readingMinutes: 35, walkingMinutes: 7)
        for tier in tiers {
            for interval in FactorMode.allCases {
                for walk in FactorMode.allCases {
                    let modes: [ExperimentFactor: FactorMode] = [.readingInterval: interval, .walkLength: walk]
                    let table: Rhythm = PersonalRhythm.personalDefault(tier: tier, modes: modes)
                    let named: Int = PersonalRhythm.resolve(tier: tier, userOverrides: RhythmOverrides(), modes: modes).readingMinutes
                    for n in 0..<64 {
                        let units = plan(
                            ExperimentFixture.context(tier: tier, tableRhythm: table, factorModes: modes), sessionID: ExperimentFixture.sessionID(n)
                        ).units
                        #expect(units.first?.assignedReadingMinutes == named)
                    }
                    let off = plan(ExperimentFixture.context(enabled: false, tier: tier, tableRhythm: table, factorModes: modes))
                    #expect(off.units.first?.assignedReadingMinutes == named)
                }
            }
        }
        let mine = plan(ExperimentFixture.context(userOverride: own))
        #expect(mine.units.first?.assignedReadingMinutes == 35)
        // Drawn is what comes after it: over the 64 sessions both lengths and both walks turn up.
        let later = (0..<64).map { plan(ExperimentFixture.context(), sessionID: ExperimentFixture.sessionID($0)).rhythms }
        #expect(Set(later.map { $0[1].readingMinutes }) == [25, 50])
        #expect(Set(later.map { $0[0].walkingMinutes }) == [5, 10])
    }

    /// The morning's settlement can turn the hill between the button's reading of it and the press: "Focus 40 min" then starts 40 minutes on
    /// a day whose own length is 25. That stretch has no level, whatever the factor's mode, and nothing else in the plan moves.
    @Test("The first stretch is as long as the button said when it was pressed, though the day's own length has changed since; the rest of the plan stays")
    func firstStretchKeepsWhatTheButtonSaid() throws {
        for interval in FactorMode.allCases {
            let modes: [ExperimentFactor: FactorMode] = [.readingInterval: interval]
            let table: Rhythm = PersonalRhythm.personalDefault(tier: .recover, modes: modes)
            let own = plan(ExperimentFixture.context(tier: .recover, tableRhythm: table, factorModes: modes))
            let said = plan(ExperimentFixture.context(tier: .recover, tableRhythm: table, factorModes: modes, firstReadingMinutes: 40))
            #expect(own.rhythms[0].readingMinutes != 40)
            #expect(said.rhythms[0] == Rhythm(readingMinutes: 40, walkingMinutes: own.rhythms[0].walkingMinutes), "\(interval)")
            #expect(Array(said.rhythms.dropFirst()) == Array(own.rhythms.dropFirst()) && said.experimentTag == own.experimentTag)
            let first = try #require(said.units.first)
            #expect(first.assignedReadingMinutes == 40 && first.intervalHigh == nil && first.pInterval == nil, "\(interval)")
            #expect(said.units.dropFirst().first?.carryIntervalHigh == nil, "\(interval)")
            // The same number as the day's own is the same plan, a settled comparison's level included.
            let same = plan(ExperimentFixture.context(
                tier: .recover, tableRhythm: table, factorModes: modes, firstReadingMinutes: table.readingMinutes
            ))
            #expect(same == own, "\(interval)")
        }
        // Nothing drawn (the comparison off, an alert, their own times): the first stretch as said, the rest the day's.
        for context in [
            ExperimentFixture.context(enabled: false, tier: .recover, firstReadingMinutes: 40),
            ExperimentFixture.context(tier: .recover, acute: true, firstReadingMinutes: 40),
            ExperimentFixture.context(tier: .recover, userOverride: FocusConstants.Rhythms.recover, firstReadingMinutes: 40),
        ] {
            let result = plan(context)
            #expect(result.rhythms == FocusConstants.Rhythms.recover.pairs(ExperimentConstants.pairsPerSession, firstReadingMinutes: 40))
            #expect(result.units.first?.assignedReadingMinutes == 40 && result.units.dropFirst().first?.assignedReadingMinutes == 25)
            #expect(result.units.allSatisfy { $0.pInterval == nil && $0.skipReason != nil } && result.experimentTag == nil)
        }
        // A workout has no stretches: nothing to hold to.
        let workout = plan(ExperimentFixture.context(kind: .exercise, firstReadingMinutes: 25))
        #expect(workout == plan(ExperimentFixture.context(kind: .exercise)))
    }

    @Test("计划：运动会话无单元、无标签")
    func exerciseSessionHasNoUnits() {
        let result = plan(ExperimentFixture.context(kind: .exercise, tier: .care))
        #expect(result.units.isEmpty)
        #expect(result.experimentTag == nil)
        #expect(result.rhythms == Array(repeating: FocusConstants.Rhythms.care, count: ExperimentConstants.pairsPerSession))
        #expect(ExperimentPlanner.skipReason(for: ExperimentFixture.context(kind: .exercise)) == .exerciseSession)
    }

    @Test("计划：急性候选日不随机化、用表节奏、单元带 skipReason")
    func acuteCandidateDaySkips() {
        let context = ExperimentFixture.context(tier: .recover, acute: true)
        let result = plan(context)
        #expect(result.rhythms == Array(repeating: FocusConstants.Rhythms.recover, count: ExperimentConstants.pairsPerSession))
        #expect(result.experimentTag == nil)
        // 表节奏 25/10：读段在 0、35、70、105、140、175 分钟开始，末段截到兜底只剩 5 分钟——单元照出。
        let readings = FocusSessionMachine.plannedSegments(kind: .reading, start: ExperimentFixture.start, rhythms: [FocusConstants.Rhythms.recover])
            .filter { $0.kind == .reading }
        #expect(result.units.count == readings.count)
        #expect(result.units.map(\.plannedStart) == readings.map(\.start))
        for unit in result.units {
            #expect(unit.skipReason == .acuteCandidate)
            #expect(unit.pWalk == nil && unit.pInterval == nil)
            #expect(unit.walkBeforeHigh == nil && unit.intervalHigh == nil)
            #expect(unit.carryWalkHigh == nil && unit.carryIntervalHigh == nil)
            #expect(unit.assignedReadingMinutes == 25)
            #expect(unit.walkBeforeMinutes == (unit.readingIndex == 0 ? nil : 10))
        }
        // 跳过时计划与种子无关。
        #expect(plan(ExperimentFixture.context(seed: 42, tier: .recover, acute: true)) == result)
    }

    @Test("计划：用户覆盖该档时用覆盖节奏、不随机化")
    func userOverrideSkips() {
        let override = Rhythm(readingMinutes: 35, walkingMinutes: 7)
        let result = plan(ExperimentFixture.context(tier: .go, userOverride: override))
        #expect(result.rhythms == Array(repeating: override, count: ExperimentConstants.pairsPerSession))
        #expect(result.experimentTag == nil)
        #expect(!result.units.isEmpty)
        #expect(result.units.allSatisfy { $0.skipReason == .userOverride && $0.pWalk == nil && $0.pInterval == nil })
        #expect(result.units.allSatisfy { $0.assignedReadingMinutes == 35 })
        #expect(result.units.dropFirst().allSatisfy { $0.walkBeforeMinutes == 7 })
        // 急性候选日也照用户覆盖（跳过时整对 = explicit ?? override ?? table），原因记急性。
        let acute = plan(ExperimentFixture.context(tier: .go, acute: true, userOverride: override))
        #expect(acute.rhythms.allSatisfy { $0 == override })
        #expect(acute.units.allSatisfy { $0.skipReason == .acuteCandidate })
    }

    @Test("计划：实验关闭与显式节奏同样跳过；显式节奏优先于用户覆盖")
    func disabledAndExplicitSkip() {
        let disabled = plan(ExperimentFixture.context(enabled: false, tier: .care))
        #expect(disabled.rhythms.allSatisfy { $0 == FocusConstants.Rhythms.care })
        #expect(disabled.units.allSatisfy { $0.skipReason == .disabled && $0.pInterval == nil })
        #expect(disabled.experimentTag == nil)

        let explicit = Rhythm(readingMinutes: 45, walkingMinutes: 6)
        let shortcut = plan(ExperimentFixture.context(userOverride: Rhythm(readingMinutes: 35, walkingMinutes: 7), explicitRhythm: explicit))
        #expect(shortcut.rhythms.allSatisfy { $0 == explicit })
        #expect(shortcut.units.allSatisfy { $0.skipReason == .explicitRhythm })
        #expect(shortcut.experimentTag == nil)
    }

    @Test("计划：一个因子已固定、另一个仍随机（p 分别为 1 与 0.5）")
    func oneFactorFixedOtherRandomized() {
        let walkWon = plan(ExperimentFixture.context(factorModes: [.walkLength: .fixedHigh]))
        #expect(walkWon.experimentTag == Experiment.protocolTag)
        #expect(walkWon.rhythms.allSatisfy { $0.walkingMinutes == 10 })
        for (pair, rhythm) in walkWon.rhythms.enumerated() {
            #expect(rhythm.readingMinutes == (pair == 0 ? 40 : draw(pair, .readingInterval) ? 25 : 50))
        }
        for unit in walkWon.units {
            #expect(unit.pInterval == (unit.readingIndex == 0 ? nil : 0.5))
            #expect(unit.pWalk == (unit.readingIndex == 0 ? nil : 1))
            #expect(unit.walkBeforeHigh == (unit.readingIndex == 0 ? nil : true))
            #expect(unit.skipReason == nil)
        }

        // 间隔因子固定为低（50 分钟）：p = 0，走动照常随机。
        let intervalLost = plan(ExperimentFixture.context(factorModes: [.readingInterval: .fixedLow]))
        #expect(intervalLost.rhythms.allSatisfy { $0.readingMinutes == 50 })
        #expect(intervalLost.units.allSatisfy { $0.pInterval == 0 && $0.intervalHigh == false })
        #expect(intervalLost.units.dropFirst().allSatisfy { $0.pWalk == 0.5 })

        // 回表（一年未结论）：该因子取表值、p 与水平为 nil；缓坡表走动 5 分钟。
        let walkTable = plan(ExperimentFixture.context(tier: .steady, factorModes: [.walkLength: .tableDefault]))
        #expect(walkTable.rhythms.allSatisfy { $0.walkingMinutes == FocusConstants.Rhythms.steady.walkingMinutes })
        #expect(walkTable.units.allSatisfy { $0.pWalk == nil && $0.walkBeforeHigh == nil })
        #expect(walkTable.units.dropFirst().allSatisfy { $0.pInterval == 0.5 } && walkTable.units.first?.pInterval == nil)
        #expect(walkTable.experimentTag == Experiment.protocolTag)

        // 两个因子都已结论：不再有随机化，没有协议标签，但也不是「跳过」。
        let bothConcluded = plan(ExperimentFixture.context(factorModes: [.walkLength: .fixedHigh, .readingInterval: .tableDefault]))
        #expect(bothConcluded.experimentTag == nil)
        #expect(bothConcluded.units.allSatisfy { $0.skipReason == nil })
        #expect(bothConcluded.rhythms.allSatisfy { $0 == Rhythm(readingMinutes: FocusConstants.Rhythms.steady.readingMinutes, walkingMinutes: 10) })
    }

    @Test("计划：W_k 取第 k−1 对的走动，carry 取上一单元的处理")
    func walkBeforeComesFromPreviousPair() throws {
        // 找一个在出了单元的读段里、相邻两对走动抽样不同的会话，变异「W_k 取第 k 对」才看得出来（确定性搜索，不靠运气）。
        let sessionID = try #require((0..<64).lazy.map(ExperimentFixture.sessionID).first { id in
            let units = plan(ExperimentFixture.context(), sessionID: id).units.count
            guard units > 1 else { return false }
            return (1..<units).contains { draw($0 - 1, .walkLength, sessionID: id) != draw($0, .walkLength, sessionID: id) }
        })
        let result = plan(ExperimentFixture.context(), sessionID: sessionID)
        let all = segments(result)
        let readingPositions = all.indices.filter { all[$0].kind == .reading }
        #expect(readingPositions.count == result.units.count)

        let first = try #require(result.units.first)
        #expect(first.walkBeforeMinutes == nil && first.walkBeforeHigh == nil && first.pWalk == nil)
        #expect(first.carryWalkHigh == nil && first.carryIntervalHigh == nil)

        for k in 1..<result.units.count {
            let unit = result.units[k]
            let walkSegment = all[readingPositions[k] - 1]
            #expect(walkSegment.kind == .walking)
            // 紧挨在读段 k 前面的走动段 = 第 k − 1 对的走动。
            #expect(unit.walkBeforeHigh == draw(k - 1, .walkLength, sessionID: sessionID))
            #expect(unit.walkBeforeMinutes == Int(walkSegment.minutes))
            #expect(unit.walkBeforeMinutes == result.rhythms[k - 1].walkingMinutes)
            // A_{k−1} = 上一单元的处理 (W_{k−1}, I_{k−1})。
            #expect(unit.carryWalkHigh == result.units[k - 1].walkBeforeHigh)
            #expect(unit.carryIntervalHigh == result.units[k - 1].intervalHigh)
            #expect(unit.carryIntervalHigh == (k == 1 ? nil : draw(k - 1, .readingInterval, sessionID: sessionID)), "the first stretch is not drawn")
        }
        // k = 1 的走动 carry 是 W_0，读段 0 前面没有走动。
        if result.units.count > 1 {
            #expect(result.units[1].carryWalkHigh == nil)
        }
    }

    @Test("计划：兜底截断的读段仍出单元")
    func timeoutTruncatedReadingStillHasUnit() throws {
        // 两因子都固定为低 → 50/5：读段 0–50、55–105、110–160、165–180（末段截到兜底只剩 15 分钟）。
        let result = plan(ExperimentFixture.context(factorModes: [.walkLength: .fixedLow, .readingInterval: .fixedLow]))
        #expect(result.units.count == 4)
        let last = try #require(result.units.last)
        #expect(last.plannedStart == ExperimentFixture.at(165))
        #expect(last.plannedEnd == ExperimentFixture.at(180))
        #expect(last.assignedReadingMinutes == 50)
        // 合格与否在分析时判：这一段整场跑满也会被兜底截断。
        let session = ExperimentFixture.endedReadingSession(rhythms: result.rhythms, endMinutes: 200)
        let segment = Segment(kind: .reading, start: last.plannedStart, end: last.plannedEnd)
        #expect(!FocusSessionMachine.isEligibleReadingSegment(segment, session: session))
    }

    @Test("计划：超出预抽 6 对的读段不在实验里（段表复用最后一对的节奏，不是独立抽样）")
    func readingsBeyondDrawnPairsAreOutsideExperiment() throws {
        // 回表的间隔因子取一个 10 分钟的表读段：每对只有 15 或 20 分钟，3 小时要 9–12 对。
        let context = ExperimentFixture.context(
            tableRhythm: Rhythm(readingMinutes: 10, walkingMinutes: 5), factorModes: [.readingInterval: .tableDefault]
        )
        let result = plan(context)
        let pairs = ExperimentConstants.pairsPerSession
        #expect(result.units.count > pairs + 1)
        for unit in result.units {
            let k = unit.readingIndex
            // 读段 k 前的走动是第 k − 1 对：k − 1 < 6 才是预抽的独立抽样。
            #expect(unit.pWalk == ((k >= 1 && k - 1 < pairs) ? 0.5 : nil))
            #expect(unit.walkBeforeHigh == ((k >= 1 && k - 1 < pairs) ? draw(k - 1, .walkLength) : nil))
            #expect(unit.pInterval == nil)
        }
        // 段表仍是 plannedSegments 的：超出部分复用第 6 对的节奏。
        let readings = segments(result).filter { $0.kind == .reading }
        #expect(result.units.map(\.plannedStart) == readings.map(\.start))
        let lastRhythm = try #require(result.rhythms.last)
        #expect(result.units.dropFirst(pairs + 1).allSatisfy { $0.walkBeforeMinutes == lastRhythm.walkingMinutes })
    }
}
