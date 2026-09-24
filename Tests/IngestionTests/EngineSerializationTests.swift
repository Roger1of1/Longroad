import Foundation
import ModelEngine
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 引擎运行串行化：回填接进来之后引擎有了第二个调用方（回填完成时的全量重放），它可能与另一个触发的结算撞在一起。
/// `EngineService.run` 在 actor 内有多处挂起点（读库、落事件、存快照），两次运行交错会让后一次读到前一次存之前的快照、
/// 晚存的旧快照覆盖新的——所以运行按到达顺序排队，一次跑完再跑下一次。
@Suite("引擎服务：运行串行化", .serialized)
struct EngineSerializationTests {

    private let profile = UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    @Test("并发的两次运行按到达顺序串行：第二次看到第一次存下的快照而推进，全程只有一次全量重放")
    func concurrentRunsAreSerialized() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let set = EngineFixtures.consecutiveDays(40)
        let fetchedAt = EngineFixtures.date(day: 400)
        for cycle in set.cycles { _ = try await store.ingest(cycle: cycle, fetchedAt: fetchedAt) }
        for sleep in set.sleeps { _ = try await store.ingest(sleep: sleep, fetchedAt: fetchedAt) }
        for recovery in set.recoveries.values.sorted(by: { $0.cycleID.rawValue < $1.cycleID.rawValue }) {
            _ = try await store.ingest(recovery: recovery, fetchedAt: fetchedAt)
        }
        let service = EngineService(store: store, profile: profile, seed: 11, now: { EngineFixtures.date(day: 41) })

        async let first = service.run(upTo: CycleID("39"), forceReplay: false)
        // 让第一次先到（它要全量重放 39 行、读写库，远长于这 1 毫秒）；第二次到达时第一次还在飞。
        try await Task.sleep(for: .milliseconds(1))
        async let second = service.run(upTo: CycleID("40"), forceReplay: false)
        let outputs = try await (first, second)
        #expect(outputs.0?.cycleID == CycleID("39"))
        #expect(outputs.1?.cycleID == CycleID("40"))

        let replays = try await store.events(kind: EngineService.replayEventKind)
        #expect(replays.count == 1, "第二次在第一次存下快照之后才开始：推进一天，不再 noSnapshot 重放")
        let runs = try await store.events(kind: EngineService.engineRunEventKind)
        #expect(runs.count == 40, "第 0–38 天各一条（重放）+ 第 39 天一条（推进）")
    }
}
