import Experiment
import Foundation
import Ingestion
import Insights
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 行为关联的服务侧（阶段 7 Task 25）：`Insights` 的 Newey–West 与实验分析的按日聚合 HAC 逐位对拍、库里的记录 → 行为日原料、
/// 每周一次的事件（幂等）、周报第五句读同一周这一份。真实的内存库、串行。
@Suite("InsightsService：行为关联", .serialized)
struct InsightsAssociationsTests {

    @Test("Newey–West 与 Experiment 的 DayClusteredHAC 在「每日一个单元」时逐位相同（含空日、间隔大于滞后的段、4 列与 2 列）")
    func neweyWestMatchesDayClusteredHAC() throws {
        var generator = SeededGenerator(seed: 2_026)
        func uniform() -> Double { Double(generator.next() >> 11) / Double(1 << 53) }
        for columns in [2, 4] {
            var day = 0
            var dayIndex: [Int] = []
            var design: [[Double]] = []
            var residuals: [Double] = []
            for row in 0..<90 {
                day += row % 17 == 0 ? 9 : (row % 5 == 0 ? 2 : 1)
                dayIndex.append(day)
                design.append([1, uniform() < 0.3 ? 1 : 0, uniform() < 0.28 ? 1 : 0, 2 * uniform() - 1].prefix(columns).map { $0 })
                residuals.append(uniform() - 0.5)
            }
            let ours = try #require(DailyNeweyWest.covariance(design: design, residuals: residuals, dayIndex: dayIndex, lag: 7))
            let theirs = try #require(DayClusteredHAC.covariance(design: design, residuals: residuals, dayIndex: dayIndex, lag: 7))
            #expect(ours == theirs, "\(columns) 列")
        }
    }

