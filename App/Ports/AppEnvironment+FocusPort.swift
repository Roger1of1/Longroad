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

    func startFocus(_ kind: FocusKind) async throws -> FocusSessionState {
        try await focus.start(kind: kind)
    }

    func endFocus() async throws -> (state: FocusSessionState, cost: FocusCost)? {
        try await focus.end(reason: .user)
    }

    func rateSession(_ rating: SelfRating) async throws {
        try await focus.rate(rating)
    }

    /// 走动段对刚结束的读段自评（裁定 R-P6-11）：实验单元服务按（会话，读段序号）落，首击为准。
    func rateSegment(sessionID: UUID, readingIndex: Int, rating: SelfRating) async {
        await experiments.segmentRated(sessionID: sessionID, readingIndex: readingIndex, rating: rating, at: now())
    }

    var ratingMemory: RatingPromptMemory {
        RatingPromptMemory(defaults: defaults)
    }
}
