import Foundation
import Ingestion
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 精神预报校准与记分卡的周任务（阶段 4 计划 Task 11；阶段 7 Task 26）：读最近 26 周的 `forecastLabel` ∪ `forecastCheckInLabel` →
/// (LP2: only `.energy` labels count; most fixtures below declare `.energy`, the LP2 tests use real session / feeling outcomes) →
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
                ForecastLabel(outcome: .energy, referenceTime: Fixture.at(day: day, hour: hour), rating: rating, inputs: inputs(day: day))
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
        let late = ForecastLabel(outcome: .energy, referenceTime: Self.cutoff.addingTimeInterval(-30), rating: 1, inputs: Self.inputs(day: 14))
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

    @Test("LP2: only energy answers train; session ratings and feel answers are kept, identifiable; a slot's latest check-in supplies its labels")
    func onlyEnergyLabelsTrain() async throws {
        // 20 session ratings (days 0–4): kept as `.sessionRating`, never energy.
        let sessions = Self.labels(days: 0..<5).map { $0.with(outcome: .sessionRating) }
        // Check-ins on days 0–14 at 09:00 (energy 4, feel 1) and 21:00 (energy 2, feel 5): 30 energy + 30 feeling labels.
        var energy: [ForecastLabel] = []
        var feeling: [ForecastLabel] = []
        for day in 0..<15 {
            for (hour, energyValue, feelValue) in [(9.0, 4, 1), (21.0, 2, 5)] {
                let labels = ForecastLabel.checkInLabels(
                    feel: feelValue, energy: energyValue, referenceTime: Fixture.at(day: day, hour: hour), inputs: Self.inputs(day: day)
                )
                energy.append(labels[0])
                feeling.append(labels[1])
            }
        }
        // Corrections in the same slot (R-P7-F5: the slot's latest check-in decides): day 5 morning 09:40 with both answers replaces
        // both labels of that slot; day 7 morning 10:00 without energy replaces the slot's labels too, so that slot has no energy
        // label any more. One extra afternoon check-in on day 7 keeps the energy count at 30.
        let morningFix = ForecastLabel.checkInLabels(feel: 2, energy: 5, referenceTime: Fixture.at(day: 5, hour: 9 + 40.0 / 60), inputs: Self.inputs(day: 5))
        let feelOnly = ForecastLabel.checkInLabels(feel: 3, energy: nil, referenceTime: Fixture.at(day: 7, hour: 10), inputs: Self.inputs(day: 7))
        let afternoon = ForecastLabel.checkInLabels(feel: 3, energy: 3, referenceTime: Fixture.at(day: 7, hour: 15), inputs: Self.inputs(day: 7))
        #expect(morningFix.map(\.outcome) == [.energy, .feeling] && feelOnly.map(\.outcome) == [.feeling])
        let checkIns = energy + feeling + morningFix + feelOnly + afternoon
        let harness = try await Harness(labels: sessions, checkIns: checkIns)

        let effective = ForecastCalibrationJob.checkInLabels(checkIns.map { ($0, $0.referenceTime) })
        #expect(effective.count == 61)
        let effectiveEnergy = effective.filter { $0.outcome == .energy }
        #expect(effectiveEnergy.count == 30 && effectiveEnergy.contains(morningFix[0]) && !effectiveEnergy.contains(energy[10]))
        #expect(!effectiveEnergy.contains(energy[14]), "day 7 09:00 energy dropped: the slot's latest check-in skipped energy")
        #expect(effectiveEnergy.contains(afternoon[0]))
        #expect(effective.contains(feelOnly[0]) && !effective.contains(feeling[14]))
        #expect(ForecastCalibrationJob.checkInLabels(checkIns.reversed().map { ($0, $0.referenceTime) }) == effective, "independent of input order")

        let loaded = try await ForecastCalibrationJob.labels(store: harness.store, before: Self.cutoff)
        #expect(loaded.count == 81)
        #expect(loaded.filter { $0.outcome == .sessionRating }.count == 20)
        #expect(loaded.filter { $0.outcome == .feeling }.count == 31)
        #expect(loaded.filter { $0.outcome == .energy }.count == 30)
        try await harness.job.run(weekIndex: Self.week)
        let runs = try await harness.runs()
        try #require(runs.count == 1)
        #expect(runs[0].run.labels == 30, "only the 30 energy answers count")
        #expect(runs[0].run == ForecastCalibrator.step(state: .initial, labels: effectiveEnergy, now: Self.cutoff).run)

        // Session ratings and feel answers alone (20 + 30 effective labels, none of them energy): calibration and the scorecard do not run.
        let withoutEnergy = try await Harness(labels: sessions, checkIns: feeling + feelOnly)
        try await withoutEnergy.job.run(weekIndex: Self.week)
        #expect(try await withoutEnergy.runs().isEmpty)
        #expect(try await withoutEnergy.scorecards().isEmpty)
        #expect(ForecastCalibrationState.load(from: withoutEnergy.defaults) == .initial)
    }

    @Test("LP2: session-only ratings never calibrate or score the energy forecast, however many there are")
    func sessionOnlyRatingsDoNotTrain() async throws {
        let sessions = Self.labels(days: 0..<15).map { $0.with(outcome: .sessionRating) }
        let harness = try await Harness(labels: sessions)
        #expect(try await ForecastCalibrationJob.labels(store: harness.store, before: Self.cutoff).count == sessions.count)
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.runs().isEmpty)
        #expect(try await harness.scorecards().isEmpty)
        #expect(harness.defaults.data(forKey: AppCoreConstants.ForecastCalibration.defaultsKey) == nil)
    }

    /// A label payload as 3.6.0 wrote it: the same JSON without the `outcome` key.
    static func legacyPayload(_ label: ForecastLabel) throws -> Data {
        let text = String(decoding: try CanonicalJSON.encode(label), as: UTF8.self)
        let legacy = text.replacingOccurrences(of: #""outcome":"\#(label.outcome.rawValue)","#, with: "")
        #expect(!legacy.contains("outcome"))
        return Data(legacy.utf8)
    }

    @Test("LP2: old event payloads decode; their meaning is recovered from the retained check-ins or marked unknown, never energy")
    func recoversLegacyPayloads() async throws {
        let harness = try await Harness(labels: [])
        func rating(_ value: Int, day: Int, hour: Double) -> ForecastLabel {
            ForecastLabel(outcome: .legacyUnknown, referenceTime: Fixture.at(day: day, hour: hour), rating: value, inputs: Self.inputs(day: day))
        }
        // Old check-in labels (value = energy ?? feel) with the check-ins the app kept at the same instant.
        let withEnergy = rating(4, day: 1, hour: 9)        // check-in feel 2, energy 4 → energy
        let feelOnly = rating(3, day: 2, hour: 9)          // check-in feel 3, no energy → feeling
        let orphan = rating(5, day: 3, hour: 9)            // no check-in kept → unknown
        let mismatch = rating(2, day: 4, hour: 9)          // check-in feel 2, energy 4: the old rule would have stored 4 → unknown
        let session = rating(5, day: 1, hour: 10)          // old session rating → session rating
        let answers: [(Date, Int, Int?)] = [
            (withEnergy.referenceTime, 2, 4), (feelOnly.referenceTime, 3, nil), (mismatch.referenceTime, 2, 4),
        ]
        for (at, feel, energyValue) in answers {
            let checkIn = FeelCheckIn(
                id: "feel.\(Int(at.timeIntervalSince1970))", recordedAt: at, timezoneOffset: Fixture.offset,
                slot: .morning, feel: feel, energy: energyValue, entry: .app
            )
            try await harness.store.appendEvent(cycleID: "", kind: FeelCheckIn.eventKind, detail: try CanonicalJSON.encode(checkIn), at: at)
        }
        for label in [withEnergy, feelOnly, orphan, mismatch] {
            try await harness.store.appendEvent(
                cycleID: "", kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind,
                detail: try Self.legacyPayload(label.with(outcome: .energy)), at: label.referenceTime
            )
        }
        try await harness.store.appendEvent(
            cycleID: "", kind: AppCoreConstants.ForecastCalibration.labelEventKind,
            detail: try Self.legacyPayload(session.with(outcome: .sessionRating)), at: session.referenceTime.addingTimeInterval(60)
        )

        let loaded = try await ForecastCalibrationJob.labels(store: harness.store, before: Self.cutoff)
        let outcomes = Dictionary(uniqueKeysWithValues: loaded.map { ("\($0.referenceTime.timeIntervalSince1970)", $0.outcome) })
        func outcome(_ label: ForecastLabel) -> ForecastLabelOutcome? { outcomes["\(label.referenceTime.timeIntervalSince1970)"] }
        #expect(loaded.count == 5)
        #expect(outcome(withEnergy) == .energy)
        #expect(outcome(feelOnly) == .feeling)
        #expect(outcome(orphan) == .legacyUnknown)
        #expect(outcome(mismatch) == .legacyUnknown)
        #expect(outcome(session) == .sessionRating)
        #expect(loaded.map(\.rating).sorted() == [2, 3, 4, 5, 5], "values are kept as stored")
        #expect(loaded.filter(ForecastCalibrator.trainsEnergyForecast) == [withEnergy.with(outcome: .energy)])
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
        #expect(ForecastScorecardCopy.lines(nil, language: .zhHans) == ["攒够 21 条精力回答后，这里会给预报打分。"])
    }

    @Test("LP2: scorecards from before SceneEngine 3.7.0 (mixed targets) are not shown; the not-enough sentence stays until an energy-only card exists")
    func hidesScorecardsScoredBeforeEnergyOnly() async throws {
        func card(_ version: String, day: Int) -> ForecastScorecard {
            ForecastScorecard(
                evaluatedAt: Fixture.at(day: day, hour: 0), sceneVersion: version, labels: 40,
                forecast: ForecastHitRate(hits: 26, total: 40), alwaysCloudy: ForecastHitRate(hits: 12, total: 40),
                persistence: ForecastHitRate(hits: 14, total: 40),
                versusAlwaysCloudy: .better, versusPersistence: .better, parameters: .initial
            )
        }
        func append(_ card: ForecastScorecard, to store: VitalsStore) async throws {
            try await store.appendEvent(
                cycleID: "", kind: ForecastScorecard.eventKind, detail: try CanonicalJSON.encode(card), at: card.evaluatedAt.addingTimeInterval(60)
            )
        }
        // A 3.6.0 card (scored mostly on session ratings) and too few energy answers for a new one.
        let harness = try await Harness(labels: Array(Self.labels(days: 0..<15).prefix(20)))
        let mixed = card("3.6.0", day: 14)
        try await append(mixed, to: harness.store)
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.scorecards() == [mixed], "no new card from 20 labels; the old event stays in the store")
        #expect(try await ForecastCalibrationJob.latestScorecard(store: harness.store) == nil)
        #expect(ForecastScorecardCopy.lines(nil, language: .en) == ["The forecast gets a score once there are 21 energy answers to check it against."])

        // Energy-only cards are shown even when the mixed card has a later cutoff; the version compare is numeric.
        let current = card(SceneEngine.version, day: 10)
        let later = card("3.10.0", day: 12)
        try await append(current, to: harness.store)
        #expect(try await ForecastCalibrationJob.latestScorecard(store: harness.store) == current)
        try await append(later, to: harness.store)
        #expect(try await ForecastCalibrationJob.latestScorecard(store: harness.store) == later)
        #expect(!card("3.6.9", day: 1).scoresEnergyOnly && card("3.7.0", day: 1).scoresEnergyOnly)
    }

    @Test("LP2: a pre-3.7.0 card at the same cutoff does not block the energy-only card (interrupted 3.6.0 run or restored backup)")
    func energyOnlyCardBesideMixedCardAtSameCutoff() async throws {
        let harness = try await Harness(labels: Self.labels(days: 0..<15))
        let mixed = ForecastScorecard(
            evaluatedAt: Self.cutoff, sceneVersion: "3.6.0", labels: 40,
            forecast: ForecastHitRate(hits: 26, total: 40), alwaysCloudy: ForecastHitRate(hits: 12, total: 40),
            persistence: ForecastHitRate(hits: 14, total: 40),
            versusAlwaysCloudy: .better, versusPersistence: .better, parameters: .initial
        )
        try await harness.store.appendEvent(
            cycleID: "", kind: ForecastScorecard.eventKind, detail: try CanonicalJSON.encode(mixed), at: Self.cutoff.addingTimeInterval(60)
        )
        try await harness.job.run(weekIndex: Self.week)
        let cards = try await harness.scorecards()
        try #require(cards.count == 2)
        #expect(cards[0] == mixed)
        #expect(cards[1].evaluatedAt == Self.cutoff && cards[1].scoresEnergyOnly)
        #expect(try await ForecastCalibrationJob.latestScorecard(store: harness.store) == cards[1])
        // Rerunning the same week finds the energy-only card and writes no third one.
        try await harness.job.run(weekIndex: Self.week)
        #expect(try await harness.scorecards() == cards)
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
