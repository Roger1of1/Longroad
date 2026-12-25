import Experiment
import FocusSession
import Foundation
import Ingestion
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 周实验分析作业（阶段 4 计划 Task 10）：读全部单元 → 分析 → 落 `experimentAnalysis` → 推进生命周期 → 存状态，
/// 模式变化时落 `experimentLifecycle`。真实内存库 + 生产的计划器造单元（p = 0.5 随机化），自评按已知效应生成。
@Suite("周实验分析作业：落分析事件、推进生命周期、回写个人节奏（规格 9.2–9.4）", .serialized)
struct ExperimentAnalysisJobTests {
    static let seed: UInt64 = 0x5EED_0000_0000_0010

    /// 确定性的 [−1, 1) 噪声（SplitMix64，测试自带，不依赖系统随机源）。
    struct Noise {
        var state: UInt64

        mutating func next() -> Double {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            z ^= z >> 31
            return Double(z >> 11) / Double(UInt64(1) << 53) * 2 - 1
        }
    }

    /// day `days` 里每天 10:00 一场读书会话（缓坡、周期 `cycle-<日>`），生产计划器随机化两因子；前 3 个读段读满、其余没读。
    /// 自评 = round(2.5 + walkEffect · W + 0.9 · 噪声) 截到 1–5（间隔因子无效应）。前 3 个读段后面都有走动段、都被提示（π = 1），
    /// 自评是走动段开始后 1 分钟的一键自评（阶段 7 Task 8 的主分析集）。
    static func units(days: Range<Int>, walkEffect: Double = 1.5) -> [ExperimentUnit] {
        var noise = Noise(state: seed)
        var all: [ExperimentUnit] = []
        for day in days {
            let context = ExperimentContextBuilder.context(
                kind: .reading, tier: .steady, explicitRhythm: nil, preferences: AppPreferences(), latestOutput: nil,
                cycleID: "cycle-\(day)", seed: seed, factorModes: [:], isRestDay: false
            )
            let sessionID = UUID(uuid: (
                0x0E, 0x5E, 0x7A, 0x10, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0,
                UInt8(truncatingIfNeeded: day >> 8), UInt8(truncatingIfNeeded: day)
            ))
            let plan = ExperimentPlanner.plan(sessionID: sessionID, start: Fixture.at(day: day, hour: 10), context: context)
            for planned in plan.units {
                var unit = planned
                unit.truncatedByTimeout = false
                guard unit.readingIndex < 3 else {
                    unit.effectiveMinutes = 0
                    all.append(unit)
                    continue
                }
                unit.effectiveMinutes = unit.plannedEnd.timeIntervalSince(unit.plannedStart) / 60
                unit.readingCompleted = true
                let walk: Double = unit.walkBeforeHigh == true ? 1 : 0
                let latent = 2.5 + walkEffect * walk + 0.9 * noise.next()
                unit.recordRating(
                    Int(min(5, max(1, latent.rounded()))), source: .segmentPrompt, at: unit.plannedEnd.addingTimeInterval(60), delayMinutes: 1
                )
                all.append(unit)
            }
        }
        return all
    }

    struct Harness {
        let store: VitalsStore
        let defaults: SharedDefaults
        let clock: TestClock
        let job: ExperimentAnalysisJob

        init(units: [ExperimentUnit], preferences: AppPreferences = AppPreferences(), now: Date = Fixture.at(day: 75, hour: 8)) async throws {
            store = try Fixture.makeStore()
            defaults = makeDefaults()
            preferences.save(to: defaults)
            clock = TestClock(now)
            try await store.upsertExperimentUnits(try units.map { try ExperimentUnitService.snapshot($0, at: Fixture.day0) })
            try await store.upsertSettlement(try Fixture.settlement(cycleID: "cycle-75", settledAt: Fixture.at(day: 75, hour: 7.5)))
            job = ExperimentAnalysisJob(store: store, defaults: defaults, calendar: Fixture.calendar, now: clock.closure)
        }

        func events(_ kind: String) async throws -> [EventLogSnapshot] {
            try await store.events(kind: kind)
        }
    }

