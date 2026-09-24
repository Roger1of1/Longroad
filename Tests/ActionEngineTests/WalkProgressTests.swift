import FocusSession
import Foundation
import Testing
@testable import ActionEngine

private typealias S = SelectionFixtures

@Suite("A 的投放进度：只读会话的走动段（规格 8.2 载体表「当日走动段累计 ≥ N」；阶段 4b 规则 E）")
struct WalkProgressTests {

    /// 决定日 `S.t` 的当地日。
    static let day = DateInterval(start: S.at(S.t, 0), end: S.at(S.t, 24))

    /// 一段读书会话：从 `start` 起按 25 / 10 交替（读 25、走 10）。
    static func reading(_ start: Date, id: UInt8, rhythm: Rhythm = Rhythm(readingMinutes: 25, walkingMinutes: 10)) -> FocusSessionState {
        FocusSessionMachine.start(
            kind: .reading, at: start, statusTier: .recover, rhythm: rhythm,
            id: UUID(uuid: (id, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
        )
    }

    @Test("走动进度：只数读书会话、只数已开始的走动段、跨午夜的会话按当地日切、提前结束按 end 截")
    func walkedMinutes() {
        // 10:00 开始的读书会话：走动段 10:25–10:35、11:00–11:10、……
        let morning = Self.reading(S.at(S.t, 10), id: 1)
        // 11:05：第一段走完 10 分钟，第二段走了 5 分钟；11:10 之后的段还没开始，不算。
        #expect(WalkProgress.walkedMinutes(sessions: [morning], day: Self.day, now: S.at(S.t, 11, 5)) == 15)
        #expect(WalkProgress.walkedMinutes(sessions: [morning], day: Self.day, now: S.at(S.t, 10, 20)) == 0)
        // 走动段内的读段不算：10:30 只有 5 分钟。
        #expect(WalkProgress.walkedMinutes(sessions: [morning], day: Self.day, now: S.at(S.t, 10, 30)) == 5)

        // 运动会话（单个运动段）不算。
        let exercise = FocusSessionMachine.start(
            kind: .exercise, at: S.at(S.t, 7), statusTier: nil, rhythm: Rhythm(readingMinutes: 25, walkingMinutes: 10),
            id: UUID(uuid: (2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
        )
        #expect(WalkProgress.walkedMinutes(sessions: [exercise], day: Self.day, now: S.at(S.t, 11)) == 0)

        // 提前结束：14:00 开始、14:30 本人结束 → 走动段 14:25–14:35 截在 14:30，只算 5 分钟；之后的段不算。
        var ended = Self.reading(S.at(S.t, 14), id: 3)
        FocusSessionMachine.end(&ended, at: S.at(S.t, 14, 30), reason: .user)
        #expect(WalkProgress.walkedMinutes(sessions: [ended], day: Self.day, now: S.at(S.t, 18)) == 5)

        // 跨午夜：前一天 23:30 开始 → 走动段 23:55–00:05 在今天只算 00:00–00:05；00:30–00:40 整段在今天。
        let overnight = Self.reading(S.at(S.t - 1, 23, 30), id: 4)
        #expect(WalkProgress.walkedMinutes(sessions: [overnight], day: Self.day, now: S.at(S.t, 0, 45)) == 5 + 10)
        let yesterday = DateInterval(start: S.at(S.t - 1, 0), end: S.at(S.t - 1, 24))
        #expect(WalkProgress.walkedMinutes(sessions: [overnight], day: yesterday, now: S.at(S.t, 0, 45)) == 5)
        // 今天结束前的会话进度截到当地日末。
        let lateNight = Self.reading(S.at(S.t, 23, 30), id: 5)
        #expect(WalkProgress.walkedMinutes(sessions: [lateNight], day: Self.day, now: S.at(S.t, 25)) == 5)

        // 几段会话相加，顺序无关。11:05 时：上午那段 15；跨午夜那段到 02:30 兜底，今天的走动 5 + 10 + 10 + 10 + 10；
        // 14:00 那段还没开始。
        let sessions = [morning, exercise, ended, overnight]
        let total = WalkProgress.walkedMinutes(sessions: sessions, day: Self.day, now: S.at(S.t, 11, 5))
        #expect(total == 15 + 45)
        #expect(WalkProgress.walkedMinutes(sessions: sessions.reversed(), day: Self.day, now: S.at(S.t, 11, 5)) == total)
        // 会话本身不被改动（只读）。
        #expect(sessions[0] == Self.reading(S.at(S.t, 10), id: 1))
    }
}
