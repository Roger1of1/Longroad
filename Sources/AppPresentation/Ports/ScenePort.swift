import AppCore
import Foundation
import Ingestion
import SceneEngine

/// 主场景屏读的东西（阶段 6 第 7.1 节）：最新快照、首跑状态、通知落点；Field Notebook 起另有回填进度记录与今天的步数细节（例外 E3、E5）。
@MainActor
public protocol ScenePort: AnyObject {
    /// 每完成一次触发 2 加一：场景屏据此重读快照。
    var sceneRevision: Int { get }
    /// 点开急性 / 周报通知留下的落点（裁定 R-P6-12；R3 改写过的急性通知是改写后的一版）；没有为 nil。
    var pendingLanding: NotificationLanding? { get }
    /// 库里最新一行场景快照（解码后）；还没有为 nil。
    func latestSceneSnapshot() async throws -> SceneSnapshot?
    /// 库里最新一行场景快照是不是还没有任何结算时写的（T36 起没有结算也画，那一行挂 `AppCoreConstants.Scene.unsettledCycleID`）；
    /// 没有快照为 false。场景屏据「没有已结算的快照」判首跑（例外 E3：T36 之后「没有快照」已经到不了）。
    /// On the scene Home also true on the first day while the only settled picture is of a day long over (`AppCore.FirstDayPicture`): the
    /// first run goes on until there is one of the person's own days.
    func latestSceneSnapshotIsUnsettled() async throws -> Bool
    /// 首次回填的进度记录（阶段、各类资源拉到哪、白天聚合处理了几天）；还没判定为 nil。首跑那一句与随回填填满的细线读它
    ///（A11，例外 E3：替换只给阶段的 `backfillPhase()`；裁定 R-P6-24 的首跑状态仍按其中的阶段）。
    func backfillProgress() async -> BackfillProgress?
    /// What the watch already holds (UI plan lane 3; the probe the onboarding's last page read, read only): Home's first-run page
    /// and line say the same as that page from it (`FirstPictureOutlook`). nil while it cannot answer.
    func nightHistory() async -> NightHistorySummary?
    /// 今天的步数、5 分钟桶、步速、按此刻步速推到睡前的步数、步数上限、习惯入睡与天气时刻表右端（例外 E5，`SceneService.todayDetail(at:)`，
    /// 只读）；设备锁定或读库失败为 nil。
    func todayDetail() async -> SceneTodayDetail?
    /// 取走落点（场景屏读到后调，不再重复显示）。
    func consumeLanding()
    func recordNotificationFeedback(notificationID: String, useful: Bool) async
}
