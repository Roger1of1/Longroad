import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

/// 实验生命周期（规格 9.2–9.4；阶段 4 计划 Task 10）：何时下结论、一年期限、已结论不复评、同周幂等、状态的持久化口径。
@Suite("实验生命周期：连续两周同号才结论、一年回表、同周幂等（规格 9.2–9.4）")
struct ExperimentLifecycleTests {
    typealias F = LifecycleFixture

    // MARK: - 下结论

    @Test("连续两周同号才结论；中间一周 observing 计数清零")
    func twoConsecutiveSameSignWeeksConclude() {
        // 第 1 周有帮助 → 计 +1、仍随机；第 2 周还在观察 → 清零；第 3、4 周连续有帮助 → 第 4 周定为高水平。
        var state = F.advance(.initial, weeks: [[.walkLength: F.helps()]])
        #expect(state.streak[.walkLength] == 1)
        #expect(state.mode(for: .walkLength) == .randomized)
        #expect(state.concludedAt.isEmpty)

        state = F.advance(state, weeks: [[.walkLength: F.observing()]], from: F.firstWeek + 1)
        #expect(state.streak[.walkLength] == nil, "中间一周不满足即清零")
        #expect(state.mode(for: .walkLength) == .randomized)

        state = F.advance(state, weeks: [[.walkLength: F.helps()]], from: F.firstWeek + 2)
        #expect(state.streak[.walkLength] == 1)
        #expect(state.mode(for: .walkLength) == .randomized, "清零后重新数：一次同号不够")

        state = F.advance(state, weeks: [[.walkLength: F.helps()]], from: F.firstWeek + 3)
        #expect(state.modes[.walkLength] == .fixedHigh)
        #expect(state.concludedAt[.walkLength] == F.weekStart(F.firstWeek + 3))
        #expect(state.streak[.walkLength] == nil, "结论后不再计数")
        #expect(state.lastAnalyzedWeek == F.firstWeek + 3)

        // 反向：连续两周「看不出差别或可能反效果」→ 固定为低水平；有帮助与反效果交替不累计（带号计数翻号即从 ∓1 重数）。
        let harm = F.advance(.initial, weeks: [[.readingInterval: F.harm()], [.readingInterval: F.harm()]])
        #expect(harm.modes[.readingInterval] == .fixedLow)
        let flipping = F.advance(.initial, weeks: [
            [.readingInterval: F.helps()], [.readingInterval: F.harm()], [.readingInterval: F.helps()],
        ])
        #expect(flipping.mode(for: .readingInterval) == .randomized)
        #expect(flipping.streak[.readingInterval] == 1)
        #expect(ExperimentLifecycle.requiredStreak == 2)
    }

