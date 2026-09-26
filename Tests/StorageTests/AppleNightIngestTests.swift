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

    private func night(anchor: String, start: Double, sleepRHR: Double? = 52, fetchedAt: Double) -> AppleNightRecord {
        let main = SleepSession(
            start: h(start), end: h(start + 8), timezoneOffset: 0, asleepTime: 7.5 * 3600,
            remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
        )
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor), main: main, naps: [],
            sleepRHR: sleepRHR, heartBucketCount: 90, hrvRMSSD: 48, rmssdSampleCount: 10, hrvSDNN: nil, sdnnSampleCount: 0,
            respiratoryRate: 14.5, wristTemperatureCelsius: nil, spo2Percentage: nil, watchProductType: "Watch7,1",
            isSyncedAfterWake: true, fetchedAt: h(fetchedAt)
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
}
