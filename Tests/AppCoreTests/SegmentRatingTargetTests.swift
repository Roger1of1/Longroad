import Experiment
import FocusSession
import Foundation
import Testing
import VitalsCore
@testable import AppCore

/// 走动段的一键自评落到哪个读段（阶段 6 裁定 R-P6-11，Task 10 风险名单）：读段号错一位会把自评写进错的实验单元、事后无法区分。
/// 三个入口（通知 id、Live Activity 的读段终点、app 内走动段的起点）都只经 `SegmentRatingTarget` 解析，这里表驱动覆盖边界：
/// 第一段、最后一段（含兜底截断的末段）、id 格式不对、会话号不对、终点对不上；并与实验计划器预排的单元逐个对拍。
@Suite("分段自评的读段解析 SegmentRatingTarget")
struct SegmentRatingTargetTests {

    private static let start = Fixture.at(day: 0, hour: 10)
    private static let sessionID = UUID(uuidString: "5E6A0000-0000-4000-8000-00000000A10C") ?? UUID()

    private static func minutes(_ value: Double) -> Date {
        start.addingTimeInterval(value * 60)
    }

    private static func session(_ rhythms: [Rhythm], id: UUID = sessionID) -> FocusSessionState {
        FocusSessionMachine.start(kind: .reading, at: start, statusTier: .steady, rhythms: rhythms, id: id, experimentTag: nil)
    }

