import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 阶段 7 Task 15（裁定 R-P7-25；`EngineService` 类型注释「时钟拨动与身体不适」）：身体不适标签改到已处理过的夜时，从最早受影响行之前的
/// 检查点续跑，结果 = 对同一库内容的全量重放；只影响新行的标签照常增量。历史与清晨的触发同 `AnchorResumeTests`（男性档案、生产的月经外壳），
/// 服务按 T15₀（`LabelSettings.withoutAltitude`）打标签。
@Suite("身体不适标签变化从检查点续跑 = 全量重放（阶段 7 Task 15）", .serialized)
struct UserStateTagResumeTests {

    private static let budget = 200
    private let seed: UInt64 = 20_261_002
    private let profile = UserProfile(sex: .male, ageYears: 38, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    /// 第 d 天那一夜的当地日零点（`SyntheticHistory` 的时区偏移在第 45–51 天之外为 0）。
    private static func night(_ day: Int) -> Date {
        Date(timeIntervalSince1970: SyntheticHistory.epoch + Double(day) * 86_400)
    }

    private struct World {
        let store: VitalsStore
        let engine: RecordingCycleEngine
        let clock: SteppingClock
        let service: EngineService
        let days: [SyntheticDay]
        var stamp: TimeInterval = 1_000
    }

    /// 落前 `historyCount` 天并首跑。
    private func makeWorld(historyCount: Int = 110, totalDays: Int = 130) async throws -> World {
        let days = SyntheticHistory.days(totalDays, seed: seed)
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let engine = RecordingCycleEngine(calibrationSimulations: Self.budget, menstrual: .production)
        let clock = SteppingClock(Date(timeIntervalSince1970: 1_900_000_000))
        let service = EngineService(
            store: store, profile: profile, seed: seed, now: { clock.now }, engine: engine, labels: .withoutAltitude
        )
        let fetchedAt = Date(timeIntervalSince1970: 1_890_000_000)
        for index in 0..<historyCount {
            let day = days[index]
            if index < historyCount - 1 {
                let end = days[index + 1].onset
                _ = try await store.ingest(cycle: day.closedCycle(end: end), fetchedAt: fetchedAt)
                _ = try await store.ingest(appleDaily: day.appleDaily(end: end, fetchedAt: fetchedAt), fetchedAt: fetchedAt)
            } else {
                _ = try await store.ingest(cycle: day.openCycle(), fetchedAt: fetchedAt)
            }
            _ = try await store.ingest(sleep: day.sleep(), fetchedAt: fetchedAt)
            _ = try await store.ingest(recovery: day.recovery(), fetchedAt: fetchedAt)
        }
        _ = try await service.run(upTo: days[historyCount - 1].cycleID, forceReplay: false)
        return World(store: store, engine: engine, clock: clock, service: service, days: days)
    }

    /// 一个清晨（同 `AnchorResumeTests.morning`）：昨天的目标闭合、Apple 日聚合落库、今天的周期落库，`forceReplay` + `earliestChange`。
    @discardableResult
    private func morning(_ world: inout World, index: Int) async throws -> EngineReplayEvent? {
        world.clock.advance(by: 86_400)
        let today = world.days[index]
        let yesterday = world.days[index - 1]
        world.stamp += 1
        _ = try await world.store.ingest(
            cycle: yesterday.closedCycle(end: today.onset, updatedAt: world.stamp), fetchedAt: world.clock.now
        )
        _ = try await world.store.ingest(
            appleDaily: yesterday.appleDaily(end: today.onset, fetchedAt: world.clock.now), fetchedAt: world.clock.now
        )
        _ = try await world.store.ingest(cycle: today.openCycle(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(sleep: today.sleep(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(recovery: today.recovery(), fetchedAt: world.clock.now)
        _ = try await world.service.run(upTo: today.cycleID, forceReplay: true, earliestChange: yesterday.onset)
        return try await summary(world)
    }

    private func summary(_ world: World) async throws -> EngineReplayEvent? {
        try await world.store.events(kind: EngineService.replayEventKind)
            .filter { $0.recordedAt == world.clock.now }
            .map { try JSONDecoder().decode(EngineReplayEvent.self, from: $0.detail) }
            .last
    }

    /// 落一条 `userStateTag` 事件（记录时刻 = 时钟此刻加 `offset` 秒，同一时刻的几条按先后排开）。
    private func change(
        _ world: World, _ action: UserStateTagChange.Action, id: String, first: Int, last: Int?, offset: TimeInterval = 0
    ) async throws {
        let tag = UserStateTag(
            id: id, kind: .feelingUnwell, firstDay: Self.night(first), lastDay: last.map(Self.night), createdAt: world.clock.now,
            source: .userTag
        )
        try await world.store.appendEvent(
            cycleID: "", kind: UserStateTagChange.eventKind,
            detail: try CanonicalJSON.encode(UserStateTagChange(action: action, tag: tag)), at: world.clock.now.addingTimeInterval(offset)
        )
    }

    /// 服务存下的快照 ≡ 对同一份行的全量重放（逐字节）。
    private func expectMatchesFullReplay(_ world: World) async throws {
        let reference = EngineRunner.replay(
            rows: world.engine.lastRows, profile: profile, seed: seed, calibrationSimulations: Self.budget
        )
        let saved = try #require(try await world.store.loadEngineSnapshot())
        #expect(saved.data == (try Self.encoder.encode(reference.snapshot)), "快照与全量重放逐字节不同")
    }

    /// 这份行里夜锚点是第 `day` 天的那一行。
    private func row(ofDay day: Int, in world: World) -> Int? {
        world.engine.lastRows.firstIndex { CycleModel.nightDate(of: $0) == Self.night(day) }
    }

    /// 这一步（时钟此刻）落的 engineRun。
    private func runsNow(_ world: World) async throws -> [DailyEngineOutput] {
        try await world.store.events(kind: EngineService.engineRunEventKind)
            .filter { $0.recordedAt == world.clock.now }
            .map { try JSONDecoder().decode(DailyEngineOutput.self, from: $0.detail) }
    }

    @Test("晚 3 天补标两夜身体不适 → 从受影响行之前的检查点续跑，结果 = 全量重放；理由 userStateTagsChanged、补标的夜带 FEELING_UNWELL；之后照常")
    func lateTagResumesFromCheckpoint() async throws {
        var world = try await makeWorld()
        for index in 110...117 {
            try await morning(&world, index: index)
        }
        try await change(world, .upsert, id: "state.1", first: 115, last: 116)
        let target = try #require(world.days.firstIndex { $0.day == 118 })
        let event = try #require(try await morning(&world, index: target))
        #expect(event.reason == .userStateTagsChanged)
        let affected = try #require(row(ofDay: 115, in: world))
        #expect(try #require(event.resumedFromCheckpoint) <= affected - 1)
        try await expectMatchesFullReplay(world)
        let runs = try await runsNow(world)
        let tagged = runs.filter { $0.labels.contains(.feelingUnwell) }.map(\.dayIndex).sorted()
        #expect(tagged == [affected, affected + 1])
        #expect(world.engine.lastRows.filter { $0.labels.contains(.feelingUnwell) }.count == 2)
        // 标签不再变：下一天是普通的续跑（理由 forced）。
        try await morning(&world, index: target + 1)
        #expect(try await summary(world)?.reason == .forced)
        try await expectMatchesFullReplay(world)
    }

    @Test("删掉补过的标签 → 再续跑一次，标签从行上消失，结果 = 全量重放")
    func removedTagResumes() async throws {
        var world = try await makeWorld()
        for index in 110...113 {
            try await morning(&world, index: index)
        }
        try await change(world, .upsert, id: "state.1", first: 111, last: 111)
        try await morning(&world, index: 114)
        #expect(world.engine.lastRows.contains { $0.labels.contains(.feelingUnwell) })
        try await change(world, .remove, id: "state.1", first: 111, last: 111)
        let event = try #require(try await morning(&world, index: 115))
        #expect(event.reason == .userStateTagsChanged)
        #expect(!world.engine.lastRows.contains { $0.labels.contains(.feelingUnwell) })
        try await expectMatchesFullReplay(world)
    }

    @Test("标签不变 → 非强制的一天只增量推进、不落 engineReplay；只覆盖还没处理的目标这一夜的新标签同样只增量推进")
    func unchangedOrTargetOnlyTagAdvances() async throws {
        let world = try await makeWorld()
        // 进行中的标签从这次的目标那一夜开始：已处理过的夜都不受影响（按目标自己的日子——合成历史约 2% 的天缺失，下标 110 不一定是第 110 天）。
        let today = world.days[110]
        try await change(world, .upsert, id: "state.2", first: today.day, last: nil)
        world.clock.advance(by: 86_400)
        _ = try await world.store.ingest(cycle: today.openCycle(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(sleep: today.sleep(), fetchedAt: world.clock.now)
        _ = try await world.store.ingest(recovery: today.recovery(), fetchedAt: world.clock.now)
        _ = try await world.service.run(upTo: today.cycleID, forceReplay: false)
        #expect(try await summary(world) == nil)
        #expect(world.engine.lastRows.last?.labels.contains(.feelingUnwell) == true)
        try await expectMatchesFullReplay(world)
    }

    @Test("事件折叠：upsert 按 id 换成最新、remove 删掉、结束日早于开始按开始；结果按 (开始日, id) 升序")
    func ledgerFolds() {
        let created = Date(timeIntervalSince1970: 1_900_000_000)
        func tag(_ id: String, _ first: Int, _ last: Int?) -> UserStateTag {
            UserStateTag(
                id: id, kind: .feelingUnwell, firstDay: Self.night(first), lastDay: last.map(Self.night), createdAt: created,
                source: .userTag
            )
        }
        let changes: [UserStateTagChange] = [
            UserStateTagChange(action: .upsert, tag: tag("b", 5, nil)),
            UserStateTagChange(action: .upsert, tag: tag("a", 9, nil)),
            UserStateTagChange(action: .upsert, tag: tag("c", 1, 2)),
            UserStateTagChange(action: .upsert, tag: tag("b", 5, nil).ending(on: Self.night(7))),
            UserStateTagChange(action: .remove, tag: tag("c", 1, 2)),
        ]
        let folded = UserStateTagLedger.tags(from: changes)
        #expect(folded.map(\.id) == ["b", "a"])
        #expect(folded.first?.lastDay == Self.night(7))
        #expect(tag("d", 5, nil).ending(on: Self.night(3)).lastDay == Self.night(5))
    }

    @Test("导入的 journal「生病」答「是」→ 一条 importedJournal 标签，覆盖那个周期的夜与下一夜；答「否」或别的问题不给")
    func importedJournalTags() {
        let days = SyntheticHistory.days(6, seed: seed)
        let cycles = days.indices.map { index in
            index + 1 < days.count ? days[index].closedCycle(end: days[index + 1].onset) : days[index].openCycle()
        }
        func journal(_ question: String, _ index: Int, yes: Bool) -> ExportEnvelope.JournalTag {
            ExportEnvelope.JournalTag(
                cycleStart: days[index].onset, cycleEnd: days[index].onset.addingTimeInterval(86_400), question: question,
                answeredYes: yes, notes: ""
            )
        }
        let tags = UserStateTagSources.importedJournal(
            tags: [journal("Feeling sick or ill?", 2, yes: true), journal("Feeling sick or ill?", 3, yes: false),
                   journal("Had any alcoholic drinks?", 4, yes: true)],
            cycles: cycles
        )
        #expect(tags.count == 1)
        let tag = tags[0]
        #expect(tag.source == .importedJournal && tag.kind == .feelingUnwell && tag.id == "journal.\(days[2].cycleID.rawValue)")
        #expect(tag.firstDay == Self.night(days[2].day) && tag.lastDay == Self.night(days[2].day + 1))
    }
}
