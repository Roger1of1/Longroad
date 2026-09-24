import FocusSession
import Foundation
import Testing
@testable import AppCore

/// 15 分钟收尾保留期内跳过自评（关掉收尾弹层）的记忆：存 App Group，重启后不再补弹（规格 10.5「自评」「收尾状态保留 15 分钟」）。
@Suite("跳过自评的记忆", .serialized)
struct RatingPromptMemoryTests {
    private static let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// 别处结束、成本已出、还没自评的一场（开 app 时会补弹的那种）。
    private static func costedSession(endingAt end: Date) throws -> FocusSessionState {
        let started = try #require(FocusSessionMachine.reduce(
            nil, event: .start(kind: .reading, at: start, statusTier: .steady, rhythms: [FocusConstants.Rhythms.steady], id: UUID(), experimentTag: nil),
            language: .zhHans
        ).state)
        let ended = try #require(FocusSessionMachine.reduce(started, event: .userEnd(at: end), language: .zhHans).state)
        let cost = FocusCost(elevationBPM: nil, slopePer10Min: nil, recoveryMinutes: nil, seatedMinutes: 30, hrCoverage: 0)
        return try #require(FocusSessionMachine.reduce(ended, event: .costComputed(cost, at: end), language: .zhHans).state)
    }

    @Test("关掉弹层后「重启」（同一 App Group、新实例）：保留期内不再补弹；没关过的照弹")
    func dismissalSurvivesRelaunch() throws {
        let defaults = makeDefaults()
        let end = Self.start.addingTimeInterval(1_800)
        let session = try Self.costedSession(endingAt: end)
        let shownAt = end.addingTimeInterval(60)

        // 第一个进程：补弹，本人点「跳过」。
        let first = RatingPromptMemory(defaults: defaults)
        let summary = try #require(SessionEndSummary.pending(
            state: session, at: shownAt, selfRatingEnabled: true, dismissed: first.dismissedSessionIDs(at: shownAt),
            language: .zhHans
        ))
        first.rememberDismissal(of: summary.sessionID, at: shownAt.addingTimeInterval(5))

        // 重启：新实例读同一个 App Group。
        let relaunched = RatingPromptMemory(defaults: defaults)
        let later = end.addingTimeInterval(8 * 60)
        #expect(relaunched.dismissedSessionIDs(at: later).contains(session.id))
        #expect(SessionEndSummary.pending(
            state: session, at: later, selfRatingEnabled: true, dismissed: relaunched.dismissedSessionIDs(at: later),
            language: .zhHans
        ) == nil)

        // 另一场没关过：照弹。
        let other = try Self.costedSession(endingAt: end)
        #expect(SessionEndSummary.pending(
            state: other, at: later, selfRatingEnabled: true, dismissed: relaunched.dismissedSessionIDs(at: later),
            language: .zhHans
        ) != nil)
    }

    @Test("记忆只留一个保留期：过期的条目读不到，下一次写入时顺手清掉")
    func expiredEntriesArePruned() {
        let defaults = makeDefaults()
        let memory = RatingPromptMemory(defaults: defaults)
        let old = UUID()
        let at = Self.start
        memory.rememberDismissal(of: old, at: at)
        #expect(memory.dismissedSessionIDs(at: at.addingTimeInterval(FocusConstants.endStateRetention - 1)) == [old])
        #expect(memory.dismissedSessionIDs(at: at.addingTimeInterval(FocusConstants.endStateRetention)).isEmpty)

        let fresh = UUID()
        memory.rememberDismissal(of: fresh, at: at.addingTimeInterval(FocusConstants.endStateRetention + 60))
        #expect(memory.storedCount == 1, "过期的那条已清掉，App Group 里不越积越多")
    }

    @Test("存的东西解不开按没有记忆（最坏多弹一次），不崩")
    func corruptStorageIsEmpty() {
        let defaults = makeDefaults()
        defaults.set(Data("not json".utf8), forKey: AppCoreConstants.Settings.ratingPromptDismissalsKey)
        #expect(RatingPromptMemory(defaults: defaults).dismissedSessionIDs(at: Self.start).isEmpty)
    }
}
