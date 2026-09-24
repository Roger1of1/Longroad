import FocusSession
import Foundation
import VitalsCore

/// 会话的「起身走走」通知计划（规格 10.5「按转换时刻预约本地通知，时间敏感级别；一次会话 ≤ 8 条」）：
/// 每个走动段起点一条，按时间序取前 8（与 `FocusSessionMachine.transitionTimes` 同一组时刻）；运动会话没有。文案是占位（Task 15 定）。
///
/// 正文「走 N 分钟」的 N 是**该走动段自己的**分钟数（阶段 4 Task 8）：实验会话每对节奏可以不同（规格 9.2），不能再用会话的
/// 第一对节奏；被 3 小时兜底截短的末段按截短后的长度（那一刻真正要走的）。段长是整分钟（预排边界都在「起点 + 整分钟」上）。
public enum NotificationPlan {

    /// 文案按 `language`（阶段 5 copy-en；会话服务构造时收的语言）。
    public static func requests(for state: FocusSessionState, language: CopyLanguage) -> [NotificationRequestSpec] {
        let walks = state.plannedSegments.filter { $0.kind == .walking }.prefix(FocusConstants.notificationCap)
        return walks.enumerated().map { index, walk in
            NotificationRequestSpec(
                id: id(sessionID: state.id, index: index),
                at: walk.start,
                title: AppCoreConstants.Notification.walkTitle.text(language),
                body: AppCoreConstants.Notification.walkBody.text(language, ["minutes": String(minutes(walk))]),
                isTimeSensitive: true
            )
        }
    }

    /// 两句（目录测试核对两种语言齐全、占位符配对）。
    public static let catalog: [CopyEntry] = [
        CopyEntry("notification.walk.title", AppCoreConstants.Notification.walkTitle),
        CopyEntry("notification.walk.body", AppCoreConstants.Notification.walkBody),
    ]

    /// 走动段的整分钟数（至少 1）。
    private static func minutes(_ walk: Segment) -> Int {
        max(1, Int(walk.minutes.rounded()))
    }

    /// 结束时取消用：与 `requests(for:)` 同一批 id。
    public static func ids(for state: FocusSessionState) -> [String] {
        state.plannedSegments.filter { $0.kind == .walking }.prefix(FocusConstants.notificationCap).indices.map {
            id(sessionID: state.id, index: $0)
        }
    }

    static func id(sessionID: UUID, index: Int) -> String {
        AppCoreConstants.Notification.walkIDPrefix + sessionID.uuidString + "." + String(index)
    }
}
