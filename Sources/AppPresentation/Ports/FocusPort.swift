import AppCore
import FocusSession
import Foundation

/// 专注会话（规格 10.5）：开始、结束、自评与分段自评（阶段 6 第 7.1 节、裁定 R-P6-11）。
///
/// 开始不带类型（A1，例外 E1）：首页只有一颗「Start focus」，类型按此刻的状态由会话服务定——识别为运动 → 运动，否则读书，
/// 与组件的按钮同一条规则（`FocusSessionService.start(kind: nil)`）。App Shortcuts 的「开始读书 / 运动专注」带类型，不经这个端口。
@MainActor
public protocol FocusPort: AnyObject {
    /// 进行中，或刚结束、仍在收尾保留期内的会话。
    func currentSession() async throws -> FocusSessionState?
    /// 开始一场专注，类型按此刻的状态定（识别为运动 → 运动，否则读书）。
    func startFocus() async throws -> FocusSessionState
    /// 本人结束；没有进行中的会话为 nil。
    func endFocus() async throws -> (state: FocusSessionState, cost: FocusCost)?
    /// The end sheet's one-tap rating, for the session the sheet is about (`SessionEndSummary.sessionID`): it lands only while
    /// that session is the current one and has ended (`FocusSessionService.rate(_:sessionID:)`), never on a newer session.
    func rateSession(_ rating: SelfRating, sessionID: UUID) async throws
    /// 走动段对刚结束的读段自评（`ExperimentUnitService.segmentRated`，首击为准）。
    func rateSegment(sessionID: UUID, readingIndex: Int, rating: SelfRating) async
    /// "Remind me then" (D-UI-25): asks for notifications and schedules the running session's walks that are still ahead. What was
    /// scheduled at the session's start, before the person had allowed any, the system did not keep.
    func remindOfWalks() async
    /// 锁定或删除进行中时不能开新会话（R-P5-B6）；进行中的照样能结束、自评。
    func allowsNewFocusSessions() async -> Bool
    /// 跳过自评的记忆（App Group），保留期内不再补弹。
    var ratingMemory: RatingPromptMemory { get }
}
