import Foundation
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// LP4 Steps A–B in AppCore (design `docs/plans/2026-10-22-lp4-scene-axes-design.md` §5.2): the current-energy inputs built from
/// stored records, the shadow reading, and the unchanged snapshot under the default `.morningTier` policy.
@Suite("LP4: current-energy inputs and the shadow spirit reading", .serialized)
struct SceneCurrentEnergyTests {

    private static func checkIn(feel: Int = 3, energy: Int?, at: Date, entry: CheckInEntry = .app) -> FeelCheckIn {
        FeelCheckIn(
            id: "feel.\(Int(at.timeIntervalSince1970))", recordedAt: at, timezoneOffset: Fixture.offset,
            slot: FeelCheckInRules.slot(recordedAt: at, timezoneOffset: Fixture.offset), feel: feel, energy: energy, entry: entry
        )
    }

    private static func store(_ checkIn: FeelCheckIn, in store: VitalsStore) async throws {
        try await store.appendEvent(cycleID: "", kind: FeelCheckIn.eventKind, detail: try CanonicalJSON.encode(checkIn), at: checkIn.recordedAt)
    }

    // MARK: - SceneInputsBuilder (pure)

    @Test("Reports: only explicit energy answers of the scene day, with the check-in's id, entry and time; the feel answer never")
    func reportsFromCheckIns() {
        let now = Fixture.at(day: 0, hour: 15)
        let dayStart = SceneHorizon.dayStart(containing: now, calendar: Fixture.calendar)
        #expect(dayStart == Fixture.at(day: 0, hour: 4))
        let checkIns = [
            Self.checkIn(feel: 5, energy: nil, at: Fixture.at(day: 0, hour: 9)),
            Self.checkIn(feel: 2, energy: 4, at: Fixture.at(day: 0, hour: 11), entry: .widget),
            Self.checkIn(energy: 1, at: Fixture.at(day: 0, hour: 3.5)),     // the previous scene day
            Self.checkIn(energy: 2, at: Fixture.at(day: 0, hour: 16)),      // after now
        ]
        let reports = SceneInputsBuilder.currentEnergyReports(checkIns: checkIns, dayStart: dayStart, now: now)
        let expected = CurrentEnergyReport(
            value: 4, observedAt: Fixture.at(day: 0, hour: 11), availableAt: Fixture.at(day: 0, hour: 11), surface: "widget",
            questionVersion: SceneConstants.Scene.CurrentEnergy.questionVersion,
            recordID: "feel.\(Int(Fixture.at(day: 0, hour: 11).timeIntervalSince1970))"
        )
        #expect(reports == [expected])
    }

    @Test("Candidate window is the scene day: a 22:30 answer stays a candidate at 00:30; a 03:00 answer is gone at 05:00")
    func sceneDayWindow() {
        let lateEvening = Self.checkIn(energy: 4, at: Fixture.at(day: 0, hour: 22.5))
        let afterMidnight = Fixture.at(day: 0, hour: 24.5)
        let start = SceneHorizon.dayStart(containing: afterMidnight, calendar: Fixture.calendar)
        let kept = SceneInputsBuilder.currentEnergyReports(checkIns: [lateEvening], dayStart: start, now: afterMidnight)
        #expect(kept.count == 1)
        let reading = CurrentEnergyPolicy.reading(
            reports: kept, knownSleepStarts: [], horizon: SceneHorizon.after(afterMidnight, calendar: Fixture.calendar),
            predicted: [], now: afterMidnight
        )
        #expect(reading.source == .reported && reading.expiresAt == Fixture.at(day: 0, hour: 25.5))

        let small = Self.checkIn(energy: 3, at: Fixture.at(day: 1, hour: 3))
        let morning = Fixture.at(day: 1, hour: 5)
        let morningStart = SceneHorizon.dayStart(containing: morning, calendar: Fixture.calendar)
        #expect(SceneInputsBuilder.currentEnergyReports(checkIns: [small], dayStart: morningStart, now: morning).isEmpty)
    }

