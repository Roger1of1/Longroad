import Foundation
import Storage
import Testing
import VitalsCore
@testable import AppCore

/// The first day's only settled picture, where it is of a day long over (`FirstDayPicture`; a review of 25 December 2026).
@Suite("The first day's picture: one of a night long over is not the first of one's own")
struct FirstDayPictureTests {

    /// Friday 13:00: the app is opened for the first time and reads the history.
    private static let readAt = Fixture.at(day: 5, hour: 13)

    @Test("A night that ended up to twenty hours before the history was read is the first day's own; an older one is not")
    func waitsForTheFirstDaysNight() {
        let end = Fixture.at(day: 5, hour: 7)
        #expect(!FirstDayPicture.isOfADayLongOver(nightEnd: end, historyReadAt: end.addingTimeInterval(6 * 3_600)))
        #expect(!FirstDayPicture.isOfADayLongOver(nightEnd: end, historyReadAt: end.addingTimeInterval(20 * 3_600)), "twenty hours exactly")
        #expect(FirstDayPicture.isOfADayLongOver(nightEnd: end, historyReadAt: end.addingTimeInterval(20 * 3_600 + 1)))
        #expect(FirstDayPicture.isOfADayLongOver(nightEnd: end, historyReadAt: end.addingTimeInterval(30 * 3_600)), "the night before last")
    }

    /// A store with nights that ended on the mornings of `nights`, of which `settled` have a settlement, written on the first day.
    private func store(nights: [Int], settled: [Int]) async throws -> VitalsStore {
        let store = try Fixture.makeStore()
        for day in nights {
            _ = try await store.ingest(sleep: Fixture.sleep(endDay: day), fetchedAt: Self.readAt)
        }
        for day in settled {
            try await store.upsertSettlement(try Fixture.settlement(
                cycleID: "cycle-\(day)", sleepID: "sleep-\(day)", settledAt: Self.readAt.addingTimeInterval(Double(day) * 60)
            ))
        }
        return store
    }

    private func isLongOver(_ store: VitalsStore, readAt: Date? = Self.readAt) async throws -> Bool {
        try await FirstDayPicture.isOfADayLongOver(in: store) { readAt }
    }

    @Test("Installed on Friday, the last night on record ended on Wednesday: its picture waits, until a night of one's own days is settled")
    func onlyAnOldNight() async throws {
        let store = try await store(nights: [1, 2, 3], settled: [3])
        #expect(try await isLongOver(store))
        try await store.upsertSettlement(try Fixture.settlement(
            cycleID: "cycle-6", sleepID: "sleep-6", settledAt: Fixture.at(day: 6, hour: 7.5)
        ))
        #expect(try await isLongOver(store) == false, "Saturday's")
    }

    @Test("However old: a watch that lay in a drawer for two months has one night of long ago to show")
    func aNightOfLongAgo() async throws {
        let store = try Fixture.makeStore()
        let night: SleepRecord = Fixture.sleep(endDay: 5)
        _ = try await store.ingest(sleep: night, fetchedAt: Self.readAt)
        try await store.upsertSettlement(try Fixture.settlement(cycleID: "cycle-5", sleepID: night.sleepID.rawValue, settledAt: Self.readAt))
        #expect(try await isLongOver(store) == false, "last night")
        #expect(try await isLongOver(store, readAt: night.end.addingTimeInterval(60 * 86_400)))
    }

    @Test("With last night on record the picture is one's own at once, and stays it: a night without the watch brings no sample back")
    func lastNightOnRecord() async throws {
        let store = try await store(nights: [3, 4, 5], settled: [5])
        #expect(try await isLongOver(store) == false)
    }

    @Test("An unlock settles before the history is read: the settlement's own time stands in, so the old picture does not flash by")
    func settledBeforeTheReading() async throws {
        let old = try await store(nights: [3], settled: [3])
        #expect(try await isLongOver(old, readAt: nil))
        let lastNight = try await store(nights: [5], settled: [5])
        #expect(try await isLongOver(lastNight, readAt: nil) == false)
    }

    @Test("Nothing settled, or a settlement whose night is not on record: as ever")
    func nothingToJudge() async throws {
        let nothingSettled = try await store(nights: [3], settled: [])
        #expect(try await isLongOver(nothingSettled) == false)
        let nightMissing = try await store(nights: [], settled: [3])
        #expect(try await isLongOver(nightMissing) == false)
    }

    @Test("Everyone past their first day costs one count: with two settled nights the reading is not even asked for")
    func laterDaysAskNothing() async throws {
        let store = try await store(nights: [2, 3], settled: [2, 3])
        let asked = TestFlag(false)
        let isLongOver: Bool = try await FirstDayPicture.isOfADayLongOver(in: store) {
            asked.set(true)
            return Self.readAt
        }
        #expect(!isLongOver && !asked.isOn)
    }
}
