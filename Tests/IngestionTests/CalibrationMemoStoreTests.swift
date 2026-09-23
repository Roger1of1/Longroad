import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 审查第三步 S1 第 2 条：校准备忘落库（`"_calibrationMemo"` 行）、跨运行命中、条目上限、`invalidateDerivedState` 删不到。
@Suite("校准备忘落库", .serialized)
struct CalibrationMemoStoreTests {

    private static let budget = 200

    /// `CalibrationMemoStore` 负载的形状（测试按公开的 JSON 契约读写，改其中的阈值来证明「命中」）。
    private struct Payload: Codable {
        struct Memo: Codable {
            let configuration: CalibrationMemo.Configuration?
            let results: [ARCalibrationResult]
        }
        let memo: Memo
        let insertionOrder: [UInt64]
    }

    private static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    /// 真实引擎（小预算）跑 80 天随机历史：打分夜到 56 夜时第一次校准，之后可能再校准。
    private func seededStore(days count: Int = 80) async throws -> (VitalsStore, [SyntheticDay]) {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let days = SyntheticHistory.days(count, seed: 4_242)
        let fetchedAt = Date(timeIntervalSince1970: 1_890_000_000)
        for (index, day) in days.enumerated() {
            let end = index + 1 < days.count ? days[index + 1].onset : day.onset.addingTimeInterval(86_400)
            _ = try await store.ingest(cycle: day.closedCycle(end: end), fetchedAt: fetchedAt)
            _ = try await store.ingest(appleDaily: day.appleDaily(end: end, fetchedAt: fetchedAt), fetchedAt: fetchedAt)
            _ = try await store.ingest(sleep: day.sleep(), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: day.recovery(), fetchedAt: fetchedAt)
        }
        return (store, days)
    }

    private func service(_ store: VitalsStore) -> EngineService {
        EngineService(
            store: store, profile: UserProfile(sex: .male, ageYears: 40, isRegularlyTrained: false, menstrualCycleLengthDays: nil),
            seed: 11, now: { Date(timeIntervalSince1970: 1_900_000_000) },
            engine: EngineRunnerDriver(calibrationSimulations: Self.budget)
        )
    }