    @Test("Known sleep starts: recorded episodes only (end ≤ now), started in the scene day; replays cannot see a future sleep")
    func knownSleepStarts() {
        let now = Fixture.at(day: 0, hour: 14)
        let dayStart = Fixture.at(day: 0, hour: 4)
        let sleeps = [
            Fixture.sleep(endDay: 0),                                                              // 23:00–07:00, started yesterday
            Fixture.sleep(endDay: 0, wakeHour: 13.5, hours: 0.5, id: "nap-done", isNap: true),     // 13:00–13:30
            Fixture.sleep(endDay: 0, wakeHour: 14.5, hours: 1, id: "nap-running", isNap: true),    // 13:30–14:30, not ended
        ]
        #expect(SceneInputsBuilder.knownSleepStarts(sleeps: sleeps, dayStart: dayStart, now: now) == [Fixture.at(day: 0, hour: 13)])
    }

    @Test("Predicted spirit: the policy's timeline over the sky's window; empty without forecast inputs")
    func predictedSpirit() {
        let inputs = ForecastInputs(
            episodes: (-6...0).map { day in SleepEpisode(start: Fixture.at(day: day - 1, hour: 23), end: Fixture.at(day: day, hour: 7)) },
            wakeTime: Fixture.at(day: 0, hour: 7), habitualWakeSecondsOfDay: 7 * 3_600, lastWorkoutEnd: nil,
            timezoneOffset: Fixture.offset, usesSteadyStateStart: false
        )
        let end = Fixture.at(day: 0, hour: 23)
        let timeline = SceneInputsBuilder.predictedSpirit(forecast: inputs, timelineEnd: end, parameters: .initial)
        #expect(timeline == CurrentEnergyPolicy.predictedTimeline(from: inputs.wakeTime, until: end, inputs: inputs, parameters: .initial))
        #expect(timeline.first?.at == inputs.wakeTime)
        #expect(SceneInputsBuilder.predictedSpirit(forecast: nil, timelineEnd: end, parameters: .initial).isEmpty)
        #expect(SceneInputsBuilder.predictedSpirit(forecast: inputs, timelineEnd: nil, parameters: .initial).isEmpty)
    }

    // MARK: - SceneService (shadow reading, snapshot unchanged)

