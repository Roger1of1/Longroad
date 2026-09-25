import AppCore
import FocusSession
import Foundation

/// 专注会话（规格 10.5）：开始、结束、自评与分段自评（阶段 6 第 7.1 节、裁定 R-P6-11）。
@MainActor
public protocol FocusPort: AnyObject {
    /// 进行中，或刚结束、仍在收尾保留期内的会话。
    func currentSession() async throws -> FocusSessionState?
    func startFocus(_ kind: FocusKind) async throws -> FocusSessionState
    /// 本人结束；没有进行中的会话为 nil。
    func endFocus() async throws -> (state: FocusSessionState, cost: FocusCost)?
    func rateSession(_ rating: SelfRating) async throws
    /// 走动段对刚结束的读段自评（`ExperimentUnitService.segmentRated`，首击为准）。
    func rateSegment(sessionID: UUID, readingIndex: Int, rating: SelfRating) async
    /// 锁定或删除进行中时不能开新会话（R-P5-B6）；进行中的照样能结束、自评。
    func allowsNewFocusSessions() async -> Bool
    /// 跳过自评的记忆（App Group），保留期内不再补弹。
    var ratingMemory: RatingPromptMemory { get }
}
