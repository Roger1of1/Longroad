import Foundation
import ModelEngine
import Synchronization
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 阶段 5 C 线，裁定 R-P5-C3：`finding` 按 (周期, 层, 特征键, 内容；忽略行下标) 去重。重放路径的事件集合含上次的最后一行与同日重跑的目标，
/// 它们重算出**相同**的发现不再重记；内容变了（白天字段到齐后的精化）照落。串行：SwiftData 内存容器并发创建会段错误。
@Suite("引擎服务：finding 去重（R-P5-C3）", .serialized)
struct EngineServiceFindingDedupTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func ingest(_ set: EngineFixtures.DaySet, into store: VitalsStore) async throws {
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
    }

    private func service(store: VitalsStore, engine: any EngineDriving) -> EngineService {
        EngineService(store: store, profile: profile, seed: 1, now: { now }, engine: engine)
    }

    private func findings(in store: VitalsStore) async throws -> [(cycleID: String, event: EngineFindingEvent)] {
        try await store.events(kind: EngineService.findingEventKind)
            .map { ($0.cycleID, try JSONDecoder().decode(EngineFindingEvent.self, from: $0.detail)) }
    }

    private static let steps = BehaviorFinding(
        key: .steps, slopePerWeek: -300, probabilityDeclining: 0.97, cumulativeChange: -2_100, weeks: 8
    )

    private static func walkingSpeed(change: Double, day: Int) -> LongTermFinding {
        LongTermFinding(
            key: .walkingSpeed, cumulativeChange: change, credibleInterval: (change - 0.04)...(change + 0.04),
            isImprovement: false, exceedsMDC: true, exceedsMCID: change <= -0.10, evaluatedAtDay: day
        )
    }

    @Test("同日重跑与次日重放里上次的最后一行：重算出相同的发现不再重记（行为层与长期层各一条，三次运行后仍各一条）")
    func identicalFindingsAreNotRelogged() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let engine = FakeEngineDriver { row, dayIndex in
            EngineFixtures.output(
                cycleID: row.cycleID, dayIndex: dayIndex,
                longTermFindings: dayIndex == 4 ? [Self.walkingSpeed(change: -0.12, day: dayIndex)] : [],
                behaviorFindings: dayIndex == 4 ? [Self.steps] : []
            )
        }
        let service = service(store: store, engine: engine)

        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        #expect(try await findings(in: store).count == 2)

        // 同日重跑（临时结算之后打分）：目标照写 engineRun，发现不重记。
        _ = try await service.run(upTo: CycleID("5"), forceReplay: true)
        #expect(try await store.events(kind: EngineService.engineRunEventKind).filter { $0.cycleID == "5" }.count == 2)
        #expect(try await findings(in: store).count == 2)

        // 次日：上次的最后一行（5）在 R-17-2 集合里重算（从检查点续跑与全量重放同一集合）；发现不变 → 不重记。
        try await ingest(EngineFixtures.consecutiveDays(1, from: 5), into: store)
        _ = try await service.run(upTo: CycleID("6"), forceReplay: true, earliestChange: EngineFixtures.date(day: 4))
        #expect(try await store.events(kind: EngineService.engineRunEventKind).filter { $0.cycleID == "5" }.count == 3)
        let recorded = try await findings(in: store)
        #expect(recorded.count == 2)
        #expect(Set(recorded.map(\.event.layer)) == [.longTerm, .behavior])
        #expect(recorded.allSatisfy { $0.cycleID == "5" })
    }

    @Test("内容变了（白天字段到齐后长期层步速的精化，第二版才过 MCID）照落一条")
    func refinedFindingIsLogged() async throws {
        let store = try makeStore()
        try await ingest(EngineFixtures.consecutiveDays(5), into: store)
        let complete = Mutex(false)
        let engine = FakeEngineDriver { row, dayIndex in
            let change = complete.withLock { $0 } ? -0.11 : -0.09
            return EngineFixtures.output(
                cycleID: row.cycleID, dayIndex: dayIndex,
                longTermFindings: dayIndex == 4 ? [Self.walkingSpeed(change: change, day: dayIndex)] : []
            )
        }
        let service = service(store: store, engine: engine)

        _ = try await service.run(upTo: CycleID("5"), forceReplay: false)
        complete.withLock { $0 = true }
        try await ingest(EngineFixtures.consecutiveDays(1, from: 5), into: store)
        _ = try await service.run(upTo: CycleID("6"), forceReplay: true)

        let recorded = try await findings(in: store).compactMap(\.event.longTerm)
        #expect(recorded.map(\.cumulativeChange) == [-0.09, -0.11])
        #expect(recorded.map(\.exceedsMCID) == [false, true], "只有第二版过 MCID 门：留第一条就会丢掉它")
    }

    @Test("行下标不进比较：回填插入更早的周期后同一周期同一发现的下标平移，重放不重记；内容相同、周期不同的各落一条")
    func shiftedIndicesAreStillTheSameFinding() async throws {
        let store = try makeStore()
        let all = EngineFixtures.consecutiveDays(8)
        // 先只有后 5 个周期（4…8）；周期 6、7、8 各有同一条步数行为发现（内容相同、周期不同），周期 8 另有长期发现。
        var late = all
        late.cycles = Array(all.cycles.suffix(5))
        try await ingest(late, into: store)
        let engine = FakeEngineDriver { row, dayIndex in
            let id = row.cycleID.rawValue
            return EngineFixtures.output(
                cycleID: row.cycleID, dayIndex: dayIndex,
                longTermFindings: id == "8" ? [Self.walkingSpeed(change: -0.12, day: dayIndex)] : [],
                behaviorFindings: ["6", "7", "8"].contains(id) ? [Self.steps] : []
            )
        }
        let service = service(store: store, engine: engine)
        _ = try await service.run(upTo: CycleID("8"), forceReplay: false)
        let before = try await findings(in: store)
        #expect(before.count == 4)
        #expect(before.filter { $0.cycleID == "8" }.map(\.event.dayIndex) == [4, 4])

        // 回填补上前 3 个周期：行错位 → 全量重放，上次的最后一行下标 4 起算的新天是周期 5…8（周期 8 现在是第 7 行）。
        try await ingest(all, into: store)
        _ = try await service.run(upTo: CycleID("8"), forceReplay: false)
        #expect(try await store.events(kind: EngineService.replayEventKind).count == 2)
        #expect(try await store.events(kind: EngineService.engineRunEventKind).filter { $0.cycleID == "8" }.count == 2)
        // 周期 6、7、8 的发现下标都平移了 3，内容相同 → 一条都不重记。
        let after = try await findings(in: store)
        #expect(after.count == 4)
        #expect(after.filter { $0.cycleID == "8" }.map(\.event.dayIndex) == [4, 4])
    }

    @Test("EngineFindingSlot：内容与层、键、周期都参与比较；±0 相同；行下标与 cycleStart 不参与")
    func slotEquality() throws {
        let base = EngineFindingEvent(
            dayIndex: 4, layer: .longTerm, longTerm: Self.walkingSpeed(change: -0.12, day: 4), behavior: nil,
            cycleStart: EngineFixtures.date(day: 4)
        )
        let shifted = EngineFindingEvent(
            dayIndex: 9, layer: .longTerm, longTerm: Self.walkingSpeed(change: -0.12, day: 9), behavior: nil, cycleStart: nil
        )
        let slot = try #require(EngineFindingSlot(cycleID: "5", event: base))
        #expect(EngineFindingSlot(cycleID: "5", event: shifted) == slot)
        #expect(EngineFindingSlot(cycleID: "6", event: base) != slot)
        let refined = EngineFindingEvent(
            dayIndex: 4, layer: .longTerm, longTerm: Self.walkingSpeed(change: -0.13, day: 4), behavior: nil, cycleStart: nil
        )
        #expect(EngineFindingSlot(cycleID: "5", event: refined) != slot)
        let behavior = EngineFindingEvent(dayIndex: 4, layer: .behavior, longTerm: nil, behavior: Self.steps, cycleStart: nil)
        #expect(EngineFindingSlot(cycleID: "5", event: behavior) != slot)
        let zero = BehaviorFinding(key: .steps, slopePerWeek: 0.0, probabilityDeclining: 0.97, cumulativeChange: -2_100, weeks: 8)
        let negativeZero = BehaviorFinding(key: .steps, slopePerWeek: -0.0, probabilityDeclining: 0.97, cumulativeChange: -2_100, weeks: 8)
        #expect(
            EngineFindingSlot(cycleID: "5", event: .init(dayIndex: 1, layer: .behavior, longTerm: nil, behavior: zero))
                == EngineFindingSlot(cycleID: "5", event: .init(dayIndex: 1, layer: .behavior, longTerm: nil, behavior: negativeZero))
        )
        // 层与负载对不上的坏事件：不参与去重。
        #expect(EngineFindingSlot(cycleID: "5", event: .init(dayIndex: 1, layer: .behavior, longTerm: nil, behavior: nil)) == nil)
        // 从库里解回来的（JSON 往返）与刚算出的同一个值相等。
        let roundTripped = try JSONDecoder().decode(EngineFindingEvent.self, from: try JSONEncoder().encode(base))
        #expect(EngineFindingSlot(cycleID: "5", event: roundTripped) == slot)
    }
}
