import AppCore
import AppPresentation
import Foundation
import Ingestion
import Observation
import SceneEngine

/// 假场景端口：快照（与它是不是未结算时写的）、回填进度记录、今天的步数细节、落点可编排；`consumeLanding` 取走落点，反馈逐条记下。
@Observable @MainActor
final class FakeScenePort: ScenePort {
    var sceneRevision = 0
    var pendingLanding: NotificationLanding?
    var snapshotResult: Result<SceneSnapshot?, any Error> = .success(nil)
    /// 最新快照是还没有任何结算时写的（T36）。
    var snapshotIsUnsettled = false
    var progress: BackfillProgress?
    /// The first day's probe (not in `calls`: older tests count the reads they expect).
    var history: NightHistorySummary?
    var detail: SceneTodayDetail?
    private(set) var feedback: [(notificationID: String, useful: Bool)] = []
    private(set) var calls: [String] = []

    func latestSceneSnapshot() async throws -> SceneSnapshot? {
        calls.append("latestSceneSnapshot")
        return try snapshotResult.get()
    }

    /// Runs between the two reads of the picture: what a view would see there.
    @ObservationIgnored var betweenPictureReads: (() -> Void)?

    func latestSceneSnapshotIsUnsettled() async throws -> Bool {
        calls.append("latestSceneSnapshotIsUnsettled")
        betweenPictureReads?()
        return try snapshotResult.get() != nil && snapshotIsUnsettled
    }

    /// Runs before each answer about the reading: a day that goes on while the model asks.
    @ObservationIgnored var beforeProgress: (() -> Void)?

    func backfillProgress() async -> BackfillProgress? {
        calls.append("backfillProgress")
        beforeProgress?()
        return progress
    }

    /// Runs while the probe is asked.
    @ObservationIgnored var duringHistory: (@MainActor () async -> Void)?

    func nightHistory() async -> NightHistorySummary? {
        await duringHistory?()
        return history
    }

    func todayDetail() async -> SceneTodayDetail? {
        calls.append("todayDetail")
        return detail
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
