import Foundation
import Testing
import VitalsCore
@testable import FocusSession

/// 3.2.0：会话按每对节奏预排（规格 9.2 实验的注入点）；只给一个节奏时与 3.1.0 逐位相同。
@Suite("每对节奏（FocusSession 3.2.0）")
struct PairRhythmTests {
    /// 实验常见的一组每对节奏：四臂轮流出现（读 50/25 × 走 5/10），第 4 对的走动段恰好止于兜底。
    static let mixed = [
        Rhythm(readingMinutes: 50, walkingMinutes: 5),
        Rhythm(readingMinutes: 25, walkingMinutes: 10),
        Rhythm(readingMinutes: 25, walkingMinutes: 5),
        Rhythm(readingMinutes: 50, walkingMinutes: 10),
        Rhythm(readingMinutes: 25, walkingMinutes: 10),
        Rhythm(readingMinutes: 50, walkingMinutes: 5),
    ]
    static let tag = "rhythm-2x2-v1"

    @Test("start 收每对节奏，段表逐对不同")
    func startTakesPairRhythms() throws {
        let event = FocusEvent.start(
            kind: .reading, at: FocusFixture.start, statusTier: .steady, rhythms: Self.mixed, id: FocusFixture.id, experimentTag: Self.tag
        )
        let transition = FocusSessionMachine.reduce(nil, event: event, language: .zhHans)
        let state = try #require(transition.state)

        // 段表 = plannedSegments(rhythms:)：读 50 走 5 | 读 25 走 10 | 读 25 走 5 | 读 50 走 10（止于 180）。
        #expect(state.plannedSegments == FocusSessionMachine.plannedSegments(kind: .reading, start: FocusFixture.start, rhythms: Self.mixed))
        #expect(state.plannedSegments.map(\.minutes) == [50, 5, 25, 10, 25, 5, 50, 10])
        #expect(state.plannedSegments.map(\.kind) == [.reading, .walking, .reading, .walking, .reading, .walking, .reading, .walking])
        #expect(state.plannedSegments.last?.end == state.timeoutDate)
        // 记录列的节奏 = 第一对；实验标签写进 experimentArm。
        #expect(state.rhythm == Self.mixed[0])
        #expect(state.experimentArm == Self.tag)
        // 走动通知时刻 = 各走动段起点（50、80、115、170 分钟），与段表逐对一致。
        #expect(transition.effects.contains(.scheduleWalkNotifications(at: [
            FocusFixture.at(50), FocusFixture.at(80), FocusFixture.at(115), FocusFixture.at(170),
        ])))
        // 原语与归约同一结果。
        #expect(state == FocusSessionMachine.start(
            kind: .reading, at: FocusFixture.start, statusTier: .steady, rhythms: Self.mixed, id: FocusFixture.id, experimentTag: Self.tag
        ))
    }

    @Test("pairRhythms 从段表反推；重启恢复后不变")
    func pairRhythmsDerivedFromSegments() throws {
        let state = FocusSessionMachine.start(
            kind: .reading, at: FocusFixture.start, statusTier: .steady, rhythms: Self.mixed, id: FocusFixture.id, experimentTag: Self.tag
        )
        // 段表用上了前 4 对（第 4 对的走动段恰好止于兜底，完整）。
        #expect(state.pairRhythms == Array(Self.mixed.prefix(4)))
        #expect(state.pairRhythms.first == state.rhythm)

        // 本人提前结束截短的段按预排值：结束前后不变。
        var ended = state
        FocusSessionMachine.end(&ended, at: FocusFixture.at(62), reason: .user)
        #expect(ended.pairRhythms == state.pairRhythms)

        // 「重启恢复」：状态只经段表与记录列重建（Codable 往返；AppCore 的记录映射另有测试），反推结果不变。
        let decoded = try CanonicalJSON.decode(FocusSessionState.self, from: CanonicalJSON.encode(ended))
        #expect(decoded.pairRhythms == state.pairRhythms)
        let rebuilt = FocusSessionState(
            id: state.id, kind: state.kind, start: state.start, rhythm: state.rhythm, statusTier: state.statusTier,
            plannedSegments: try FocusSessionCodec.decodeSegments(FocusSessionCodec.encodeSegments(state.plannedSegments))
        )
        #expect(rebuilt.pairRhythms == state.pairRhythms)

        // 兜底截断的末对：走动段被 3 小时截短 → 记截短后的分钟数；读段直抵兜底、后面没有走动段 → 不成对、不出。
        let walkCut = FocusSessionMachine.start(
            kind: .reading, at: FocusFixture.start, statusTier: .steady,
            rhythms: Array(repeating: Rhythm(readingMinutes: 25, walkingMinutes: 5), count: 5) + [Rhythm(readingMinutes: 25, walkingMinutes: 10)],
            id: FocusFixture.id, experimentTag: Self.tag
        )
        #expect(walkCut.plannedSegments.suffix(2).map(\.minutes) == [25, 5])   // 150–175 读、175–180 走（原排 10 分钟）
        #expect(walkCut.pairRhythms.count == 6)
        #expect(walkCut.pairRhythms.last == Rhythm(readingMinutes: 25, walkingMinutes: 5))
        let go = FocusFixture.reading(tier: .go)   // 50/5：末段 165–180 读 15 分钟、后面没有走动段
        #expect(go.pairRhythms == Array(repeating: FocusConstants.Rhythms.go, count: 3))
        #expect(FocusFixture.exercise().pairRhythms.isEmpty)
    }

    /// 3.1.0 的开始（阶段 3 定稿）：单一节奏、按它铺满兜底的段表、`experimentArm` 恒为 nil；effects 为
    /// 记事件 → 预约走动通知（读书且有走动段）→ Live Activity → reload。这里按 3.1.0 的写法独立重建一遍，不调 3.2.0 的原语。
    @Test("只给一个节奏时 3.2.0 与 3.1.0 逐位相同")
    func singleRhythmMatchesLegacy() throws {
        for kind in FocusKind.allCases {
            for tier in [StatusTier?.none, .go, .steady, .care, .recover] {
                let rhythm = Rhythm.standard(for: tier)
                let transition = FocusSessionMachine.reduce(nil, event: .start(
                    kind: kind, at: FocusFixture.start, statusTier: tier, rhythms: [rhythm], id: FocusFixture.id, experimentTag: nil
                ), language: .zhHans)

                let legacyState = FocusSessionState(
                    id: FocusFixture.id, kind: kind, start: FocusFixture.start, rhythm: rhythm, statusTier: tier,
                    plannedSegments: Self.legacySegments(kind: kind, rhythm: rhythm)
                )
                var legacyEffects: [FocusEffect] = [
                    .recordEvent(FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.start, payload: .started(kind))),
                ]
                let walks = legacyState.plannedSegments.filter { $0.kind == .walking }.map(\.start).prefix(FocusConstants.notificationCap)
                if !walks.isEmpty {
                    legacyEffects.append(.scheduleWalkNotifications(at: Array(walks)))
                }
                legacyEffects.append(.presentLiveActivity(LiveActivityContentBuilder.content(
                    for: legacyState, at: FocusFixture.start, cost: nil, upcomingWeather: [],
                    language: .zhHans
                )))
                legacyEffects.append(.reloadWidget(.sessionStart))
                let legacy = FocusTransition(state: legacyState, effects: legacyEffects)

                #expect(transition == legacy)
                #expect(try CanonicalJSON.encode(transition) == CanonicalJSON.encode(legacy))
                #expect(transition.state?.experimentArm == nil)
                #expect(FocusSessionMachine.start(kind: kind, at: FocusFixture.start, statusTier: tier, rhythm: rhythm, id: FocusFixture.id)
                    == legacyState)
            }
        }
    }

    /// 3.1.0 的单一节奏预排（阶段 3 的写法）：读 → 走交替到兜底，末段截断在兜底；运动一段到 4 小时。
    private static func legacySegments(kind: FocusKind, rhythm: Rhythm) -> [Segment] {
        let deadline = FocusFixture.start.addingTimeInterval(kind.timeout)
        guard kind == .reading else { return [Segment(kind: .exercising, start: FocusFixture.start, end: deadline)] }
        var segments: [Segment] = []
        var cursor = FocusFixture.start
        while cursor < deadline {
            let readingEnd = min(cursor.addingTimeInterval(rhythm.readingDuration), deadline)
            segments.append(Segment(kind: .reading, start: cursor, end: readingEnd))
            cursor = readingEnd
            guard cursor < deadline else { break }
            let walkingEnd = min(cursor.addingTimeInterval(rhythm.walkingDuration), deadline)
            segments.append(Segment(kind: .walking, start: cursor, end: walkingEnd))
            cursor = walkingEnd
        }
        return segments
    }
}
