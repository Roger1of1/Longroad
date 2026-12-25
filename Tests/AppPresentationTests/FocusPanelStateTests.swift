import AppCore
import FocusSession
import Foundation
import Testing
@testable import AppPresentation

/// 场景屏的会话面板（阶段 6 Task 10；第 3.3 节、裁定 R-P6-4、R-P6-11）：读段只有计时与 End，走动段多一条分段自评条（对着刚结束的读段），
/// 运动没有；进度的旁白读三档定性词。纯函数。
@Suite("会话面板 FocusPanelState")
struct FocusPanelStateTests {

    private static let start = Date(timeIntervalSince1970: 1_790_000_000)
    private static let sessionID = UUID(uuidString: "F0C05000-0000-4000-8000-0000000000A1") ?? UUID()

    private static func minutes(_ value: Double) -> Date {
        start.addingTimeInterval(value * 60)
    }

    private static func reading(_ rhythms: [Rhythm]) -> FocusSessionState {
        FocusSessionMachine.start(kind: .reading, at: start, statusTier: .steady, rhythms: rhythms, id: sessionID, experimentTag: nil)
    }

    @Test("面板：读段显示计时（倒计时）与 End、无自评条、带接下来走几分钟；走动段有自评条（对着刚结束的读段）；运动段无")
    func readingWalkingAndExercise() throws {
        // 25 / 5：读 0–25、走 25–30、读 30–55、走 55–60……
        let session = Self.reading([Rhythm(readingMinutes: 25, walkingMinutes: 5)])

        let inReading = try #require(FocusPanelState.make(session: session, at: Self.minutes(10)))
        #expect(inReading.progress.stage == .reading && inReading.progress.countsDown)
        #expect(inReading.progress.interval == Self.start...Self.minutes(25))
        #expect(inReading.segmentRating == nil)
        #expect(inReading.nextWalkMinutes == 5, "读段里带着接下来走几分钟（NextWalk，D-UI-10 第 23 条）")
        #expect(!inReading.returnsToFocus)

        let inWalk = try #require(FocusPanelState.make(session: session, at: Self.minutes(27)))
        #expect(inWalk.progress.stage == .walking && !inWalk.progress.countsDown)
        #expect(inWalk.segmentRating == SegmentRatingPrompt(sessionID: Self.sessionID, readingIndex: 0))
        #expect(inWalk.nextWalkMinutes == nil && inWalk.returnsToFocus)
        // The sixth walk ends with the session, at three hours.
        let lastWalk = try #require(FocusPanelState.make(session: session, at: Self.minutes(177)))
        #expect(lastWalk.progress.stage == .walking && !lastWalk.returnsToFocus)

        let exercise = FocusSessionMachine.start(
            kind: .exercise, at: Self.start, statusTier: .steady, rhythms: [Rhythm(readingMinutes: 25, walkingMinutes: 5)],
            id: Self.sessionID, experimentTag: nil
        )
        let inExercise = try #require(FocusPanelState.make(session: exercise, at: Self.minutes(27)))
        #expect(inExercise.progress.stage == .exercising)
        #expect(inExercise.segmentRating == nil && inExercise.nextWalkMinutes == nil)
    }

    @Test("The panel says whether the stretches after this one change in length: in a session with a draw, and in no other")
    func lengthsChangeOnlyWithADraw() throws {
        let rhythms = [Rhythm(readingMinutes: 40, walkingMinutes: 5)]
        let drawn = FocusSessionMachine.start(
            kind: .reading, at: Self.start, statusTier: .steady, rhythms: rhythms, id: Self.sessionID, experimentTag: "rhythm-2x2-v2"
        )
        for (session, changes) in [(drawn, true), (Self.reading(rhythms), false)] {
            let panel = try #require(FocusPanelState.make(session: session, at: Self.minutes(10)))
            #expect(panel.lengthsChange == changes)
            #expect(panel.withoutSegmentRating == panel)
        }
    }

    @Test("走动段的读段号：表驱动——第一个、中间、最后一个走动段，走动段的第一秒与最后一秒；读段与走动段交界两侧")
    func walkPromptsAcrossTheSession() {
        // 实验节奏 25/10、50/5 交替：读 0–25 走 –35 读 –85 走 –90 读 –115 走 –125 读 –175 走 –180。
        let session = Self.reading([
            Rhythm(readingMinutes: 25, walkingMinutes: 10), Rhythm(readingMinutes: 50, walkingMinutes: 5),
            Rhythm(readingMinutes: 25, walkingMinutes: 10), Rhythm(readingMinutes: 50, walkingMinutes: 5),
        ])
        let table: [(label: String, at: Date, expected: Int?)] = [
            ("第一个读段里", Self.minutes(24.99), nil),
            ("第一个走动段的第一秒", Self.minutes(25), 0),
            ("第一个走动段中间", Self.minutes(30), 0),
            ("第一个走动段的最后一秒", Self.minutes(35).addingTimeInterval(-1), 0),
            ("第二个读段的第一秒", Self.minutes(35), nil),
            ("第二个走动段", Self.minutes(87), 1),
            ("第三个走动段", Self.minutes(120), 2),
            ("最后一个走动段", Self.minutes(178), 3),
        ]
        for row in table {
            let prompt = FocusPanelState.make(session: session, at: row.at)?.segmentRating
            #expect(prompt?.readingIndex == row.expected, "\(row.label)")
            if row.expected != nil {
                #expect(prompt?.sessionID == Self.sessionID, "\(row.label)")
            }
        }
        // 兜底到点：会话按结束算，没有面板。
        #expect(FocusPanelState.make(session: session, at: session.timeoutDate) == nil)
    }

