import ActivityKit
import AppCore
import FocusSession
import Foundation
import os

/// `LiveActivityPresenting` 的生产实现（规格 10.5「Live Activity」）。无状态：每次按 `sessionID` 从
/// `Activity<FocusActivityAttributes>.activities` 找活动（`Activity` 未标注 Sendable，不存进 actor；系统自己持有它们，
/// app 被杀后重启也找得回）。
///
/// - `start`：`Activity.request`；用户关闭了 Live Activity 时抛 `ActivityKitPresenterError.disabled`，会话照常（服务只记日志）。
///   Every other Longroad activity is ended first, `.immediate`: one focus card at a time, so a finished session's card (up for
///   15 minutes with its rating figures) is not left stacked under the new one.
/// - `update`：找不到活动无副作用。
/// - `end`：`dismissalPolicy: .after(now + retention)`——收尾内容（成本句 + 自评按钮）保留 15 分钟；ActivityKit 之后不能再 update，
///   所以 AppCore 只在成本句到达后才调这里（Task 9 传下）。Only a card that is still running (`.active` or `.stale`) is ended: one
///   that has ended keeps its content and dismissal date, so the service's relaunch reconciliation can name an ended session's
///   card without redrawing it (WG-1).
/// - `endAll(except:)` (WG-1): every other card ends at once, `.immediate`, whatever its state; `start` and the service's relaunch
///   reconciliation use it.
/// - `staleDate` 直接取内容里的：读段 / 走动段结束时刻，视图在 `isStale` 时改画下一段（规格 10.5）；for an exercise session, the
///   first weather change ahead if it comes before the timeout (`FocusSessionService.redrawingAtWeatherChange`).
struct ActivityKitPresenter: LiveActivityPresenting {
    private let now: @Sendable () -> Date
    private let logger = Logger(subsystem: "com.longroad.app", category: "live-activity")

    init(now: @escaping @Sendable () -> Date) {
        self.now = now
    }

    func start(sessionID: UUID, content: LiveActivityContent) async throws {
        await endAll(except: sessionID)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            throw ActivityKitPresenterError.disabled
        }
        _ = try Activity.request(
            attributes: FocusActivityAttributes(sessionID: sessionID),
            content: ActivityContent(state: content, staleDate: content.staleDate)
        )
    }

    func update(sessionID: UUID, content: LiveActivityContent) async {
        guard let activity = Self.activity(for: sessionID) else {
            logger.notice("没有会话 \(sessionID.uuidString, privacy: .public) 的 Live Activity，跳过 update")
            return
        }
        await activity.update(ActivityContent(state: content, staleDate: content.staleDate))
    }

    func end(sessionID: UUID, content: LiveActivityContent, retention: TimeInterval) async {
        guard let activity = Self.activity(for: sessionID) else { return }
        let state = activity.activityState
        guard state == .active || state == .stale else {
            logger.debug("会话 \(sessionID.uuidString, privacy: .public) 的 Live Activity 已结束，不再 end")
            return
        }
        await activity.end(
            ActivityContent(state: content, staleDate: nil),
            dismissalPolicy: .after(now().addingTimeInterval(retention))
        )
    }

    func endAll(except sessionID: UUID?) async {
        for activity in Activity<FocusActivityAttributes>.activities where activity.attributes.sessionID != sessionID {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private static func activity(for sessionID: UUID) -> Activity<FocusActivityAttributes>? {
        Activity<FocusActivityAttributes>.activities.first { $0.attributes.sessionID == sessionID }
    }
}