    /// 裁定 R4-10-1（2026-09-24）：一周没读书时，那周的分析与上周看的是同一批数据；把它算作第二票，等于同一份证据看两遍就定案。
    /// 没有新合格单元（该因子处理列非 0 的行里最晚的单元起点不晚于上次计票时）的那一周不投票，连号计数原样保留、不清零。
    @Test("没有新合格单元的那一周不投票，连号计数不变（裁定 R4-10-1）")
    func weekWithoutNewUnitsDoesNotVote() {
        let first = F.firstWeek
        // 第 1 周有帮助 → +1；第 2 周没读书（数据停在第 1 周）、同样有帮助 → 不算第二票；第 3 周有新单元、有帮助 → 定案。
        var state = F.advance(.initial, weeks: [[.walkLength: F.helps()]])
        #expect(state.streak[.walkLength] == 1)
        #expect(state.votedThrough[.walkLength] == F.latestUnit(week: first))

        state = F.advance(state, weeks: [[.walkLength: F.stale(F.helps(), dataWeek: first)]], from: first + 1)
        #expect(state.mode(for: .walkLength) == .randomized, "同一批数据看第二遍不是第二票")
        #expect(state.streak[.walkLength] == 1, "连号计数不变")
        #expect(state.votedThrough[.walkLength] == F.latestUnit(week: first))
        #expect(state.lastAnalyzedWeek == first + 1, "这一周照样记为已分析（同周幂等不受影响）")

        state = F.advance(state, weeks: [[.walkLength: F.helps()]], from: first + 2)
        #expect(state.modes[.walkLength] == .fixedHigh)
        #expect(state.concludedAt[.walkLength] == F.weekStart(first + 2))

        // 没有新数据的一周也不清零：+1 之后一周没读书、状态退回还在观察（例如次夜改标），计数照样保留。
        let kept = F.advance(.initial, weeks: [
            [.readingInterval: F.harm()],
            [.readingInterval: F.stale(F.observing(), dataWeek: first)],
            [.readingInterval: F.harm()],
        ])
        #expect(kept.modes[.readingInterval] == .fixedLow)

        // 最晚单元往回退（最后那天被改标剔除）也不算新数据。
        let receded = F.advance(.initial, weeks: [
            [.walkLength: F.helps()],
            [.walkLength: F.stale(F.helps(), dataWeek: first - 1)],
        ])
        #expect(receded.mode(for: .walkLength) == .randomized)
        #expect(receded.streak[.walkLength] == 1)

        // 按因子各自判：第 2 周走动有新单元、间隔没有 → 走动定案，间隔的 +1 原样保留。
        let perFactor = F.advance(.initial, weeks: [
            [.walkLength: F.helps(), .readingInterval: F.helps()],
            [.walkLength: F.helps(), .readingInterval: F.stale(F.helps(), dataWeek: first)],
        ])
        #expect(perFactor.modes == [.walkLength: .fixedHigh])
        #expect(perFactor.streak == [.readingInterval: 1])

        // 自评结局整个缺席（还没有有自评的合格单元）也是没有新数据：不清零已有计数。
        let absent = F.advance(state, weeks: [[:]], from: first + 3)
        #expect(absent.modes[.walkLength] == .fixedHigh)
        let absentStreak = F.advance(.initial, weeks: [[.readingInterval: F.helps()], [:]])
        #expect(absentStreak.streak[.readingInterval] == 1)

        // 一年期限按时间走，与有没有新数据无关：没有新单元的那周照样回表。
        var old = ExperimentLifecycleState.initial
        old.startedAt = F.weekStart(first)
        old.streak = [.walkLength: 1]
        old.votedThrough = [.walkLength: F.latestUnit(week: first + 51)]
        let expired = ExperimentLifecycle.advance(
            old, analysis: F.analysis([.walkLength: F.stale(F.helps(), dataWeek: first + 51)], week: first + 53),
            weekIndex: first + 53, now: F.weekStart(first + 53)
        )
        #expect(expired.modes[.walkLength] == .tableDefault)
        #expect(expired.streak.isEmpty && expired.votedThrough.isEmpty)
    }

    @Test("n < 60 的结论态不计入")
    func claimsBelowSixtyUnitsDoNotCount() {
        let below = F.advance(.initial, weeks: [[.walkLength: F.helps(n: 59)], [.walkLength: F.helps(n: 59)]])
        #expect(below.mode(for: .walkLength) == .randomized)
        #expect(below.streak[.walkLength] == nil)

        let atThreshold = F.advance(.initial, weeks: [[.walkLength: F.helps(n: 60)], [.walkLength: F.helps(n: 60)]])
        #expect(atThreshold.modes[.walkLength] == .fixedHigh, "门槛本身（n = 60）计入")

        // 自评结局整个缺席（还没有任何有自评的合格单元）：两个因子都记 0 票。
        let none = F.advance(.initial, weeks: [[:], [:]])
        #expect(none.modes.isEmpty && none.streak.isEmpty)
        #expect(none.lastAnalyzedWeek == F.firstWeek + 1)
    }

    @Test("decaying 的因子不结论")
    func decayingFactorDoesNotConclude() {
        let decaying = F.advance(.initial, weeks: [
            [.walkLength: F.helps(decaying: true)], [.walkLength: F.helps(decaying: true)],
        ])
        #expect(decaying.mode(for: .walkLength) == .randomized)
        #expect(decaying.streak[.walkLength] == nil)

        // 第二周才开始衰减：清零，不结论。
        let late = F.advance(.initial, weeks: [[.walkLength: F.helps()], [.walkLength: F.helps(decaying: true)]])
        #expect(late.mode(for: .walkLength) == .randomized)

        // 近 4 周未判（跨度不足 56 天，键缺席）不算衰减。
        let unjudged = F.advance(.initial, weeks: [[.walkLength: F.helps(decaying: nil)], [.walkLength: F.helps(decaying: nil)]])
        #expect(unjudged.modes[.walkLength] == .fixedHigh)
    }

