import Experiment
import FocusSession
import Foundation
import VitalsCore

/// 会话的「起身走走」通知计划（规格 10.5「按转换时刻预约本地通知，时间敏感级别；一次会话 ≤ 8 条」）：
/// 每个走动段起点一条，按时间序取前 8（与 `FocusSessionMachine.transitionTimes` 同一组时刻）；运动会话没有。文案是占位（Task 15 定）。
///
/// 正文「走 N 分钟」的 N 是**该走动段自己的**分钟数（阶段 4 Task 8）：实验会话每对节奏可以不同（规格 9.2），不能再用会话的
/// 第一对节奏；被 3 小时兜底截短的末段按截短后的长度（那一刻真正要走的）。段长是整分钟（预排边界都在「起点 + 整分钟」上）。
///
/// 一键自评（阶段 7 Task 8，裁定 R-P7-9；阶段 6 裁定 R-P6-11 的通知入口）：走动段 k 紧跟读段 k，id 的序号就是读段序号；读段 k 的
/// 提示决定抽中（`PromptDecision.prompted`）时这条通知带走动类别（`walkCategoryID`：五个后台自评动作，app target 注册），否则没有类别。
public enum NotificationPlan {

    /// 文案按 `language`（阶段 5 copy-en；会话服务构造时收的语言）。`promptedReadings`：提示决定抽中的读段序号（会话服务从本场计划的
    /// 单元取）；缺省为空 = 没有一键自评（没有实验通路的会话服务与 3.1.0 逐位相同）。
    public static func requests(
        for state: FocusSessionState, language: CopyLanguage, promptedReadings: Set<Int> = []
    ) -> [NotificationRequestSpec] {
        let walks = state.plannedSegments.filter { $0.kind == .walking }.prefix(FocusConstants.notificationCap)
        return walks.enumerated().map { index, walk in
            NotificationRequestSpec(
                id: id(sessionID: state.id, index: index),
                at: walk.start,
                title: AppCoreConstants.Notification.walkTitle.text(language),
                body: AppCoreConstants.Notification.walkBody.text(language, ["minutes": String(minutes(walk))]),
                isTimeSensitive: true,
                categoryID: promptedReadings.contains(index) ? AppCoreConstants.Notification.walkCategoryID : nil
            )
        }
    }

    /// 本场计划里提示决定抽中的读段序号（`FocusSessionService` 开会话时据计划的单元算，交给 `requests`）。
    public static func promptedReadings(_ units: [ExperimentUnit]) -> Set<Int> {
        Set(units.filter { $0.promptDecision?.prompted == true }.map(\.readingIndex))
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