    /// 手工段表：读 25 分钟、走 30 秒、读 25 分钟（容差测试要有牙：30 秒的走动段，中点离两侧读段的边界都只有 15 秒）。
    private static func shortWalk() -> FocusSessionState {
        let readingEnd = minutes(25)
        let walkEnd = readingEnd.addingTimeInterval(30)
        return FocusSessionState(
            id: sessionID, kind: .reading, start: start, rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 1), statusTier: .steady,
            plannedSegments: [
                Segment(kind: .reading, start: start, end: readingEnd),
                Segment(kind: .walking, start: readingEnd, end: walkEnd),
                Segment(kind: .reading, start: walkEnd, end: walkEnd.addingTimeInterval(25 * 60)),
            ]
        )
    }

    // MARK: - Live Activity 与 app 内：读段终点 → 序号

    @Test("读段号：标准节奏第 0、1、2 个读段终点 → 0、1、2；末段（兜底前最后一个）→ 末段序号")
    func standardRhythmReadingEnds() {
        // Steady 40 / 5：读段终点 40、85、130、175 分钟（第 4 个读段 135–175，之后走 175–180）。
        let state = Self.session([Rhythm.standard(for: .steady)])
        let table: [(minutes: Double, expected: Int)] = [(40, 0), (85, 1), (130, 2), (175, 3)]
        for row in table {
            #expect(SegmentRatingTarget.readingIndex(in: state, readingEnd: Self.minutes(row.minutes)) == row.expected, "\(row.minutes) 分")
        }
        #expect(state.plannedSegments.filter { $0.kind == .reading }.count == table.count, "表覆盖到最后一个读段")
    }

    @Test("读段号：实验会话每对节奏不同（25/10、50/5 交替）仍对；兜底截断的末段终点 → 末段序号")
    func experimentRhythmsAndTruncatedLastReading() {
        // 25/10、50/5 交替：读 0–25 走 –35 读 –85 走 –90 读 –115 走 –125 读 –175 走 –180。
        let alternating = Self.session([
            Rhythm(readingMinutes: 25, walkingMinutes: 10), Rhythm(readingMinutes: 50, walkingMinutes: 5),
            Rhythm(readingMinutes: 25, walkingMinutes: 10), Rhythm(readingMinutes: 50, walkingMinutes: 5),
        ])
        let alternatingTable: [(minutes: Double, expected: Int)] = [(25, 0), (85, 1), (115, 2), (175, 3)]
        for row in alternatingTable {
            #expect(SegmentRatingTarget.readingIndex(in: alternating, readingEnd: Self.minutes(row.minutes)) == row.expected, "\(row.minutes) 分")
        }

        // 50/5、25/5 交替：读 0–50 走 –55 读 –80 走 –85 读 –135 走 –140 读 –165 走 –170 读 –180（50 分钟截成 10 分钟，后面没有走动段）。
        let truncated = Self.session([
            Rhythm(readingMinutes: 50, walkingMinutes: 5), Rhythm(readingMinutes: 25, walkingMinutes: 5),
            Rhythm(readingMinutes: 50, walkingMinutes: 5), Rhythm(readingMinutes: 25, walkingMinutes: 5),
            Rhythm(readingMinutes: 50, walkingMinutes: 5),
        ])
        let readings = truncated.plannedSegments.filter { $0.kind == .reading }
        #expect(readings.last?.end == truncated.timeoutDate && readings.last?.duration == 10.0 * 60, "夹具：末段被兜底截断")
        #expect(truncated.plannedSegments.last?.kind == .reading, "夹具：末段后面没有走动段")
        let truncatedTable: [(minutes: Double, expected: Int)] = [(50, 0), (80, 1), (135, 2), (165, 3), (180, 4)]
        for row in truncatedTable {
            #expect(SegmentRatingTarget.readingIndex(in: truncated, readingEnd: Self.minutes(row.minutes)) == row.expected, "\(row.minutes) 分")
        }
    }

    @Test("读段号：±1 s 内认（日期编码往返）；走动段中间、会话外、差 2 s、差 30 s → nil")
    func toleranceAndMisses() {
        let state = Self.session([Rhythm.standard(for: .steady)])
        let firstEnd = Self.minutes(40)
        let table: [(label: String, at: Date, expected: Int?)] = [
            ("恰好", firstEnd, 0),
            ("早 1 s（含）", firstEnd.addingTimeInterval(-1), 0),
            ("晚 1 s（含）", firstEnd.addingTimeInterval(1), 0),
            ("晚 0.4 s", firstEnd.addingTimeInterval(0.4), 0),
            ("晚 2 s", firstEnd.addingTimeInterval(2), nil),
            ("早 2 s", firstEnd.addingTimeInterval(-2), nil),
            ("晚 30 s", firstEnd.addingTimeInterval(30), nil),
            ("走动段中间", Self.minutes(42.5), nil),
            ("走动段终点（= 下一读段起点）", Self.minutes(45), nil),
            ("会话开始", Self.start, nil),
            ("会话之前", Self.start.addingTimeInterval(-3_600), nil),
            ("兜底之后", state.timeoutDate.addingTimeInterval(600), nil),
        ]
        for row in table {
            #expect(SegmentRatingTarget.readingIndex(in: state, readingEnd: row.at) == row.expected, "\(row.label)")
        }

        // 30 秒的走动段：中点离读段 0 的终点只有 15 秒，容差放宽到分钟级就会认成读段 0。
        #expect(SegmentRatingTarget.readingIndex(in: Self.shortWalk(), readingEnd: Self.minutes(25).addingTimeInterval(15)) == nil)
        #expect(SegmentRatingTarget.readingIndex(in: Self.shortWalk(), readingEnd: Self.minutes(25)) == 0)
        #expect(SegmentRatingTarget.readingIndex(in: Self.shortWalk(), readingEnd: Self.minutes(50.5)) == 1)

        // 运动会话没有读段。
        let exercise = FocusSessionMachine.start(
            kind: .exercise, at: Self.start, statusTier: .steady, rhythms: [Rhythm.standard(for: .steady)], id: Self.sessionID, experimentTag: nil
        )
        #expect(SegmentRatingTarget.readingIndex(in: exercise, readingEnd: Self.minutes(40)) == nil)
    }

    @Test("读段号与实验计划器预排单元的 readingIndex 逐个相同；走动通知 id、走动段起点三条路对到同一个单元（同一夹具，多场随机化）")
    func agreesWithPlannedUnits() throws {
        var checkedUnits = 0
        for n in 0..<24 {
            let digits = String(n)
            let id = UUID(uuidString: "00000000-0000-4000-8000-" + String(repeating: "0", count: 12 - digits.count) + digits) ?? UUID()
            let context = ExperimentContext(
                enabled: true, seed: 0x5EED_0000_0000_2026, kind: .reading, statusTier: .steady, acuteCandidateActive: false,
                userOverride: nil, explicitRhythm: nil, tableRhythm: Rhythm.standard(for: .steady), cycleID: "cycle-0",
                dayLabels: [], isRestDay: false
            )
            let plan = ExperimentPlanner.plan(sessionID: id, start: Self.start, context: context)
            let state = FocusSessionMachine.start(
                kind: .reading, at: Self.start, statusTier: .steady, rhythms: plan.rhythms, id: id, experimentTag: plan.experimentTag
            )
            try #require(!plan.units.isEmpty)

            // Live Activity 的路：单元的预排终点 → 序号。
            for unit in plan.units {
                #expect(SegmentRatingTarget.readingIndex(in: state, readingEnd: unit.plannedEnd) == unit.readingIndex)
                checkedUnits += 1
            }

            // 通知的路：走动通知 k 的 id → (会话, k)，k 号单元的提示时刻 = 这条通知的时刻 = 该读段的预排终点。
            let specs = NotificationPlan.requests(
                for: state, language: .en, promptedReadings: NotificationPlan.promptedReadings(plan.units)
            )
            for spec in specs {
                let target = try #require(SegmentRatingTarget.walkPrompt(notificationID: spec.id))
                #expect(target.sessionID == id)
                let unit = try #require(plan.units.first { $0.readingIndex == target.readingIndex })
                #expect(unit.plannedEnd == spec.at, "走动段 k 紧跟读段 k")
                #expect(unit.promptDecision?.walkStart == spec.at)
            }

            // app 内的路：走动段的起点（= 刚结束读段的终点）→ 序号，与通知的序号相同。
            let walks = state.plannedSegments.filter { $0.kind == .walking }
            for (k, walk) in walks.enumerated() {
                #expect(SegmentRatingTarget.readingIndex(in: state, readingEnd: walk.start) == k)
            }
        }
        #expect(checkedUnits >= 24 * 3)
    }

    // MARK: - 通知：走动 id → (会话, 读段)

    @Test("走动 id：focus.walk.<UUID>.<k> → (UUID, k)，第一段与最后一段都对；NotificationPlan 原样生成的 id 往返")
    func walkPromptParsesPlanIDs() throws {
        let table: [(id: String, expected: Int)] = [
            ("focus.walk.\(Self.sessionID.uuidString).0", 0),
            ("focus.walk.\(Self.sessionID.uuidString).3", 3),
            ("focus.walk.\(Self.sessionID.uuidString).7", 7),
        ]
        for row in table {
            let parsed = try #require(SegmentRatingTarget.walkPrompt(notificationID: row.id), "\(row.id)")
            #expect(parsed.sessionID == Self.sessionID && parsed.readingIndex == row.expected)
        }

        // 一场真实会话的全部走动通知：第一条 → 0，最后一条 → 条数 − 1。
        let state = Self.session([Rhythm.standard(for: .recover)])
        let ids = NotificationPlan.ids(for: state)
        try #require(ids.count >= 2)
        for (k, id) in ids.enumerated() {
            let parsed = try #require(SegmentRatingTarget.walkPrompt(notificationID: id))
            #expect(parsed.sessionID == state.id && parsed.readingIndex == k)
        }
    }

    @Test("走动 id 格式不对 → nil：急性、周报、坏 UUID、小写 UUID、负号、正号、前导零、缺序号、多一段、空串")
    func walkPromptRejectsMalformedIDs() {
        let upper = Self.sessionID.uuidString
        let lower = upper.lowercased()
        let table: [String] = [
            "acute.cycle-1",
            "weekly.2900",
            "focus.walk.not-a-uuid.1",
            "focus.walk.\(lower).1",
            "focus.walk.\(upper).-1",
            "focus.walk.\(upper).+1",
            "focus.walk.\(upper).01",
            "focus.walk.\(upper). 1",
            "focus.walk.\(upper).",
            "focus.walk.\(upper)",
            "focus.walk.\(upper).1.2",
            "focus.walk.\(upper).1x",
            "focus.walk..1",
            "focus.walk.",
            "xfocus.walk.\(upper).1",
            "",
        ]
        for id in table {
            #expect(SegmentRatingTarget.walkPrompt(notificationID: id) == nil, "「\(id)」")
        }
    }

    // MARK: - 动作 id

    @Test("动作 id 往返：五个评分 ↔ 五个动作 id；未知、越界、变形的 id → nil")
    func actionIDRoundTrip() throws {
        for value in FocusConstants.ratingRange {
            let rating = try #require(SelfRating(rawValue: value))
            let action = SegmentRatingTarget.actionID(for: rating)
            #expect(action == "notification.walk.rate.\(value)")
            #expect(SegmentRatingTarget.rating(fromActionID: action) == rating)
        }
        let unknown: [String] = [
            AppCoreConstants.Notification.usefulActionID,
            AppCoreConstants.Notification.irrelevantActionID,
            "com.apple.UNNotificationDefaultActionIdentifier",
            "com.apple.UNNotificationDismissActionIdentifier",
            "notification.walk.rate.0",
            "notification.walk.rate.6",
            "notification.walk.rate.+4",
            "notification.walk.rate.04",
            "notification.walk.rate.",
            "notification.walk.rate",
            "",
        ]
        for action in unknown {
            #expect(SegmentRatingTarget.rating(fromActionID: action) == nil, "「\(action)」")
        }
    }
}
