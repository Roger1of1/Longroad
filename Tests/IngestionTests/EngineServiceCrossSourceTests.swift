import Foundation
import ModelEngine
import Synchronization
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// `EngineService` 接跨源静息心率一致性（阶段 4 Task 6）：每次运行按到目标为止的行算状态；
/// `crossSourceRHR` 事件只在状态翻转、或本周（运行时刻所在的 ISO 周）第一次运行时落。
/// 串行执行：SwiftData 内存容器并发创建会段错误（阶段 1 Task 8 的结论）。
@Suite("引擎服务：跨源静息心率一致性", .serialized)
struct EngineServiceCrossSourceTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    /// 2027-01-15（星期五）08:00Z。
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// 第 0–44 天的完整三件套；WHOOP 睡眠 RHR 恒 52（夹具默认），Apple 日间 RHR 恒 72 → D = 20，越界。
    private func makeStore() async throws -> VitalsStore {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let set = EngineFixtures.consecutiveDays(45)
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
        for day in 0..<45 {
            let base = EngineFixtures.appleDaily(day: day)
            let daily = AppleDailyRecord(
                cycleID: base.cycleID, windowStart: base.windowStart, windowEnd: base.windowEnd,
                steps: base.steps, walkingSpeed: base.walkingSpeed, vo2Max: base.vo2Max, standHours: base.standHours,
                heartSampleCount: base.heartSampleCount, fetchedAt: base.fetchedAt, restingHeartRate: 72
            )
            _ = try await store.ingest(appleDaily: daily, fetchedAt: fetchedAt)
        }
        return store
    }

    private func loggedStatuses(in store: VitalsStore) async throws -> [(cycleID: String, status: CrossSourceRHRStatus)] {
        try await store.events(kind: CrossSourceRHRCheck.eventKind).map {
            ($0.cycleID, try JSONDecoder().decode(CrossSourceRHRStatus.self, from: $0.detail))
        }
    }

    /// 第 d 天的周期号（夹具：`"\(d + 1)"`）。
    private func cycle(day: Int) -> CycleID {
        CycleID("\(day + 1)")
    }

    @Test("EngineService：每次运行给状态；只在翻转与每周第一次落事件")
    func statusEveryRunEventsOnFlipAndWeekly() async throws {
        let store = try await makeStore()
        let clock = Mutex(start)
        let service = EngineService(
            store: store, profile: profile, seed: seed, now: { clock.withLock { $0 } }, engine: FakeEngineDriver()
        )
        #expect(await service.latestCrossSourceStatus() == nil)

        // 1. 到第 20 天：D 从第 13 天起才有（两源各 14 个值），最近 14 天里前 6 天缺 → 一致。本周第一次运行 → 落一条。
        _ = try await service.run(upTo: cycle(day: 20), forceReplay: false)
        let first = try #require(await service.latestCrossSourceStatus())
        #expect(first.latestDate == "2026-09-21")
        #expect(!first.isInconsistent)
        #expect(try await loggedStatuses(in: store).map(\.status) == [first])

        // 2. 同一周、状态没翻：给新状态（最新日前移一天），不落事件。
        _ = try await service.run(upTo: cycle(day: 21), forceReplay: false)
        #expect(await service.latestCrossSourceStatus()?.latestDate == "2026-09-22")
        #expect(try await loggedStatuses(in: store).count == 1)

        // 3. 到第 30 天：第 17–30 天 D 全是 20 → 不一致，翻转 → 落一条，记在目标周期名下。
        _ = try await service.run(upTo: cycle(day: 30), forceReplay: false)
        let flipped = try #require(await service.latestCrossSourceStatus())
        #expect(flipped.isInconsistent)
        #expect(flipped.recentDifferences == Array(repeating: 20, count: 14))
        let afterFlip = try await loggedStatuses(in: store)
        #expect(afterFlip.map(\.status) == [first, flipped])
        #expect(afterFlip.last?.cycleID == cycle(day: 30).rawValue)

        // 4. 同一周、仍不一致：不落。
        _ = try await service.run(upTo: cycle(day: 31), forceReplay: false)
        #expect(try await loggedStatuses(in: store).count == 2)

        // 5. 下一周第一次运行：状态没翻也落一条（规格 4.4「每周」的审计痕迹）。
        clock.withLock { $0 = start.addingTimeInterval(7 * 86_400) }
        _ = try await service.run(upTo: cycle(day: 32), forceReplay: false)
        let weekly = try #require(await service.latestCrossSourceStatus())
        #expect(weekly.isInconsistent)
        #expect(try await loggedStatuses(in: store).map(\.status) == [first, flipped, weekly])

        // 6. 同一周再跑：不落。
        clock.withLock { $0 = start.addingTimeInterval(8 * 86_400) }
        _ = try await service.run(upTo: cycle(day: 33), forceReplay: false)
        #expect(try await loggedStatuses(in: store).count == 3)
    }

    @Test("新的服务实例按库里最近一条事件判翻转与周：进程重启后同一周不重复落")
    func previousStateComesFromTheEventLog() async throws {
        let store = try await makeStore()
        let first = EngineService(store: store, profile: profile, seed: seed, now: { start }, engine: FakeEngineDriver())
        _ = try await first.run(upTo: cycle(day: 30), forceReplay: false)
        #expect(try await loggedStatuses(in: store).count == 1)

        // 同一周、同一状态，换一个实例（内存里什么都没有）：不落。
        let relaunched = EngineService(
            store: store, profile: profile, seed: seed, now: { start.addingTimeInterval(3600) }, engine: FakeEngineDriver()
        )
        // 重启后、下一次运行之前：状态回退到库里最近一条事件（Task 12 进前台重算周报时据它丢 sleepRHR 发现），不是 nil。
        let persisted = try #require(try await loggedStatuses(in: store).last?.status)
        #expect(persisted.isInconsistent)
        #expect(await relaunched.latestCrossSourceStatus() == persisted)
        _ = try await relaunched.run(upTo: cycle(day: 31), forceReplay: false)
        #expect(try await loggedStatuses(in: store).count == 1)
        // 跑过之后以本次运行为准：最新日前移一天（同一周没翻转，库里那条不动）。
        let fresh = try #require(await relaunched.latestCrossSourceStatus())
        #expect(fresh.isInconsistent)
        #expect(fresh.latestDate != persisted.latestDate)
    }

    @Test("库里没有跨源事件、本实例也没跑过：状态为 nil（证据不全不抑制）")
    func noEventAndNoRunGivesNil() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let service = EngineService(store: store, profile: profile, seed: seed, now: { start }, engine: FakeEngineDriver())
        #expect(await service.latestCrossSourceStatus() == nil)
    }
}
