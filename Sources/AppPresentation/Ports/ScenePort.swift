import AppCore
import Foundation
import Ingestion
import SceneEngine

/// 主场景屏读的东西（阶段 6 第 7.1 节）：最新快照、首跑状态、通知落点。
@MainActor
public protocol ScenePort: AnyObject {
    /// 每完成一次触发 2 加一：场景屏据此重读快照。
    var sceneRevision: Int { get }
    /// 点开急性 / 周报通知留下的落点（裁定 R-P6-12；R3 改写过的急性通知是改写后的一版）；没有为 nil。
    var pendingLanding: NotificationLanding? { get }
    /// 库里最新一行场景快照（解码后）；还没有为 nil。
    func latestSceneSnapshot() async throws -> SceneSnapshot?
    /// 首次回填走到哪一步；还没判定为 nil（裁定 R-P6-24 的首跑状态）。
    func backfillPhase() async -> BackfillProgress.Phase?
    /// 取走落点（场景屏读到后调，不再重复显示）。
    func consumeLanding()
    func recordNotificationFeedback(notificationID: String, useful: Bool) async
}
