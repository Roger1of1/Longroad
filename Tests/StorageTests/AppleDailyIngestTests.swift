import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// 串行执行。SwiftData 内存容器并发创建会段错误，见阶段 1 Task 8 的结论。
@Suite("Apple 日聚合 ingest 与降级事件", .serialized)
struct AppleDailyIngestTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func appleDaily(
        cycle: String, windowStartHour: Double, steps: Double? = 8123,
        heartSampleCount: Int? = 132, fetchedAt: TimeInterval
    ) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID(cycle),
            windowStart: Date(timeIntervalSince1970: windowStartHour * 3600),
            windowEnd: Date(timeIntervalSince1970: (windowStartHour + 16.5) * 3600),
            steps: steps, walkingSpeed: 1.32, vo2Max: nil, standHours: 7.5,
            heartSampleCount: heartSampleCount,
            fetchedAt: Date(timeIntervalSince1970: fetchedAt)
        )
    }

    @Test("首次写入返回 inserted，能按窗口起点读回")
    func firstIngestInserts() async throws {
        let store = try makeStore()
        let record = appleDaily(cycle: "1", windowStartHour: 6.5, fetchedAt: 31 * 3600)
        let outcome = try await store.ingest(appleDaily: record, fetchedAt: Date(timeIntervalSince1970: 31 * 3600))
        #expect(outcome == .inserted)

        let fetched = try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 48 * 3600)
        )
        #expect(fetched == [record])
    }

    @Test("同一周期重拉一次、内容没变（只有 fetchedAt 更新）返回 unchanged，不产生第二条也不覆盖")
    func refetchWithSameMeasurementsIsUnchanged() async throws {
        let store = try makeStore()
        let first = appleDaily(cycle: "1", windowStartHour: 6.5, fetchedAt: 31 * 3600)
        _ = try await store.ingest(appleDaily: first, fetchedAt: Date(timeIntervalSince1970: 31 * 3600))

        // 一天四次触发都会重拉。fetchedAt 变新但内容一样：必须是 unchanged，
        // 否则 requiresReplay 会让引擎每次都白白重放。
        let refetched = appleDaily(cycle: "1", windowStartHour: 6.5, fetchedAt: 35 * 3600)
        let outcome = try await store.ingest(appleDaily: refetched, fetchedAt: Date(timeIntervalSince1970: 35 * 3600))

        #expect(outcome == .unchanged)
        #expect(!outcome.requiresReplay)
        let fetched = try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 48 * 3600)
        )
        #expect(fetched.count == 1)
        // 存的仍是第一次那份（fetchedAt 没被改写）。
        #expect(fetched.first?.fetchedAt == Date(timeIntervalSince1970: 31 * 3600))
    }

    @Test("完全相同的记录写两次返回 unchanged")
    func identicalIngestTwiceIsUnchanged() async throws {
        let store = try makeStore()
        let record = appleDaily(cycle: "1", windowStartHour: 6.5, fetchedAt: 31 * 3600)
        _ = try await store.ingest(appleDaily: record, fetchedAt: Date(timeIntervalSince1970: 31 * 3600))
        let second = try await store.ingest(appleDaily: record, fetchedAt: Date(timeIntervalSince1970: 32 * 3600))
        #expect(second == .unchanged)
    }

    @Test("内容变化且 fetchedAt 更新时覆盖并返回 replaced，报告上一版的 fetchedAt")
    func changedMeasurementsReplace() async throws {
        let store = try makeStore()
        let first = appleDaily(cycle: "1", windowStartHour: 6.5, steps: 8123, fetchedAt: 31 * 3600)
        _ = try await store.ingest(appleDaily: first, fetchedAt: Date(timeIntervalSince1970: 31 * 3600))

        // 手表晚同步，步数补齐。
        let updated = appleDaily(cycle: "1", windowStartHour: 6.5, steps: 9010, fetchedAt: 35 * 3600)
        let outcome = try await store.ingest(appleDaily: updated, fetchedAt: Date(timeIntervalSince1970: 35 * 3600))

        #expect(outcome == .replaced(previousUpdatedAt: Date(timeIntervalSince1970: 31 * 3600)))
        #expect(outcome.requiresReplay)
        let fetched = try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 48 * 3600)
        )
        #expect(fetched == [updated])
    }

    @Test("心率桶数从 nil 变成 0 也算内容变化：读不到与读到 0 个桶不是同一件事")
    func nilToZeroHeartBucketsReplaces() async throws {
        let store = try makeStore()
        let unavailable = appleDaily(cycle: "1", windowStartHour: 6.5, heartSampleCount: nil, fetchedAt: 31 * 3600)
        _ = try await store.ingest(appleDaily: unavailable, fetchedAt: Date(timeIntervalSince1970: 31 * 3600))
        let zero = appleDaily(cycle: "1", windowStartHour: 6.5, heartSampleCount: 0, fetchedAt: 35 * 3600)
        let outcome = try await store.ingest(appleDaily: zero, fetchedAt: Date(timeIntervalSince1970: 35 * 3600))
        #expect(outcome == .replaced(previousUpdatedAt: Date(timeIntervalSince1970: 31 * 3600)))
    }

    @Test("内容变化但 fetchedAt 更早（乱序）时不写，返回 unchanged")
    func staleFetchIsIgnored() async throws {
        let store = try makeStore()
        let newer = appleDaily(cycle: "1", windowStartHour: 6.5, steps: 9010, fetchedAt: 35 * 3600)
        _ = try await store.ingest(appleDaily: newer, fetchedAt: Date(timeIntervalSince1970: 35 * 3600))
        let older = appleDaily(cycle: "1", windowStartHour: 6.5, steps: 8123, fetchedAt: 31 * 3600)
        let outcome = try await store.ingest(appleDaily: older, fetchedAt: Date(timeIntervalSince1970: 36 * 3600))

        #expect(outcome == .unchanged)
        let fetched = try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 48 * 3600)
        )
        #expect(fetched.first?.steps == 9010)
    }

    @Test("按窗口起点的半开区间取回，按窗口起点升序，不混入其它种类的观测")
    func fetchByWindowStartRange() async throws {
        let store = try makeStore()
        // 乱序写入三天：第 2 天、第 0 天、第 1 天。
        for day in [2.0, 0.0, 1.0] {
            _ = try await store.ingest(
                appleDaily: appleDaily(cycle: "\(Int(day))", windowStartHour: 6.5 + day * 24, fetchedAt: 100),
                fetchedAt: Date(timeIntervalSince1970: 100)
            )
        }
        // 同一时段还有一条 cycle 观测，不能被当成 appleDaily 读出来。
        _ = try await store.ingest(
            cycle: CycleRecord(
                cycleID: CycleID("0"), start: Date(timeIntervalSince1970: 6.5 * 3600),
                end: Date(timeIntervalSince1970: 30.5 * 3600), timezoneOffset: 0, strain: 12,
                scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 100)
            ),
            fetchedAt: Date(timeIntervalSince1970: 100)
        )

        // [第 0 天 06:30, 第 2 天 06:30)：含第 0、1 天，不含第 2 天（半开）。
        let fetched = try await store.appleDailies(
            from: Date(timeIntervalSince1970: 6.5 * 3600),
            to: Date(timeIntervalSince1970: (6.5 + 48) * 3600)
        )
        #expect(fetched.map(\.cycleID) == [CycleID("0"), CycleID("1")])
        // 反过来，cycle 那一边也只有那一条，appleDaily 的三条没有混进去。
        let cycles = try await store.cycles(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 100 * 3600)
        )
        #expect(cycles.map(\.cycleID) == [CycleID("0")])
    }

    @Test("载荷解不开的行记日志跳过、不抛，其余行照常返回（R-16-3）")
    func undecodablePayloadIsSkippedNotThrown() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)
        let good = appleDaily(cycle: "1", windowStartHour: 6.5, fetchedAt: 100)
        _ = try await store.ingest(appleDaily: good, fetchedAt: Date(timeIntervalSince1970: 100))

        // 绕过 ingest 直接塞一行坏载荷：模拟旧版本写入或磁盘损坏。
        let context = ModelContext(container)
        context.insert(RawObservationRecord(
            kind: ObservationKind.appleDaily.rawValue, externalID: "2",
            payload: Data("not json".utf8),
            observedAt: Date(timeIntervalSince1970: 30.5 * 3600),
            fetchedAt: Date(timeIntervalSince1970: 100),
            sourceUpdatedAt: Date(timeIntervalSince1970: 100)
        ))
        context.insert(RawObservationRecord(
            kind: ObservationKind.cycle.rawValue, externalID: "broken",
            payload: Data("{}".utf8),
            observedAt: Date(timeIntervalSince1970: 6.5 * 3600),
            fetchedAt: Date(timeIntervalSince1970: 100),
            sourceUpdatedAt: Date(timeIntervalSince1970: 100)
        ))
        try context.save()

        let dailies = try await store.appleDailies(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 48 * 3600)
        )
        #expect(dailies == [good])
        let cycles = try await store.cycles(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 48 * 3600)
        )
        #expect(cycles.isEmpty)
        // 坏行仍在表里，没有被悄悄删掉，也没有落 degraded 事件（R-16-3）。
        #expect(try context.fetchCount(FetchDescriptor<RawObservationRecord>()) == 3)
        #expect(try await store.eventCount() == 0)
    }

    @Test("记录降级事件：kind 为 degraded，detail 是 key 与 reason 的 JSON，按种类读回时不混入其它事件")
    func recordDegradationWritesDegradedEvent() async throws {
        let store = try makeStore()
        try await store.appendEvent(
            cycleID: "1", kind: "settlement", detail: Data(#"{"x":1}"#.utf8),
            at: Date(timeIntervalSince1970: 100)
        )
        try await store.recordDegradation(
            cycleID: CycleID("1"), key: "heartSampleCount.unavailable",
            reason: "未授权", at: Date(timeIntervalSince1970: 300)
        )
        try await store.recordDegradation(
            cycleID: CycleID("1"), key: "baseline.insufficient",
            reason: "有效夜 9 < 10", at: Date(timeIntervalSince1970: 200)
        )

        #expect(try await store.eventCount() == 3)
        let degraded = try await store.events(kind: EventLogEntry.degradedKind)
        #expect(degraded.map(\.kind) == ["degraded", "degraded"])
        // 按记录时刻升序：200 在 300 前面。
        #expect(degraded.map(\.recordedAt) == [
            Date(timeIntervalSince1970: 200), Date(timeIntervalSince1970: 300),
        ])
        #expect(degraded.map(\.cycleID) == ["1", "1"])
        let details = try degraded.map { try JSONDecoder().decode(DegradationDetail.self, from: $0.detail) }
        #expect(details == [
            DegradationDetail(key: "baseline.insufficient", reason: "有效夜 9 < 10"),
            DegradationDetail(key: "heartSampleCount.unavailable", reason: "未授权"),
        ])
        #expect(try await store.events(kind: "settlement").count == 1)
    }

    @Test("补充字段（阶段 7 Task 4）落在同一种 appleDaily 观测里：读回逐字段相等；只有补充字段变了也是 replaced（不新增 kind、不升 schema）")
    func supplementaryFieldsRideInAppleDaily() async throws {
        let store = try makeStore()
        let plain = appleDaily(cycle: "1", windowStartHour: 6.5, fetchedAt: 31 * 3600)
        #expect(try await store.ingest(appleDaily: plain, fetchedAt: Date(timeIntervalSince1970: 31 * 3600)) == .inserted)

        let supplemented = AppleDailyRecord(
            cycleID: plain.cycleID, windowStart: plain.windowStart, windowEnd: plain.windowEnd,
            steps: plain.steps, walkingSpeed: plain.walkingSpeed, vo2Max: plain.vo2Max, standHours: plain.standHours,
            heartSampleCount: plain.heartSampleCount, fetchedAt: Date(timeIntervalSince1970: 35 * 3600),
            zeroStepHeartRate: 63, zeroStepBucketCount: 70, walkingHeartRateAverage: 101, heartRateRecovery: 28, pushCount: nil
        )
        let outcome = try await store.ingest(appleDaily: supplemented, fetchedAt: Date(timeIntervalSince1970: 35 * 3600))
        #expect(outcome == .replaced(previousUpdatedAt: Date(timeIntervalSince1970: 31 * 3600)))
        let fetched = try await store.appleDailies(from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 48 * 3600))
        #expect(fetched == [supplemented])
        #expect(try await store.observationCount(kind: .appleDaily, before: .distantFuture) == 1)
        #expect(ObservationKind.allCases.map(\.rawValue) == ["cycle", "sleep", "recovery", "workout", "whoopWorkout", "appleDaily", "appleNight"])
        #expect(VitalsStore.whoopPurgedObservationKinds.contains(.appleDaily))
    }
}
