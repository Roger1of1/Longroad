import AppCore
import AppPresentation
import Foundation
import Ingestion
import SceneEngine

/// 阶段 6 第 7.1 节：组合根遵守 `ScenePort`。只转发；通知落点（`pendingLanding`）Task 1 恒 nil，Task 9 实现。
extension AppEnvironment: ScenePort {

    var pendingLanding: NotificationLanding? {
        nil
    }

    /// 库里最新一行场景快照，解码后返回；还没有为 nil。
    func latestSceneSnapshot() async throws -> SceneSnapshot? {
        guard let row = try await store.latestSceneSnapshot() else { return nil }
        return try SceneSnapshotCodec.decode(row.payload)
    }

    /// 首次回填走到哪一步（场景屏的首跑状态，裁定 R-P6-24）；还没判定为 nil。
    func backfillPhase() async -> BackfillProgress.Phase? {
        await backfill.progress()?.phase
    }

    func consumeLanding() {}
}