    @Test("兜底截断：末段读段（后面没有走动段）没有自评条；被截短的末段走动段对着它前面那个读段")
    func truncatedLastSegments() {
        // 50 / 12：读 0–50 走 –62 读 –112 走 –124 读 –174 走 –180（12 分钟截成 6 分钟）。
        let walkCut = Self.reading([Rhythm(readingMinutes: 50, walkingMinutes: 12)])
        #expect(FocusPanelState.make(session: walkCut, at: Self.minutes(177))?.segmentRating?.readingIndex == 2)

        // 40 / 10：读 0–40 走 –50 读 –90 走 –100 读 –140 走 –150 读 –180（40 分钟截成 30 分钟，后面没有走动段）。
        let readingCut = Self.reading([Rhythm(readingMinutes: 40, walkingMinutes: 10)])
        let last = FocusPanelState.make(session: readingCut, at: Self.minutes(170))
        #expect(last?.progress.stage == .reading)
        #expect(last?.segmentRating == nil)
    }

    @Test("面板：结束后没有面板（收尾保留期内也没有）")
    func endedSessionHasNoPanel() {
        var session = Self.reading([Rhythm(readingMinutes: 25, walkingMinutes: 5)])
        FocusSessionMachine.end(&session, at: Self.minutes(27), reason: .user)
        #expect(FocusPanelState.make(session: session, at: Self.minutes(27)) == nil)
        #expect(FocusPanelState.make(session: session, at: Self.minutes(30)) == nil)
        #expect(FocusPanelState.make(session: session, at: Self.minutes(26))?.segmentRating?.readingIndex == 0, "结束之前的走动段照常")
    }

    @Test("面板：进度三档随时刻变化（读段倒计时、走动段正计时都按这一段过了多少）")
    func bucketFollowsTime() {
        // 30 / 6：读 0–30、走 30–36。
        let session = Self.reading([Rhythm(readingMinutes: 30, walkingMinutes: 6)])
        let table: [(minutes: Double, expected: ProgressBucket)] = [
            (0, .justStarted), (9.9, .justStarted), (10, .midway), (19.9, .midway), (20, .almostDone), (29.9, .almostDone),
            (30, .justStarted), (32, .midway), (34, .almostDone),
        ]
        for row in table {
            #expect(FocusPanelState.make(session: session, at: Self.minutes(row.minutes))?.bucket == row.expected, "\(row.minutes) 分")
        }
    }

    @Test("去掉自评条只去掉自评条（计时与档位不变）")
    func withoutSegmentRatingKeepsTheRest() throws {
        let session = Self.reading([Rhythm(readingMinutes: 25, walkingMinutes: 5)])
        let walk = try #require(FocusPanelState.make(session: session, at: Self.minutes(27)))
        #expect(walk.segmentRating != nil)
        #expect(
            walk.withoutSegmentRating
                == FocusPanelState(progress: walk.progress, bucket: walk.bucket, segmentRating: nil, returnsToFocus: true)
        )
    }

    @Test("Boundaries: every stretch's start and end, the timeout and the end, once each and ascending; between two of them the panel changes only its progress word (UI review U5)")
    func boundariesHoldThePanel() throws {
        // 25 / 5: read 0–25, walk 25–30, read 30–55, walk 55–60 … to the timeout.
        let session = Self.reading([Rhythm(readingMinutes: 25, walkingMinutes: 5)])
        let moments = FocusPanelState.boundaries(of: session)
        #expect(moments == moments.sorted() && Set(moments).count == moments.count)
        #expect(moments.first == Self.start && moments.last == session.timeoutDate)
        #expect(moments.contains(Self.minutes(25)) && moments.contains(Self.minutes(30)) && moments.contains(Self.minutes(55)))
        // Inside one stretch: the same stage, interval, rating and next walk; only the bucket moves.
        let early = try #require(FocusPanelState.make(session: session, at: Self.minutes(1)))
        let late = try #require(FocusPanelState.make(session: session, at: Self.minutes(24)))
        #expect(early.progress == late.progress && early.segmentRating == late.segmentRating)
        #expect(early.nextWalkMinutes == late.nextWalkMinutes && early.bucket != late.bucket)

        var ended = session
        ended.end = Self.minutes(40)
        #expect(FocusPanelState.boundaries(of: ended).contains(Self.minutes(40)))
    }

    @Test("Home's text schedule: the base moments with the session's boundaries merged in, ascending and once each; those not after the start dropped")
    func mergedMoments() {
        let base: [Date] = [Self.minutes(0), Self.minutes(1), Self.minutes(2), Self.minutes(3)]
        let extra: [Date] = [Self.minutes(2), Self.minutes(1.5), Self.minutes(-5), Self.minutes(0), Self.minutes(1.5), Self.minutes(9)]
        let merged = Array(MergedMoments(base.makeIterator(), merging: extra, after: Self.minutes(0)))
        #expect(merged == [Self.minutes(0), Self.minutes(1), Self.minutes(1.5), Self.minutes(2), Self.minutes(3), Self.minutes(9)])
        #expect(Array(MergedMoments(base.makeIterator(), merging: [], after: Self.minutes(0))) == base)
    }
}
