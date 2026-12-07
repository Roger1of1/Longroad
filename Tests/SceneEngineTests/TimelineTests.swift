import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// 规格 10.6「刷新」：条目预先算好——天气转换、会话读 / 走交替、晚间条目、年龄行 3 秒收回；按时间升序、去重、封顶。
@Suite("SceneTimelineBuilder")
struct TimelineTests {

    /// 基参数：晴、站着看路、u 0.5、û 0.7、无线稿态。
    private static let base = SceneParameters(
        slopeTier: .steady, position: 0.5, projectedPosition: 0.7, weather: .clear,
        body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing,
        keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "比实际 −3 岁 (35–39)", sceneVersion: SceneEngine.version
    )

    private static func at(_ hour: Double) -> Date { GoldenDay.at(day: 0, hour: hour) }

    private static func snapshot(
        base: SceneParameters = base,
        weather: [WeatherTransition] = [],
        postures: [PostureInterval] = [],
        eveningEntryAt: Date? = nil,
        ageLineUntil: Date? = nil,
        eveningSubtitle: String? = nil
    ) -> SceneSnapshot {
        SceneSnapshot(
            base: base, generatedAt: at(7), weatherTimeline: weather, postureTimeline: postures, eveningEntryAt: eveningEntryAt,
            ageLineUntil: ageLineUntil, eveningSubtitle: eveningSubtitle
        )
    }

    private static func with(_ base: SceneParameters, sketch: SketchFlags, weather: Weather?) -> SceneParameters {
        SceneParameters(
            slopeTier: base.slopeTier, position: base.position, projectedPosition: base.projectedPosition,
            weather: weather, body: base.body, spirit: base.spirit, posture: base.posture, keyframePhase: base.keyframePhase,
            sketch: sketch, figureOpacity: base.figureOpacity, subtitle: base.subtitle, ageLine: base.ageLine, sceneVersion: base.sceneVersion
        )
    }

    /// 只比较除 weather / posture / position / projectedPosition 之外的字段。
    private static func sameApartFromReplacedFields(_ a: SceneParameters, _ b: SceneParameters) -> Bool {
        a.slopeTier == b.slopeTier && a.slopeDegrees == b.slopeDegrees && a.body == b.body && a.spirit == b.spirit
            && a.keyframePhase == b.keyframePhase && a.sketch == b.sketch && a.figureOpacity == b.figureOpacity
            && a.subtitle == b.subtitle && a.ageLine == b.ageLine && a.sceneVersion == b.sceneVersion
    }

    // MARK: - 天气

    @Test("时间线展开：天气转换替换 weather、其余字段不变；from 之前的转换决定首条天气")
    func weatherTransitionsReplaceWeather() {
        let weather = [
            WeatherTransition(at: Self.at(7), weather: .clear),
            WeatherTransition(at: Self.at(11.4166667), weather: .cloudy),
            WeatherTransition(at: Self.at(20), weather: .rain),
        ]
        let entries = SceneTimelineBuilder.entries(snapshot: Self.snapshot(weather: weather), from: Self.at(10), until: Self.at(24))
        #expect(entries.map(\.date) == [Self.at(10), Self.at(11.4166667), Self.at(20)])
        #expect(entries.map(\.parameters.weather) == [.clear, .cloudy, .rain])
        for entry in entries {
            #expect(Self.sameApartFromReplacedFields(entry.parameters, Self.base))
            #expect(entry.parameters.posture == Self.base.posture)
            #expect(entry.parameters.position == Self.base.position)
            #expect(entry.parameters.projectedPosition == Self.base.projectedPosition)
            #expect(!entry.showsAgeLine)
        }
        // 没有任何转换 ≤ from 时沿用基参数的天气。
        let later = SceneTimelineBuilder.entries(snapshot: Self.snapshot(base: Self.with(Self.base, sketch: [], weather: .cloudy), weather: [WeatherTransition(at: Self.at(12), weather: .rain)]), from: Self.at(10), until: Self.at(13))
        #expect(later.map(\.parameters.weather) == [.cloudy, .rain])
    }

