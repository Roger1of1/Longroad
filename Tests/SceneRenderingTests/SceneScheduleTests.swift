import Foundation
import SceneEngine
import SwiftUI
import Testing
@testable import SceneRendering

/// app 屏取参的时刻表（阶段 6 Task 9，裁定 R-P6-6）：快照的全部转换时刻 ∪ 每分钟；没有快照只有每分钟。
/// `@MainActor`：SwiftUI 的 `TimelineSchedule` 在新 SDK 里若带主 actor 隔离，`entries(from:mode:)` 也跟着隔离；放在主 actor 上两种情形都能调。
@Suite("场景屏时刻表 SceneSchedule")
@MainActor
struct SceneScheduleTests {

    private static func snapshot(generatedAt: Date, weather: [WeatherTransition], postures: [PostureInterval], evening: Date?) -> SceneSnapshot {
        SceneSnapshot(
            base: SceneSamples.parameters(slope: .steady, weather: .clear, posture: .standing),
            generatedAt: generatedAt, weatherTimeline: weather, postureTimeline: postures,
            // 晚间条目换一句字幕：画面变了，组件时间线才会留下这一条（相同画面的相邻条目被去掉）。
            eveningEntryAt: evening, ageLineUntil: nil, eveningSubtitle: evening == nil ? nil : "Wind down tonight"
        )
    }

    @Test("给出快照全部转换时刻与其间每分钟：起点、每 60 秒、天气转换、读 / 走交替、20:00 条目都在，升序不重")
    func mergesTransitionsWithMinutes() {
        let start = referenceDate
        let rain = WeatherTransition(at: start.addingTimeInterval(90), weather: .rain)
        // 读段 [2.5 min, 4.5 min)、走动段 [4.5 min, 5 min)：读段起点 150 s、交替 270 s、收尾 300 s（正好撞上第 5 个整分钟）。
        let reading = PostureInterval(start: start.addingTimeInterval(150), end: start.addingTimeInterval(270), posture: .reading, positionDelta: 0)
        let walking = PostureInterval(start: start.addingTimeInterval(270), end: start.addingTimeInterval(300), posture: .walking, positionDelta: 0.01)
        let evening = start.addingTimeInterval(330)
        let schedule = SceneSchedule(snapshot: Self.snapshot(generatedAt: start, weather: [rain], postures: [reading, walking], evening: evening))

        let dates = Array(schedule.entries(from: start, mode: .normal).prefix(12))
        let offsets = dates.map { $0.timeIntervalSince(start) }
        #expect(offsets == [0, 60, 90, 120, 150, 180, 240, 270, 300, 330, 360, 420], "\(offsets)")
        #expect(dates == dates.sorted() && Set(dates).count == dates.count)

        // 转换时刻都来自组件时间线同一组条目（`SceneTimelineBuilder.entries`）。
        let timeline = SceneTimelineBuilder.entries(
            snapshot: Self.snapshot(generatedAt: start, weather: [rain], postures: [reading, walking], evening: evening),
            from: start, until: start.addingTimeInterval(400)
        ).map { $0.date }
        for date in timeline {
            #expect(dates.contains(date), "转换时刻 \(date.timeIntervalSince(start)) s 不在时刻表里")
        }
    }

    @Test("时刻表从任意起点排：起点之前的转换不再出现，之后的照常合并")
    func startsFromGivenDate() {
        let origin = referenceDate
        let rain = WeatherTransition(at: origin.addingTimeInterval(30), weather: .rain)
        let clear = WeatherTransition(at: origin.addingTimeInterval(200), weather: .clear)
        let schedule = SceneSchedule(snapshot: Self.snapshot(generatedAt: origin, weather: [rain, clear], postures: [], evening: nil))
        let start = origin.addingTimeInterval(100)
        let offsets = Array(schedule.entries(from: start, mode: .lowFrequency).prefix(4)).map { $0.timeIntervalSince(start) }
        #expect(offsets == [0, 60, 100, 120], "\(offsets)")
    }

    @Test("无快照只有每分钟")
    func noSnapshotIsEveryMinute() {
        let start = referenceDate.addingTimeInterval(17.5)
        let dates = Array(SceneSchedule(snapshot: nil).entries(from: start, mode: .normal).prefix(5))
        #expect(dates.map { $0.timeIntervalSince(start) } == [0, 60, 120, 180, 240])
        #expect(SceneRenderingConstants.Animation.parameterRefreshInterval == 60)
    }
}
