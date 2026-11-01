import FocusSession
import Foundation

/// Live Activity 的抽象（规格 10.5「Live Activity」）。生产实现是 app target 的 `ActivityKitPresenter`；AppCore 不 import ActivityKit。
///
/// ActivityKit 的约束由 `FocusSessionService` 在协议之上遵守：`end` 之后不能再 `update`，所以收尾时先 `update` 已结束内容，
/// 等成本句算出（心率桶到齐）再 `end`——`end` 带的内容就是最终画面，`retention` 秒后系统撤下（规格 10.5 收尾状态保留 15 分钟）。
public protocol LiveActivityPresenting: Sendable {
    /// 请求一个新的 Live Activity。用户关了 Live Activity、或系统拒绝时抛错；服务记日志不中断会话。
    func start(sessionID: UUID, content: LiveActivityContent) async throws
    /// 更新内容；没有对应活动或已结束时无副作用。
    func update(sessionID: UUID, content: LiveActivityContent) async
    /// 结束并保留 `retention` 秒后撤下。No effect when there is no such activity or it has ended already (an ended card keeps the
    /// content it ended with).
    func end(sessionID: UUID, content: LiveActivityContent, retention: TimeInterval) async
    /// Ends every Longroad Live Activity that does not belong to `sessionID` (nil: every one) at once, whatever its state (WG-1,
    /// 1 November 2026). `start` does this first (one focus card at a time), and `FocusSessionService` calls it when it loads its
    /// session after a relaunch, so no card outlives the session it shows: spec 10.5 shows the activity only during a session and
    /// its end state, and ActivityKit would otherwise keep a card it was never told to end for eight hours, then up to four more
    /// on the Lock Screen.
    func endAll(except sessionID: UUID?) async
}