    /// 第 75 天（2026-05-15，周五）所在周；周一 = 第 71 天 00:00。
    static let week = WeekIndex.index(of: Fixture.at(day: 75, hour: 8), calendar: Fixture.calendar)

    @Test("experimentAnalysis 事件可解码为 ExperimentAnalysis；两周同号后走动固定为 10，回写成四档默认节奏")
    func analysisEventDecodesAndConclusionWritesBack() async throws {
        let units = Self.units(days: 0..<70)
        let harness = try await Harness(units: units)
        let weekStart = try #require(ExperimentAnalysisJob.weekStart(Self.week, calendar: Fixture.calendar))
        #expect(weekStart == Fixture.at(day: 71, hour: 0))

        try await harness.job.run(weekIndex: Self.week)
        let first = try await harness.events(AppCoreConstants.ExperimentData.analysisEventKind)
        try #require(first.count == 1)
        let decoded = try ExperimentCodec.decode(ExperimentAnalysis.self, from: first[0].detail)
        let expected = ExperimentAnalyzer.analyze(
            ExperimentAnalysisInputsBuilder.inputs(units: units, outputs: [:], cycles: [], calendar: Fixture.calendar),
            asOf: weekStart
        )
        #expect(decoded == expected)
        #expect(decoded.asOf == weekStart && decoded.totalUnits == units.count)
        #expect(first[0].cycleID == "cycle-75" && first[0].recordedAt == Fixture.at(day: 75, hour: 8))
        #expect(decoded.rating?.states[.walkLength] == .helps)

        var state = ExperimentLifecycleState.load(from: harness.defaults)
        #expect(state.lastAnalyzedWeek == Self.week)
        #expect(state.streak[.walkLength] == 1 && state.mode(for: .walkLength) == .randomized)
        // The first session's second stretch: its first is not drawn (`rhythm-2x2-v2`).
        #expect(units[1].readingIndex == 1 && state.startedAt == units[1].plannedStart)
        #expect(try await harness.events(AppCoreConstants.ExperimentData.lifecycleEventKind).isEmpty, "模式没变不落生命周期事件")

        // 同周再跑：不重复写、状态不变。
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.events(AppCoreConstants.ExperimentData.analysisEventKind).count == 1)
        #expect(ExperimentLifecycleState.load(from: harness.defaults) == state)

        // 下一周没读书（库里没有新单元）：照样分析、落事件，但同一批数据看第二遍不算第二票（裁定 R4-10-1）。
        harness.clock.set(Fixture.at(day: 78, hour: 8))
        try await harness.job.run(weekIndex: Self.week + 1)
        #expect(try await harness.events(AppCoreConstants.ExperimentData.analysisEventKind).count == 2)
        state = ExperimentLifecycleState.load(from: harness.defaults)
        #expect(state.mode(for: .walkLength) == .randomized, "没有新合格单元的那一周不投票")
        #expect(state.streak[.walkLength] == 1 && state.lastAnalyzedWeek == Self.week + 1)
        #expect(try await harness.events(AppCoreConstants.ExperimentData.lifecycleEventKind).isEmpty)

        // 再下一周：这周读了书（第 71–77 天的单元）、第二次同号 → 走动固定为高水平（10 分钟），落一条生命周期事件。
        try await harness.store.upsertExperimentUnits(
            try Self.units(days: 71..<78).map { try ExperimentUnitService.snapshot($0, at: Fixture.at(day: 77, hour: 12)) }
        )
        harness.clock.set(Fixture.at(day: 85, hour: 8))
        try await harness.job.run(weekIndex: Self.week + 2)
        #expect(try await harness.events(AppCoreConstants.ExperimentData.analysisEventKind).count == 3)
        state = ExperimentLifecycleState.load(from: harness.defaults)
        #expect(state.modes[.walkLength] == .fixedHigh)
        #expect(state.concludedAt[.walkLength] == Fixture.at(day: 85, hour: 0))
        // 间隔因子无效应：阶段 7 Task 9 起置信序列落进 ±0.5 即「大概没差别」，同样两周定案、固定少动的水平（读 50）。
        #expect(state.modes[.readingInterval] == .fixedLow, "间隔因子无效应 → 大概没差别 → 固定少动")
        let lifecycle = try await harness.events(AppCoreConstants.ExperimentData.lifecycleEventKind)
        try #require(lifecycle.count == 1)
        #expect(try ExperimentCodec.decode(ExperimentLifecycleState.self, from: lifecycle[0].detail) == state)

