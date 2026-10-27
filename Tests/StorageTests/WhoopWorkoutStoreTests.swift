import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// WHOOP 锻炼落为原始观测（阶段 4 收口，`ObservationKind.whoopWorkout`）：按 `updated_at` 幂等、按开始时刻范围读、随备份进出。
/// 串行执行：SwiftData 内存容器并发创建会段错误（Task 8 的结论）。
@Suite("WHOOP 锻炼的原始观测", .serialized)
struct WhoopWorkoutStoreTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    /// 第 `hour` 小时（纪元起）开始、`minutes` 分钟的锻炼，来源版本戳 `updatedAt`（秒）。
    private func workout(_ id: String, hour: Double, minutes: Double = 45, strain: Double? = 11.2, updatedAt: TimeInterval) -> WhoopWorkoutRecord {
        let start = Date(timeIntervalSince1970: hour * 3_600)
        return WhoopWorkoutRecord(
            workoutID: WorkoutID(id), start: start, end: start.addingTimeInterval(minutes * 60), timezoneOffset: 8 * 3_600,
            sportName: "cycling", sportID: 1, scoreState: strain == nil ? .pendingScore : .scored, strain: strain,
            averageHeartRate: strain.map { _ in 128 }, maxHeartRate: strain.map { _ in 161 }, kilojoule: nil, percentRecorded: 99,
            distanceMeter: nil, altitudeGainMeter: nil, altitudeChangeMeter: nil,
            zoneDurations: strain == nil ? [] : [120, 600, 900, 700, 250, 30], updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    @Test("按 updated_at 幂等：首次 inserted；同一版本 unchanged；打分后的新版本覆盖（replaced）；乱序拿到的旧版本不写")
    func ingestIsIdempotentOnUpdatedAt() async throws {
        let store = try makeStore()
        let fetchedAt = Date(timeIntervalSince1970: 500_000)
        let pending = workout("w-1", hour: 100, strain: nil, updatedAt: 360_100)
        #expect(try await store.ingest(whoopWorkout: pending, fetchedAt: fetchedAt) == .inserted)
        #expect(try await store.ingest(whoopWorkout: pending, fetchedAt: fetchedAt.addingTimeInterval(60)) == .unchanged)

        let scored = workout("w-1", hour: 100, strain: 13.5, updatedAt: 363_000)
        #expect(try await store.ingest(whoopWorkout: scored, fetchedAt: fetchedAt) == .replaced(previousUpdatedAt: Date(timeIntervalSince1970: 360_100)))
        #expect(try await store.whoopWorkouts(from: .distantPast, to: .distantFuture) == [scored])

        // 乱序的旧响应（还是 PENDING 那版）：不回退。
        #expect(try await store.ingest(whoopWorkout: pending, fetchedAt: fetchedAt) == .unchanged)
        #expect(try await store.whoopWorkouts(from: .distantPast, to: .distantFuture) == [scored])
    }

    @Test("按开始时刻取 [from, to)，(开始, id) 升序；与阶段 1 预留的通用锻炼一种互不相干")
    func rangeQueryByStart() async throws {
        let store = try makeStore()
        let fetchedAt = Date(timeIntervalSince1970: 900_000)
        let late = workout("b", hour: 30, updatedAt: 200_000)
        let tie = workout("a", hour: 30, updatedAt: 200_000)
        let early = workout("c", hour: 10, updatedAt: 100_000)
        let outside = workout("d", hour: 50, updatedAt: 300_000)
        for record in [late, outside, early, tie] {
            _ = try await store.ingest(whoopWorkout: record, fetchedAt: fetchedAt)
        }
        // A generic-workout row (kind "workout") stays out. Nothing writes that kind any more, but a backup can still
        // carry one: the import writes `kind` verbatim (R-18-1).
        _ = try await store.importEnvelope(ExportEnvelope(
            schemaVersion: VitalsSchema.schema.version.major, engineVersion: "", exportedAt: fetchedAt,
            observations: [ExportEnvelope.Observation(
                kind: ObservationKind.workout.rawValue, externalID: late.workoutID.rawValue,
                payload: try JSONEncoder().encode(late.workoutRecord),
                observedAt: late.start, fetchedAt: fetchedAt, sourceUpdatedAt: late.end
            )],
            settlements: [], events: [], journalTags: []
        ))
        #expect(try await store.observationCount(kind: .workout, before: .distantFuture) == 1)

        let window = try await store.whoopWorkouts(from: Date(timeIntervalSince1970: 10 * 3_600), to: Date(timeIntervalSince1970: 50 * 3_600))
        #expect(window.map(\.workoutID.rawValue) == ["c", "a", "b"], "from 含、to 不含；同刻按 id")
        #expect(try await store.whoopWorkouts(from: Date(timeIntervalSince1970: 10 * 3_600 + 1), to: .distantFuture).map(\.workoutID.rawValue)
            == ["a", "b", "d"])
    }

    @Test("随备份进出：导出里是 kind whoopWorkout 的行，导入新库后原样读回")
    func roundTripsThroughBackup() async throws {
        let source = try makeStore()
        let record = workout("ecfc6a15-4661-442f-a9a4-f160dd7afae8", hour: 72, updatedAt: 262_000)
        _ = try await source.ingest(whoopWorkout: record, fetchedAt: Date(timeIntervalSince1970: 262_500))
        let envelope = try await source.exportEnvelope()
        #expect(envelope.observations.map(\.kind) == [ObservationKind.whoopWorkout.rawValue])
        #expect(envelope.observations.first?.externalID == "ecfc6a15-4661-442f-a9a4-f160dd7afae8")

        let target = try makeStore()
        _ = try await target.importEnvelope(envelope)
        #expect(try await target.whoopWorkouts(from: .distantPast, to: .distantFuture) == [record])
    }
}