    @Test("结论后该因子固定、另一因子继续随机")
    func concludedFactorIsFixedWhileOtherKeepsRandomizing() {
        var state = F.advance(.initial, weeks: [
            [.walkLength: F.helps(), .readingInterval: F.observing()],
            [.walkLength: F.helps(), .readingInterval: F.helps()],
        ])
        #expect(state.modes == [.walkLength: .fixedHigh])
        #expect(state.streak == [.readingInterval: 1])

        // 已结论的因子不复评：之后的分析即便反号也不动它；另一因子照常计数、结论。
        state = F.advance(state, weeks: [[.walkLength: F.harm(), .readingInterval: F.helps()]], from: F.firstWeek + 2)
        #expect(state.modes == [.walkLength: .fixedHigh, .readingInterval: .fixedHigh])
        #expect(state.concludedAt[.walkLength] == F.weekStart(F.firstWeek + 1))
        #expect(state.concludedAt[.readingInterval] == F.weekStart(F.firstWeek + 2))

        // 规划：走动固定为 10（p = 1）、间隔仍随机（p = 0.5），会话仍带实验标签。
        let halfway: [ExperimentFactor: FactorMode] = [.walkLength: .fixedHigh]
        let plan = ExperimentPlanner.plan(
            sessionID: ExperimentFixture.sessionID, start: ExperimentFixture.start,
            context: ExperimentFixture.context(factorModes: halfway)
        )
        #expect(plan.experimentTag == Experiment.protocolTag)
        #expect(plan.rhythms.allSatisfy { $0.walkingMinutes == 10 })
        #expect(plan.units.dropFirst().allSatisfy { $0.pWalk == 1 && $0.walkBeforeHigh == true })
        #expect(plan.units.filter { (1..<ExperimentConstants.pairsPerSession).contains($0.readingIndex) }.allSatisfy { $0.pInterval == 0.5 })
        #expect(plan.units.first?.pInterval == nil, "the first stretch has the day's own length (`rhythm-2x2-v2`)")
    }

    // MARK: - 一年期限

    @Test("满 365 天未结论 → tableDefault，不再随机")
    func horizonReturnsUnconcludedFactorsToTable() {
        let start = F.weekStart(F.firstWeek)
        var state = ExperimentLifecycleState.initial
        state.startedAt = start
        state.modes = [.walkLength: .fixedHigh]
        state.streak = [.readingInterval: 1]
        state.analysisTag = Experiment.analysisTag                         // 同一口径下攒的连号（口径变化另测）
        let day: TimeInterval = 86_400

        let before = ExperimentLifecycle.advance(
            state, analysis: F.analysis([.readingInterval: F.observing()], week: 400), weekIndex: 400,
            now: start.addingTimeInterval(364 * day)
        )
        #expect(before.mode(for: .readingInterval) == .randomized)

        let after = ExperimentLifecycle.advance(
            state, analysis: F.analysis([.readingInterval: F.observing()], week: 400), weekIndex: 400,
            now: start.addingTimeInterval(365 * day)
        )
        #expect(after.modes == [.walkLength: .fixedHigh, .readingInterval: .tableDefault], "已结论的走动不受期限影响")
        #expect(after.concludedAt[.readingInterval] == start.addingTimeInterval(365 * day))
        #expect(after.streak.isEmpty)
        #expect(ExperimentLifecycle.horizonDays == 365)

        // 期限那一周恰好凑满两周同号：按数据下结论，不回表。
        let concludedOnTime = ExperimentLifecycle.advance(
            state, analysis: F.analysis([.readingInterval: F.helps()], week: 400), weekIndex: 400,
            now: start.addingTimeInterval(365 * day)
        )
        #expect(concludedOnTime.modes[.readingInterval] == .fixedHigh)

        // 没有起点（还没有随机化过的单元）就没有期限。
        var unstarted = state
        unstarted.startedAt = nil
        let years = ExperimentLifecycle.advance(
            unstarted, analysis: F.analysis([:], week: 500), weekIndex: 500, now: start.addingTimeInterval(1_000 * day)
        )
        #expect(years.mode(for: .readingInterval) == .randomized)

        // 回表的因子不再随机：p 记 nil、取表节奏的分钟；两因子都不随机时会话不带实验标签。
        let plan = ExperimentPlanner.plan(
            sessionID: ExperimentFixture.sessionID, start: ExperimentFixture.start,
            context: ExperimentFixture.context(tier: .care, factorModes: after.modes)
        )
        #expect(plan.experimentTag == nil)
        #expect(plan.rhythms.allSatisfy { $0 == Rhythm(readingMinutes: FocusConstants.Rhythms.care.readingMinutes, walkingMinutes: 10) })
        #expect(plan.units.allSatisfy { $0.pInterval == nil && $0.intervalHigh == nil })
    }