        // 回写：没有用户覆盖的档，走动都为 10（有帮助）、读段都为 50（大概没差别 → 少动）；用户覆盖不被改写。
        let preferences = AppPreferences.load(from: harness.defaults)
        #expect(preferences.rhythmOverrides.isEmpty, "结论不写进用户的覆盖")
        for tier in [StatusTier.go, .steady, .care, .recover] {
            let resolved = PersonalRhythm.resolve(tier: tier, userOverrides: preferences.rhythmOverrides, modes: state.modes)
            #expect(resolved == Rhythm(readingMinutes: 50, walkingMinutes: 10))
        }
    }

    @Test("同一库两次跑（换一份 defaults 重来），分析事件逐字节相同、生命周期状态相同")
    func sameStoreSameWeekIsDeterministic() async throws {
        let harness = try await Harness(units: Self.units(days: 0..<70))
        try await harness.job.run(weekIndex: Self.week)
        let firstState = ExperimentLifecycleState.load(from: harness.defaults)

        let freshDefaults = makeDefaults()
        harness.clock.set(Fixture.at(day: 77, hour: 21))
        let again = ExperimentAnalysisJob(store: harness.store, defaults: freshDefaults, calendar: Fixture.calendar, now: harness.clock.closure)
        try await again.run(weekIndex: Self.week)

        let events = try await harness.events(AppCoreConstants.ExperimentData.analysisEventKind)
        try #require(events.count == 2)
        #expect(events[0].detail == events[1].detail)
        #expect(ExperimentLifecycleState.load(from: freshDefaults) == firstState)
    }

    @Test("实验关闭：计划跳过、状态冻结")
    func disabledExperimentFreezesLifecycle() async throws {
        var frozen = ExperimentLifecycleState.initial
        frozen.modes = [.readingInterval: .fixedHigh]
        frozen.streak = [.walkLength: 1]
        frozen.lastAnalyzedWeek = Self.week - 1
        let harness = try await Harness(units: Self.units(days: 0..<70), preferences: AppPreferences(experimentEnabled: false))
        try frozen.save(to: harness.defaults)

        // 周任务照常成功返回（本周记为已跑），但不分析、不推进、不落事件。
        let runner = WeeklyJobRunner(defaults: harness.defaults, now: harness.clock.closure, calendar: Fixture.calendar, jobs: [harness.job])
        await runner.runDue()
        #expect(await runner.lastSuccessfulWeek(jobID: ExperimentAnalysisJob.jobID) == Self.week)
        #expect(ExperimentLifecycleState.load(from: harness.defaults) == frozen)
        #expect(try await harness.events(AppCoreConstants.ExperimentData.analysisEventKind).isEmpty)
        #expect(try await harness.events(AppCoreConstants.ExperimentData.lifecycleEventKind).isEmpty)

        // 计划：整场跳过（disabled），节奏 = 个人默认（已结论的间隔赢家 25 + 表的走动），不随机化。
        let context = ExperimentContextBuilder.context(
            kind: .reading, tier: .steady, explicitRhythm: nil, preferences: AppPreferences.load(from: harness.defaults),
            latestOutput: nil, cycleID: "cycle-75", seed: Self.seed, factorModes: frozen.modes, isRestDay: false
        )
        let plan = ExperimentPlanner.plan(sessionID: UUID(), start: Fixture.at(day: 75, hour: 10), context: context)
        #expect(plan.experimentTag == nil)
        #expect(plan.rhythms.allSatisfy { $0 == Rhythm(readingMinutes: 25, walkingMinutes: 5) })
        #expect(!plan.units.isEmpty && plan.units.allSatisfy { $0.skipReason == .disabled && $0.pWalk == nil && $0.pInterval == nil })
    }

    @Test("只分析本周一 00:00 之前的单元；一个单元都没有时只记周序号、不落分析事件")
    func onlyUnitsBeforeWeekStart() async throws {
        // 第 71 天（本周一）起的单元不进本周分析。
        let harness = try await Harness(units: Self.units(days: 66..<74))
        try await harness.job.run(weekIndex: Self.week)
        let events = try await harness.events(AppCoreConstants.ExperimentData.analysisEventKind)
        try #require(events.count == 1)
        let analysis = try ExperimentCodec.decode(ExperimentAnalysis.self, from: events[0].detail)
        #expect(analysis.totalUnits == Self.units(days: 66..<71).count)

        let empty = try await Harness(units: [])
        try await empty.job.run(weekIndex: Self.week)
        #expect(try await empty.events(AppCoreConstants.ExperimentData.analysisEventKind).isEmpty)
        let state = ExperimentLifecycleState.load(from: empty.defaults)
        #expect(state.lastAnalyzedWeek == Self.week && state.startedAt == nil && state.modes.isEmpty)
    }

    // MARK: - 输入整理

    static func output(cycle: String, labels: Set<ContextLabel> = [], yellow: Bool = false, deviation: Double?) -> DailyEngineOutput {
        DailyEngineOutput(
            cycleID: CycleID(cycle), dayIndex: 0,
            activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: false),
            labels: labels,
            features: deviation.map {
                [.lnRMSSD: FeatureDailyOutput(level: 4, levelInterval: 3.9...4.1, deviationFromLevel: $0, standardizedInnovation: nil, logPredictiveDensity: nil)]
            } ?? [:],
            baselineZ: [:], acute: yellow ? .illnessCandidate : .none, acuteIsYellow: yellow, cusumStatistic: 0, cusumIsRed: false,
            band: .unavailable, longTermFindings: [], behaviorFindings: [], degradations: []
        )
    }

    @Test("输入整理：每个周期取记录时刻最新的引擎输出；远端结局取按起点排序的下一个周期；日序号按日历日")
    func inputsBuilderMapsEngineOutputs() throws {
        let units = Self.units(days: 0..<3)
        let cycles = (0..<4).map { Fixture.cycle(startDay: $0, id: "cycle-\($0)") }
        let encoder = JSONEncoder()
        let events = [
            EventLogSnapshot(recordedAt: Fixture.at(day: 0, hour: 7), cycleID: "cycle-0", kind: "engineRun",
                             detail: try encoder.encode(Self.output(cycle: "cycle-0", deviation: 0.01))),
            EventLogSnapshot(recordedAt: Fixture.at(day: 1, hour: 7), cycleID: "cycle-0", kind: "engineRun",
                             detail: try encoder.encode(Self.output(cycle: "cycle-0", labels: [.exogenous], deviation: 0.02))),
            EventLogSnapshot(recordedAt: Fixture.at(day: 1, hour: 7), cycleID: "cycle-1", kind: "engineRun",
                             detail: try encoder.encode(Self.output(cycle: "cycle-1", yellow: true, deviation: -0.03))),
            EventLogSnapshot(recordedAt: Fixture.at(day: 2, hour: 7), cycleID: "cycle-2", kind: "engineRun", detail: Data("坏".utf8)),
            EventLogSnapshot(recordedAt: Fixture.at(day: 3, hour: 7), cycleID: "cycle-3", kind: "engineRun",
                             detail: try encoder.encode(Self.output(cycle: "cycle-3", deviation: 0.04))),
            EventLogSnapshot(recordedAt: Fixture.at(day: 3, hour: 7), cycleID: "cycle-9", kind: "engineRun",
                             detail: try encoder.encode(Self.output(cycle: "cycle-9", deviation: 0.5))),
        ]
        let needed = ExperimentAnalysisInputsBuilder.neededCycles(units: units, cycles: cycles)
        #expect(needed == ["cycle-0", "cycle-1", "cycle-2", "cycle-3"])
        let outputs = ExperimentAnalysisInputsBuilder.latestOutputs(events, cycles: needed)
        #expect(outputs.keys.sorted() == ["cycle-0", "cycle-1", "cycle-3"], "解不开的跳过，无关周期不解")
        #expect(outputs["cycle-0"]?.labels == [.exogenous], "同一周期取最新一条（次夜的改标）")

        let inputs = ExperimentAnalysisInputsBuilder.inputs(units: units, outputs: outputs, cycles: cycles, calendar: Fixture.calendar)
        #expect(inputs.dayLabels == ["cycle-0": [.exogenous], "cycle-1": []])
        #expect(inputs.acuteCandidateCycles == ["cycle-1"])
        #expect(inputs.morningDeviation == ["cycle-0": 0.02, "cycle-1": -0.03])
        #expect(inputs.nextCycleDeviation == ["cycle-0": -0.03, "cycle-2": 0.04])
        #expect(inputs.alcoholAnswers == nil)
        let days = units.map { inputs.unitDayIndex[$0.unitID] }
        let firstDay = try #require(days.first ?? nil)
        for (unit, day) in zip(units, days) {
            let offset = Int((unit.plannedStart.timeIntervalSince(Fixture.at(day: 0, hour: 0)) / 86_400).rounded(.down))
            #expect(day == firstDay + offset)
        }
    }

    @Test("取数窗前的参照周期（R4-C-4 的边界，收口闸）：没戴 WHOOP 的空洞跨过「最早单元 − 14 天」、换时区后第一个周期的偏移差要对着窗前最后一个周期算——周分析多取它一个，占位日的旅行判定与整表起算相同")
    func contextCyclesIncludeTheCycleBeforeTheWindow() async throws {
        // p（UTC+0）之后 12 天没戴 WHOOP；f 起东移 8 小时（引擎：TRAVEL 7 天）；i 之后那一夜又没戴，第 0 天 10:00 的会话落在占位行上，
        // 那一行仍在倒计时里（f 起第 5 行）。
        typealias Inputs = ExperimentAnalysisInputsTests
        let cycles = [
            Inputs.cycle("p", startDay: -16, hours: 0), Inputs.cycle("f", startDay: -4, hours: 8), Inputs.cycle("g", startDay: -3, hours: 8),
            Inputs.cycle("h", startDay: -2, hours: 8), Inputs.cycle("i", startDay: -1, hours: 8), Inputs.cycle("j", startDay: 1, hours: 8),
        ]
        let start = Fixture.at(day: 0, hour: 10)
        let units = Inputs.units(start: start, cycleID: "i")
        func travelling(_ table: [CycleRecord]) -> Bool {
            let inputs = ExperimentAnalysisInputsBuilder.inputs(units: units, outputs: [:], cycles: table, calendar: Fixture.calendar)
            return units.allSatisfy { inputs.dayLabels[inputs.cycleID(of: $0)]?.contains(.travel) == true }
        }
        let store = try Fixture.makeStore()
        for cycle in cycles {
            _ = try await store.ingest(cycle: cycle, fetchedAt: Fixture.day0)
        }
        let from = start.addingTimeInterval(-AppCoreConstants.ExperimentData.analysisContextLookback)
        let windowOnly = try await store.cycles(from: from, to: .distantFuture)
        #expect(windowOnly.map(\.cycleID.rawValue) == ["f", "g", "h", "i", "j"])
        let context = try await ExperimentAnalysisJob.contextCycles(store: store, from: from)
        #expect(context.map(\.cycleID.rawValue) == ["p", "f", "g", "h", "i", "j"])

        #expect(travelling(cycles), "整表起算（与引擎同一个倒计时）：占位日在旅行里")
        #expect(!travelling(windowOnly), "只取窗内：看不到 p，这次换时区按 0——修正前的缺陷")
        #expect(travelling(context))
        #expect(try await store.latestCycle(before: Fixture.at(day: -17, hour: 0)) == nil)
    }

    @Test("规划上下文的表节奏是个人默认值：急性候选日整场用赢家，回表的因子取表值")
    func contextTableRhythmIsPersonalDefault() {
        let modes: [ExperimentFactor: FactorMode] = [.walkLength: .fixedHigh, .readingInterval: .tableDefault]
        let context = ExperimentContextBuilder.context(
            kind: .reading, tier: .go, explicitRhythm: nil, preferences: AppPreferences(), latestOutput: Self.output(cycle: "c", yellow: true, deviation: nil),
            cycleID: "c", seed: Self.seed, factorModes: modes, isRestDay: nil
        )
        #expect(context.tableRhythm == Rhythm(readingMinutes: 50, walkingMinutes: 10))
        let plan = ExperimentPlanner.plan(sessionID: UUID(), start: Fixture.at(day: 0, hour: 10), context: context)
        #expect(plan.units.allSatisfy { $0.skipReason == .acuteCandidate })
        #expect(plan.rhythms.allSatisfy { $0 == Rhythm(readingMinutes: 50, walkingMinutes: 10) })
    }

    @Test("生命周期状态存取 SharedDefaults：没存过为初值；存了原样读回")
    func lifecycleStateDefaults() throws {
        let defaults = makeDefaults()
        #expect(ExperimentLifecycleState.load(from: defaults) == .initial)
        var state = ExperimentLifecycleState.initial
        state.modes = [.walkLength: .fixedLow]
        state.lastAnalyzedWeek = 330
        try state.save(to: defaults)
        #expect(ExperimentLifecycleState.load(from: defaults) == state)
        #expect(defaults.defaults.data(forKey: "experiment.lifecycle") == (try ExperimentCodec.encode(state)))
        defaults.defaults.set(Data("坏".utf8), forKey: "experiment.lifecycle")
        #expect(ExperimentLifecycleState.load(from: defaults) == .initial)
    }

    @Test("单元按计划时记下的时区归周：进程换了时区重跑同一周，分析的单元集合不变")
    func unitsJoinWeeksByRecordedTimezone() async throws {
        let minus5 = Calendar.deterministic(offset: -5 * 3_600)
        // 本周 = 第 71 天（周一）起。在纽约（−05:00）的周日 20:00 开的会话 = +08:00 的周一 09:00：属于上一周。
        // 回到 +08:00 后周一 07:00 开的会话：属于本周。
        func session(_ start: Date, offset: TimeInterval, id: UInt8) -> [ExperimentUnit] {
            let context = ExperimentContextBuilder.context(
                kind: .reading, tier: .steady, explicitRhythm: nil, preferences: AppPreferences(), latestOutput: nil,
                cycleID: "", seed: Self.seed, factorModes: [:], isRestDay: false, timezoneOffset: offset
            )
            let sessionID = UUID(uuid: (0x0E, 0x5E, 0x7A, 0x77, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, id))
            return ExperimentPlanner.plan(sessionID: sessionID, start: start, context: context).units
        }
        let sundayInNewYork = session(Fixture.at(day: 71, hour: 9), offset: -5 * 3_600, id: 1)
        let mondayAtHome = session(Fixture.at(day: 71, hour: 7), offset: 8 * 3_600, id: 2)
        let earlier = Self.units(days: 60..<70)
        let expected = earlier.count + sundayInNewYork.count

        let home = try await Harness(units: earlier + sundayInNewYork + mondayAtHome)
        try await home.job.run(weekIndex: Self.week)
        // 进程在纽约重启：app 日历 −05:00，同一周序号。
        let awayDefaults = makeDefaults()
        let away = ExperimentAnalysisJob(store: home.store, defaults: awayDefaults, calendar: minus5, now: home.clock.closure)
        try await away.run(weekIndex: Self.week)

        let events = try await home.events(AppCoreConstants.ExperimentData.analysisEventKind)
        try #require(events.count == 2)
        let atHome = try ExperimentCodec.decode(ExperimentAnalysis.self, from: events[0].detail)
        let inNewYork = try ExperimentCodec.decode(ExperimentAnalysis.self, from: events[1].detail)
        #expect(atHome.totalUnits == expected, "纽约周日的会话属于上一周（按 +08:00 的截止它在截止之后）")
        #expect(inNewYork.totalUnits == expected, "+08:00 周一的会话属于本周（按 −05:00 的截止它在截止之前）")
        #expect(atHome.eligibleUnits == inNewYork.eligibleUnits)
    }
}
