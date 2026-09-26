import Foundation
import Ingestion
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 精神预报校准与记分卡的周任务（阶段 4 计划 Task 11；阶段 7 Task 26）：读最近 26 周的 `forecastLabel` ∪ `forecastCheckInLabel` →
/// 记分卡（≥ 20 条落 `forecastScorecard`）→ `ForecastCalibrator.step`（≥ 30 条）→ 落 `forecastCalibration` 事件 → 存个人参数
///（`"forecast.calibration"`）。真实内存库。
@Suite("精神预报校准周任务：四周一次、≥ 30 条、每次最多一格、标签含打卡、记分卡（规格 10.3）", .serialized)
struct ForecastCalibrationJobTests {

    /// day 21（2026-03-22，周日）所在周；周一 = day 15 00:00，截止之前是 day 0–14。
    static let week = WeekIndex.index(of: Fixture.at(day: 21, hour: 12), calendar: Fixture.calendar)
    static let cutoff = Fixture.at(day: 15, hour: 0)

    /// day `day` 的预报输入：前七夜 23:00–07:00，习惯起床 07:00。
    static func inputs(day: Int) -> ForecastInputs {
        ForecastInputs(
            episodes: (0..<7).map { back in
                let end = Fixture.at(day: day - back, hour: 7)
                return SleepEpisode(start: end.addingTimeInterval(-8 * 3_600), end: end)
            }.reversed(),
            wakeTime: Fixture.at(day: day, hour: 7), habitualWakeSecondsOfDay: 7 * 3_600,
            lastWorkoutEnd: nil, timezoneOffset: Fixture.offset, usesSteadyStateStart: false
        )
    }

    /// 每天四场：10:00 自评 5、12:00 自评 4、14:30 自评 2、20:00 自评 2——午后低谷里已经发沉，比初值（午后只到多云）的雨线低。
    static func labels(days: Range<Int>) -> [ForecastLabel] {
        days.flatMap { day in
            [(10.0, 5), (12, 4), (14.5, 2), (20, 2)].map { hour, rating in
                ForecastLabel(referenceTime: Fixture.at(day: day, hour: hour), rating: rating, inputs: inputs(day: day))
            }
        }
    }

    struct Harness {
        let store: VitalsStore
        let defaults: SharedDefaults
        let clock: TestClock
        let job: ForecastCalibrationJob

        init(labels: [ForecastLabel], checkIns: [ForecastLabel] = [], now: Date = Fixture.at(day: 21, hour: 8)) async throws {
            store = try Fixture.makeStore()
            defaults = makeDefaults()
            clock = TestClock(now)
            try await store.upsertSettlement(try Fixture.settlement(cycleID: "cycle-21", settledAt: Fixture.at(day: 21, hour: 7.5)))
            // 自评按参考时刻后一分钟记录，与会话服务落的一致；打卡的记录时刻 = 参考时刻（`FeelCheckInService`）。
            try await store.appendEvents(try labels.map { label in
                (cycleID: "", kind: AppCoreConstants.ForecastCalibration.labelEventKind,
                 detail: try CanonicalJSON.encode(label), at: label.referenceTime.addingTimeInterval(60))
            })
            try await store.appendEvents(try checkIns.map { label in
                (cycleID: "", kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind,
                 detail: try CanonicalJSON.encode(label), at: label.referenceTime)
            })
            job = ForecastCalibrationJob(store: store, defaults: defaults, calendar: Fixture.calendar, now: clock.closure)
        }

        func runs() async throws -> [(event: EventLogSnapshot, run: ForecastCalibrationRun)] {
            try await store.events(kind: AppCoreConstants.ForecastCalibration.runEventKind).map {
                ($0, try CanonicalJSON.decode(ForecastCalibrationRun.self, from: $0.detail))
            }
        }

        func scorecards() async throws -> [ForecastScorecard] {
            try await store.events(kind: ForecastScorecard.eventKind).map { try CanonicalJSON.decode(ForecastScorecard.self, from: $0.detail) }
        }
    }

