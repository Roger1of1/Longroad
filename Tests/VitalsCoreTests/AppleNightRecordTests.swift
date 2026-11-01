import Foundation
import Testing
@testable import VitalsCore

/// Apple 的一夜（阶段 7 车道 I）：周期号、内容比较（存储幂等的依据）与编码往返。
@Suite("Apple 夜记录")
struct AppleNightRecordTests {

    static func session(start: Double = 23, hours: Double = 7.5) -> SleepSession {
        SleepSession(
            start: Date(timeIntervalSince1970: start * 3600), end: Date(timeIntervalSince1970: (start + hours + 0.5) * 3600),
            timezoneOffset: 0, asleepTime: hours * 3600, remTime: 5400, deepTime: 3600, awakeTime: 1800,
            anchorDay: "1970-01-01"
        )
    }

    static func night(
        fetchedAt: Double = 40, sleepRHR: Double? = 52.4, synced: Bool = true, quality: AppleNightQuality? = nil
    ) -> AppleNightRecord {
        AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: "1970-01-01"), main: session(), naps: [],
            sleepRHR: sleepRHR, heartBucketCount: 90, hrvRMSSD: 48, rmssdSampleCount: 12, hrvSDNN: 55, sdnnSampleCount: 4,
            respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96, watchProductType: "Watch8,1",
            isSyncedAfterWake: synced, fetchedAt: Date(timeIntervalSince1970: fetchedAt * 3600), quality: quality
        )
    }

    static let quality = AppleNightQuality(
        watchOSVersion: "26.1.0",
        heartRateCoverage: AppleNightQuality.HeartRateCoverage(whole: 0.9375, firstHalf: 1, secondHalf: 0.875)
    )

    /// The payload keys of a night before HK-4 (1 November 2026).
    static let keysBeforeHK4: Set<String> = [
        "cycleID", "main", "naps", "sleepRHR", "heartBucketCount", "hrvRMSSD", "rmssdSampleCount", "hrvSDNN", "sdnnSampleCount",
        "respiratoryRate", "wristTemperatureCelsius", "spo2Percentage", "watchProductType", "isSyncedAfterWake", "fetchedAt",
    ]

    static func keys(_ data: Data) throws -> Set<String> {
        Set(try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any]).keys)
    }

    @Test("周期号 aw-<锚点日>；与 WHOOP 的 UUID、占位行的 missing- 可区分")
    func cycleID() {
        #expect(AppleNightRecord.cycleID(anchorDay: "2026-09-25").rawValue == "aw-2026-09-25")
        #expect(AppleNightRecord.isAppleNight(CycleID("aw-2026-09-25")))
        #expect(!AppleNightRecord.isAppleNight(CycleID("missing-2026-09-25")))
        #expect(!AppleNightRecord.isAppleNight(CycleID("93845")))
    }

    @Test("内容比较不看读取时刻，看其余每个字段")
    func sameMeasurements() {
        let base = Self.night()
        #expect(base.hasSameMeasurements(as: Self.night(fetchedAt: 99)))
        #expect(!base.hasSameMeasurements(as: Self.night(sleepRHR: 52.5)))
        #expect(!base.hasSameMeasurements(as: Self.night(synced: false)))
    }

    @Test("JSON 编码往返逐字段相同")
    func codableRoundTrip() throws {
        let record = Self.night()
        let data = try JSONEncoder().encode(record)
        #expect(try JSONDecoder().decode(AppleNightRecord.self, from: data) == record)
        let withQuality = Self.night(quality: Self.quality)
        #expect(try JSONDecoder().decode(AppleNightRecord.self, from: try JSONEncoder().encode(withQuality)) == withQuality)
    }

    @Test("HK-4 is additive: a night without quality encodes the keys it had before; a payload written before decodes with nil")
    func qualityIsAdditive() throws {
        #expect(try Self.keys(try JSONEncoder().encode(Self.night())) == Self.keysBeforeHK4)
        let written = try JSONEncoder().encode(Self.night(quality: Self.quality))
        #expect(try Self.keys(written) == Self.keysBeforeHK4.union(["quality"]))
        // A payload from before HK-4: the same night with the key taken out.
        var object = try #require(try JSONSerialization.jsonObject(with: written) as? [String: Any])
        object["quality"] = nil
        let old = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(AppleNightRecord.self, from: old)
        #expect(decoded.quality == nil)
        #expect(decoded == Self.night())
        // A quality record with nil members keeps the key with an empty object, and decodes back to it.
        let unknown = Self.night(quality: AppleNightQuality(watchOSVersion: nil, heartRateCoverage: nil))
        #expect(try JSONDecoder().decode(AppleNightRecord.self, from: try JSONEncoder().encode(unknown)) == unknown)
    }

    @Test("Quality is not a measurement: a night that differs only there (or in its read time) is the same version; restamping keeps it")
    func qualityOutsideMeasurements() {
        let base = Self.night()
        let annotated = Self.night(fetchedAt: 99, quality: Self.quality)
        #expect(base.hasSameMeasurements(as: annotated) && annotated.hasSameMeasurements(as: base))
        #expect(base != annotated)
        #expect(!base.hasSameMeasurements(as: Self.night(sleepRHR: 52.5, quality: Self.quality)))

        let restamped = annotated.restamped(at: Date(timeIntervalSince1970: 500 * 3600))
        #expect(restamped.quality == Self.quality && restamped.fetchedAt == Date(timeIntervalSince1970: 500 * 3600))
        let requalified = base.with(quality: Self.quality)
        #expect(requalified == Self.night(quality: Self.quality), "same stamp, new quality")
        #expect(requalified.with(quality: nil) == base)
    }
}
