import Foundation
import Ingestion
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 精神预报校准的周任务（阶段 4 计划 Task 11）：读最近 26 周的 `forecastLabel` → `ForecastCalibrator.step` → 落
/// `forecastCalibration` 事件 → 存个人参数（`"forecast.calibration"`）。真实内存库。
@Suite("精神预报校准周任务：四周一次、≥ 40 条、每次最多一格（规格 10.3）", .serialized)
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

        init(labels: [ForecastLabel], now: Date = Fixture.at(day: 21, hour: 8)) async throws {
            store = try Fixture.makeStore()
            defaults = makeDefaults()
            clock = TestClock(now)
            try await store.upsertSettlement(try Fixture.settlement(cycleID: "cycle-21", settledAt: Fixture.at(day: 21, hour: 7.5)))
            // 标签按自评时刻（参考时刻后一分钟）记录，与会话服务落的一致。
            try await store.appendEvents(try labels.map { label in
                (cycleID: "", kind: AppCoreConstants.ForecastCalibration.labelEventKind,
                 detail: try CanonicalJSON.encode(label), at: label.referenceTime.addingTimeInterval(60))
            })
            job = ForecastCalibrationJob(store: store, defaults: defaults, calendar: Fixture.calendar, now: clock.closure)
        }

        func runs() async throws -> [(event: EventLogSnapshot, run: ForecastCalibrationRun)] {
            try await store.events(kind: AppCoreConstants.ForecastCalibration.runEventKind).map {
                ($0, try CanonicalJSON.decode(ForecastCalibrationRun.self, from: $0.detail))
            }
        }
    }

    @Test("≥ 40 条：邻格一步、存 forecast.calibration、落 forecastCalibration 事件；同一周重跑不重复写；不足 4 周不再跑")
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
        #expect(abs(stored.parameters.e0 - ForecastParameters.initial.e0) <= 0.05 + 1e-9)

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

    @Test("少于 40 条：不改状态、不落事件，个人参数与规格初值逐位相同")
    func tooFewLabelsChangesNothing() async throws {
        let harness = try await Harness(labels: Array(Self.labels(days: 0..<15).prefix(39)))
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.runs().isEmpty)
        #expect(harness.defaults.data(forKey: AppCoreConstants.ForecastCalibration.defaultsKey) == nil, "一个字节都不写")
        #expect(ForecastCalibrationState.load(from: harness.defaults) == .initial)
        #expect(ForecastCalibrationState.load(from: harness.defaults).parameters == .initial)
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
        let state = ForecastCalibrationState(parameters: moved, lastRunAt: Self.cutoff)
        try state.save(to: defaults)
        #expect(ForecastCalibrationState.load(from: defaults) == state)
        #expect(defaults.data(forKey: AppCoreConstants.ForecastCalibration.defaultsKey) == (try CanonicalJSON.encode(state)))
        defaults.set(Data("not json".utf8), forKey: AppCoreConstants.ForecastCalibration.defaultsKey)
        #expect(ForecastCalibrationState.load(from: defaults) == .initial)
    }
}
