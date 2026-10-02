import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 车道 I T32 的缺口 ③（裁定 R-P7-I16）：只戴 Apple Watch 时，`AppleNightAssembler` 从库里 Apple 夜合成出来的换表时刻与设置里登记的 WHOOP 更换
/// 一起进建行的硬件更换——换表那一夜的行标 `hardwareChanged`，引擎同样放宽过程噪声、重建 SWC 带。真实引擎、小校准预算。
@Suite("引擎服务：Apple 换表", .serialized)
struct EngineServiceAppleDeviceChangeTests {

    private let profile = UserProfile(
        sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil, nightSource: .appleWatch
    )
    private let engine = EngineRunnerDriver(calibrationSimulations: 200)

    private static func h(_ hours: Double) -> Date { Date(timeIntervalSince1970: hours * 3600) }

    /// 第 k 夜（k 从 0 起）23:00 + 24k 入睡、睡 7.5 h，手表型号 `product`。
    private static func night(_ k: Int, product: String) -> AppleNightRecord {
        let start = 23 + 24 * Double(k)
        let anchor = SleepSessionBuilder.anchorDay(start: h(start), offset: 0)
        let wobble = Double((k * 7) % 5) - 2
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor),
            main: SleepSession(
                start: h(start), end: h(start + 8), timezoneOffset: 0, asleepTime: 7.5 * 3600,
                remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
            ),
            naps: [], sleepRHR: 52 + 0.4 * wobble, heartBucketCount: 90, hrvRMSSD: 48 + 2 * wobble, rmssdSampleCount: 10,
            hrvSDNN: 60, sdnnSampleCount: 4, respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96,
            watchProductType: product, isSyncedAfterWake: true, fetchedAt: h(start + 9)
        )
    }

    private func snapshotAfterRun(changeAt: Int?) async throws -> EngineSnapshot {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let nights = (0..<60).map { k in Self.night(k, product: changeAt.map { k >= $0 } == true ? "Watch7,5" : "Watch7,1") }
        let fetchedAt = Self.h(24 * 61)
        for night in nights { _ = try await store.ingest(appleNight: night, fetchedAt: fetchedAt) }
        let assembled = AppleNightAssembler.assemble(nights)
        for cycle in assembled.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in assembled.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in assembled.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
        let service = EngineService(store: store, profile: profile, seed: 20_261_002, now: { fetchedAt }, engine: engine)
        let last = try #require(assembled.cycles.last?.cycleID)
        _ = try await service.run(upTo: last, forceReplay: false)
        let saved = try #require(try await store.loadEngineSnapshot())
        return try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
    }

    @Test("第 40 夜换了表型号 → 那一行标 hardwareChanged（快照 hardwareChangeDays = [40]）；一直同一块表时没有更换行")
    func appleDeviceChangeMarksTheRow() async throws {
        #expect(AppleNightAssembler.assemble((0..<60).map { Self.night($0, product: $0 >= 40 ? "Watch7,5" : "Watch7,1") }).deviceChanges
            == [Self.h(23 + 24 * 40)])
        #expect(try await snapshotAfterRun(changeAt: 40).hardwareChangeDays == [40])
        #expect(try await snapshotAfterRun(changeAt: nil).hardwareChangeDays == nil)
    }
}