    /// 周期 c<d>（day d − 1 的 23:00 入睡）的一夜与白天，外加引擎输出（次夜 d_t 与标签）。
    private static func seed(_ store: VitalsStore, days: ClosedRange<Int>, late: Set<Int> = [], hrvDeviation: (Int) -> Double = { _ in 0 }) async throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        for day in days {
            let cycle = Fixture.cycle(startDay: day, id: "c\(day)")
            let start = cycle.start
            let sleep = SleepRecord(
                sleepID: SleepID("s\(day)"), start: start, end: start.addingTimeInterval(8 * 3_600), timezoneOffset: Fixture.offset,
                isNap: false, scoreState: .scored, totalSleepTime: 7 * 3_600, remTime: 5_400, slowWaveTime: 5_400, awakeTime: 1_800,
                respiratoryRate: 14, sleepNeeded: 7.5 * 3_600, updatedAt: start
            )
            let fetched = start.addingTimeInterval(9 * 3_600)
            _ = try await store.ingest(cycle: cycle, fetchedAt: fetched)
            _ = try await store.ingest(sleep: sleep, fetchedAt: fetched)
            _ = try await store.ingest(recovery: RecoveryRecord(
                cycleID: cycle.cycleID, sleepID: sleep.sleepID, scoreState: .scored, userCalibrating: false, restingHeartRate: 52,
                hrvRMSSD: 60, spo2Percentage: 96, skinTempCelsius: 33.4, updatedAt: fetched
            ), fetchedAt: fetched)
            let level = FeatureDailyOutput(level: 4.1, levelInterval: 4...4.2, deviationFromLevel: hrvDeviation(day), standardizedInnovation: 0, logPredictiveDensity: nil)
            let output = DailyEngineOutput(
                cycleID: cycle.cycleID, dayIndex: day,
                activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
                labels: late.contains(day) ? [.late] : [], features: [.lnRMSSD: level], baselineZ: [:], acute: .none, acuteIsYellow: false,
                cusumStatistic: 0, cusumIsRed: false, band: .within, longTermFindings: [], behaviorFindings: [], degradations: []
            )
            try await store.appendEvent(cycleID: "c\(day)", kind: EngineService.engineRunEventKind, detail: try encoder.encode(output), at: fetched)
        }
    }

    private static func service(store: VitalsStore, defaults: SharedDefaults, now: Date) -> InsightsService {
        InsightsService(
            store: store, sources: InsightsSources(relabels: { [:] }, crossSource: { nil }, hardwareChanges: { [] }),
            preferences: defaults, now: { now }
        )
    }

    @Test("库里的记录 → 行为日原料：journal 按周期起点对齐、没答的周期缺键；白天窗里的 WHOOP 锻炼与小睡；次夜的 LATE 与 d_t 取次夜周期的引擎输出；次晨感觉取醒来那天早上的打卡")
    func factsFromStore() async throws {
        let store = try Fixture.makeStore()
        try await Self.seed(store, days: 0...5, late: [3], hrvDeviation: { $0 == 3 ? -0.2 : 0.01 })
        // 周期 c<d> 在 day d − 1 的 23:00 入睡、day d 的 07:00 起床，白天 = day d（行为日）。c2 的白天（day 2）：18:00–21:00 锻炼、13:00 小睡；
        // c2 答了饮酒「是」、c4 答「否」，其余没答。
        let workout = WhoopWorkoutRecord(
            workoutID: WorkoutID("w"), start: Fixture.at(day: 2, hour: 18), end: Fixture.at(day: 2, hour: 21), timezoneOffset: Fixture.offset,
            sportName: "running", sportID: 0, scoreState: .scored, strain: 12, averageHeartRate: nil, maxHeartRate: nil, kilojoule: nil,
            percentRecorded: nil, distanceMeter: nil, altitudeGainMeter: nil, altitudeChangeMeter: nil, zoneDurations: [], updatedAt: Fixture.at(day: 3, hour: 0)
        )
        _ = try await store.ingest(whoopWorkout: workout, fetchedAt: Fixture.at(day: 3, hour: 0))
        let nap = SleepRecord(
            sleepID: SleepID("nap"), start: Fixture.at(day: 2, hour: 13), end: Fixture.at(day: 2, hour: 13.5), timezoneOffset: Fixture.offset,
            isNap: true, scoreState: .scored, totalSleepTime: 1_500, remTime: nil, slowWaveTime: nil, awakeTime: nil, respiratoryRate: nil,
            sleepNeeded: nil, updatedAt: Fixture.at(day: 2, hour: 14)
        )
        _ = try await store.ingest(sleep: nap, fetchedAt: Fixture.at(day: 2, hour: 14))
        let tags = [(2, true), (4, false)].map { cycleDay, yes in
            ExportEnvelope.JournalTag(
                cycleStart: Fixture.cycle(startDay: cycleDay).start, cycleEnd: Fixture.cycle(startDay: cycleDay + 1).start,
                question: "Have any alcoholic drinks?", answeredYes: yes, notes: ""
            )
        }
        _ = try await store.importEnvelope(ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: Fixture.at(day: 5, hour: 9), observations: [],
            settlements: [], events: [], journalTags: tags
        ))
        // day 3 早上 07:30 打卡 4 分（周期 c3 那一夜醒来的早上 = c2 白天的「次晨」）。
        let checkIn = FeelCheckIn(
            id: "feel.1", recordedAt: Fixture.at(day: 3, hour: 7.5), timezoneOffset: Fixture.offset, slot: .morning, feel: 4, energy: nil, entry: .app
        )
        try await store.appendEvent(cycleID: "c3", kind: FeelCheckIn.eventKind, detail: try CanonicalJSON.encode(checkIn), at: checkIn.recordedAt)

        let service = Self.service(store: store, defaults: makeDefaults(), now: Fixture.at(day: 6, hour: 9))
        let asOf = LocalDay(date: Fixture.at(day: 4, hour: 12), calendar: Fixture.calendar)
        let facts = try await service.behaviorFacts(asOf: asOf)
        let byDay = Dictionary(uniqueKeysWithValues: facts.map { ($0.day, $0) })
        // c2 的白天 = day 2（c2 那一夜的夜锚点日 day 1，+1）。
        let c2 = try #require(byDay[LocalDay(date: Fixture.at(day: 2, hour: 12), calendar: Fixture.calendar)])
        #expect(c2.alcohol == true && c2.workoutEnds == [workout.end] && c2.naps == 1 && c2.whoopDayKnown)
        #expect(c2.nextNightLate == true && c2.nextNightHRVDeviation == -0.2, "次夜 = 周期 c3：带 LATE、d_t −0.2")
        #expect(c2.nextMorningFeel == 4 && c2.nextNightSleepHours == 7 && c2.priorNightSleepHours == 7)
        let c3 = try #require(byDay[LocalDay(date: Fixture.at(day: 3, hour: 12), calendar: Fixture.calendar)])
        #expect(c3.alcohol == nil && c3.workoutEnds.isEmpty && c3.naps == 0 && c3.nextNightLate == false && c3.nextMorningFeel == nil)
        let c4 = try #require(byDay[LocalDay(date: Fixture.at(day: 4, hour: 12), calendar: Fixture.calendar)])
        #expect(c4.alcohol == false)
        #expect(facts.allSatisfy { $0.day <= asOf })
        // 表：c2 的白天 workoutDay、napDay、lateBedtime 都是「是」、晚锻炼（21:00 结束、23:00 入睡 → 2 小时）也是。
        let table = BehaviorDays.table(facts)
        let row = try #require(table.first { $0.day == c2.day })
        #expect(row.behaviors["workoutDay"] == true && row.behaviors["napDay"] == true && row.behaviors["lateWorkout"] == true)
        #expect(row.behaviors["loggedAlcohol"] == true && row.behaviors["lateBedtime"] == true)
    }

    @Test("一周一次：落 behaviorAssociations 事件（同一周重跑不重复落）；周报第五句读同一周这一份（clear 的关联 → 「试一试」）；周任务算上一周")
    func weeklyRunAndDigest() async throws {
        let store = try Fixture.makeStore()
        let defaults = makeDefaults()
        let now = Fixture.at(day: 8, hour: 8)
        let service = Self.service(store: store, defaults: defaults, now: now)
        let week = WeekIndex.index(of: Fixture.at(day: 7, hour: 20), calendar: Fixture.calendar)
        let run = try await service.assembleBehaviorAssociations(weekIndex: week, calendar: Fixture.calendar)
        #expect(run.weekIndex == week && run.asOf == LocalDay(date: Fixture.at(day: 7, hour: 12), calendar: Fixture.calendar))
        #expect(run.associations.isEmpty && run.evaluatedPairs == 0, "空库：没有可评估的对")
        _ = try await service.assembleBehaviorAssociations(weekIndex: week, calendar: Fixture.calendar)
        #expect(try await store.events(kind: BehaviorAssociationRun.eventKind).count == 1)
        #expect(await service.behaviorAssociations(weekIndex: week) == run)

        // 这一周另有一份报出 clear 关联的运行（最后一条为准）→ 周报第五句是「试一试」（周报这一周有数据时；这里给一份有夜的库）。
        try await Self.seed(store, days: -40...7)
        let association = BehaviorAssociation(
            behavior: .loggedAlcohol, outcome: .nextNightHRV, daysWith: 20, daysWithout: 90, effect: -9, interval95: -14 ... -4, unit: .percent,
            qValue: 0.01, strength: .clear, coOccursWith: [], proposal: nil
        )
        let clear = BehaviorAssociationRun(weekIndex: week, asOf: run.asOf, evaluatedPairs: 12, associations: [association])
        try await store.appendEvent(cycleID: "", kind: BehaviorAssociationRun.eventKind, detail: try CanonicalJSON.encode(clear), at: now.addingTimeInterval(60))
        let digest = try await service.assembleWeeklyDigest(weekIndex: week, calendar: Fixture.calendar)
        #expect(digest.sentences.last == DigestSentence(topic: .oneSuggestion, verdict: .suggestion(.tryAssociation(.loggedAlcohol))))
        #expect(ReportRenderer.lines(for: digest, language: .en).last
            == "If you're curious about the alcohol you logged, you could check it with a short self-experiment")

        // 周任务算上一周。
        let slot = InsightsServiceSlot()
        slot.set(service)
        let job = BehaviorAssociationJob(insights: { slot.current }, calendar: Fixture.calendar)
        try await job.run(weekIndex: week + 2)
        #expect(await service.behaviorAssociations(weekIndex: week + 1) != nil)
        #expect(job.id == "behaviorAssociations" && job.everyWeeks == 1)
    }
}