    @Test("An energy answer: the shadow reading is reported; the written snapshot differs from the same day without it only in its undrawn inputs")
    func shadowReadingLeavesSnapshotUnchanged() async throws {
        let answered = try await SceneServiceTests.Harness()
        let silent = try await SceneServiceTests.Harness()
        for harness in [answered, silent] {
            try await harness.seedNormalDay()
            await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        }
        try await Self.store(Self.checkIn(feel: 4, energy: 2, at: Fixture.at(day: 0, hour: 9.5)), in: answered.store)

        #expect(await answered.service.shadowSpiritReading() == nil, "nothing composed yet")
        try await answered.service.refreshAfterSettlement()
        try await silent.service.refreshAfterSettlement()

        let reading = try #require(await answered.service.shadowSpiritReading())
        #expect(reading == SpiritReading(
            source: .reported, band: .low, value: 2, observedAt: Fixture.at(day: 0, hour: 9.5), expiresAt: Fixture.at(day: 0, hour: 12.5)
        ))
        let answeredRow = try await answered.latestSnapshot()
        let silentRow = try await silent.latestSnapshot()
        // The snapshot carries the reading's inputs (31 October 2026), so the answer is in them and nowhere else: without them the
        // payloads are byte-identical, and the expansion is the same.
        #expect(answeredRow.snapshot.currentEnergyInputs?.reports.map(\.value) == [2])
        #expect(silentRow.snapshot.currentEnergyInputs?.reports.isEmpty == true)
        #expect(
            try SceneSnapshotCodec.encode(Self.withoutInputs(answeredRow.snapshot))
                == SceneSnapshotCodec.encode(Self.withoutInputs(silentRow.snapshot)),
            "under .morningTier the answer changes nothing drawn"
        )
        #expect(
            SceneTimelineBuilder.entries(snapshot: answeredRow.snapshot, from: Fixture.at(day: 0, hour: 10), until: Fixture.at(day: 0, hour: 23))
                == SceneTimelineBuilder.entries(snapshot: silentRow.snapshot, from: Fixture.at(day: 0, hour: 10), until: Fixture.at(day: 0, hour: 23))
        )
        #expect(answeredRow.snapshot.base.spirit == SpiritMapper.spirit(for: .steady), "spirit is still this morning's tier")
        #expect(answeredRow.snapshot.spiritReading(at: answeredRow.snapshot.generatedAt) == reading, "the snapshot's reading is the shadow's")
    }

    /// `snapshot` without its current-energy inputs (every other field carried).
    private static func withoutInputs(_ snapshot: SceneSnapshot) -> SceneSnapshot {
        SceneSnapshot(
            base: snapshot.base, generatedAt: snapshot.generatedAt, weatherTimeline: snapshot.weatherTimeline,
            postureTimeline: snapshot.postureTimeline, eveningEntryAt: snapshot.eveningEntryAt, ageLineUntil: snapshot.ageLineUntil,
            eveningSubtitle: snapshot.eveningSubtitle, basePostureTimeline: snapshot.basePostureTimeline
        )
    }

    @Test("At a check-in's opening the drawn snapshot gives the earlier answer, never the one being given; the next opening reads it")
    func openingExcludesTheAnswerBeingGiven() async throws {
        let harness = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 9.75))
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 33, steps: 100, heartRate: 62)
        try await Self.store(Self.checkIn(energy: 5, at: Fixture.at(day: 0, hour: 9)), in: harness.store)
        try await harness.service.refreshAfterSettlement()
        let drawn = try await harness.latestSnapshot().snapshot
        #expect(drawn.generatedAt == Fixture.at(day: 0, hour: 9.75))

        // Opened at 10:00 on the 09:45 picture, answered 1 a minute later (stored as the app stores it), then the app refreshes.
        let opening = Fixture.at(day: 0, hour: 10)
        let shown = try #require(drawn.spiritReading(at: opening))
        #expect(shown.source == .reported && shown.value == 5 && shown.band == .high && shown.observedAt == Fixture.at(day: 0, hour: 9))
        try await Self.store(Self.checkIn(energy: 1, at: opening.addingTimeInterval(60)), in: harness.store)
        #expect(drawn.spiritReading(at: opening) == shown, "the drawn snapshot cannot know the answer")
        harness.clock.set(opening.addingTimeInterval(120))
        try await harness.service.refreshAfterSettlement()
        let next = try await harness.latestSnapshot().snapshot
        #expect(next.currentEnergyInputs?.reports.map(\.value) == [5, 1])
        #expect(next.spiritReading(at: opening)?.value == 5, "read at the first opening, the newer inputs still leave the answer out")
        #expect(next.spiritReading(at: opening.addingTimeInterval(600))?.value == 1, "a later opening reads it")
    }

    @Test("No answer (or feel only): the shadow reading is predicted from the body, marked .predicted, and agrees with the sky")
    func shadowReadingPredicted() async throws {
        let harness = try await SceneServiceTests.Harness()
        try await harness.seedNormalDay()
        await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 36, steps: 100, heartRate: 62)
        try await Self.store(Self.checkIn(feel: 1, energy: nil, at: Fixture.at(day: 0, hour: 9)), in: harness.store)

        try await harness.service.refreshAfterSettlement()
        let reading = try #require(await harness.service.shadowSpiritReading())
        #expect(reading.source == .predicted && reading.noReport == .notReported && reading.value == nil)
        // A typical 8 h night at 10:00: high since waking, until the early-afternoon dip.
        #expect(reading.band == .high)
        #expect(reading.observedAt == Fixture.at(day: 0, hour: 7))
        let until = try #require(reading.expiresAt)
        #expect(until > Fixture.at(day: 0, hour: 12) && until < Fixture.at(day: 0, hour: 13.5))
        #expect(try await harness.latestSnapshot().snapshot.base.weather == .clear)
    }

    @Test("The prediction uses the person's parameters: calibrated θ 0.27 reads low at 14:30 where the initial θ reads steady")
    func shadowPredictionUsesPersonalParameters() async throws {
        let calibrated: ForecastParameters = {
            var parameters = ForecastParameters.initial
            parameters.theta = 0.27
            return parameters
        }()
        let personal = try await SceneServiceTests.Harness(
            now: Fixture.at(day: 0, hour: 14.5), forecastParameters: { _ in calibrated }
        )
        let initial = try await SceneServiceTests.Harness(now: Fixture.at(day: 0, hour: 14.5))
        for harness in [personal, initial] {
            try await harness.seedNormalDay()
            await harness.setBuckets(from: Fixture.at(day: 0, hour: 7), count: 90, steps: 50, heartRate: 62)
            try await harness.service.refreshAfterSettlement()
        }
        #expect(await personal.service.shadowSpiritReading()?.band == .low)
        #expect(try await personal.latestSnapshot().snapshot.base.weather == .rain, "trough exactly when the sky rains")
        #expect(await initial.service.shadowSpiritReading()?.band == .steady)
        #expect(try await initial.latestSnapshot().snapshot.base.weather != .rain)
    }

    // MARK: - DebugDigest

    @Test("Debug rows: reported, predicted after an expired answer, unknown, and nil")
    func debugRows() {
        let zone = TimeZone(secondsFromGMT: Int(Fixture.offset)) ?? .gmt
        func value(_ rows: [DebugRow], _ label: String) -> String? { rows.first { $0.label == label }?.value }

        let reported = DebugDigest.spiritReadingRows(SpiritReading(
            source: .reported, band: .high, value: 5, observedAt: Fixture.at(day: 0, hour: 14), expiresAt: Fixture.at(day: 0, hour: 17)
        ), timeZone: zone)
        #expect(value(reported, "精神头来源（影子）") == "reported" && value(reported, "精神头档") == "high")
        #expect(value(reported, "精力回答") == "5")
        #expect(value(reported, "自何时") == "2026-03-01T14:00:00+08:00" && value(reported, "到何时") == "2026-03-01T17:00:00+08:00")
        #expect(value(reported, "为何没用回答") == "—" && value(reported, "上次回答") == "—")

        let predicted = DebugDigest.spiritReadingRows(SpiritReading(
            source: .predicted, band: .low, observedAt: Fixture.at(day: 0, hour: 13), expiresAt: nil, noReport: .expired,
            lastReportAt: Fixture.at(day: 0, hour: 9)
        ), timeZone: zone)
        #expect(value(predicted, "精神头来源（影子）") == "predicted" && value(predicted, "精力回答") == "—")
        #expect(value(predicted, "到何时") == "—" && value(predicted, "为何没用回答") == "expired")
        #expect(value(predicted, "上次回答") == "2026-03-01T09:00:00+08:00")

        let unknown = DebugDigest.spiritReadingRows(SpiritReading(source: .unknown, noReport: .notReported), timeZone: zone)
        #expect(value(unknown, "精神头档") == "—" && value(unknown, "为何没用回答") == "notReported")

        let none = DebugDigest.spiritReadingRows(nil, timeZone: zone)
        #expect(none.count == 7 && none.allSatisfy { $0.value == "—" })
        #expect(Set(none.map(\.label)).count == none.count, "labels are the rows' ids")
    }
}
