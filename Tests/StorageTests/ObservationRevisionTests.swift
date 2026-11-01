import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// `VitalsStore.observationRevision` (30 October 2026): it moves on every write that can change what `cycles`, `sleeps`,
/// `recoveries(forCycles:)` or `appleDailies` return, and only then, so `EngineService` can keep its decoded inputs between runs.
/// Times are hours since 1970-01-01 00:00 UTC. Serialized (in-memory SwiftData containers).
@Suite("Observation revision", .serialized)
struct ObservationRevisionTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    private static func cycle(_ id: String, start: Double, updatedAt: Double) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: h(start), end: h(start + 24), timezoneOffset: 0, strain: 12, scoreState: .scored,
            updatedAt: h(updatedAt)
        )
    }

    private static func sleep(_ id: String, start: Double, updatedAt: Double) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: h(start), end: h(start + 8), timezoneOffset: 0, isNap: false, scoreState: .scored,
            totalSleepTime: 7 * 3600, remTime: nil, slowWaveTime: nil, awakeTime: nil, respiratoryRate: nil, sleepNeeded: nil,
            updatedAt: h(updatedAt)
        )
    }

    private static func recovery(_ cycle: String, hrv: Double, updatedAt: Double) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID("s-\(cycle)"), scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: hrv, spo2Percentage: 96, skinTempCelsius: 33.2, updatedAt: h(updatedAt)
        )
    }

    private static func daily(_ cycle: String, steps: Double, fetchedAt: Double) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID(cycle), windowStart: h(31), windowEnd: h(47), steps: steps, walkingSpeed: nil, vo2Max: nil,
            standHours: nil, heartSampleCount: 130, fetchedAt: h(fetchedAt)
        )
    }

    private static func night(anchor: String, start: Double, fetchedAt: Double) -> AppleNightRecord {
        let main = SleepSession(
            start: h(start), end: h(start + 8), timezoneOffset: 0, asleepTime: 7.5 * 3600,
            remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
        )
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor), main: main, naps: [],
            sleepRHR: 52, heartBucketCount: 90, hrvRMSSD: 48, rmssdSampleCount: 10, hrvSDNN: nil, sdnnSampleCount: 0,
            respiratoryRate: 14.5, wristTemperatureCelsius: nil, spo2Percentage: nil, watchProductType: "Watch7,1",
            isSyncedAfterWake: true, fetchedAt: h(fetchedAt)
        )
    }

    @Test("Every ingest that writes moves it once; an unchanged or older version does not")
    func ingestsMoveIt() async throws {
        let store = try makeStore()
        #expect(await store.observationRevision == 0)
        var expected: UInt64 = 0
        func step(_ comment: Comment, moves: Bool, _ write: () async throws -> IngestOutcome) async throws {
            _ = try await write()
            if moves { expected += 1 }
            #expect(await store.observationRevision == expected, comment)
        }

        try await step("cycle inserted", moves: true) {
            try await store.ingest(cycle: Self.cycle("1", start: 23, updatedAt: 40), fetchedAt: Self.h(50))
        }
        try await step("cycle unchanged", moves: false) {
            try await store.ingest(cycle: Self.cycle("1", start: 23, updatedAt: 40), fetchedAt: Self.h(51))
        }
        try await step("cycle replaced", moves: true) {
            try await store.ingest(cycle: Self.cycle("1", start: 23, updatedAt: 45), fetchedAt: Self.h(52))
        }
        try await step("an older cycle", moves: false) {
            try await store.ingest(cycle: Self.cycle("1", start: 23, updatedAt: 41), fetchedAt: Self.h(53))
        }
        try await step("sleep inserted", moves: true) {
            try await store.ingest(sleep: Self.sleep("s-1", start: 23, updatedAt: 40), fetchedAt: Self.h(50))
        }
        try await step("sleep replaced", moves: true) {
            try await store.ingest(sleep: Self.sleep("s-1", start: 23, updatedAt: 46), fetchedAt: Self.h(52))
        }
        try await step("recovery inserted", moves: true) {
            try await store.ingest(recovery: Self.recovery("1", hrv: 60, updatedAt: 40), fetchedAt: Self.h(50))
        }
        try await step("recovery unchanged", moves: false) {
            try await store.ingest(recovery: Self.recovery("1", hrv: 60, updatedAt: 40), fetchedAt: Self.h(51))
        }
        try await step("Apple daily inserted", moves: true) {
            try await store.ingest(appleDaily: Self.daily("1", steps: 8_000, fetchedAt: 48), fetchedAt: Self.h(48))
        }
        // The same measurements read again later: unchanged by content.
        try await step("Apple daily unchanged", moves: false) {
            try await store.ingest(appleDaily: Self.daily("1", steps: 8_000, fetchedAt: 50), fetchedAt: Self.h(50))
        }
        try await step("Apple daily replaced", moves: true) {
            try await store.ingest(appleDaily: Self.daily("1", steps: 9_000, fetchedAt: 52), fetchedAt: Self.h(52))
        }
        let night = Self.night(anchor: "1970-01-03", start: 71, fetchedAt: 80)
        try await step("Apple night inserted", moves: true) { try await store.ingest(appleNight: night, fetchedAt: Self.h(80)) }
        try await step("Apple night unchanged", moves: false) { try await store.ingest(appleNight: night, fetchedAt: Self.h(81)) }
        // HK-4: only the quality differs. The outcome is .unchanged (nothing replays) but the payload is written in place.
        let annotated = night.with(quality: AppleNightQuality(watchOSVersion: "26.1.0", heartRateCoverage: nil))
        try await step("Apple night quality written in place", moves: true) {
            let outcome = try await store.ingest(appleNight: annotated, fetchedAt: Self.h(82))
            #expect(outcome == .unchanged)
            return outcome
        }
        try await step("Apple night quality unchanged", moves: false) {
            try await store.ingest(appleNight: annotated, fetchedAt: Self.h(83))
        }
    }

    @Test("Writes that change no observation leave it alone: an ordinary event, a state row, the engine snapshot")
    func otherWritesDoNotMoveIt() async throws {
        let store = try makeStore()
        _ = try await store.ingest(cycle: Self.cycle("1", start: 23, updatedAt: 40), fetchedAt: Self.h(50))
        let before = await store.observationRevision
        try await store.appendEvent(cycleID: "1", kind: "engineRun", detail: Data("{}".utf8), at: Self.h(60))
        try await store.saveState(featureKey: "_snapshot.test", payload: Data([1]), engineVersion: "test", at: .distantPast)
        try await store.saveEngineSnapshot(Data("{}".utf8), engineVersion: "test", at: Self.h(23))
        #expect(await store.observationRevision == before)
    }

    @Test("Removing Apple nights moves it; a removal that finds nothing does not")
    func removingAppleNightsMovesIt() async throws {
        let store = try makeStore()
        let night = Self.night(anchor: "1970-01-03", start: 71, fetchedAt: 80)
        _ = try await store.ingest(appleNight: night, fetchedAt: Self.h(80))
        let before = await store.observationRevision
        _ = try await store.removeAppleNights([AppleNightRecord.cycleID(anchorDay: "1970-01-09")], restampingPredecessorsAt: Self.h(90))
        #expect(await store.observationRevision == before)
        _ = try await store.removeAppleNights([night.cycleID], restampingPredecessorsAt: Self.h(90))
        #expect(await store.observationRevision > before)
    }

    @Test("A night-source switch, the import and both deletions move it")
    func switchImportAndDeletionsMoveIt() async throws {
        let store = try makeStore()
        _ = try await store.ingest(cycle: Self.cycle("1", start: 23, updatedAt: 40), fetchedAt: Self.h(50))
        var before = await store.observationRevision
        #expect(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.h(60)) != nil)
        #expect(await store.observationRevision > before, "the timeline filters cycles and sleeps")

        let source = try makeStore()
        _ = try await source.ingest(cycle: Self.cycle("2", start: 47, updatedAt: 60), fetchedAt: Self.h(70))
        before = await store.observationRevision
        _ = try await store.importEnvelope(try await source.exportEnvelope())
        #expect(await store.observationRevision > before, "import")

        before = await store.observationRevision
        try await store.purgeWhoopData(retainingEventKinds: [])
        #expect(await store.observationRevision > before, "purgeWhoopData")

        _ = try await store.ingest(cycle: Self.cycle("3", start: 71, updatedAt: 80), fetchedAt: Self.h(90))
        before = await store.observationRevision
        try await store.deleteAllRows()
        #expect(await store.observationRevision > before, "deleteAllRows")
    }
}
