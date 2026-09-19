import FocusSession
import Foundation

/// 会话的「起身走走」通知计划（规格 10.5「按转换时刻预约本地通知，时间敏感级别；一次会话 ≤ 8 条」）：
/// 每个走动段起点一条，按时间序取前 8（`FocusSessionMachine.transitionTimes`）；运动会话没有。文案是占位（Task 15 定）。
public enum NotificationPlan {

    public static func requests(for state: FocusSessionState) -> [NotificationRequestSpec] {
        FocusSessionMachine.transitionTimes(state).enumerated().map { index, at in
            NotificationRequestSpec(
                id: id(sessionID: state.id, index: index),
                at: at,
                title: AppCoreConstants.Notification.walkTitle,
                body: AppCoreConstants.Notification.walkBodyPrefix + String(state.rhythm.walkingMinutes) + AppCoreConstants.Notification.walkBodySuffix,
                isTimeSensitive: true
            )
        }
    }

    /// 结束时取消用：与 `requests(for:)` 同一批 id。
    public static func ids(for state: FocusSessionState) -> [String] {
        requests(for: state).map(\.id)
    }

    static func id(sessionID: UUID, index: Int) -> String {
        AppCoreConstants.Notification.walkIDPrefix + sessionID.uuidString + "." + String(index)
    }
}
