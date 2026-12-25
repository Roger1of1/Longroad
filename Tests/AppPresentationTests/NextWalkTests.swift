import FocusSession
import Foundation
import Testing
@testable import AppPresentation

/// 会话条目读段里「· then walk N min」的 N（D-UI-10 第 23 条）。只用纯包的类型：也在云端的探测包里编、跑（例外 E10）。
@Suite("会话条目：接下来走几分钟 NextWalk")
struct NextWalkTests {

    private static let start = Date(timeIntervalSince1970: 1_790_000_000)

    private static func minutes(_ value: Double) -> Date {
        start.addingTimeInterval(value * 60)
    }

    private static func reading(_ rhythms: [Rhythm]) -> FocusSessionState {
        FocusSessionMachine.start(kind: .reading, at: start, statusTier: .steady, rhythms: rhythms, id: UUID(), experimentTag: nil)
    }

    @Test("读段里：紧接着的走动段的分钟数；每对节奏各自的走动长度（实验逐对给的节奏，超出用最后一个）")
    func readingStretchNamesTheNextWalk() {
        // 先 25/10、再 50/5，之后各对沿用最后一个：读 0–25 走 –35 读 –85 走 –90 读 –140 走 –145……
        let session = Self.reading([Rhythm(readingMinutes: 25, walkingMinutes: 10), Rhythm(readingMinutes: 50, walkingMinutes: 5)])
        #expect(NextWalk.minutes(in: session, at: Self.minutes(0)) == 10)
        #expect(NextWalk.minutes(in: session, at: Self.minutes(24.99)) == 10)
        #expect(NextWalk.minutes(in: session, at: Self.minutes(40)) == 5)
        #expect(NextWalk.minutes(in: session, at: Self.minutes(100)) == 5, "超出给的节奏用最后一个")
    }

    @Test("走动段、运动、已结束、过了兜底：没有这半句")
    func onlyDuringReading() {
        var session = Self.reading([Rhythm(readingMinutes: 25, walkingMinutes: 5)])
        #expect(NextWalk.minutes(in: session, at: Self.minutes(27)) == nil, "走动段里")
        #expect(NextWalk.minutes(in: session, at: session.timeoutDate) == nil, "过了兜底")
        FocusSessionMachine.end(&session, at: Self.minutes(10), reason: .user)
        #expect(NextWalk.minutes(in: session, at: Self.minutes(12)) == nil, "已结束")

        let exercise = FocusSessionMachine.start(
            kind: .exercise, at: Self.start, statusTier: .steady, rhythms: [Rhythm(readingMinutes: 25, walkingMinutes: 5)], id: UUID(),
            experimentTag: nil
        )
        #expect(NextWalk.minutes(in: exercise, at: Self.minutes(10)) == nil, "运动")
    }

    @Test("兜底截断：末段走动段截短后按截短的长度；末段读段后面没有走动段 → nil")
    func truncatedLastSegments() {
        // 50 / 12：读 0–50 走 –62 读 –112 走 –124 读 –174 走 –180（12 分钟截成 6 分钟）。
        let walkCut = Self.reading([Rhythm(readingMinutes: 50, walkingMinutes: 12)])
        #expect(NextWalk.minutes(in: walkCut, at: Self.minutes(10)) == 12)
        #expect(NextWalk.minutes(in: walkCut, at: Self.minutes(150)) == 6)

        // 40 / 10：读 0–40 走 –50 读 –90 走 –100 读 –140 走 –150 读 –180（截成 30 分钟，后面没有走动段）。
        let readingCut = Self.reading([Rhythm(readingMinutes: 40, walkingMinutes: 10)])
        #expect(NextWalk.minutes(in: readingCut, at: Self.minutes(170)) == nil)
        #expect(NextWalk.minutes(in: readingCut, at: Self.minutes(120)) == 10)
    }

    /// Until later on 25 December 2026 every walk said "Then back to it", the last one too, and the session ended with it.
    @Test("A walk goes back to focusing, but for the last one before the limit; off a walk there is nothing to go back to")
    func afterAWalk() {
        // The ordinary day's 40 / 5: focus 0-40, walk -45, focus -85, walk -90, focus -130, walk -135, focus -175, walk -180, the limit.
        let ordinary = Self.reading([Rhythm(readingMinutes: 40, walkingMinutes: 5)])
        #expect(ordinary.plannedSegments.last?.kind == .walking && ordinary.timeoutDate == Self.minutes(180))
        for minute in [40.0, 44.9, 87, 134] {
            #expect(NextWalk.returnsToFocus(in: ordinary, at: Self.minutes(minute)), "\(minute)")
        }
        for minute in [175.0, 177, 179.9] {
            #expect(!NextWalk.returnsToFocus(in: ordinary, at: Self.minutes(minute)), "\(minute): the session ends with this walk")
        }
        #expect(!NextWalk.returnsToFocus(in: ordinary, at: Self.minutes(10)) && !NextWalk.returnsToFocus(in: ordinary, at: Self.minutes(180)))

        // 40 / 10: the last walk is followed by a stretch the limit cuts short; it is a stretch all the same.
        let cut = Self.reading([Rhythm(readingMinutes: 40, walkingMinutes: 10)])
        #expect(NextWalk.returnsToFocus(in: cut, at: Self.minutes(145)))

        var ended = ordinary
        FocusSessionMachine.end(&ended, at: Self.minutes(42), reason: .user)
        #expect(!NextWalk.returnsToFocus(in: ended, at: Self.minutes(43)))
    }
}
