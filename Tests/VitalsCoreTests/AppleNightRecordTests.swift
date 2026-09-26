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

    static func night(fetchedAt: Double = 40, sleepRHR: Double? = 52.4, synced: Bool = true) -> AppleNightRecord {
        AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: "1970-01-01"), main: session(), naps: [],
            sleepRHR: sleepRHR, heartBucketCount: 90, hrvRMSSD: 48, rmssdSampleCount: 12, hrvSDNN: 55, sdnnSampleCount: 4,
            respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96, watchProductType: "Watch8,1",
            isSyncedAfterWake: synced, fetchedAt: Date(timeIntervalSince1970: fetchedAt * 3600)
        )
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
    }
}
