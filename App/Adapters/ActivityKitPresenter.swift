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
///   所以 AppCore 只在成本句到达后才调这里（Task 9 传下）。
/// - `staleDate` 直接取内容里的：读段 / 走动段结束时刻，视图在 `isStale` 时改画下一段（规格 10.5）；for an exercise session, the
///   first weather change ahead if it comes before the timeout (`FocusSessionService.redrawingAtWeatherChange`).
struct ActivityKitPresenter: LiveActivityPresenting {
    private let now: @Sendable () -> Date
    private let logger = Logger(subsystem: "com.longroad.app", category: "live-activity")

    init(now: @escaping @Sendable () -> Date) {
        self.now = now
    }

    func start(sessionID: UUID, content: LiveActivityContent) async throws {
        for previous in Activity<FocusActivityAttributes>.activities where previous.attributes.sessionID != sessionID {
            await previous.end(nil, dismissalPolicy: .immediate)
        }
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
        await activity.end(
            ActivityContent(state: content, staleDate: nil),
            dismissalPolicy: .after(now().addingTimeInterval(retention))
        )
    }

    private static func activity(for sessionID: UUID) -> Activity<FocusActivityAttributes>? {
        Activity<FocusActivityAttributes>.activities.first { $0.attributes.sessionID == sessionID }
    }
}
