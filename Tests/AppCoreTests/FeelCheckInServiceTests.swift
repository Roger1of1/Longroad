import Foundation
import Ingestion
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// 一键感觉打卡的服务（阶段 7 Task 22，裁定 R-P7-40）：落 `feelCheckIn` 事件（全留）、精力作预报标签（单独的事件种类）、
/// 当天报告的感觉摘要随打卡更新、读口与滚动一致率。
@Suite("FeelCheckInService：落事件、预报标签、报告的感觉摘要、一致率", .serialized)
struct FeelCheckInServiceTests {

    /// 一份第 `day` 天（夜锚点日）的报告：显示档 `tier`（nil = haze 全）。周期号 `c<day>`。
    static func report(day: Int, tier: StatusTier?) -> DailyReport {
        let settledAt = Fixture.at(day: day + 1, hour: 7.5)
        let facts = tier == nil
            ? HazeFacts(
                isProvisional: false, isScored: false, hasSleepRecord: true, isTravel: false, bandEstablished: true, weekWindowEvaluable: true,
                watchWornYesterday: true, appleDataAvailable: true, isAgeCalibrating: false, isStale: false
            )
            : .complete
        let base = ReportSceneConsistencyTests.report(haze: facts, tier: tier ?? .steady, generatedAt: settledAt)
        return DailyReport(
            cycleID: CycleID("c\(day)"), day: LocalDay(date: Fixture.at(day: day, hour: 12), calendar: Fixture.calendar),
            generatedAt: settledAt, versions: base.versions, settlementKind: base.settlementKind, coverage: base.coverage,
            baseline: base.baseline, confidence: base.confidence, haze: base.haze, readiness: base.readiness, offSignal: base.offSignal,
            bodyAge: nil, action: nil, feel: nil, dataNotes: [], revision: nil
        )
    }

    private static let inputs = ForecastInputs(
        episodes: [SleepEpisode(start: Fixture.at(day: 0, hour: -1), end: Fixture.at(day: 0, hour: 7))], wakeTime: Fixture.at(day: 0, hour: 7),
        habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil, timezoneOffset: Fixture.offset, usesSteadyStateStart: false
    )

    private func service(_ store: VitalsStore, now _: Date) -> FeelCheckInService {
        FeelCheckInService(
            store: store, labels: ForecastLabelRecorder(store: store, inputs: { Self.inputs }), calendar: Fixture.calendar
        )
    }

    private func checkInEvents(_ store: VitalsStore) async throws -> [FeelCheckIn] {
        try await store.events(kind: FeelCheckIn.eventKind).map { try CanonicalJSON.decode(FeelCheckIn.self, from: $0.detail) }
    }

