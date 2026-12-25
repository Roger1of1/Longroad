import FocusSession
import Foundation
import SceneEngine
import Storage
import Testing
@testable import WidgetCore

/// 还没有结算（库里没有场景快照）时开了专注：组件用线稿态参数，姿态取会话此刻的姿态，按钮给「结束」。
@Suite("没有场景快照时的会话姿态")
struct SessionWithoutSceneTests {

    private let now = Fixture.at(hour: 10.1)

    /// 带真实段表的会话行：40/5 读书，或单段运动。
    private func row(_ kind: FocusKind, start: Date) throws -> FocusSessionSnapshot {
        var row = Fixture.focusRow(kind: kind, start: start)
        row.segmentsPayload = try FocusSessionCodec.encodeSegments(
            FocusSessionMachine.plannedSegments(kind: kind, start: start, rhythms: [Rhythm(readingMinutes: 40, walkingMinutes: 5)])
        )
        return row
    }

    private func loader(focusRow: FocusSessionSnapshot?) -> SceneWidgetLoader {
        SceneWidgetLoader(
            gate: { .ready },
            open: { FakeSource(snapshotRow: .success(nil), focusRow: .success(focusRow)) },
            ageLineFlag: { nil },
            now: { [now] in now },
            calendar: Fixture.calendar
        )
    }

    @Test("会话行的段表解得开：读段坐着读书、走动段走、运动跑；会话外站着；段表坏了按种类")
    func focusPostureFollowsSegments() throws {
        let start = Fixture.at(hour: 9.5)
        let reading = try #require(SceneWidgetFocus(try row(.reading, start: start)))
        #expect(reading.posture(at: Fixture.minutes(10, after: start)) == .reading)
        #expect(reading.posture(at: Fixture.minutes(42, after: start)) == .walking)
        #expect(reading.posture(at: Fixture.minutes(50, after: start)) == .reading)
        #expect(reading.posture(at: start.addingTimeInterval(-1)) == .standing)
        #expect(reading.posture(at: reading.timeoutDate) == .standing)

        let exercise = try #require(SceneWidgetFocus(try row(.exercise, start: start)))
        #expect(exercise.posture(at: Fixture.minutes(30, after: start)) == .running)

        let undecodable = try #require(SceneWidgetFocus(Fixture.focusRow(kind: .reading, start: start)))
        #expect(undecodable.posture(at: Fixture.minutes(42, after: start)) == .reading, "没有段表时读书会话按坐着读书")
    }

    @Test("没有快照、有进行中的读书会话：线稿参数 + 会话姿态，按段切换；有「结束」按钮、不能点小人；兜底时刻换回占位")
    func readingSessionWithoutSnapshot() async throws {
        let start = Fixture.at(hour: 9.5)
        let focusRow = try row(.reading, start: start)
        let timeline = await loader(focusRow: focusRow).timeline()

        let first = try #require(timeline.entries.first)
        #expect(first.date == now)
        #expect(first.placeholder == nil)
        #expect(first.parameters.posture == .reading)
        #expect(first.parameters.sketch == SceneWidgetPlaceholder.parameters.sketch)
        #expect(first.parameters.position == 0 && first.parameters.weather == nil)
        #expect(first.focusActive && first.showsFocusButton)
        // Since 25 December 2026 (D-UI-25) the widget says the session where the day's sentence would stand; there was nothing before.
        #expect(!first.allowsAgeLineTap && first.caption(maxSubtitleCharacters: 12, language: .zhHans) == .subtitle("专注中"))

        // 下一条在走动段开始（开始后 40 分钟），再下一条回到读段。
        try #require(timeline.entries.count > 3)
        #expect(timeline.entries[1].date == Fixture.minutes(40, after: start))
        #expect(timeline.entries[1].parameters.posture == .walking)
        #expect(timeline.entries[2].date == Fixture.minutes(45, after: start))
        #expect(timeline.entries[2].parameters.posture == .reading)
        #expect(zip(timeline.entries, timeline.entries.dropFirst()).allSatisfy { $0.date < $1.date })

        let last = try #require(timeline.entries.last)
        #expect(last.date == start.addingTimeInterval(FocusConstants.readingTimeout))
        #expect(last.placeholder == .noScene && !last.focusActive && !last.showsFocusButton)
        #expect(timeline.policy == .never)
    }

    @Test("没有快照、有进行中的运动会话：跑；没有会话照旧是「打开 Longroad」")
    func exerciseAndNoSession() async throws {
        let exercise = await loader(focusRow: try row(.exercise, start: Fixture.at(hour: 9.5))).timeline()
        #expect(exercise.entries.first?.parameters.posture == .running)
        #expect(exercise.entries.first?.focusActive == true)
        #expect(exercise.entries.count == 2, "运动只有一段：现在一条、兜底一条")

        let none = await loader(focusRow: nil).timeline()
        #expect(none.entries.map(\.placeholder) == [.noScene])
    }
}
