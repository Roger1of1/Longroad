import FocusSession
import Foundation
import os

/// 组件上唯一的按钮（规格 10.5 开始表第一行、10.6 家族表）：`ToggleFocusIntent` 在 app 进程执行时的决策与执行。
///
/// **按钮显示什么就做什么，状态已变则只刷新**：intent 带着按下那一刻按钮上的字（`buttonShowsEnd`）。组件画面可能落后于真实状态——
/// 运动会话被活动识别自动收尾了、组件还显示「结束」；或会话开始时快照没写成、组件还显示「开始」。照「翻转」执行会在前一种情况
/// 替本人开一场他没要的读书会话，所以：
///
/// | 按钮上的字 | 真实状态 | 动作 |
/// |---|---|---|
/// | 开始专注 | 没有会话 / 已结束 / 已过兜底还没收尾 | 开始（`kind: nil`：识别为运动则运动会话，否则读书；过兜底的旧会话由 `start` 先收尾） |
/// | 开始专注 | 进行中（兜底之前） | 不动，只把组件刷新到真实状态（换成「结束」） |
/// | 结束专注 | 进行中（含已过兜底还没收尾） | 结束（`.user`） |
/// | 结束专注 | 没有会话 / 已结束 | 不动，只刷新组件（换成「开始」） |
///
/// reload 走 `WidgetReloadRoute.widgetButton`：按钮 intent 带来的刷新不计预算（规格 10.6）。
public enum FocusToggle {

    public enum Action: Sendable, Equatable {
        case start
        case end
        case none
    }

    public static func action(buttonShowsEnd: Bool, current: FocusSessionState?, now: Date) -> Action {
        let unended = current.map { !$0.isEnded } ?? false
        if buttonShowsEnd {
            return unended ? .end : .none
        }
        let activeBeforeTimeout = current.map { !$0.isEnded && now < $0.timeoutDate } ?? false
        return activeBeforeTimeout ? .none : .start
    }

    /// 读当前会话、按 `action` 执行，返回做了什么。开始时撞上并发开始（`sessionAlreadyActive`）按「不动」处理。
    @discardableResult
    public static func perform(buttonShowsEnd: Bool, on focus: some FocusSessionControlling, now: Date) async throws -> Action {
        let action = action(buttonShowsEnd: buttonShowsEnd, current: try await focus.currentSession(), now: now)
        switch action {
        case .start:
            do {
                _ = try await focus.start(kind: nil, rhythm: nil, route: .widgetButton)
            } catch AppCoreError.sessionAlreadyActive {
                Logger(subsystem: "com.thinkspace.dualvitals", category: "focus")
                    .notice("组件按钮开始专注时已有会话进行中（并发开始），只刷新组件")
                await focus.refreshWidgetForButton()
                return .none
            }
        case .end:
            _ = try await focus.end(reason: .user, route: .widgetButton)
        case .none:
            await focus.refreshWidgetForButton()
        }
        return action
    }
}
