import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import WidgetCore

/// 阶段 4b Task 16（计划附录 B 第 2 条）：`SceneWidgetPlanner` 逐字段重建快照的两处（年龄行、隐藏年龄行）都带上 `eveningSubtitle`——
/// 丢了不报错，组件 20:00 起就沿用早间的字幕（或空行），B / C 的晚间动作整晚不出现。
@Suite("组件：年龄行两处快照复制保留 20:00 晚间字幕")
struct EveningSubtitleCopyTests {

    private static let bedtime = "今晚 23:00 前躺下"

    @Test("widget：SceneWidgetPlanner 的年龄行复制与隐藏年龄行复制都保留 eveningSubtitle")
    func ageLineCopiesKeepEveningSubtitle() {
        let snapshot = Fixture.snapshot(
            base: Fixture.base(subtitle: "今天走 25 分钟，够了"), eveningEntryAt: Fixture.at(hour: 20), eveningSubtitle: Self.bedtime
        )
        let now = Fixture.at(hour: 10.1)

        // 年龄行标志在（`withAgeLine` 那一处复制）。
        let withFlag = SceneWidgetPlanner.timeline(
            snapshot: snapshot, focus: nil, ageLineFlagUntil: now.addingTimeInterval(3), now: now, calendar: Fixture.calendar
        )
        // 设置里隐藏了年龄行（`withoutAgeLine` 那一处复制）。
        let hidden = SceneWidgetPlanner.timeline(
            snapshot: snapshot, focus: nil, ageLineFlagUntil: nil, hidesAgeLine: true, now: now, calendar: Fixture.calendar
        )
        for timeline in [withFlag, hidden] {
            let evening = timeline.entries.first { $0.date == Fixture.at(hour: 20) }
            #expect(evening?.parameters.subtitle == Self.bedtime)
            #expect(timeline.entries.first?.parameters.subtitle == "今天走 25 分钟，够了")
        }
    }

    /// SceneEngine 3.15.0 (D-UI-25): the widget's own line is worded from the advice, so a copy that loses it falls back to the
    /// sentence and the state is gone from the line.
    @Test("Both copies keep what the sentence asks for, by day and from 20:00")
    func ageLineCopiesKeepTheAdvice() {
        let snapshot = Fixture.snapshot(
            base: Fixture.base(subtitle: "Walk 25 min today", advice: .walk(minutes: 25)), eveningEntryAt: Fixture.at(hour: 20),
            eveningSubtitle: "In bed by 11 PM", eveningAdvice: .bedtime(minuteOfDay: 1_380)
        )
        let now = Fixture.at(hour: 10.1)
        for hides in [false, true] {
            let timeline = SceneWidgetPlanner.timeline(
                snapshot: snapshot, focus: nil, ageLineFlagUntil: hides ? nil : now.addingTimeInterval(3), hidesAgeLine: hides, now: now,
                calendar: Fixture.calendar
            )
            #expect(timeline.entries.first?.parameters.advice == .walk(minutes: 25), "hides the age line: \(hides)")
            let evening = timeline.entries.first { $0.date == Fixture.at(hour: 20) }
            #expect(evening?.parameters.advice == .bedtime(minuteOfDay: 1_380), "hides the age line: \(hides)")
        }
    }
}
