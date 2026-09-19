import Foundation
import Testing
@testable import VitalsCore

@Suite("Apple 白天聚合记录")
struct AppleDailyRecordTests {

    private func record(
        steps: Double? = 8123, walkingSpeed: Double? = 1.32, vo2Max: Double? = 41.5,
        standHours: Double? = 7.5, heartSampleCount: Int? = 132,
        fetchedAt: TimeInterval = 31 * 3600
    ) -> AppleDailyRecord {
        AppleDailyRecord(
            cycleID: CycleID("1"),
            windowStart: Date(timeIntervalSince1970: 6.5 * 3600),
            windowEnd: Date(timeIntervalSince1970: 23 * 3600),
            steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max,
            standHours: standHours, heartSampleCount: heartSampleCount,
            fetchedAt: Date(timeIntervalSince1970: fetchedAt)
        )
    }

    @Test("Codable 往返后逐字段相等，可选字段为 nil 时也一样")
    func codableRoundTrip() throws {
        let full = record()
        let sparse = record(steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, heartSampleCount: nil)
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
}
