import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 车道 I T32 缺口 ②（裁定 R-P7-I10）：设置里换夜间来源（WHOOP → Apple Watch）。库里两种周期并存（换之后回填把换之前的 Apple 夜也读了进来），
/// 引擎只看当时生效的来源：换之前是 WHOOP 的行、之后是 Apple 的行，换的那一夜标 `hardwareChanged`；档案的夜间来源变了 → 全量重放一次，
/// 结果与新库一次重放逐位相同。计划 T32 测试清单「换来源 → 那一夜 hardwareChanged、全量重放一次」。真实引擎、小校准预算。
@Suite("引擎服务：换夜间来源", .serialized)
struct EngineServiceNightSourceSwitchTests {

    private let whoopProfile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_261_007
    private let engine = EngineRunnerDriver(calibrationSimulations: 200)
    private static let switchedAt = EngineFixtures.date(day: 40, hour: 10)
    private static let now = EngineFixtures.date(day: 71)

    private var appleProfile: UserProfile { whoopProfile.with(nightSource: .appleWatch) }

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func service(_ store: VitalsStore, profile: UserProfile) -> EngineService {
        EngineService(store: store, profile: profile, seed: seed, now: { Self.now }, engine: engine)
    }

    /// WHOOP 第 0–39 天（周期号 "1"…"40"；第 39 天的周期仍开放——换来源之后 WHOOP 不再同步）。
    private func ingestWhoop(into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 40, hour: 8)
        for day in 0..<40 {
            let wobble = Double((day * 7) % 5) - 2
            _ = try await store.ingest(cycle: EngineFixtures.cycle(day: day, isOpen: day == 39), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: EngineFixtures.sleep(day: day), fetchedAt: fetchedAt)
            _ = try await store.ingest(
                recovery: EngineFixtures.recovery(day: day, rhr: 52 + 0.4 * wobble, hrv: 61 + 2 * wobble), fetchedAt: fetchedAt
            )
        }
    }

    /// 第 `day` 天 23:06 入睡的 Apple 夜（与 WHOOP 同一夜晚 6 分钟），水平与 WHOOP 不同（换设备的阶跃）。
    private static func appleNight(day: Int) -> AppleNightRecord {
        let start = EngineFixtures.date(day: day, hour: 23.1)
        let anchor = SleepSessionBuilder.anchorDay(start: start, offset: 0)
        let wobble = Double((day * 7) % 5) - 2
        return AppleNightRecord(
            cycleID: AppleNightRecord.cycleID(anchorDay: anchor),
            main: SleepSession(
                start: start, end: start.addingTimeInterval(8 * 3600), timezoneOffset: 0, asleepTime: 7.5 * 3600,
                remTime: 5400, deepTime: 3600, awakeTime: 1800, anchorDay: anchor
            ),
            naps: [], sleepRHR: 56 + 0.4 * wobble, heartBucketCount: 90, hrvRMSSD: 44 + 2 * wobble, rmssdSampleCount: 10,
            hrvSDNN: 60, sdnnSampleCount: 4, respiratoryRate: 14.5, wristTemperatureCelsius: 34.2, spo2Percentage: 96,
            watchProductType: "Watch7,1", isSyncedAfterWake: true, fetchedAt: start.addingTimeInterval(9 * 3600)
        )
    }

    /// Apple 第 30–69 天：原始观测 + 读取器合成的同形记录（校准夜从换到 Apple 的时刻起数，与 `AppleNightlyReader` 同一条路）。
    private func ingestApple(into store: VitalsStore) async throws {
        let nights = (30..<70).map(Self.appleNight)
        let fetchedAt = EngineFixtures.date(day: 70, hour: 8)
        for night in nights { _ = try await store.ingest(appleNight: night, fetchedAt: fetchedAt) }
        let restarts = try await store.nightSourceTimeline().starts(of: .appleWatch)
        let assembled = AppleNightAssembler.assemble(nights, calibrationRestarts: restarts)
        for cycle in assembled.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in assembled.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in assembled.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
    }

    private func savedSnapshot(in store: VitalsStore) async throws -> EngineSnapshot {
        let saved = try #require(try await store.loadEngineSnapshot())
        return try JSONDecoder().decode(EngineSnapshot.self, from: saved.data)
    }

    private func replayEvents(in store: VitalsStore) async throws -> [EngineReplayEvent] {
        try await store.events(kind: EngineService.replayEventKind)
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
    }

    private static var lastAppleCycle: CycleID { appleNight(day: 69).cycleID }

    @Test("WHOOP 跑了 40 天后换到 Apple：之前只留 WHOOP、之后只留 Apple，第 40 行标 hardwareChanged，全量重放一次（档案变了）；与新库一次重放逐位相同；Apple 的前 4 个打分夜在校准")
    func switchToAppleRebuildsOnce() async throws {
        let store = try makeStore()
        try await ingestWhoop(into: store)
        _ = try await service(store, profile: whoopProfile).run(upTo: CycleID("40"), forceReplay: false)
        #expect(try await savedSnapshot(in: store).hardwareChangeDays == nil)

        // 设置里换到 Apple Watch（组合根 `refreshNightSource`）：生效时刻 = WHOOP 最新周期（第 39 天 23:00）+ 12 h。
        let change = try #require(try await store.recordNightSourceSwitch(to: .appleWatch, at: Self.switchedAt))
        #expect(change.at == EngineFixtures.date(day: 40, hour: 11))
        #expect(try await HardwareChanges.all(registered: [], store: store) == [change.at])
        try await ingestApple(into: store)

        let cycles = try await store.cycles(from: .distantPast, to: .distantFuture)
        #expect(cycles.count == 70)
        #expect(cycles.prefix(40).allSatisfy { !AppleNightRecord.isAppleNight($0.cycleID) })
        #expect(cycles.suffix(30).allSatisfy { AppleNightRecord.isAppleNight($0.cycleID) })
        #expect(cycles[39].end == cycles[40].start)
        let calibrating = try await store.recoveries(forCycles: cycles.suffix(30).map(\.cycleID))
        // Typed steps: as one comparison inside `#expect` this took about 3.6 s in the Linux type checker
        // (tools/linux-check/typecheck-time.py).
        let calibratingFlags: [Bool] = cycles.suffix(30).map { calibrating[$0.cycleID]?.userCalibrating ?? false }
        let expectedFlags: [Bool] = Array(repeating: true, count: 4) + Array(repeating: false, count: 26)
        #expect(calibratingFlags == expectedFlags)

        _ = try await service(store, profile: appleProfile).run(upTo: Self.lastAppleCycle, forceReplay: false)
        let replay = try #require(try await replayEvents(in: store).last)
        #expect(replay.reason == .profileChanged)
        #expect(replay.from == 0)
        let switched = try await savedSnapshot(in: store)
        #expect(switched.hardwareChangeDays == [40])
        #expect(switched.profile.nightSource == .appleWatch)
        #expect(switched.lastCycleID == Self.lastAppleCycle)

        // 对拍：新库、同样的原始观测与换来源记录，一次重放。
        let fresh = try makeStore()
        try await ingestWhoop(into: fresh)
        #expect(try await fresh.recordNightSourceSwitch(to: .appleWatch, at: Self.switchedAt) == change)
        try await ingestApple(into: fresh)
        _ = try await service(fresh, profile: appleProfile).run(upTo: Self.lastAppleCycle, forceReplay: false)
        #expect(try await savedSnapshot(in: fresh) == switched)

        // 之后的日常运行照常续跑，不再全量重放。
        _ = try await service(store, profile: appleProfile).run(upTo: Self.lastAppleCycle, forceReplay: false)
        #expect(try await replayEvents(in: store).filter { $0.reason == .profileChanged }.count == 1)
    }

    @Test("没换过来源：同样的 WHOOP 与 Apple 原始观测都在库里时周期照旧全给（现状不变）；只有记了换来源，读的一侧才分段")
    func noSwitchKeepsCurrentBehaviour() async throws {
        let store = try makeStore()
        try await ingestWhoop(into: store)
        try await ingestApple(into: store)
        #expect(try await store.nightSourceTimeline().isEmpty)
        #expect(try await store.cycles(from: .distantPast, to: .distantFuture).count == 80)
        #expect(try await HardwareChanges.all(registered: [], store: store).isEmpty)
    }
}
