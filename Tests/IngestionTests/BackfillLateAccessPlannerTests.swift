import Foundation
import Testing
@testable import Ingestion

/// Health allowed late (D-UI-25, 25 December 2026; `BackfillService` type doc): when a finished read looks again, how far back, and what
/// it starts over with. Pure, so it runs on Linux too; the service's side is `BackfillLateAccessTests`.
@Suite("Backfill: a finished read that found no night that counts looks again")
struct BackfillLateAccessPlannerTests {

    private static func day(_ value: Double) -> Date { Date(timeIntervalSince1970: value * 86_400) }

    /// A finished read with `records` nights, `scored` of which count (nil: a row from before they were counted).
    private static func finished(records: Int, scored: Int?, phase: BackfillProgress.Phase = .completed) -> BackfillProgress {
        var progress = BackfillProgress(window: day(10)..<day(100), startedAt: day(100))
        progress.phase = phase
        progress.sleeps.records = records
        progress.recoveries.records = records
        progress.recoveries.scored = scored
        progress.recoveries.isDone = true
        return progress
    }

    @Test("No night, or none that counts: it looks again; one that counts: never")
    func rule() {
        #expect(BackfillPlanner.looksAgain(after: Self.finished(records: 0, scored: 0)), "refused, or no watch")
        #expect(BackfillPlanner.looksAgain(after: Self.finished(records: 40, scored: 0)), "sleep allowed, the heart rate not")
        #expect(!BackfillPlanner.looksAgain(after: Self.finished(records: 40, scored: 1)))
        #expect(!BackfillPlanner.looksAgain(after: Self.finished(records: 90, scored: 88)))
    }

    @Test("A row from before scored nights were counted goes by its nights: whoever has some is left alone")
    func rowsFromBefore() {
        #expect(BackfillPlanner.looksAgain(after: Self.finished(records: 0, scored: nil)))
        #expect(!BackfillPlanner.looksAgain(after: Self.finished(records: 40, scored: nil)))
    }

    @Test("Only a finished read: one that is still going finds the nights itself, and a history that came with a backup needs none")
    func onlyFinished() {
        for phase in [BackfillProgress.Phase.whoop, .health, .replay, .notNeeded] {
            let progress = Self.finished(records: 0, scored: 0, phase: phase)
            #expect(!BackfillPlanner.looksAgain(after: progress), "\(phase)")
            #expect(BackfillPlanner.lateAccessWindow(after: progress, now: Self.day(101)) == nil, "\(phase)")
        }
    }

    @Test("Without a night the look takes the whole window that ends now, with the unlock catch-up's floor; with nights that do not count, three days")
    func window() {
        let now = Self.day(120)
        let empty = Self.finished(records: 0, scored: 0)
        #expect(BackfillPlanner.lateAccessWindow(after: empty, now: now) == Self.day(30)..<now)
        var rearmed = empty
        rearmed.catchUpFloor = Self.day(28)
        #expect(BackfillPlanner.lateAccessWindow(after: rearmed, now: now) == Self.day(28)..<now)
        #expect(BackfillPlanner.lateAccessWindow(after: Self.finished(records: 40, scored: 0), now: now) == Self.day(117)..<now)
        #expect(BackfillPlanner.lateAccessWindow(after: Self.finished(records: 40, scored: 3), now: now) == nil)
    }

    @Test("It starts over from nothing over the window that ends now, and what was revised once stays done")
    func restart() {
        var finished = Self.finished(records: 0, scored: 0)
        finished.completedAt = Self.day(100)
        finished.runs = 3
        finished.dailyWindowRevision = BackfillPlanner.dailyWindowRevision
        finished.appleSourceRevision = BackfillPlanner.appleSourceRevision
        finished.restingHeartRateRevision = BackfillPlanner.restingHeartRateRevision
        finished.appleFieldsRevision = BackfillPlanner.appleFieldsRevision
        finished.catchUpFloor = Self.day(28)
        let now = Self.day(120)
        let restarted = BackfillPlanner.lateAccessRestart(after: finished, now: now)

        var expected = BackfillProgress(window: Self.day(28)..<now, startedAt: now)
        expected.catchUpFloor = Self.day(28)
        expected.carryRevisions(from: finished)
        #expect(restarted == expected)
        #expect(!restarted.isFinished && restarted.hasNotFetchedAnyPage && !restarted.revisionsPending)
        #expect(!BackfillPlanner.looksAgain(after: restarted), "it reads now, there is nothing to look for")
    }

    @Test("Nights that did not count: the daytime figures stored with them may have been read without access, so they are read again")
    func daytimeFiguresAreReadAgain() {
        var finished = Self.finished(records: 40, scored: 0)
        finished.dailyWindowRevision = BackfillPlanner.dailyWindowRevision
        finished.appleSourceRevision = BackfillPlanner.appleSourceRevision
        finished.restingHeartRateRevision = BackfillPlanner.restingHeartRateRevision
        finished.appleFieldsRevision = BackfillPlanner.appleFieldsRevision
        #expect(!finished.revisionsPending)
        let restarted = BackfillPlanner.lateAccessRestart(after: finished, now: Self.day(120))
        #expect(restarted.appleSourceRevision == nil && restarted.appleSourceCursor == nil)
        #expect(restarted.revisionsPending)
        #expect(restarted.dailyWindowRevision == BackfillPlanner.dailyWindowRevision)
    }

    @Test("The stored row: without the count it is written as before, and a row from before reads as nil")
    func storedRow() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let before = try encoder.encode(Self.finished(records: 40, scored: nil))
        #expect(try #require(String(data: before, encoding: .utf8)).contains("scored") == false)
        #expect(try JSONDecoder().decode(BackfillProgress.self, from: before).recoveries.scored == nil)
        let counted = Self.finished(records: 40, scored: 0)
        #expect(try JSONDecoder().decode(BackfillProgress.self, from: try encoder.encode(counted)) == counted)
    }
}
