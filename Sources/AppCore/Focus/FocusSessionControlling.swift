import FocusSession
import Foundation

/// 会话入口的抽象：组件按钮与 Live Activity 的 intent（app 进程）经它开始、结束、自评。生产是 `FocusSessionService`；
/// 测试注入假对象，断言「无会话时开始、有会话时结束」（阶段 3 计划 Task 14 测试清单）。
public protocol FocusSessionControlling: Sendable {
    func currentSession() async throws -> FocusSessionState?
    func start(kind: FocusKind?, rhythm: Rhythm?, route: WidgetReloadRoute) async throws -> FocusSessionState
    func end(reason: EndReason, route: WidgetReloadRoute) async throws -> (state: FocusSessionState, cost: FocusCost)?
    /// Rates the current session if it has ended and, when `sessionID` is given, is that session; otherwise throws
    /// `AppCoreError.noSession`.
    func rate(_ rating: SelfRating, sessionID: UUID?) async throws
    /// 组件按钮这次什么都不改时，把组件刷新到真实状态（不计预算）。
    func refreshWidgetForButton() async
}

extension FocusSessionService: FocusSessionControlling {}