    @Test("首跑记下校准条目；把库里的条目阈值都挪一个 ulp 后再全量重放：快照里的阈值就是挪过的（读了备忘），备忘行一字未变（没有一次未命中）；换回原条目再重放与首跑逐字节相同")
    func secondReplayHitsEveryCalibration() async throws {
        let (store, days) = try await seededStore()
        let target = try #require(days.last?.cycleID)
        let service = service(store)
        _ = try await service.run(upTo: target, forceReplay: false)

        let stored = try #require(try await store.loadState(featureKey: CalibrationMemoStore.featureKey))
        #expect(stored.engineVersion == ModelEngine.version)
        let payload = try JSONDecoder().decode(Payload.self, from: stored.data)
        #expect(!payload.memo.results.isEmpty, "80 天里至少校准一次")
        #expect(payload.insertionOrder.count == payload.memo.results.count)
        let firstSnapshot = try #require(try await store.loadEngineSnapshot()).data
        let decodedFirst = try JSONDecoder().decode(EngineSnapshot.self, from: firstSnapshot)
        let genuine = try #require(decodedFirst.calibration)

        // 每条阈值挪到下一个可表示的数：命中就原样取回挪过的值、不再记；未命中会重算出原值并覆盖回去。
        let doctored = Payload(
            memo: Payload.Memo(
                configuration: payload.memo.configuration,
                results: payload.memo.results.map {
                    ARCalibrationResult(phi: $0.phi, threshold: $0.threshold.nextUp, achievedARL0: $0.achievedARL0, simulations: $0.simulations)
                }
            ),
            insertionOrder: payload.insertionOrder
        )
        let doctoredBytes = try Self.encode(doctored)
        try await store.saveState(
            featureKey: CalibrationMemoStore.featureKey, payload: doctoredBytes, engineVersion: ModelEngine.version, at: .distantPast
        )
        _ = try await service.run(upTo: target, forceReplay: true)
        let afterDoctored = try JSONDecoder().decode(EngineSnapshot.self, from: try #require(try await store.loadEngineSnapshot()).data)
        #expect(afterDoctored.calibration?.threshold == genuine.threshold.nextUp)
        #expect(try await store.loadState(featureKey: CalibrationMemoStore.featureKey)?.data == doctoredBytes)

        // 换回真条目：全量重放与首跑逐字节相同，也与不带备忘的真全量重放相同。
        try await store.saveState(
            featureKey: CalibrationMemoStore.featureKey, payload: stored.data, engineVersion: ModelEngine.version, at: .distantPast
        )
        _ = try await service.run(upTo: target, forceReplay: true)
        #expect(try await store.loadEngineSnapshot()?.data == firstSnapshot)
        #expect(try await store.loadState(featureKey: CalibrationMemoStore.featureKey)?.data == stored.data)
    }

    @Test("备忘行 updatedAt = distantPast：按周期作废删掉快照与检查点，备忘行留下")
    func invalidationKeepsMemoRow() async throws {
        let (store, days) = try await seededStore(days: 70)
        _ = try await service(store).run(upTo: try #require(days.last?.cycleID), forceReplay: false)
        #expect(try await store.loadState(featureKey: CalibrationMemoStore.featureKey) != nil)
        _ = try await store.invalidateDerivedState(fromCycleStart: try #require(days.first?.onset))
        #expect(try await store.loadEngineSnapshot() == nil)
        #expect(try await store.loadStates(featureKeyPrefix: EngineCheckpointPolicy.featureKeyPrefix).isEmpty)
        #expect(try await store.loadState(featureKey: CalibrationMemoStore.featureKey) != nil)
    }

    // MARK: - 上限与插入顺序（纯值）

    /// 用公开的带备忘校准往备忘里真实地加条目（极小预算，毫秒级）。
    private func record(_ phis: [Double], seed: UInt64 = 1, into memo: inout CalibrationMemo) {
        for phi in phis {
            _ = ARCalibrator.calibrate(phi: phi, targetARL0: 120, k: 0.5, simulations: 2, maxLength: 10, seed: seed, memo: &memo)
        }
    }

    private func keys(of store: CalibrationMemoStore) throws -> (order: [UInt64], entries: Set<UInt64>) {
        let payload = try JSONDecoder().decode(Payload.self, from: try store.payload())
        return (payload.insertionOrder, Set(payload.memo.results.map(\.phi.bitPattern)))
    }

    @Test("上限 256：一次运行里新增的按比特升序排进顺序表尾，超出淘汰最旧的；下一次运行的新条目排在后面，再超出先淘汰上一轮最旧的")
    func capacityEvictsOldestInsertions() throws {
        var store = CalibrationMemoStore(payload: nil)
        let before = store.memo.configuration
        let firstRun = (0..<260).map { -0.5 + Double($0) * 0.003 }
        record(firstRun, into: &store.memo)
        store.absorbRun(previousConfiguration: before)
        let first = try keys(of: store)
        #expect(first.order.count == CalibrationMemoStore.capacity)
        #expect(first.entries == Set(first.order))
        let sortedFirst = firstRun.map(\.bitPattern).sorted()
        #expect(first.order == Array(sortedFirst.suffix(CalibrationMemoStore.capacity)))

        let configuration = store.memo.configuration
        let secondRun = [0.33, 0.34, 0.35]
        record(secondRun, into: &store.memo)
        store.absorbRun(previousConfiguration: configuration)
        let second = try keys(of: store)
        #expect(second.order.count == CalibrationMemoStore.capacity)
        #expect(Array(second.order.suffix(3)) == secondRun.map(\.bitPattern).sorted())
        #expect(Array(second.order.prefix(CalibrationMemoStore.capacity - 3)) == Array(first.order.dropFirst(3)))
        #expect(second.entries == Set(second.order))

        // 存回、读出：顺序表与条目原样（超限的旧负载读出时也按上限裁）。
        let reloaded = CalibrationMemoStore(payload: try store.payload())
        #expect(reloaded == store)
    }

    @Test("配置变了（换种子 / 升版本）：旧条目随 CalibrationMemo 整体作废，顺序表只剩新条目")
    func configurationChangeResetsOrder() throws {
        var store = CalibrationMemoStore(payload: nil)
        record([0.1, 0.2], into: &store.memo)
        store.absorbRun(previousConfiguration: nil)
        let configuration = store.memo.configuration
        record([0.3], seed: 2, into: &store.memo)
        store.absorbRun(previousConfiguration: configuration)
        let result = try keys(of: store)
        #expect(result.order == [Double(0.3).bitPattern])
        #expect(result.entries == [Double(0.3).bitPattern])
    }

    @Test("旧负载的顺序表缺条目或有重复：读出时对齐（缺的按比特升序补到表尾、重复与多余的删掉）")
    func loadReconcilesOrder() throws {
        var seeded = CalibrationMemoStore(payload: nil)
        record([0.1, 0.2, 0.3], into: &seeded.memo)
        seeded.absorbRun(previousConfiguration: nil)
        let payload = try JSONDecoder().decode(Payload.self, from: try seeded.payload())
        let messy = Payload(memo: payload.memo, insertionOrder: [Double(0.3).bitPattern, Double(0.3).bitPattern, Double(0.9).bitPattern])
        let reloaded = CalibrationMemoStore(payload: try Self.encode(messy))
        let result = try keys(of: reloaded)
        #expect(result.order == [Double(0.3).bitPattern] + [Double(0.1).bitPattern, Double(0.2).bitPattern].sorted())
        #expect(CalibrationMemoStore(payload: Data("not json".utf8)).memo.count == 0)
    }
}
