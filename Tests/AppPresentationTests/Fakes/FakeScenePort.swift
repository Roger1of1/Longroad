import AppCore
import AppPresentation
import Foundation
import Ingestion
import Observation
import SceneEngine

/// 假场景端口：快照、回填阶段、落点可编排；`consumeLanding` 取走落点，反馈逐条记下。
@Observable @MainActor
final class FakeScenePort: ScenePort {
    var sceneRevision = 0
    var pendingLanding: NotificationLanding?
    var snapshotResult: Result<SceneSnapshot?, any Error> = .success(nil)
    var phase: BackfillProgress.Phase?
    private(set) var feedback: [(notificationID: String, useful: Bool)] = []
    private(set) var calls: [String] = []

    func latestSceneSnapshot() async throws -> SceneSnapshot? {
        calls.append("latestSceneSnapshot")
        return try snapshotResult.get()
    }

    func backfillPhase() async -> BackfillProgress.Phase? {
        calls.append("backfillPhase")
        return phase
    }

    func consumeLanding() {
        calls.append("consumeLanding")
        pendingLanding = nil
    }

    func recordNotificationFeedback(notificationID: String, useful: Bool) async {
        calls.append("recordNotificationFeedback")
        feedback.append((notificationID, useful))
    }
}
