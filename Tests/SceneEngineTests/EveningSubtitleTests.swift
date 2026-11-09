import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// SceneEngine 3.3.0（阶段 4b Task 16）：快照的 `eveningSubtitle`——20:00 晚间条目起的字幕行（规格 8.3「晚间动作由组件 timeline 在
/// 20:00 再渲染一次」、10.6）。nil = 沿用基准（旧快照同形），"" = 清空，其余 = 替换。
@Suite("场景快照：20:00 晚间字幕（SceneEngine 3.3.0）")
struct EveningSubtitleTests {

    private static func at(_ hour: Double) -> Date { GoldenDay.at(day: 0, hour: hour) }

    private static func base(subtitle: String) -> SceneParameters {
        SceneParameters(
            slopeTier: .gentle, position: 0.5, projectedPosition: 0.7, weather: .clear,
            body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing,
            keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: subtitle, ageLine: "比实际 −3 岁 (35–39)",
            sceneVersion: SceneEngine.version
        )
    }

    private static func snapshot(base: SceneParameters, eveningSubtitle: String?) -> SceneSnapshot {
        SceneSnapshot(
            base: base, generatedAt: at(7.5),
            weatherTimeline: [WeatherTransition(at: at(7), weather: .clear), WeatherTransition(at: at(21), weather: .cloudy)],
            postureTimeline: [], eveningEntryAt: at(20), ageLineUntil: nil, eveningSubtitle: eveningSubtitle
        )
    }

    @Test("SceneEngine 3.3.0：≥ 20:00 条目用 eveningSubtitle，\"\" 清空；旧快照 JSON 无键解出 nil、时间线展开与 3.2.0 逐位相同")
    func eveningEntriesUseEveningSubtitle() throws {
        // Numeric: "3.10.0" is not older than "3.3.0".
        #expect(SceneEngine.version.compare("3.3.0", options: .numeric) != .orderedAscending, "3.4.0 / 3.5.0 不动晚间字幕")
        let morning = "今天走 25 分钟，够了"
        let bedtime = "今晚 23:00 前躺下"

        // B / C：早窗的动作行到 20:00 换成晚间行；20:00 之后的天气转换条目也用晚间行。
        let replaced = SceneTimelineBuilder.entries(
            snapshot: Self.snapshot(base: Self.base(subtitle: morning), eveningSubtitle: bedtime), from: Self.at(10), until: Self.at(23)
        )
        #expect(replaced.map(\.date) == [Self.at(10), Self.at(20), Self.at(21)])
        #expect(replaced.map(\.parameters.subtitle) == [morning, bedtime, bedtime])

        // A / D / E："" → 20:00 清空（晚间条目因此不被去重）。
        let cleared = SceneTimelineBuilder.entries(
            snapshot: Self.snapshot(base: Self.base(subtitle: morning), eveningSubtitle: ""), from: Self.at(10), until: Self.at(23)
        )
        #expect(cleared.map(\.parameters.subtitle) == [morning, "", ""])
        #expect(SceneTimelineBuilder.parameters(at: Self.at(19.99), snapshot: Self.snapshot(base: Self.base(subtitle: morning), eveningSubtitle: "")).subtitle == morning)
        #expect(SceneTimelineBuilder.parameters(at: Self.at(20), snapshot: Self.snapshot(base: Self.base(subtitle: morning), eveningSubtitle: "")).subtitle == "", "恰在 20:00 起（含）")

        // 旧快照：没有这个键 → nil；nil 的快照编码也不写键（新旧同形）；展开时字幕全程是基准的，晚间条目与前一条相同被去重（3.2.0 的行为）。
        let legacy = Self.snapshot(base: Self.base(subtitle: ""), eveningSubtitle: nil)
        let data = try SceneSnapshotCodec.encode(legacy)
        #expect(!String(decoding: data, as: UTF8.self).contains("eveningSubtitle"))
        let decoded = try SceneSnapshotCodec.decode(data)
        #expect(decoded.eveningSubtitle == nil)
        #expect(decoded == legacy)
        let legacyEntries = SceneTimelineBuilder.entries(snapshot: decoded, from: Self.at(10), until: Self.at(23))
        #expect(legacyEntries.map(\.date) == [Self.at(10), Self.at(21)], "20:00 条目与前一条同画面，照旧被去重")
        #expect(legacyEntries.allSatisfy { $0.parameters == SceneTimelineBuilder.parameters(at: $0.date, snapshot: decoded) })
        #expect(legacyEntries.allSatisfy { $0.parameters.subtitle == "" })

        // 带键往返。
        let withKey = Self.snapshot(base: Self.base(subtitle: ""), eveningSubtitle: bedtime)
        #expect(try SceneSnapshotCodec.decode(try SceneSnapshotCodec.encode(withKey)) == withKey)
    }

    @Test("没有 20:00 条目时刻（eveningEntryAt 为 nil）：晚间字幕不生效")
    func noEveningEntryMeansNoReplacement() {
        let snapshot = SceneSnapshot(
            base: Self.base(subtitle: "x"), generatedAt: Self.at(7.5), weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil,
            ageLineUntil: nil, eveningSubtitle: "y"
        )
        #expect(SceneTimelineBuilder.parameters(at: Self.at(22), snapshot: snapshot).subtitle == "x")
    }
}
