import Foundation
import ModelEngine
import Synchronization
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// `EngineService` 接跨源静息心率（阶段 4 Task 6；阶段 7 Task 5 改为个人偏移，裁定 R-P7-22）：每次运行按到目标为止的全部行算状态；
/// `crossSourceRHR` 事件只在状态翻转（`state.kind` 或 `unusualOffset` 变了）、或本周（运行时刻所在的 ISO 周）第一次运行时落。
/// 串行执行：SwiftData 内存容器并发创建会段错误（阶段 1 Task 8 的结论）。
@Suite("引擎服务：跨源静息心率", .serialized)
struct EngineServiceCrossSourceTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_924
    /// 2027-01-15（星期五）08:00Z。
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private static let dayCount = 100
    /// Apple 日间 RHR 第 70 天起从 72 升到 92（WHOOP 睡眠 RHR 恒 52，夹具默认）：D 从 20 升到 40。
    private static let shiftDay = 70

    /// 第 0–99 天的完整三件套；D = 20（第 55 天学完：偏移 20、带 [15, 25]），第 70 天起 Apple 升 20 → 第 90 天判 shifted。
    private func makeStore() async throws -> VitalsStore {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let set = EngineFixtures.consecutiveDays(Self.dayCount)
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
        for day in 0..<Self.dayCount {
            let base = EngineFixtures.appleDaily(day: day)
            let daily = AppleDailyRecord(
                cycleID: base.cycleID, windowStart: base.windowStart, windowEnd: base.windowEnd,
                steps: base.steps, walkingSpeed: base.walkingSpeed, vo2Max: base.vo2Max, standHours: base.standHours,
                heartSampleCount: base.heartSampleCount, fetchedAt: base.fetchedAt, restingHeartRate: day < Self.shiftDay ? 72 : 92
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

    @Test("EngineService：每次运行给状态；只在翻转（learning → consistent → shifted）与每周第一次落事件")
    func statusEveryRunEventsOnFlipAndWeekly() async throws {
        let store = try await makeStore()
        let clock = Mutex(start)
        let service = EngineService(
            store: store, profile: profile, seed: seed, now: { clock.withLock { $0 } }, engine: FakeEngineDriver()
        )
        #expect(await service.latestCrossSourceStatus() == nil)

        // 1. 到第 20 天：D 从第 13 天起才有（两源各 14 个值）→ 学习（8 个 D），不抑制。本周第一次运行 → 落一条。
        _ = try await service.run(upTo: cycle(day: 20), forceReplay: false)
        let first = try #require(await service.latestCrossSourceStatus())
        #expect(first.latestDate == "2026-09-21")
        #expect(first.state == .learning(daysWithDifference: 8))
        #expect(!first.suppressesRHRAlerts)
        #expect(try await loggedStatuses(in: store).map(\.status) == [first])

        // 2. 同一周、还在学：给新状态（天数 +1），不落事件——学习天数的变化不算翻转。
        _ = try await service.run(upTo: cycle(day: 21), forceReplay: false)
        #expect(await service.latestCrossSourceStatus()?.state == .learning(daysWithDifference: 9))
        #expect(try await loggedStatuses(in: store).count == 1)

        // 3. 到第 55 天：满 56 天学完 → consistent（偏移 20、带 [15, 25]），翻转 → 落一条，记在目标周期名下。
        _ = try await service.run(upTo: cycle(day: 55), forceReplay: false)
        let learned = try #require(await service.latestCrossSourceStatus())
        #expect(learned.state == .consistent(offset: 20, band: 15...25))
        #expect(!learned.unusualOffset && !learned.suppressesRHRAlerts)
        let afterLearning = try await loggedStatuses(in: store)
        #expect(afterLearning.map(\.status) == [first, learned])
        #expect(afterLearning.last?.cycleID == cycle(day: 55).rawValue)

        // 4. 同一周、仍 consistent：不落。
        _ = try await service.run(upTo: cycle(day: 56), forceReplay: false)
        #expect(try await loggedStatuses(in: store).count == 2)

        // 5. 下一周第一次运行：状态没翻也落一条（规格 4.4「每周」的审计痕迹）。
        clock.withLock { $0 = start.addingTimeInterval(7 * 86_400) }
        _ = try await service.run(upTo: cycle(day: 57), forceReplay: false)
        let weekly = try #require(await service.latestCrossSourceStatus())
        #expect(weekly.state.kind == .consistent)
        #expect(try await loggedStatuses(in: store).map(\.status) == [first, learned, weekly])

        // 6. 同一周：第 89 天还差一天（第 77–89 天 13 个带外的 D），不落；第 90 天 shifted → 翻转、抑制、落一条。
        clock.withLock { $0 = start.addingTimeInterval(8 * 86_400) }
        _ = try await service.run(upTo: cycle(day: 89), forceReplay: false)
        #expect(await service.latestCrossSourceStatus()?.suppressesRHRAlerts == false)
        #expect(try await loggedStatuses(in: store).count == 3)
        _ = try await service.run(upTo: cycle(day: 90), forceReplay: false)
        let shifted = try #require(await service.latestCrossSourceStatus())
        guard case .shifted(let since, let offset, let band, _) = shifted.state else {
            Issue.record("第 90 天应判 shifted：\(shifted.state)")
            return
        }
        #expect(since == "2026-11-30" && offset == 20 && band == 15...25)
        #expect(shifted.suppressesRHRAlerts)
        #expect(try await loggedStatuses(in: store).map(\.status) == [first, learned, weekly, shifted])
    }

    @Test("新的服务实例按库里最近一条事件判翻转与周：进程重启后同一周不重复落、抑制状态不丢")
    func previousStateComesFromTheEventLog() async throws {
        let store = try await makeStore()
        let first = EngineService(store: store, profile: profile, seed: seed, now: { start }, engine: FakeEngineDriver())
        _ = try await first.run(upTo: cycle(day: 90), forceReplay: false)
        #expect(try await loggedStatuses(in: store).count == 1)

        // 同一周、同一状态，换一个实例（内存里什么都没有）：不落。
        let relaunched = EngineService(
            store: store, profile: profile, seed: seed, now: { start.addingTimeInterval(3600) }, engine: FakeEngineDriver()
        )
        // 重启后、下一次运行之前：状态回退到库里最近一条事件（推送层据它抑制），不是 nil。
        let persisted = try #require(try await loggedStatuses(in: store).last?.status)
        #expect(persisted.suppressesRHRAlerts)
        #expect(await relaunched.latestCrossSourceStatus() == persisted)
        _ = try await relaunched.run(upTo: cycle(day: 91), forceReplay: false)
        #expect(try await loggedStatuses(in: store).count == 1)
        // 跑过之后以本次运行为准：最新日前移一天（同一周没翻转，库里那条不动）。
        let fresh = try #require(await relaunched.latestCrossSourceStatus())
        #expect(fresh.suppressesRHRAlerts)
        #expect(fresh.latestDate != persisted.latestDate)
    }

    @Test("阶段 7 之前的事件（固定带判「不一致」）：重启后回退为 learning、不抑制；下一次运行按全部历史重算、翻转落一条（R-P7-G11）")
    func legacyEventFallsBackToLearning() async throws {
        let store = try await makeStore()
        let legacy = #"{"isInconsistent":true,"latestDate":"2026-10-10","recentDifferences":[20,20]}"#
        try await store.appendEvent(cycleID: cycle(day: 40).rawValue, kind: CrossSourceRHRCheck.eventKind, detail: Data(legacy.utf8), at: start)
        let service = EngineService(store: store, profile: profile, seed: seed, now: { start.addingTimeInterval(60) }, engine: FakeEngineDriver())
        let fallback = try #require(await service.latestCrossSourceStatus())
        #expect(fallback.state == .learning(daysWithDifference: 0) && !fallback.suppressesRHRAlerts)

        _ = try await service.run(upTo: cycle(day: 60), forceReplay: false)
        let logged = try await loggedStatuses(in: store)
        #expect(logged.count == 2)
        #expect(logged.last?.status.state == .consistent(offset: 20, band: 15...25))
    }

    @Test("库里没有跨源事件、本实例也没跑过：状态为 nil（证据不全不抑制）")
    func noEventAndNoRunGivesNil() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let service = EngineService(store: store, profile: profile, seed: seed, now: { start }, engine: FakeEngineDriver())
        #expect(await service.latestCrossSourceStatus() == nil)
    }
}