    @Test("≥ 30 条：邻格一步、存 forecast.calibration、落 forecastCalibration 事件；同一周重跑不重复写；不足 4 周不再跑")
    func runsStepAndPersists() async throws {
        let labels = Self.labels(days: 0..<15)
        let harness = try await Harness(labels: labels)
        #expect(ExperimentAnalysisJob.weekStart(Self.week, calendar: Fixture.calendar) == Self.cutoff)
        // 截止之后才记录的标签（参考时刻在截止前一刻、自评在截止之后）与解不开的事件：都不进这一轮。
        let late = ForecastLabel(referenceTime: Self.cutoff.addingTimeInterval(-30), rating: 1, inputs: Self.inputs(day: 14))
        try await harness.store.appendEvent(
            cycleID: "", kind: AppCoreConstants.ForecastCalibration.labelEventKind,
            detail: try CanonicalJSON.encode(late), at: Self.cutoff.addingTimeInterval(30)
        )
        try await harness.store.appendEvent(
            cycleID: "", kind: AppCoreConstants.ForecastCalibration.labelEventKind, detail: Data("{}".utf8), at: Fixture.at(day: 3, hour: 9)
        )

        try await harness.job.run(weekIndex: Self.week)

        // 与纯函数在截止时刻、同一批标签上的结果逐位相同。
        let expected = ForecastCalibrator.step(state: .initial, labels: labels, now: Self.cutoff)
        let expectedRun = try #require(expected.run)
        #expect(expectedRun.to != .initial, "前提：这批标签让参数动了")
        let runs = try await harness.runs()
        try #require(runs.count == 1)
        #expect(runs[0].run == expectedRun)
        #expect(runs[0].run.labels == labels.count)
        #expect(runs[0].event.cycleID == "cycle-21")
        #expect(runs[0].event.recordedAt == Fixture.at(day: 21, hour: 8))
        let stored = ForecastCalibrationState.load(from: harness.defaults)
        #expect(stored == expected.state)
        #expect(stored.lastRunAt == Self.cutoff)
        // 每个参数至多一格。
        #expect(abs(stored.parameters.theta - ForecastParameters.initial.theta) <= 0.02 + 1e-9)
        #expect(abs(stored.parameters.a12 - ForecastParameters.initial.a12) <= 0.02 + 1e-9)
        #expect(abs(stored.parameters.e0General - ForecastParameters.initial.e0General) <= 0.05 + 1e-9)
        #expect([0.003, 0.006, 0.012].contains(stored.parameters.sleepDebtKappa))

        // 同一周重跑（运行器没来得及记周序号）：不重复写、状态不变。
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.runs().count == 1)
        #expect(ForecastCalibrationState.load(from: harness.defaults) == stored)
        // 三周后：距上次不足 28 天，不跑。
        try await harness.job.run(weekIndex: Self.week + 3)
        #expect(try await harness.runs().count == 1)
        // 四周后：再跑一次，从上次的结果出发。
        harness.clock.set(Fixture.at(day: 49, hour: 8))
        try await harness.job.run(weekIndex: Self.week + 4)
        let later = try await harness.runs()
        try #require(later.count == 2)
        #expect(later[1].run.from == stored.parameters)
        #expect(later[1].run.ranAt == Fixture.at(day: 43, hour: 0))
        #expect(ForecastCalibrationState.load(from: harness.defaults).parameters == later[1].run.to)
    }

    @Test("校准 < 30 条 → 初值：不改状态、不落运行事件，个人参数与规格初值逐位相同")
    func tooFewLabelsChangesNothing() async throws {
        let harness = try await Harness(labels: Array(Self.labels(days: 0..<15).prefix(29)))
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.runs().isEmpty)
        #expect(harness.defaults.data(forKey: AppCoreConstants.ForecastCalibration.defaultsKey) == nil, "一个字节都不写")
        #expect(ForecastCalibrationState.load(from: harness.defaults) == .initial)
        #expect(ForecastCalibrationState.load(from: harness.defaults).parameters == .initial)
        // 29 条已够记分卡（评 28 条）：记分卡照出，与校准跑不跑无关。
        #expect(try await harness.scorecards().count == 1)
    }

    @Test("标签含打卡：会话自评 20 条 + 打卡 12 条（同一时段后写覆盖前写）= 32 条，校准照跑；只有自评时不跑")
    func labelsIncludeCheckIns() async throws {
        let sessions = Array(Self.labels(days: 0..<5))   // 20 条
        // 打卡：day 5–10 每天早（09:00）、晚（21:00）各一条 = 12 条；另在 day 5 早上 09:40 改口一次、day 6 晚上 21:30 改口一次。
        var checkIns: [ForecastLabel] = []
        for day in 5..<11 {
            checkIns.append(ForecastLabel(referenceTime: Fixture.at(day: day, hour: 9), rating: 4, inputs: Self.inputs(day: day)))
            checkIns.append(ForecastLabel(referenceTime: Fixture.at(day: day, hour: 21), rating: 2, inputs: Self.inputs(day: day)))
        }
        let morningFix = ForecastLabel(referenceTime: Fixture.at(day: 5, hour: 9 + 40.0 / 60), rating: 5, inputs: Self.inputs(day: 5))
        let eveningFix = ForecastLabel(referenceTime: Fixture.at(day: 6, hour: 21.5), rating: 1, inputs: Self.inputs(day: 6))
        let harness = try await Harness(labels: sessions, checkIns: checkIns + [morningFix, eveningFix])

        let effective = ForecastCalibrationJob.checkInLabels((checkIns + [morningFix, eveningFix]).map { ($0, $0.referenceTime) })
        #expect(effective.count == 12)
        #expect(effective.contains(morningFix) && effective.contains(eveningFix))
        #expect(!effective.contains(checkIns[0]) && !effective.contains(checkIns[3]), "被改口替掉的两条不算")
        // 与输入顺序无关。
        #expect(ForecastCalibrationJob.checkInLabels((checkIns + [morningFix, eveningFix]).reversed().map { ($0, $0.referenceTime) }) == effective)

        let loaded = try await ForecastCalibrationJob.labels(store: harness.store, before: Self.cutoff)
        #expect(loaded.count == 32)
        try await harness.job.run(weekIndex: Self.week)
        let runs = try await harness.runs()
        try #require(runs.count == 1)
        #expect(runs[0].run.labels == 32)
        #expect(runs[0].run == ForecastCalibrator.step(state: .initial, labels: sessions + effective, now: Self.cutoff).run)

        // 同一批会话自评、没有打卡：20 条，不跑。
        let sessionsOnly = try await Harness(labels: sessions)
        try await sessionsOnly.job.run(weekIndex: Self.week)
        #expect(try await sessionsOnly.runs().isEmpty)
    }

    @Test("forecastScorecard 事件：≥ 20 条可评分才落，与纯函数逐位相同；同一截止只落一次；四周后按上次校准的参数评（样本外）")
    func recordsScorecard() async throws {
        let labels = Self.labels(days: 0..<15)
        let harness = try await Harness(labels: labels)
        try await harness.job.run(weekIndex: Self.week)
        let first = try await harness.scorecards()
        try #require(first.count == 1)
        #expect(first[0] == ForecastScorecard.evaluate(labels: labels, runs: [], now: Self.cutoff), "记分卡在本轮校准之前算：参数轨迹里还没有这一轮")
        #expect(first[0].evaluatedAt == Self.cutoff && first[0].labels == labels.count - 1)
        #expect(try await ForecastCalibrationJob.latestScorecard(store: harness.store) == first[0])
        // 同一周重跑：不再落。
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.scorecards().count == 1)

        // 四周后：新标签（day 15–42）进来，记分卡按运行记录还原每条标签当时的参数。
        let more = Self.labels(days: 15..<42)
        try await harness.store.appendEvents(try more.map { label in
            (cycleID: "", kind: AppCoreConstants.ForecastCalibration.labelEventKind,
             detail: try CanonicalJSON.encode(label), at: label.referenceTime.addingTimeInterval(60))
        })
        harness.clock.set(Fixture.at(day: 49, hour: 8))
        try await harness.job.run(weekIndex: Self.week + 4)
        let second = try await harness.scorecards()
        try #require(second.count == 2)
        let runs = try await harness.runs().map(\.run)
        #expect(second[1] == ForecastScorecard.evaluate(labels: labels + more, runs: [runs[0]], now: Fixture.at(day: 43, hour: 0)))
        #expect(second[1].parameters == runs[0].to)
        #expect(try await ForecastCalibrationJob.latestScorecard(store: harness.store) == second[1])
    }

    @Test("< 20 条可评分不出记分卡（不拿几条标签凑命中率）")
    func noScorecardWithTooFewLabels() async throws {
        let harness = try await Harness(labels: Array(Self.labels(days: 0..<15).prefix(20)))
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.scorecards().isEmpty)
        #expect(try await ForecastCalibrationJob.latestScorecard(store: harness.store) == nil)
        #expect(ForecastScorecardCopy.lines(nil, language: .zhHans) == ["攒够 21 条评分后，这里会给预报打分。"])
    }

    @Test("增量 = 全量：三轮周任务（状态存在 App Group、事件在库里）与从原始标签全量重放逐位相同")
    func incrementalEqualsFullReplay() async throws {
        let labels = Self.labels(days: 0..<71)
        let harness = try await Harness(labels: labels)
        let weeks = [Self.week, Self.week + 4, Self.week + 8]
        for (index, week) in weeks.enumerated() {
            harness.clock.set(Fixture.at(day: 21 + 28 * index, hour: 8))
            try await harness.job.run(weekIndex: week)
        }
        // 全量：从初值起在三个截止上依次走一步；每个截止的记分卡用之前全部运行记录。
        var state = ForecastCalibrationState.initial
        var runs: [ForecastCalibrationRun] = []
        var scorecards: [ForecastScorecard] = []
        for week in weeks {
            let cutoff = try #require(ExperimentAnalysisJob.weekStart(week, calendar: Fixture.calendar))
            let window = labels.filter { $0.referenceTime.addingTimeInterval(60) >= cutoff.addingTimeInterval(-26 * 7 * 86_400) && $0.referenceTime.addingTimeInterval(60) < cutoff }
            if let card = ForecastScorecard.evaluate(labels: window, runs: runs, now: cutoff) { scorecards.append(card) }
            let result = ForecastCalibrator.step(state: state, labels: window, now: cutoff)
            state = result.state
            if let run = result.run { runs.append(run) }
        }
        #expect(runs.count == 3)
        #expect(try await harness.runs().map(\.run) == runs)
        #expect(try await harness.scorecards() == scorecards)
        #expect(ForecastCalibrationState.load(from: harness.defaults) == state)
    }

    @Test("周任务：id forecastCalibration、每 4 周；经运行器按 4 周节拍跑")
    func runsEveryFourWeeksThroughRunner() async throws {
        let harness = try await Harness(labels: Self.labels(days: 0..<15))
        #expect(harness.job.id == "forecastCalibration")
        #expect(harness.job.everyWeeks == 4)
        let runner = WeeklyJobRunner(defaults: harness.defaults, now: harness.clock.closure, calendar: Fixture.calendar, jobs: [harness.job])
        await runner.runDue()
        #expect(try await harness.runs().count == 1)
        for week in 1...3 {
            harness.clock.set(Fixture.at(day: 21 + 7 * week, hour: 8))
            await runner.runDue()
            #expect(try await harness.runs().count == 1, "第 \(week) 周不到期")
        }
        harness.clock.set(Fixture.at(day: 49, hour: 8))
        await runner.runDue()
        #expect(try await harness.runs().count == 2)
        #expect(await runner.lastSuccessfulWeek(jobID: "forecastCalibration") == Self.week + 4)
    }

    @Test("个人参数存取：没存过 → 初值；存了 → 原样；解不开 → 初值")
    func stateDefaultsRoundTrip() throws {
        let defaults = makeDefaults()
        #expect(ForecastCalibrationState.load(from: defaults) == .initial)
        var moved = ForecastParameters.initial
        moved.theta = 0.35
        moved.e0General = -0.05
        let state = ForecastCalibrationState(parameters: moved, lastRunAt: Self.cutoff)
        try state.save(to: defaults)
        #expect(ForecastCalibrationState.load(from: defaults) == state)
        #expect(defaults.data(forKey: AppCoreConstants.ForecastCalibration.defaultsKey) == (try CanonicalJSON.encode(state)))
        defaults.set(Data("not json".utf8), forKey: AppCoreConstants.ForecastCalibration.defaultsKey)
        #expect(ForecastCalibrationState.load(from: defaults) == .initial)
    }
}
