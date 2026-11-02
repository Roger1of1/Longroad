import Foundation
import Ingestion
import Testing
import VitalsCore

/// The Apple daytimes a paged catch-up reads (31 October 2026, `CatchUpDaytimes`; through the coordinator:
/// `SettlementAgeAndCatchUpTests.catchUpStoresTheDaysItBringsBack`, end to end: `AppleWatchMorningsTests`). Pure, so it runs on
/// Linux. Fixture days as `EngineFixtures`: day d's cycle "\(d + 1)" runs 23:00 to 23:00, its main sleep 23:00 to 07:00, its
/// day from 07:00 to 23:00 the next day.
@Suite("Catch-up: the days of the cycles it brings back")
struct CatchUpDaytimesTests {

    @Test("Closed cycles off the page are read when their day is missing or has another window, oldest first; not the page's, not one already read with its window, not one without its main sleep")
    func targets() {
        let fetched = (4...9).map { EngineFixtures.cycle(day: $0, isOpen: $0 == 9) }
        // Day 7's main sleep never synced: no window for cycle "8".
        let sleeps = [4, 5, 6, 8, 9].map { EngineFixtures.sleep(day: $0) }
        let page = [EngineFixtures.cycle(day: 8), EngineFixtures.cycle(day: 9, isOpen: true)]
        // Cycle "5" was read with its window; cycle "6" with a 24-hour one.
        let other = AppleDailyRecord(
            cycleID: CycleID("6"), windowStart: EngineFixtures.date(day: 6, hour: 7), windowEnd: EngineFixtures.date(day: 7, hour: 7),
            steps: 12_000, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: 130,
            fetchedAt: EngineFixtures.date(day: 7, hour: 8)
        )
        let targets = CatchUpDaytimes.targets(
            cycles: fetched, sleeps: sleeps, page: page, storedDailies: [EngineFixtures.appleDaily(day: 4), other]
        )
        #expect(targets.map(\.cycleID.rawValue) == ["6", "7"])
        let expected = [5, 6].map { day in
            let daily = EngineFixtures.appleDaily(day: day)
            return CatchUpDaytimes.Target(
                cycleID: daily.cycleID, cycleStart: EngineFixtures.cycle(day: day).start, window: daily.windowStart..<daily.windowEnd
            )
        }
        #expect(targets == expected)
    }

    @Test("The page's earlier cycles, judged against the target and its previous one (`storeEarlierCycles`, 1 November 2026): a re-closed cycle whose day moved is read, one whose day did not is not")
    func earlierCyclesOfThePage() {
        // Day 6's night deleted: cycle "6" (day 5) now ends at day 7's night (23:00), so its day runs 18 hours from the wake,
        // not to the next 23:00. Cycle "5" (day 4) keeps its day. The latest two are cycles "8" and "9".
        let reclosed = CycleRecord(
            cycleID: CycleID("6"), start: EngineFixtures.date(day: 5, hour: 23), end: EngineFixtures.date(day: 7, hour: 23),
            timezoneOffset: 0, strain: 12, scoreState: .scored, updatedAt: EngineFixtures.date(day: 9, hour: 8)
        )
        let earlier = [EngineFixtures.cycle(day: 4), reclosed]
        let latest = [EngineFixtures.cycle(day: 7), EngineFixtures.cycle(day: 8, isOpen: true)]
        let sleeps = [4, 5, 7, 8].map { EngineFixtures.sleep(day: $0) }
        let targets = CatchUpDaytimes.targets(
            cycles: earlier, sleeps: sleeps, page: latest, storedDailies: [4, 5].map { EngineFixtures.appleDaily(day: $0) }
        )
        #expect(targets == [CatchUpDaytimes.Target(
            cycleID: CycleID("6"), cycleStart: reclosed.start,
            window: EngineFixtures.date(day: 6, hour: 7)..<EngineFixtures.date(day: 7, hour: 1)
        )])
    }

    @Test("A catch-up that brings back only the page reads no day")
    func pageOnly() {
        let page = [EngineFixtures.cycle(day: 8), EngineFixtures.cycle(day: 9, isOpen: true)]
        let sleeps = [8, 9].map { EngineFixtures.sleep(day: $0) }
        #expect(CatchUpDaytimes.targets(cycles: page, sleeps: sleeps, page: page, storedDailies: []).isEmpty)
    }
}