    // MARK: - 幂等与起点

    @Test("同一周重复推进不变；更早的周序号不倒退")
    func sameWeekAdvanceIsIdempotent() {
        let once = F.advance(.initial, weeks: [[.walkLength: F.helps()]])
        let twice = ExperimentLifecycle.advance(
            once, analysis: F.analysis([.walkLength: F.helps()], week: F.firstWeek), weekIndex: F.firstWeek,
            now: F.weekStart(F.firstWeek)
        )
        #expect(twice == once, "同周第二次分析不计票")
        let earlier = ExperimentLifecycle.advance(
            once, analysis: F.analysis([.walkLength: F.helps()], week: F.firstWeek - 1), weekIndex: F.firstWeek - 1,
            now: F.weekStart(F.firstWeek - 1)
        )
        #expect(earlier == once)
    }

    @Test("起点 = 首个随机化单元的 plannedStart；跳过的单元不算，已有更早的起点保留")
    func startIsFirstRandomizedUnit() throws {
        let randomized = ExperimentPlanner.plan(
            sessionID: ExperimentFixture.sessionID(2), start: ExperimentFixture.at(24 * 60), context: ExperimentFixture.context()
        ).units
        // The session's second stretch: nothing of its first is drawn (`rhythm-2x2-v2`), and before it there is no walk.
        try #require(randomized.count > 1)
        let first: Date = randomized[1].plannedStart
        #expect(first > ExperimentFixture.at(24 * 60))
        let skipped = ExperimentPlanner.plan(
            sessionID: ExperimentFixture.sessionID(1), start: ExperimentFixture.start, context: ExperimentFixture.context(acute: true)
        ).units
        #expect(ExperimentLifecycle.firstRandomizedStart(skipped) == nil)
        #expect(ExperimentLifecycle.firstRandomizedStart(skipped + randomized) == first)

        let noted = ExperimentLifecycle.noteStart(.initial, units: skipped + randomized)
        #expect(noted.startedAt == first)
        var earlier = ExperimentLifecycleState.initial
        earlier.startedAt = ExperimentFixture.start
        #expect(ExperimentLifecycle.noteStart(earlier, units: randomized).startedAt == ExperimentFixture.start)
        #expect(ExperimentLifecycle.noteStart(.initial, units: []).startedAt == nil)
    }

    // MARK: - 持久化

    @Test("生命周期状态 Codable 往返；缺键解出初值")
    func stateCodableRoundTripAndMissingKeys() throws {
        let state = ExperimentLifecycleState(
            startedAt: ExperimentFixture.start,
            modes: [.walkLength: .fixedHigh],
            streak: [.readingInterval: -1],
            concludedAt: [.walkLength: F.weekStart(F.firstWeek + 9)],
            lastAnalyzedWeek: F.firstWeek + 9,
            votedThrough: [.readingInterval: F.latestUnit(week: F.firstWeek + 9)]
        )
        let data = try ExperimentCodec.encode(state)
        #expect(try ExperimentCodec.decode(ExperimentLifecycleState.self, from: data) == state)
        #expect(try ExperimentCodec.encode(state) == data, "规范编码：两次逐字节相同")
        let json = String(decoding: data, as: UTF8.self)
        #expect(json.contains("\"modes\":{\"walkLength\":\"fixedHigh\"}"), "因子键编成对象，不是扁平数组")
        #expect(json.contains("\"streak\":{\"readingInterval\":-1}"))
        #expect(json.contains("\"votedThrough\":{\"readingInterval\":"))

        #expect(try ExperimentCodec.decode(ExperimentLifecycleState.self, from: Data("{}".utf8)) == .initial)
        let partial = try ExperimentCodec.decode(ExperimentLifecycleState.self, from: Data("{\"lastAnalyzedWeek\":7}".utf8))
        var expected = ExperimentLifecycleState.initial
        expected.lastAnalyzedWeek = 7
        #expect(partial == expected)
        #expect(try ExperimentCodec.decode(ExperimentLifecycleState.self, from: ExperimentCodec.encode(ExperimentLifecycleState.initial)) == .initial)
    }
}
