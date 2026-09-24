import Foundation
import Testing
@testable import VitalsCore

@Suite("Apple 白天聚合记录")
struct AppleDailyRecordTests {

    private func record(
        steps: Double? = 8123, walkingSpeed: Double? = 1.32, vo2Max: Double? = 41.5,
        standHours: Double? = 7.5, heartSampleCount: Int? = 132,
        fetchedAt: TimeInterval = 31 * 3600, restingHeartRate: Double? = 61
    ) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("1"),
            windowStart: Date(timeIntervalSince1970: 6.5 * 3600),
            windowEnd: Date(timeIntervalSince1970: 23 * 3600),
            steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max,
            standHours: standHours, heartSampleCount: heartSampleCount,
            fetchedAt: Date(timeIntervalSince1970: fetchedAt),
            restingHeartRate: restingHeartRate
        )
    }

    @Test("Codable 往返后逐字段相等，可选字段为 nil 时也一样")
    func codableRoundTrip() throws {
        let full = record()
        let sparse = record(
            steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: nil, restingHeartRate: nil
        )
        for original in [full, sparse] {
            let data = try JSONEncoder().encode(original)
            let decoded = try JSONDecoder().decode(AppleDailyRecord.self, from: data)
            #expect(decoded == original)
        }
    }

    @Test("只有 fetchedAt 不同时视为同一份测量")
    func sameMeasurementsIgnoresFetchedAt() {
        let first = record(fetchedAt: 31 * 3600)
        let refetched = record(fetchedAt: 35 * 3600)
        #expect(first != refetched)
        #expect(first.hasSameMeasurements(as: refetched))
    }

    @Test("任一测量字段变化都不是同一份测量，包括从 nil 变成有值")
    func anyMeasurementChangeIsDifferent() {
        let base = record()
        #expect(!base.hasSameMeasurements(as: record(steps: 8124)))
        #expect(!base.hasSameMeasurements(as: record(walkingSpeed: 1.31)))
        #expect(!base.hasSameMeasurements(as: record(vo2Max: nil)))
        #expect(!base.hasSameMeasurements(as: record(standHours: 7.0)))
        #expect(!base.hasSameMeasurements(as: record(heartSampleCount: 0)))
        // nil → 0 是「读不到」变成「读到了但没有」，必须算变化。
        #expect(!record(heartSampleCount: nil).hasSameMeasurements(as: record(heartSampleCount: 0)))
    }

    @Test("appleDaily 带上 restingHeartRate；旧 JSON 解码为 nil")
    func restingHeartRateRoundTripsAndOldPayloadDecodesToNil() throws {
        let withRHR = record(restingHeartRate: 61)
        let decoded = try JSONDecoder().decode(AppleDailyRecord.self, from: try JSONEncoder().encode(withRHR))
        #expect(decoded.restingHeartRate == 61)
        #expect(decoded == withRHR)

        // 阶段 4 Task 6 之前落库的载荷没有 restingHeartRate 这个键（库里 V3 的 RawObservation.payload 原样存着，
        // 存储层用默认 JSONEncoder：日期是距 2001-01-01 的秒数，23 400 − 978 307 200 = −978 283 800 等）。
        // 必须解得开、该字段为 nil，其余字段照旧——否则存储层按「解不开 → 按新内容覆盖」处理，每条旧记录都会被判成变化。
        let legacy = Data("""
        {"cycleID":"1","windowStart":-978283800,"windowEnd":-978224400,"steps":8123,"walkingSpeed":1.32,\
        "vo2Max":41.5,"standHours":7.5,"heartSampleCount":132,"fetchedAt":-978195600}
        """.utf8)
        let old = try JSONDecoder().decode(AppleDailyRecord.self, from: legacy)
        #expect(old.restingHeartRate == nil)
        #expect(old == record(restingHeartRate: nil))
    }

    @Test("hasSameMeasurements 把 RHR 变化算作变化")
    func restingHeartRateChangeIsDifferent() {
        #expect(!record(restingHeartRate: 61).hasSameMeasurements(as: record(restingHeartRate: 60)))
        // nil → 有值：次日 04:00 之前读的是 nil（未定稿），之后重拉拿到终值，必须算变化才会落库。
        #expect(!record(restingHeartRate: nil).hasSameMeasurements(as: record(restingHeartRate: 61)))
        #expect(record(restingHeartRate: 61).hasSameMeasurements(as: record(fetchedAt: 40 * 3600, restingHeartRate: 61)))
    }
}
