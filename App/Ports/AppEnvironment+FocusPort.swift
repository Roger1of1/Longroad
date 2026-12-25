import AppCore
import AppPresentation
import FocusSession
import Foundation

/// 阶段 6 第 7.1 节：组合根遵守 `FocusPort`。只转发给会话服务与实验单元服务（`allowsNewFocusSessions` 在
/// `AppEnvironment+Entitlement.swift`）。
extension AppEnvironment: FocusPort {

    func currentSession() async throws -> FocusSessionState? {
        try await focus.currentSession()
    }

    /// 首页的专注按钮（A1，例外 E1）：不带类型，由会话服务按此刻的识别结果定（与组件按钮的 `FocusToggle` 同一条规则）；
    /// 预算内的刷新路线（app 内开始算今天的一次，同改前）。
    func startFocus(minutes: Int?) async throws -> FocusSessionState {
        try await focus.start(saidMinutes: minutes)
    }

    /// The UI tests' canned days (`uiTestReadouts`) are not in the store: there the button names the length their hill stands for, so that a
    /// steep day's screenshot does not say a flat day's minutes. A session those tests start has that first stretch, and the store's,
    /// a flat day's, after it.
    func focusMinutes() async throws -> Int? {
        #if DEBUG
        if let canned = Self.uiTestReadouts {
            return Rhythm.standard(for: WalkRhythmToday.statusTier(for: canned.snapshot.base.slopeTier)).readingMinutes
        }
        #endif
        return try await focus.focusMinutes()
    }

    func endFocus() async throws -> (state: FocusSessionState, cost: FocusCost)? {
        try await focus.end(reason: .user)
    }

    func rateSession(_ rating: SelfRating, sessionID: UUID) async throws {
        try await focus.rate(rating, sessionID: sessionID)
    }

    /// 走动段对刚结束的读段自评（裁定 R-P6-11）：实验单元服务按（会话，读段序号）落，首击为准。
    func rateSegment(sessionID: UUID, readingIndex: Int, rating: SelfRating) async {
        await experiments.segmentRated(sessionID: sessionID, readingIndex: readingIndex, rating: rating, at: now())
    }

    /// The person answers the system's own question first; a refusal there leaves nothing to schedule, which the scheduler only logs.
    /// An older refusal (from before a Delete All Data) the system does not ask about again: the way out is Settings' own
    /// (`NotificationConsent.settingsAction`), and the person counts as not asked.
    func remindOfWalks() async -> WalkReminder {
        if NotificationConsent.settingsAction(for: await notificationPermission()) == .openSystemSettings { return .refused }
        await requestNotificationAuthorization()
        do {
            try await focus.remindOfWalks()
        } catch {
            logger.error("Scheduling the session's walks after the permission failed: \(String(describing: error), privacy: .public)")
        }
        return .asked
    }

    var ratingMemory: RatingPromptMemory {
        RatingPromptMemory(defaults: defaults)
    }
}
