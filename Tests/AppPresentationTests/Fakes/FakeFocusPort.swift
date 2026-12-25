import AppCore
import AppPresentation
import FocusSession
import Foundation
import Observation

/// 假专注端口：当前会话、开始 / 结束 / 自评的结果可编排；分段自评逐条记下；是否放行新会话可改。
@Observable @MainActor
final class FakeFocusPort: FocusPort {
    var session: FocusSessionState?
    var startResult: Result<FocusSessionState, any Error> = .failure(FakePortError.unscripted)
    var endResult: Result<(state: FocusSessionState, cost: FocusCost)?, any Error> = .success(nil)
    var rateResult: Result<Void, any Error> = .success(())
    /// What the button would name; nil: a workout is recognised.
    var minutesResult: Result<Int?, any Error> = .success(40)
    var allowsNewSessions = true
    /// What "Remind me then" comes to: `.refused` stands for notifications that are off in the system settings.
    var walkReminder: WalkReminder = .asked
    @ObservationIgnored let ratingMemory: RatingPromptMemory
    private(set) var sessionRatings: [(sessionID: UUID, rating: SelfRating)] = []
    private(set) var segmentRatings: [(sessionID: UUID, readingIndex: Int, rating: SelfRating)] = []
    /// What each press said it would begin with (`startFocus(minutes:)`).
    private(set) var startedMinutes: [Int?] = []
    /// Runs while the port is asked whether a session may begin: what changes between a press and its session.
    var beforeAllowing: (() async -> Void)?
    private(set) var calls: [String] = []

    init(defaults: SharedDefaults) {
        ratingMemory = RatingPromptMemory(defaults: defaults)
    }

    func currentSession() async throws -> FocusSessionState? {
        calls.append("currentSession")
        return session
    }

    func startFocus(minutes: Int?) async throws -> FocusSessionState {
        calls.append("startFocus")
        startedMinutes.append(minutes)
        let started = try startResult.get()
        session = started
        return started
    }

    func focusMinutes() async throws -> Int? {
        calls.append("focusMinutes")
        return try minutesResult.get()
    }

    func endFocus() async throws -> (state: FocusSessionState, cost: FocusCost)? {
        calls.append("endFocus")
        return try endResult.get()
    }

    func rateSession(_ rating: SelfRating, sessionID: UUID) async throws {
        calls.append("rateSession")
        sessionRatings.append((sessionID, rating))
        try rateResult.get()
    }

    func rateSegment(sessionID: UUID, readingIndex: Int, rating: SelfRating) async {
        calls.append("rateSegment")
        segmentRatings.append((sessionID, readingIndex, rating))
    }

    @discardableResult
    func remindOfWalks() async -> WalkReminder {
        calls.append("remindOfWalks")
        return walkReminder
    }

    func allowsNewFocusSessions() async -> Bool {
        calls.append("allowsNewFocusSessions")
        await beforeAllowing?()
        return allowsNewSessions
    }
}
