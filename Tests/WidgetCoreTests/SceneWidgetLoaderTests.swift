import FocusSession
import Foundation
import SceneEngine
import Storage
import SwiftData
import Testing
@testable import WidgetCore

/// 读库编排：标记比对 → 只读打开 → 读两行 → 解码 → 展开（阶段 3 计划 Task 14 测试清单第一条与变异验证 1）。
@Suite("组件读库", .serialized)
struct SceneWidgetLoaderTests {

    private let now = Fixture.at(hour: 10.1)

    private func loader(
        gate: SceneWidgetStoreGate = .ready,
        opens: Counter = Counter(),
        open: @escaping @Sendable () async throws -> any SceneWidgetSource,
        flag: Date? = nil
    ) -> SceneWidgetLoader {
        SceneWidgetLoader(
            gate: { gate },
            open: {
                opens.increment()
                return try await open()
            },
            ageLineFlag: { flag },
            now: { [now] in now },
            calendar: Fixture.calendar
        )
    }

    @Test("标记不一致时只产生占位条目且不打开容器（「打开 Longroad 完成更新」，不自己再要）")
    func mismatchNeverOpens() async throws {
        let opens = Counter()
        let row = try Fixture.row(Fixture.snapshot())
        let timeline = await loader(gate: .mismatch, opens: opens) { FakeSource(snapshotRow: .success(row)) }.timeline()

        #expect(opens.count == 0, "标记不符时打开容器会让 SwiftData 自行推断迁移（承接清单第 10 条）")
        #expect(timeline.entries.count == 1)
        #expect(timeline.entries[0].placeholder == .needsAppUpdate)
        #expect(timeline.entries[0].parameters == SceneWidgetPlaceholder.parameters)
        #expect(timeline.entries[0].caption(maxSubtitleCharacters: 12, language: .zhHans) == .placeholder("打开 Longroad 完成更新"))
        #expect(!timeline.entries[0].showsFocusButton)
        #expect(timeline.policy == .never)
    }

    @Test("标记缺失（从没打开过 app）同样不打开容器，给「打开 Longroad」")
    func missingMarkerNeverOpens() async {
        let opens = Counter()
        let timeline = await loader(gate: .missing, opens: opens) { FakeSource() }.timeline()
        #expect(opens.count == 0)
        #expect(timeline.entries.map(\.placeholder) == [.noScene])
        #expect(timeline.policy == .never)
    }

    @Test("A marker that cannot be read yet (before the first unlock after a restart) is the store not readable yet: no open, asked again in 30 minutes, not a version mismatch")
    func unreadableMarkerRetries() async throws {
        let opens = Counter()
        let row = try Fixture.row(Fixture.snapshot())
        let timeline = await loader(gate: .unreadable, opens: opens) { FakeSource(snapshotRow: .success(row)) }.timeline()
        #expect(opens.count == 0)
        #expect(timeline.entries.map(\.placeholder) == [.unavailable])
        #expect(timeline.policy == .after(now.addingTimeInterval(WidgetCoreConstants.unavailableRetryInterval)))
    }

    @Test("打开时仍抛 needsMigrationByApp → 按版本不符；其它错误 → 暂时打不开，30 分钟后再要")
    func openFailures() async {
        let migration = await loader { throw VitalsSchemaError.needsMigrationByApp }.timeline()
        #expect(migration.entries.map(\.placeholder) == [.needsAppUpdate])
        #expect(migration.policy == .never)

        let other = await loader { throw TestError() }.timeline()
        #expect(other.entries.map(\.placeholder) == [.unavailable])
        #expect(other.policy == .after(now.addingTimeInterval(WidgetCoreConstants.unavailableRetryInterval)))
    }

    @Test("快照读失败 → 暂时打不开；没有快照 → 「打开 Longroad」")
    func snapshotReadOutcomes() async {
        let failing = await loader { FakeSource(snapshotRow: .failure(TestError())) }.timeline()
        #expect(failing.entries.map(\.placeholder) == [.unavailable])

        let empty = await loader { FakeSource(snapshotRow: .success(nil)) }.timeline()
        #expect(empty.entries.map(\.placeholder) == [.noScene])
        #expect(empty.policy == .never)
    }

    @Test("载荷解不开（app 已更新、还没打开过）→ 「完成更新」；只经 SceneSnapshotCodec 解")
    func undecodablePayload() async {
        let row = SceneSnapshotSnapshot(cycleID: "c", generatedAt: now, reason: "settlement", payload: Data("{}".utf8))
        let timeline = await loader { FakeSource(snapshotRow: .success(row)) }.timeline()
        #expect(timeline.entries.map(\.placeholder) == [.needsAppUpdate])
    }

