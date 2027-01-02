import Foundation
import HealthKitSource
import Ingestion
import Insights
import SceneEngine
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// What the picture says of last night, and for how long (`LastNight`; 25 December 2026, D-UI-25): his age with its reason and the
/// night's hours belong to the settled night while that is last night. On the morning after a night without the watch, on every morning
/// before the new night's data is in, and on the day of an install whose newest night is days old, they were the hours of another
/// night, told as last night's.
@Suite("The picture and last night", .serialized)
struct SceneLastNightTests {

    typealias Harness = SceneServiceTests.Harness

    private static let usual = UsualDay(night: UsualNight(hours: 7.6), steps: 5_780, ageYears: 41)

    private static func harness(at now: Date) async throws -> Harness {
        try await Harness(now: now, usualDay: { _ in Self.usual })
    }

    /// Gives the settled night of `cycle-0` all that a picture can say of it: a week under the usual, seven hours asleep, an old man
    /// for a short night.
    private static func tell(_ harness: Harness, settledAt: Date) async throws {
        let report = ReportSceneConsistencyTests.report(haze: .complete, tier: .care, generatedAt: settledAt)
        try await DailyReportLog.append(report, at: settledAt, store: harness.store)
        let record = FigureAgeShadow(
            engineVersion: "test", cycleID: CycleID("cycle-0"), day: LocalDay(date: settledAt, calendar: Fixture.calendar), dayIndex: 40,
            recordedAt: settledAt, settlementKind: .final, level: .old, basis: .history, reason: .sleepLength, score: nil, night: nil,
            sleepLength: nil, bedtime: nil, movement: nil, cycleShift: nil, percentile: nil, historyDays: 40
        )
        try await harness.store.appendEvent(
            cycleID: "cycle-0", kind: FigureAgeShadow.eventKind, detail: try CanonicalJSON.encode(record), at: settledAt
        )
    }

    /// The picture a refresh makes at `now`, with steps and a heart rate since `since`.
    private static func picture(_ harness: Harness, at now: Date, since: Date) async throws -> SceneSnapshot {
        harness.clock.set(now)
        let slots = Int(now.timeIntervalSince(since) / 300)
        await harness.setBuckets(from: since, count: slots, steps: 20, heartRate: 60)
        try await harness.service.refreshPosition(reason: .postureOrPosition)
        let snapshot = try await harness.latestSnapshot().snapshot
        #expect(snapshot.generatedAt == now)
        return snapshot
    }

    private static func speaks(_ snapshot: SceneSnapshot) -> Bool {
        let night: NightHours? = NightHours(asleepHours: 7, usualHours: 7.6)
        let saysTheAge: Bool = snapshot.base.figureAge == .old && snapshot.base.figureAgeCause == .sleepLength
        let saysTheNight: Bool = snapshot.base.readout?.night == night && snapshot.figureAgeSetAt != nil
        return saysTheAge && saysTheNight
    }

    private static func isSilent(_ snapshot: SceneSnapshot) -> Bool {
        let hasNoAge: Bool = snapshot.base.figureAge == nil && snapshot.base.figureAgeCause == nil && snapshot.figureAgeSetAt == nil
        return hasNoAge && snapshot.base.readout == nil && staysWhoHeWas(snapshot)
    }

    /// D-UI-35: an age that is not known changes nobody. Until SceneEngine 3.16.0 the old man of the day was a child from three in the
    /// morning on.
    private static func staysWhoHeWas(_ snapshot: SceneSnapshot) -> Bool {
        snapshot.base.lastFigureAge == .old && snapshot.base.drawnFigureAge == .old
    }

    /// The hill as the settled week drew it, and a sky.
    private static func keepsHillAndSky(_ snapshot: SceneSnapshot) -> Bool {
        let keepsTheHill: Bool = snapshot.base.slopeTier == .care && !snapshot.base.sketch.contains(.dashedGround)
        let keepsTheSky: Bool = snapshot.base.weather != nil && !snapshot.base.sketch.contains(.emptySky)
        return keepsTheHill && keepsTheSky && snapshot.base.subtitle.isEmpty
    }