    @Test("落事件：时段按当地时刻、id = feel.<秒>、同时段再打一次事件全留、latest(for:) 取最后一条；超出 1…5 被拒且不落")
    func recordsEvents() async throws {
        let store = try Fixture.makeStore()
        let service = service(store, now: Fixture.at(day: 1, hour: 9))
        let first = try await service.record(feel: 2, energy: nil, entry: .widget, exposure: nil, at: Fixture.at(day: 1, hour: 7))
        let second = try await service.record(feel: 4, energy: 5, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 9))
        let evening = try await service.record(feel: 3, energy: nil, entry: .notification, exposure: nil, at: Fixture.at(day: 1, hour: 20))
        #expect(first.slot == .morning && second.slot == .morning && evening.slot == .evening)
        #expect(first.id == "feel.\(Int(Fixture.at(day: 1, hour: 7).timeIntervalSince1970))")
        #expect(first.timezoneOffset == Fixture.offset)
        #expect(try await checkInEvents(store) == [first, second, evening], "事件全留")
        let day = LocalDay(date: Fixture.at(day: 1, hour: 7), calendar: Fixture.calendar)
        #expect(await service.latest(for: day) == evening)
        #expect(await service.latest(for: day, slot: .morning) == second, "同一时段后写覆盖前写")
        await #expect(throws: FeelCheckInError.outOfRange) {
            try await service.record(feel: 6, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 10))
        }
        await #expect(throws: FeelCheckInError.outOfRange) {
            try await service.record(feel: 3, energy: 0, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 10))
        }
        #expect(try await checkInEvents(store).count == 3)
    }

    @Test("Forecast labels (LP2): both answers → an energy and a feeling label; energy missing → a feeling label only, never energy")
    func forecastLabels() async throws {
        let store = try Fixture.makeStore()
        let service = service(store, now: Fixture.at(day: 1, hour: 9))
        _ = try await service.record(feel: 2, energy: 4, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 8))
        _ = try await service.record(feel: 5, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 14))
        let events = try await store.events(kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind)
        // The energy and feeling labels of one check-in share a record time and are saved in one batch; the store orders only by
        // record time, so their relative order is undefined. Order ties by outcome before comparing.
        let labels = try events.map { try CanonicalJSON.decode(ForecastLabel.self, from: $0.detail) }
            .sorted { ($0.referenceTime, $0.outcome.rawValue) < ($1.referenceTime, $1.outcome.rawValue) }
        #expect(labels.map(\.outcome) == [.energy, .feeling, .feeling])
        #expect(labels.map(\.rating) == [4, 2, 5], "the feel answer is never used as the energy value")
        #expect(labels.map(\.referenceTime) == [Fixture.at(day: 1, hour: 8), Fixture.at(day: 1, hour: 8), Fixture.at(day: 1, hour: 14)])
        #expect(events.map(\.recordedAt) == labels.map(\.referenceTime), "record time = check-in time")
        #expect(labels.allSatisfy { $0.inputs == Self.inputs })
        #expect(labels.filter(ForecastCalibrator.trainsEnergyForecast).map(\.rating) == [4], "only the declared energy answer trains")
        #expect(try await store.events(kind: AppCoreConstants.ForecastCalibration.labelEventKind).isEmpty, "会话自评的标签表不变")
    }

    @Test("Typed energy record (LP6 section 11): every check-in stores both questions (v2), its surface and the entry point's exposure; its labels link back")
    func typedEnergyRecord() async throws {
        let store = try Fixture.makeStore()
        let service = service(store, now: Fixture.at(day: 1, hour: 9))
        let shown = CheckInExposure(
            shownAt: Fixture.at(day: 1, hour: 8) - 25, sky: .clear, spirit: .high, snapshotGeneratedAt: Fixture.at(day: 1, hour: 7.9),
            sceneVersion: SceneEngine.version
        )
        let answered = try await service.record(feel: 2, energy: 4, entry: .app, exposure: shown, at: Fixture.at(day: 1, hour: 8))
        let blank = try await service.record(feel: 3, energy: nil, entry: .widget, exposure: nil, at: Fixture.at(day: 1, hour: 14))
        #expect(try await checkInEvents(store) == [answered, blank], "stored as returned")
        for checkIn in [answered, blank] {
            #expect(checkIn.feelQuestion == CheckInQuestion(id: "checkIn.feel", version: 2))
            #expect(checkIn.energyQuestion == CheckInQuestion(id: "checkIn.energy", version: 2), "asked even when left blank")
        }
        #expect(answered.entry == .app && answered.exposure == shown)
        #expect(blank.entry == .widget && blank.exposure == nil, "an entry point without a picture records none")
        #expect(SceneConstants.Scene.CurrentEnergy.questionVersions.contains(InsightsConstants.CheckIn.energyQuestion.version),
                "a version LP4-D5's band mapping covers, or the answer would change nothing")

        let labels = try await store.events(kind: AppCoreConstants.ForecastCalibration.checkInLabelEventKind)
            .map { try CanonicalJSON.decode(ForecastLabel.self, from: $0.detail) }
        #expect(labels.count == 3)
        #expect(labels.filter { $0.referenceTime == answered.recordedAt }.allSatisfy { $0.checkInID == answered.id })
        #expect(labels.filter { $0.referenceTime == blank.recordedAt }.map(\.checkInID) == [blank.id])
        #expect(labels.first { $0.outcome == .energy }?.checkInID == answered.id)

        // The scene reads the stored question version (LP4's current-energy reports).
        let reports = SceneInputsBuilder.currentEnergyReports(
            checkIns: [answered], dayStart: Fixture.at(day: 1, hour: 4), now: Fixture.at(day: 1, hour: 9)
        )
        #expect(reports.map(\.questionVersion) == [2] && reports.map(\.surface) == ["app"])
        #expect(reports.map(\.band) == [.high])
    }

    @Test("报告的感觉摘要：打卡后当天（起床日 = 报告日 + 1；这份报告没有 wakeDay，按旧报告退回）的报告补上最新一条与今晨一致性；午 / 晚的打卡只换最新一条、一致性仍按早上")
    func reportFeelSummary() async throws {
        let store = try Fixture.makeStore()
        try await DailyReportLog.append(Self.report(day: 0, tier: .go), at: Fixture.at(day: 1, hour: 7.5), store: store)
        let service = service(store, now: Fixture.at(day: 1, hour: 9))
        let morning = try await service.record(feel: 1, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 8))
        var report = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("c0")))
        #expect(report.feel == FeelSummary(latest: morning, agreement: .feelsWorseThanData))
        #expect(report.displayTier == .go, "打卡改不了档")
        let evening = try await service.record(feel: 5, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 21))
        report = try #require(try await DailyReportLog.latest(store: store, cycleID: CycleID("c0")))
        #expect(report.feel == FeelSummary(latest: evening, agreement: .feelsWorseThanData))
        // 第二天的打卡不挂到这份报告上。
        _ = try await service.record(feel: 3, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 2, hour: 8))
        #expect(try await DailyReportLog.latest(store: store, cycleID: CycleID("c0"))?.feel?.latest == evening)
    }

    @Test("夜班（风险名单审查第 8 条）：第 1 天 13:00 睡到 21:00 的那份报告醒来日是第 1 天——当晚 21:30 的打卡挂上它，第 2 天早上的不挂")
    func nightShiftSleeperCheckIns() async throws {
        let store = try Fixture.makeStore()
        let base = Self.report(day: 1, tier: .go)
        let shift = DailyReport(
            cycleID: base.cycleID, day: base.day, generatedAt: Fixture.at(day: 1, hour: 21.2), versions: base.versions,
            settlementKind: base.settlementKind, coverage: base.coverage, baseline: base.baseline, confidence: base.confidence,
            haze: base.haze, readiness: base.readiness, offSignal: base.offSignal, bodyAge: nil, action: nil, feel: nil, dataNotes: [],
            revision: nil, wakeDay: LocalDay(date: Fixture.at(day: 1, hour: 21), calendar: Fixture.calendar)
        )
        #expect(shift.effectiveWakeDay == shift.day, "醒来日与夜锚点日同一天（「+ 1」会错成第 2 天）")
        try await DailyReportLog.append(shift, at: Fixture.at(day: 1, hour: 21.2), store: store)
        let service = service(store, now: Fixture.at(day: 1, hour: 21.5))
        let evening = try await service.record(feel: 2, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 21.5))
        #expect(try await DailyReportLog.latest(store: store, cycleID: CycleID("c1"))?.feel?.latest == evening)
        _ = try await service.record(feel: 5, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 2, hour: 8))
        #expect(try await DailyReportLog.latest(store: store, cycleID: CycleID("c1"))?.feel?.latest == evening, "第 2 天早上的打卡不挂到它上面")
    }

    @Test("补齐也带上感觉：打卡早于结算（报告还没有）→ 结算后的补齐照样给出当天的感觉摘要")
    func enrichmentCarriesFeel() async throws {
        let store = try Fixture.makeStore()
        let feel = service(store, now: Fixture.at(day: 1, hour: 6.5))
        let early = try await feel.record(feel: 4, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 6.5))
        try await DailyReportLog.append(Self.report(day: 0, tier: .care), at: Fixture.at(day: 1, hour: 7.5), store: store)
        let insights = InsightsService(
            store: store,
            sources: InsightsSources(relabels: { [:] }, crossSource: { nil }, hardwareChanges: { [] }),
            preferences: makeDefaults(), now: { Fixture.at(day: 1, hour: 7.6) }
        )
        let report = try #require(await insights.afterSettlement(cycleID: CycleID("c0")))
        #expect(report.feel == FeelSummary(latest: early, agreement: .feelsBetterThanData))
    }

    @Test("一致率：只数早上的、每天一条（最后一条）、有档的天；< 20 天不出；够了给一致率、更好率、更差率与 Wilson 区间")
    func agreementStats() async throws {
        let store = try Fixture.makeStore()
        let service = service(store, now: Fixture.at(day: 40, hour: 9))
        for day in 0..<25 {
            // 第 0–19 天 Go、第 20–24 天 haze 全；第 5 天起感觉 5（一致），之前感觉 1（更差）。
            try await DailyReportLog.append(Self.report(day: day, tier: day < 20 ? .go : nil), at: Fixture.at(day: day + 1, hour: 7.5), store: store)
            _ = try await service.record(feel: 3, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: day + 1, hour: 7.8))
            _ = try await service.record(feel: day < 5 ? 1 : 5, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: day + 1, hour: 8))
            _ = try await service.record(feel: 1, energy: nil, entry: .app, exposure: nil, at: Fixture.at(day: day + 1, hour: 19))
        }
        #expect(await service.stats(through: Fixture.at(day: 19, hour: 23)) == nil, "到第 19 天只有 19 个有档的早上")
        let stats = try #require(await service.stats(through: Fixture.at(day: 40, hour: 0)))
        #expect(stats.count == 20)
        #expect(stats.agreeRate == 0.75 && stats.worseRate == 0.25 && stats.betterRate == 0)
        #expect(stats.agreeInterval95 == FeelAgreementStats.wilson(successes: 15, trials: 20))
    }

    @Test("备份导出含 feelCheckIn 事件（事件表本来就整表导出）")
    func exportCarriesCheckIns() async throws {
        let store = try Fixture.makeStore()
        _ = try await service(store, now: Fixture.at(day: 1, hour: 8)).record(feel: 4, energy: 3, entry: .app, exposure: nil, at: Fixture.at(day: 1, hour: 8))
        let envelope = try await store.exportEnvelope()
        #expect(envelope.events.contains { $0.kind == FeelCheckIn.eventKind })
    }

    // MARK: - Context (research EV-2, 1 November 2026)

    @Test("Context (EV-2): the provider's context is stored with the check-in at its time; without a provider, or past the read limit, the check-in is stored without one")
    func contextIsRecordedWithinItsLimit() async throws {
        let store = try Fixture.makeStore()
        let at = Fixture.at(day: 1, hour: 8)
        let context = CheckInContext(stepsBefore: 412, minutesSinceWorkoutEnd: 35, workoutsRead: true)
        let asked = TestClock(.distantPast)
        let withContext = FeelCheckInService(
            store: store, labels: nil, calendar: Fixture.calendar, insightsProvider: { nil },
            contextProvider: { time in
                asked.set(time)
                return context
            }
        )
        let recorded = try await withContext.record(feel: 4, energy: 3, entry: .app, exposure: nil, at: at)
        #expect(recorded.context == context && asked.closure() == at, "read at the check-in's own time")

        let without = try await service(store, now: at).record(feel: 3, energy: nil, entry: .app, exposure: nil, at: at + 3_600)
        #expect(without.context == nil)

        let slow = FeelCheckInService(
            store: store, labels: nil, calendar: Fixture.calendar, insightsProvider: { nil },
            contextProvider: { _ in
                try? await Task.sleep(for: .seconds(30))
                return context
            }
        )
        let started = Date()
        let late = try await slow.record(feel: 2, energy: 2, entry: .app, exposure: nil, at: at + 7_200)
        #expect(late.context == nil, "past the limit the check-in is stored without context")
        #expect(Date().timeIntervalSince(started) < FeelCheckInService.contextReadLimit + 10, "the check-in does not wait for the read")
        #expect(try await checkInEvents(store) == [recorded, without, late], "stored as returned")
    }

    @Test("Context reader: whole minutes since a workout's end, rounded down; nil without one; unread workouts drop the minutes")
    func contextMinutes() {
        let at = Fixture.at(day: 1, hour: 8)
        #expect(CheckInContextReader.minutes(since: at - 35 * 60 - 59, at: at) == 35)
        #expect(CheckInContextReader.minutes(since: at, at: at) == 0)
        #expect(CheckInContextReader.minutes(since: nil, at: at) == nil)
        #expect(CheckInContext(stepsBefore: nil, minutesSinceWorkoutEnd: 12, workoutsRead: false).minutesSinceWorkoutEnd == nil)
        #expect(InsightsConstants.CheckIn.contextStepsWindow == 600 && InsightsConstants.CheckIn.contextWorkoutWindow == 5_400)
    }
}