    @Test("正常路径：结果与直接展开相同；会话行进条目；年龄行标志进条目")
    func happyPath() async throws {
        let snapshot = Fixture.snapshot(weather: [WeatherTransition(at: Fixture.at(hour: 12), weather: .cloudy)])
        let row = try Fixture.row(snapshot)
        let focusRow = Fixture.focusRow(start: Fixture.at(hour: 9.5))
        let flag = now.addingTimeInterval(3)

        let timeline = await loader(open: { FakeSource(snapshotRow: .success(row), focusRow: .success(focusRow)) }, flag: flag).timeline()

        let expected = SceneWidgetPlanner.timeline(
            snapshot: snapshot, focus: SceneWidgetFocus(focusRow), ageLineFlagUntil: flag, now: now, calendar: Fixture.calendar
        )
        #expect(timeline == expected)
        #expect(timeline.entries.first?.focusActive == true)
        #expect(timeline.entries.first?.showsAgeLine == true)
    }

    @Test("会话行读失败不影响画面：按没有会话画按钮")
    func focusReadFailureStillDrawsScene() async throws {
        let row = try Fixture.row(Fixture.snapshot())
        let timeline = await loader { FakeSource(snapshotRow: .success(row), focusRow: .failure(TestError())) }.timeline()
        #expect(timeline.entries.first?.placeholder == nil)
        #expect(timeline.entries.allSatisfy { !$0.focusActive })
    }

    // MARK: - 真实的只读路径

    @Test("标记三分法：一致 → ready；缺失 → missing；旧版本 → mismatch")
    func gateFromMarker() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(SceneWidgetStoreGate.evaluate(storeDirectory: directory) == .missing)

        try VitalsStoreLocation.writeSchemaMarker(inStoreDirectory: directory, version: Schema.Version(2, 0, 0))
        #expect(SceneWidgetStoreGate.evaluate(storeDirectory: directory) == .mismatch)

        try VitalsStoreLocation.writeSchemaMarker(inStoreDirectory: directory, version: VitalsSchema.schema.version)
        #expect(SceneWidgetStoreGate.evaluate(storeDirectory: directory) == .ready)

        // A marker that is malformed is a mismatch; one that is there and cannot be read (here a folder in its place, as a
        // protected file before the first unlock cannot be opened) is unreadable (23 November 2026).
        let marker: URL = directory.appendingPathComponent(VitalsStoreLocation.schemaMarkerFileName)
        try Data("not a version".utf8).write(to: marker)
        #expect(SceneWidgetStoreGate.evaluate(storeDirectory: directory) == .mismatch)
        try FileManager.default.removeItem(at: marker)
        try FileManager.default.createDirectory(at: marker, withIntermediateDirectories: false)
        #expect(SceneWidgetStoreGate.evaluate(storeDirectory: directory) == .unreadable)
    }

    @Test("端到端：主 app 写（VitalsStore + SceneSnapshotCodec）→ 组件只读读（ReadOnlyVitalsStore）→ 条目与直接展开逐条相同")
    func endToEndThroughRealStores() async throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(VitalsStoreLocation.storeFileName)

        let snapshot = Fixture.snapshot(
            base: Fixture.base(posture: .reading),
            postures: Fixture.readingPostures(from: Fixture.at(hour: 10))
        )
        let focusRow = Fixture.focusRow(start: Fixture.at(hour: 10))
        do {
            let writer = VitalsStore(modelContainer: try VitalsSchema.container(at: storeURL))
            try await writer.saveSceneSnapshot(try Fixture.row(snapshot))
            try await writer.upsertFocusSession(focusRow)
        }

        let loader = SceneWidgetLoader(
            gate: { SceneWidgetStoreGate.evaluate(storeDirectory: directory) },
            open: { ReadOnlyVitalsStore(container: try VitalsSchema.readOnlyContainer(at: storeURL)) },
            ageLineFlag: { nil },
            now: { [now] in now },
            calendar: Fixture.calendar
        )
        let timeline = await loader.timeline()

        let expected = SceneWidgetPlanner.timeline(
            snapshot: snapshot, focus: SceneWidgetFocus(focusRow), ageLineFlagUntil: nil, now: now, calendar: Fixture.calendar
        )
        #expect(timeline == expected)
        #expect(timeline.entries.first?.parameters.posture == .reading)
        #expect(timeline.entries.first?.focusActive == true)
    }

    private func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WidgetCoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