    @Test("A night without the watch: the day before and past midnight the picture speaks of last night; from the first picture of the next morning it keeps the hill and the sky and says nothing of a night, until the road is dashed as before")
    func theMorningWhoseNightIsMissing() async throws {
        let woke = Fixture.at(day: 0, hour: 7)
        let harness = try await Self.harness(at: Fixture.at(day: 0, hour: 10))
        try await harness.seedNormalDay()
        try await Self.tell(harness, settledAt: Fixture.at(day: 0, hour: 7.5))
        // The day itself, and one o'clock at night before going to bed.
        for now in [Fixture.at(day: 0, hour: 10), Fixture.at(day: 0, hour: 22), Fixture.at(day: 1, hour: 1)] {
            let snapshot = try await Self.picture(harness, at: now, since: woke)
            #expect(Self.speaks(snapshot) && Self.keepsHillAndSky(snapshot), "\(now)")
            #expect(snapshot.lastNightUntil == Fixture.at(day: 1, hour: 3))
        }
        // No new night came in: 05:00, the ordinary hour before the watch has synced, and all day.
        for hour in [5.0, 7.2, 12, 19] {
            let snapshot = try await Self.picture(harness, at: Fixture.at(day: 1, hour: hour), since: Fixture.at(day: 1, hour: 0))
            #expect(Self.isSilent(snapshot) && Self.keepsHillAndSky(snapshot), "\(hour) h: \(snapshot.base)")
            #expect(snapshot.lastNightUntil == Fixture.at(day: 1, hour: 3), "and it knows since when")
        }
        let stale = try await Self.picture(harness, at: Fixture.at(day: 1, hour: 20), since: Fixture.at(day: 1, hour: 0))
        #expect(Self.isSilent(stale) && stale.base.sketch.contains(.dashedGround) && stale.lastNightUntil == nil, "36 hours: as before")
    }

    @Test("The day of the install, with a newest night three days old: the hill is drawn from the nights there are, and none of them is told as last night")
    func installDayWithAnOldNight() async throws {
        let now = Fixture.at(day: 0, hour: 10)
        let harness = try await Self.harness(at: now)
        for day in -9...(-3) {
            _ = try await harness.store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: now)
        }
        _ = try await harness.store.ingest(cycle: Fixture.cycle(startDay: -3, id: "cycle-0"), fetchedAt: now)
        try await harness.store.upsertSettlement(try Fixture.settlement(sleepID: "sleep--3", settledAt: now))
        try await Self.tell(harness, settledAt: now)

        let snapshot = try await Self.picture(harness, at: now, since: Fixture.at(day: 0, hour: 0))

        #expect(Self.isSilent(snapshot) && Self.keepsHillAndSky(snapshot), "\(snapshot.base)")
        #expect(snapshot.lastNightUntil == Fixture.at(day: -2, hour: 3))
    }

    @Test("Someone who works at night: asleep from eight to half past three, and at half past four the next morning the picture still speaks of that sleep")
    func nightWorker() async throws {
        let settledAt = Fixture.at(day: 0, hour: 16)
        let harness = try await Self.harness(at: settledAt)
        for day in -6...0 {
            _ = try await harness.store.ingest(sleep: Fixture.sleep(endDay: day, wakeHour: 15.5, hours: 7.5), fetchedAt: settledAt)
        }
        _ = try await harness.store.ingest(
            cycle: Fixture.cycle(startDay: 0, id: "cycle-0", bedHour: 32, isOpen: true), fetchedAt: settledAt
        )
        try await harness.store.upsertSettlement(try Fixture.settlement(settledAt: settledAt))
        try await Self.tell(harness, settledAt: settledAt)

        let snapshot = try await Self.picture(harness, at: Fixture.at(day: 1, hour: 4.5), since: Fixture.at(day: 0, hour: 15.5))

        #expect(Self.speaks(snapshot) && Self.keepsHillAndSky(snapshot), "\(snapshot.base)")
        #expect(snapshot.lastNightUntil == Fixture.at(day: 1, hour: 11.5))
    }
}
