import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// Apple 的一夜落为原始观测（阶段 7 车道 I，`ObservationKind.appleNight`）：先比内容的幂等、按入睡时刻读、删除的范围。
/// 串行执行（SwiftData 内存容器并发创建会段错误，阶段 1 Task 8）。
@Suite("Apple 夜 ingest", .serialized)
struct AppleNightIngestTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    private func night(
        anchor: String, start: Double, sleepRHR: Double? = 52, fetchedAt: Double, quality: AppleNightQuality? = nil
    ) -> AppleNightRecord {
        let main = SleepSession(
            start: h(start), end: h(start + 8), timezoneOffset: 0, asleepTime: 7.5 * 3600,
            remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
        )
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor), main: main, naps: [],
            sleepRHR: sleepRHR, heartBucketCount: 90, hrvRMSSD: 48, rmssdSampleCount: 10, hrvSDNN: nil, sdnnSampleCount: 0,
            respiratoryRate: 14.5, wristTemperatureCelsius: nil, spo2Percentage: nil, watchProductType: "Watch7,1",
            isSyncedAfterWake: true, fetchedAt: h(fetchedAt), quality: quality
        )
    }

    private func quality(_ version: String?, whole: Double) -> AppleNightQuality {
        AppleNightQuality(
            watchOSVersion: version,
            heartRateCoverage: AppleNightQuality.HeartRateCoverage(whole: whole, firstHalf: whole, secondHalf: whole)
        )
    }

    @Test("首次写入 inserted，按入睡时刻读回")
    func firstIngest() async throws {
        let store = try makeStore()
        let record = night(anchor: "1970-01-01", start: 23, fetchedAt: 32)
        #expect(try await store.ingest(appleNight: record, fetchedAt: h(32)) == .inserted)
        #expect(try await store.appleNights(from: h(0), to: h(48)) == [record])
        #expect(try await store.appleNights(from: h(24), to: h(48)).isEmpty)
    }

    @Test("重读内容没变（只有 fetchedAt 新）→ unchanged 且不覆盖；内容变了 → replaced")
    func contentComparison() async throws {
        let store = try makeStore()
        let first = night(anchor: "1970-01-01", start: 23, fetchedAt: 32)
        _ = try await store.ingest(appleNight: first, fetchedAt: h(32))
        let same = night(anchor: "1970-01-01", start: 23, fetchedAt: 36)
        #expect(try await store.ingest(appleNight: same, fetchedAt: h(36)) == .unchanged)
        #expect(try await store.appleNights(from: h(0), to: h(48)) == [first])

        let changed = night(anchor: "1970-01-01", start: 23, sleepRHR: 51, fetchedAt: 40)
        #expect(try await store.ingest(appleNight: changed, fetchedAt: h(40)) == .replaced(previousUpdatedAt: h(32)))
        #expect(try await store.appleNights(from: h(0), to: h(48)) == [changed])
        #expect(try await store.observationCount(kind: .appleNight, before: .distantFuture) == 1)
    }

    @Test("HK-4: a re-read that differs only in quality is .unchanged; the stored night takes the quality in place and keeps its version stamps, so nothing replays; a read without quality leaves it; a changed measurement still replaces")
    func qualityIsWrittenInPlace() async throws {
        let store = try makeStore()
        // Stored before HK-4: no quality.
        let first = night(anchor: "1970-01-01", start: 23, fetchedAt: 32)
        _ = try await store.ingest(appleNight: first, fetchedAt: h(32))
        let before = await store.observationRevision

        let annotated = night(anchor: "1970-01-01", start: 23, fetchedAt: 36, quality: quality("11.6.1", whole: 0.9))
        #expect(try await store.ingest(appleNight: annotated, fetchedAt: h(36)) == .unchanged)
        #expect(try await store.appleNights(from: h(0), to: h(48)) == [first.with(quality: annotated.quality)])
        #expect(try await store.appleNights(from: h(0), to: h(48)).first?.fetchedAt == h(32), "the version stamp stays")
        #expect(await store.observationRevision != before, "a raw observation was written")
        #expect(try await store.observationCount(kind: .appleNight, before: .distantFuture) == 1)

        // The same quality again: nothing is written.
        let written = await store.observationRevision
        let again = night(anchor: "1970-01-01", start: 23, fetchedAt: 40, quality: quality("11.6.1", whole: 0.9))
        #expect(try await store.ingest(appleNight: again, fetchedAt: h(40)) == .unchanged)
        #expect(await store.observationRevision == written)
        // A read without quality (a record built without HealthKit) leaves the stored one.
        #expect(try await store.ingest(appleNight: night(anchor: "1970-01-01", start: 23, fetchedAt: 41), fetchedAt: h(41)) == .unchanged)
        #expect(try await store.appleNights(from: h(0), to: h(48)).first?.quality == annotated.quality)
        // Another quality, the measurements the same: written in place again, the stamp still the first read's.
        let updated = night(anchor: "1970-01-01", start: 23, fetchedAt: 42, quality: quality("11.6.1", whole: 0.95))
        #expect(try await store.ingest(appleNight: updated, fetchedAt: h(42)) == .unchanged)
        #expect(try await store.appleNights(from: h(0), to: h(48)) == [first.with(quality: updated.quality)])

        // A changed measurement replaces the night, its quality with it.
        let changed = night(anchor: "1970-01-01", start: 23, sleepRHR: 51, fetchedAt: 44, quality: quality("26.0.0", whole: 1))
        #expect(try await store.ingest(appleNight: changed, fetchedAt: h(44)) == .replaced(previousUpdatedAt: h(32)))
        #expect(try await store.appleNights(from: h(0), to: h(48)) == [changed])
    }

    @Test("HK-4: restamping the night before a removed one keeps its quality")
    func restampKeepsQuality() async throws {
        let store = try makeStore()
        let kept = night(anchor: "1970-01-01", start: 23, fetchedAt: 32, quality: quality("26.1.0", whole: 0.8))
        _ = try await store.ingest(appleNight: kept, fetchedAt: h(32))
        _ = try await store.ingest(appleNight: night(anchor: "1970-01-02", start: 47, fetchedAt: 56), fetchedAt: h(56))
        #expect(try await store.removeAppleNights([CycleID("aw-1970-01-02")], restampingPredecessorsAt: h(100)) == [kept.cycleID])
        #expect(try await store.appleNights(from: .distantPast, to: .distantFuture) == [kept.restamped(at: h(100))])
    }

    @Test("多夜按入睡时刻升序")
    func ordering() async throws {
        let store = try makeStore()
        let second = night(anchor: "1970-01-02", start: 47, fetchedAt: 56)
        let first = night(anchor: "1970-01-01", start: 23, fetchedAt: 32)
        _ = try await store.ingest(appleNight: second, fetchedAt: h(56))
        _ = try await store.ingest(appleNight: first, fetchedAt: h(56))
        #expect(try await store.appleNights(from: h(0), to: h(100)) == [first, second])
    }

    @Test("断开 WHOOP 的删除不动 Apple 夜；删除全部数据会删")
    func purgeScope() async throws {
        let store = try makeStore()
        _ = try await store.ingest(appleNight: night(anchor: "1970-01-01", start: 23, fetchedAt: 32), fetchedAt: h(32))
        #expect(!VitalsStore.whoopPurgedObservationKinds.contains(.appleNight))
        _ = try await store.purgeWhoopData(retainingEventKinds: [])
        #expect(try await store.observationCount(kind: .appleNight, before: .distantFuture) == 1)
        _ = try await store.deleteAllRows()
        #expect(try await store.observationCount(kind: .appleNight, before: .distantFuture) == 0)
    }

    @Test("removeAppleNights: the night and everything stored under its cycle ID go in one save; the night before is restamped; other nights, other cycles and the event log stay (29 October 2026)")
    func removeAppleNights() async throws {
        let store = try makeStore()
        let nights = [
            night(anchor: "1970-01-01", start: 23, fetchedAt: 32),
            night(anchor: "1970-01-02", start: 47, fetchedAt: 56),
            night(anchor: "1970-01-03", start: 71, fetchedAt: 80),
        ]
        for record in nights { _ = try await store.ingest(appleNight: record, fetchedAt: record.fetchedAt) }
        let removed = nights[1].cycleID
        let kept = nights[2].cycleID
        for id in [removed, kept] {
            let cycle = CycleRecord(cycleID: id, start: h(47), end: nil, timezoneOffset: 0, strain: nil, scoreState: .scored, updatedAt: h(56))
            _ = try await store.ingest(cycle: cycle, fetchedAt: h(56))
            let recovery = RecoveryRecord(
                cycleID: id, sleepID: SleepID(id.rawValue + "-main"), scoreState: .scored, userCalibrating: false,
                restingHeartRate: 52, hrvRMSSD: 48, spo2Percentage: nil, skinTempCelsius: nil, updatedAt: h(56)
            )
            _ = try await store.ingest(recovery: recovery, fetchedAt: h(56))
            for suffix in ["-main", "-nap-180000"] {
                let sleep = SleepRecord(
                    sleepID: SleepID(id.rawValue + suffix), start: h(47), end: h(55), timezoneOffset: 0, isNap: suffix != "-main",
                    scoreState: .scored, totalSleepTime: 3600, remTime: nil, slowWaveTime: nil, awakeTime: nil,
                    respiratoryRate: nil, sleepNeeded: nil, updatedAt: h(56)
                )
                _ = try await store.ingest(sleep: sleep, fetchedAt: h(56))
            }
            let daily = AppleDailyRecord(
                cycleID: id, windowStart: h(55), windowEnd: h(71), steps: 8_000, walkingSpeed: nil, vo2Max: nil, standHours: nil,
                heartSampleCount: 150, fetchedAt: h(72)
            )
            _ = try await store.ingest(appleDaily: daily, fetchedAt: h(72))
            try await store.upsertSettlement(DailySettlementSnapshot(
                cycleID: id.rawValue, sleepID: id.rawValue + "-main", sourceUpdatedAt: h(56), settledAt: h(57),
                microlives: 0, microlivesLower: 0, microlivesUpper: 0, baselineAgeLower: 30, baselineAgeUpper: 32,
                statusTier: 2, contextLabels: [], headline: "", advice: "", dataQuality: .complete, isProvisional: false
            ))
        }
        try await store.appendEvent(cycleID: removed.rawValue, kind: "engineRun", detail: Data(), at: h(57))

        let restamped = try await store.removeAppleNights([removed, CycleID("123456")], restampingPredecessorsAt: h(100))
        #expect(restamped == [nights[0].cycleID])
        let left = try await store.appleNights(from: .distantPast, to: .distantFuture)
        #expect(left.map(\.cycleID) == [nights[0].cycleID, kept])
        #expect(left[0].fetchedAt == h(100) && left[0].hasSameMeasurements(as: nights[0]))
        #expect(left[1] == nights[2])
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).map(\.cycleID) == [kept])
        #expect(try await store.recovery(forCycle: removed) == nil)
        #expect(try await store.recovery(forCycle: kept) != nil)
        #expect(try await store.sleeps(from: .distantPast, to: .distantFuture).map(\.sleepID.rawValue).sorted()
            == [kept.rawValue + "-main", kept.rawValue + "-nap-180000"])
        #expect(try await store.appleDailies(from: .distantPast, to: .distantFuture).map(\.cycleID) == [kept])
        #expect(try await store.settlement(forCycle: removed) == nil)
        #expect(try await store.settlement(forCycle: kept) != nil)
        #expect(try await store.events(kind: "engineRun").count == 1)

        // Restamping only moves a stamp forward; nothing left to remove is a no-op.
        #expect(try await store.removeAppleNights([kept], restampingPredecessorsAt: h(90)).isEmpty)
        #expect(try await store.removeAppleNights([removed], restampingPredecessorsAt: h(110)).isEmpty)
    }
}