    @Test("天空空白（emptySky）时天气转换不生效，整段保持 nil")
    func emptySkyIgnoresWeatherTimeline() {
        let blank = Self.with(Self.base, sketch: [.emptySky, .dashedGround], weather: nil)
        let entries = SceneTimelineBuilder.entries(
            snapshot: Self.snapshot(base: blank, weather: [WeatherTransition(at: Self.at(9), weather: .clear), WeatherTransition(at: Self.at(12), weather: .rain)]),
            from: Self.at(10), until: Self.at(24)
        )
        #expect(entries.count == 1)
        #expect(entries[0].parameters.weather == nil)
    }

    // MARK: - 姿态与位移

    @Test("时间线展开：走动段替换姿态并按 Δu 前移，读段恢复；段内按时间线性累积；投影随位置收回")
    func walkingIntervalsAdvancePosition() {
        // 读 10:00–10:50、走 10:50–10:55（Δu 0.04）、读 10:55–11:45，之后回到基参数姿态（站着看路）。
        let postures = [
            PostureInterval(start: Self.at(10), end: Self.at(10.8333333), posture: .reading, positionDelta: 0),
            PostureInterval(start: Self.at(10.8333333), end: Self.at(10.9166667), posture: .walking, positionDelta: 0.04),
            PostureInterval(start: Self.at(10.9166667), end: Self.at(11.75), posture: .reading, positionDelta: 0),
        ]
        let entries = SceneTimelineBuilder.entries(snapshot: Self.snapshot(postures: postures), from: Self.at(10), until: Self.at(13))
        #expect(entries.map(\.date) == [Self.at(10), Self.at(10.8333333), Self.at(10.9166667), Self.at(11.75)])
        #expect(entries.map(\.parameters.posture) == [.reading, .walking, .reading, .standing])
        let positions = entries.map(\.parameters.position)
        #expect(isApproximatelyEqual(positions[0], 0.5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(positions[1], 0.5, tolerance: 1e-12))    // 走动段起点还没前移
        #expect(isApproximatelyEqual(positions[2], 0.54, tolerance: 1e-12))   // 走完前移 Δu
        #expect(isApproximatelyEqual(positions[3], 0.54, tolerance: 1e-12))   // 读段恢复姿态，位置保持
        for entry in entries {
            #expect(Self.sameApartFromReplacedFields(entry.parameters, Self.base))
            #expect(entry.parameters.weather == .clear)
            #expect(entry.parameters.projectedPosition == 0.7)   // 0.7 − 0.54 > 0.05 仍画
        }

        // 走到一半（10:52:30）展开：位置线性累积到 0.52，姿态走路。
        let midway = SceneTimelineBuilder.entries(snapshot: Self.snapshot(postures: postures), from: Self.at(10.875), until: Self.at(13))
        #expect(midway.first?.parameters.posture == .walking)
        #expect(isApproximatelyEqual(midway.first?.parameters.position ?? .nan, 0.52, tolerance: 1e-9))

        // 投影只领先 0.06：前移 0.04 后差 0.02 ≤ 0.05 → 收回。
        let nearProjection = Self.with(Self.base, sketch: [], weather: .clear)
        let near = SceneParameters(
            slopeTier: nearProjection.slopeTier, position: 0.5, projectedPosition: 0.56,
            weather: .clear, body: .level, spirit: nearProjection.spirit, posture: .standing, keyframePhase: 0, sketch: [],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let recalled = SceneTimelineBuilder.entries(snapshot: Self.snapshot(base: near, postures: postures), from: Self.at(10), until: Self.at(13))
        #expect(recalled.map(\.parameters.projectedPosition) == [0.56, 0.56, nil, nil])

        // 多个走动段累加并钳 [0, 1]。
        let many = (0..<30).map { i in
            PostureInterval(start: Self.at(10 + Double(i) * 0.1), end: Self.at(10.05 + Double(i) * 0.1), posture: .walking, positionDelta: 0.04)
        }
        let capped = SceneTimelineBuilder.entries(snapshot: Self.snapshot(postures: many), from: Self.at(14), until: Self.at(15))
        #expect(capped.count == 1)
        #expect(capped[0].parameters.position == 1)
        #expect(capped[0].parameters.projectedPosition == nil)
    }

    @Test("小人线稿（位置停在起点）时走动段只换姿态，不按预期 Δu 前移")
    func figureSketchDoesNotAdvance() {
        let sketchBase = SceneParameters(
            slopeTier: .steady, position: 0, projectedPosition: nil, weather: .clear, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .standing, keyframePhase: 0, sketch: [.figureSketch],
            figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let walk = [PostureInterval(start: Self.at(10), end: Self.at(10.1), posture: .walking, positionDelta: 0.04)]
        let entries = SceneTimelineBuilder.entries(snapshot: Self.snapshot(base: sketchBase, postures: walk), from: Self.at(10), until: Self.at(11))
        #expect(entries.map(\.parameters.posture) == [.walking, .standing])
        #expect(entries.map(\.parameters.position) == [0, 0])
    }

    @Test("3.10.0: a calibrating user's composed snapshot (body locked, figure in color) moves on a walking segment's Δu (LP5 G6)")
    func calibratingFigureAdvances() throws {
        let facts = SceneFixtures.facts(isAgeCalibrating: true, ageDisplayDelta: nil, ageLine: "Calibrating")
        let calibrating = SceneComposer.compose(SceneFixtures.inputs(facts: facts))
        #expect(calibrating.sketch == [.lockedBody])
        let walk = [PostureInterval(start: Self.at(10), end: Self.at(10.1), posture: .walking, positionDelta: 0.04)]
        let entries = SceneTimelineBuilder.entries(
            snapshot: Self.snapshot(base: calibrating, postures: walk), from: Self.at(10), until: Self.at(11)
        )
        #expect(entries.map(\.parameters.posture) == [.walking, .standing])
        let last = try #require(entries.last)
        #expect(isApproximatelyEqual(last.parameters.position, calibrating.position + 0.04, tolerance: 1e-12))
    }

    // MARK: - 会话中途写的快照、兜底之后

    /// 10:00 之后 `minutes` 分钟（整秒算术，不经小时小数）。
    private static func afterTen(_ minutes: Double) -> Date { at(10).addingTimeInterval(minutes * 60) }

    @Test("会话中途写的快照：generatedAt 之前已走完的走动段不再累积 Δu，进行中段只累积 generatedAt 之后的部分")
    func midSessionSnapshotAccumulatesFromGeneratedAt() {
        // 读 10:00–10:25、走 A 10:25–10:35（Δu 0.02）、读 10:35–11:00、走 B 11:00–11:10（Δu 0.03）。
        let postures = [
            PostureInterval(start: Self.afterTen(0), end: Self.afterTen(25), posture: .reading, positionDelta: 0),
            PostureInterval(start: Self.afterTen(25), end: Self.afterTen(35), posture: .walking, positionDelta: 0.02),
            PostureInterval(start: Self.afterTen(35), end: Self.afterTen(60), posture: .reading, positionDelta: 0),
            PostureInterval(start: Self.afterTen(60), end: Self.afterTen(70), posture: .walking, positionDelta: 0.03),
        ]
        // 10:40 写的快照：base.u 已含走 A 的实走步数。
        let midway = SceneSnapshot(
            base: Self.base, generatedAt: Self.afterTen(40), weatherTimeline: [], postureTimeline: postures,
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
        let entries = SceneTimelineBuilder.entries(snapshot: midway, from: Self.afterTen(40), until: Self.at(12))
        #expect(entries.first?.parameters.position == Self.base.position, "首条与基参数一致：走 A 已在 base.u 里，不再加一遍")
        #expect(entries.first?.parameters.posture == .reading)
        let duringB = SceneTimelineBuilder.parameters(at: Self.afterTen(65), snapshot: midway).position
        #expect(isApproximatelyEqual(duringB, 0.515, tolerance: 1e-12))
        let afterB = SceneTimelineBuilder.parameters(at: Self.at(12), snapshot: midway).position
        #expect(isApproximatelyEqual(afterB, 0.53, tolerance: 1e-12))

        // 走 B 进行到一半（11:05）写的快照：只累积 11:05 之后的那一半。
        let inWalk = SceneSnapshot(
            base: Self.base, generatedAt: Self.afterTen(65), weatherTimeline: [], postureTimeline: postures,
            eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
        )
        #expect(SceneTimelineBuilder.parameters(at: Self.afterTen(65), snapshot: inWalk).position == Self.base.position)
        #expect(isApproximatelyEqual(SceneTimelineBuilder.parameters(at: Self.at(12), snapshot: inWalk).position, 0.515, tolerance: 1e-12))
    }

    @Test("会话到兜底（最后一个姿态区间结束）之后画站着，不停留在会话姿态；区间之前沿用基参数")
    func postureReturnsToStandingAfterLastInterval() {
        let readingBase = SceneParameters(
            slopeTier: .steady, position: 0.5, projectedPosition: 0.7, weather: .clear,
            body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .reading,
            keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
        let postures = [
            PostureInterval(start: Self.afterTen(0), end: Self.afterTen(40), posture: .reading, positionDelta: 0),
            PostureInterval(start: Self.afterTen(40), end: Self.afterTen(45), posture: .walking, positionDelta: 0),
            PostureInterval(start: Self.afterTen(45), end: Self.afterTen(180), posture: .reading, positionDelta: 0),
        ]
        let snapshot = Self.snapshot(base: readingBase, postures: postures)
        let entries = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.at(12), until: Self.at(14))
        #expect(entries.map(\.date) == [Self.at(12), Self.at(13)])
        #expect(entries.map(\.parameters.posture) == [.reading, .standing])
        #expect(SceneTimelineBuilder.parameters(at: Self.at(9), snapshot: snapshot).posture == .reading)
    }

    // MARK: - 年龄行

    @Test("时间线展开：年龄行只在 3 秒窗内为真")
    func ageLineWindow() {
        let from = Self.at(10)
        let until = from.addingTimeInterval(SceneConstants.Scene.ageLineDuration)
        let entries = SceneTimelineBuilder.entries(snapshot: Self.snapshot(ageLineUntil: until), from: from, until: Self.at(24))
        #expect(entries.map(\.date) == [from, until])
        #expect(entries.map(\.showsAgeLine) == [true, false])
        #expect(entries.allSatisfy { $0.parameters == Self.base })   // 参数本身不变，只有标志变

        // 窗内的另一条目（天气转换在 1 秒后）也为真；收回后为假。
        let inWindow = WeatherTransition(at: from.addingTimeInterval(1), weather: .cloudy)
        let mixed = SceneTimelineBuilder.entries(snapshot: Self.snapshot(weather: [inWindow], ageLineUntil: until), from: from, until: Self.at(24))
        #expect(mixed.map(\.showsAgeLine) == [true, true, false])
        #expect(mixed.map(\.parameters.weather) == [.clear, .cloudy, .cloudy])

        // 已过期（ageLineUntil ≤ from）→ 全假、不产生多余条目。
        let expired = SceneTimelineBuilder.entries(snapshot: Self.snapshot(ageLineUntil: from), from: from, until: Self.at(24))
        #expect(expired.map(\.showsAgeLine) == [false])
        // 没有年龄行 → 全假。
        #expect(SceneTimelineBuilder.entries(snapshot: Self.snapshot(), from: from, until: Self.at(24)).map(\.showsAgeLine) == [false])
    }

    // MARK: - 顺序、去重、裁窗、封顶

    @Test("时间线条目按时间升序且去重：重复时刻合并、相邻同画面只留一条、窗外时刻不出条目")
    func sortedAndDeduplicated() {
        let weather = [
            WeatherTransition(at: Self.at(6), weather: .rain),        // from 之前
            WeatherTransition(at: Self.at(12), weather: .cloudy),
            WeatherTransition(at: Self.at(12), weather: .cloudy),     // 同一时刻重复
            WeatherTransition(at: Self.at(9), weather: .clear),       // 乱序给入
            WeatherTransition(at: Self.at(15), weather: .cloudy),     // 与上一档相同 → 画面无差别
            WeatherTransition(at: Self.at(25), weather: .rain),       // until 之后
        ]
        let postures = [
            PostureInterval(start: Self.at(12), end: Self.at(12.5), posture: .reading, positionDelta: 0),   // 端点与天气转换同刻
        ]
        let snapshot = Self.snapshot(weather: weather, postures: postures, eveningEntryAt: Self.at(20))
        let entries = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.at(8), until: Self.at(24))

        let dates = entries.map(\.date)
        #expect(dates == dates.sorted())
        for index in 1..<entries.count {
            #expect(entries[index].date > entries[index - 1].date, "时间必须严格递增")
            let same = entries[index].parameters == entries[index - 1].parameters && entries[index].showsAgeLine == entries[index - 1].showsAgeLine
            #expect(!same, "相邻条目至少一个字段不同：\(entries[index].date)")
        }
        // 期望：08:00 雨（沿用 06:00）、09:00 晴、12:00 多云 + 读书、12:30 恢复站着；15:00 与 20:00 无差别被去掉，25:00 在窗外。
        #expect(dates == [Self.at(8), Self.at(9), Self.at(12), Self.at(12.5)])
        #expect(entries.map(\.parameters.weather) == [.rain, .clear, .cloudy, .cloudy])
        #expect(entries.map(\.parameters.posture) == [.standing, .standing, .reading, .standing])
        #expect(entries.allSatisfy { $0.date >= Self.at(8) && $0.date <= Self.at(24) })
    }

    @Test("晚间条目：20:00 是候选时刻，与前一条有差别时出条目（例如恰在此刻的天气转换）")
    func eveningEntryIsACandidate() {
        let entries = SceneTimelineBuilder.entries(
            snapshot: Self.snapshot(weather: [WeatherTransition(at: Self.at(20), weather: .rain)], eveningEntryAt: Self.at(20)),
            from: Self.at(19), until: Self.at(24)
        )
        #expect(entries.map(\.date) == [Self.at(19), Self.at(20)])
        #expect(entries.last?.parameters.weather == .rain)
    }

    @Test("窗口边界：until < from 为空；from == until 只有首条；首条总在 from")
    func windowBounds() {
        #expect(SceneTimelineBuilder.entries(snapshot: Self.snapshot(), from: Self.at(10), until: Self.at(9)).isEmpty)
        let single = SceneTimelineBuilder.entries(snapshot: Self.snapshot(weather: [WeatherTransition(at: Self.at(10), weather: .rain)]), from: Self.at(10), until: Self.at(10))
        #expect(single.map(\.date) == [Self.at(10)])
        #expect(single[0].parameters.weather == .rain)
        let many = SceneTimelineBuilder.entries(snapshot: Self.snapshot(weather: [WeatherTransition(at: Self.at(11), weather: .rain)]), from: Self.at(10.25), until: Self.at(12))
        #expect(many.first?.date == Self.at(10.25))
    }

    @Test("总数封顶 maxEntries（WidgetKit 预算），按时间顺序保留最早的")
    func entryCountIsCapped() {
        // 每 5 分钟晴 / 多云交替 12 小时 = 144 个转换。
        let weather = (0..<144).map { i in
            WeatherTransition(at: Self.at(8 + Double(i) / 12), weather: i.isMultiple(of: 2) ? .clear : .cloudy)
        }
        let entries = SceneTimelineBuilder.entries(snapshot: Self.snapshot(weather: weather), from: Self.at(8), until: Self.at(24))
        #expect(entries.count == SceneConstants.Scene.Timeline.maxEntries)
        #expect(entries.first?.date == Self.at(8))
        #expect(entries.last?.date == Self.at(8 + 47.0 / 12))
        for index in 1..<entries.count {
            #expect(entries[index].date > entries[index - 1].date)
        }
    }

    // MARK: - 确定性与 Codable

    @Test("同一快照两次展开逐位相同；SceneSnapshot / SceneTimelineEntry / PostureInterval Codable 往返")
    func deterministicAndCodable() throws {
        let snapshot = Self.snapshot(
            weather: [WeatherTransition(at: Self.at(7), weather: .clear), WeatherTransition(at: Self.at(11.5), weather: .cloudy)],
            postures: [PostureInterval(start: Self.at(10), end: Self.at(10.1), posture: .walking, positionDelta: 0.03)],
            eveningEntryAt: Self.at(20),
            ageLineUntil: Self.at(10).addingTimeInterval(3)
        )
        let first = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.at(10), until: Self.at(24))
        let second = SceneTimelineBuilder.entries(snapshot: snapshot, from: Self.at(10), until: Self.at(24))
        #expect(first == second)

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        #expect(try encoder.encode(first) == encoder.encode(second))
        #expect(try JSONDecoder().decode([SceneTimelineEntry].self, from: encoder.encode(first)) == first)
        #expect(try JSONDecoder().decode(SceneSnapshot.self, from: encoder.encode(snapshot)) == snapshot)
        // 从解码后的快照展开，结果相同。
        let decoded = try JSONDecoder().decode(SceneSnapshot.self, from: encoder.encode(snapshot))
        #expect(SceneTimelineBuilder.entries(snapshot: decoded, from: Self.at(10), until: Self.at(24)) == first)
    }
}
