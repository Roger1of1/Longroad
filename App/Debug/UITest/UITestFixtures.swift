#if DEBUG
import AppCore
import Foundation
import ModelEngine
import SceneEngine
import SceneRendering
import Storage
import VitalsCore

/// UI 测试的夹具（裁定 R-P6-17）：按场景给交易表，往临时库里写一张场景快照（`SceneSamples.parameters`，经 `SceneSnapshotCodec`）
/// 与一条已送出的周报（`notificationSent`）。T36 起没有结算也画：放行时前台的场景刷新会写一张未结算的快照、盖掉这张夹具（锁定时流水线
/// 不跑，夹具留着）；要画面与读数稳定的首页场景不经库，由样例来源答（`UITestReadouts`，D-UI-10 第 22 条），这里只给它们解锁交易。
enum UITestFixtures {

    /// The yearly plan's free trial started 20 days ago (its two weeks ended six days ago; cancelled, so nothing renewed).
    static let expiredTrialAge: TimeInterval = 20 * 86_400
    /// The lifetime purchase was bought 30 days ago.
    static let unlockAge: TimeInterval = 30 * 86_400
    /// 夹具周报的通知 id（`weekly.<周序号>` 的形状）。
    static let weeklyNotificationID = AppCoreConstants.Notification.weeklyIDPrefix + "1"

    static func transactions(for scenario: UITestScenario, at now: Date) -> [EntitlementTransaction] {
        switch scenario {
        case .fresh:
            []
        case .lockedExpired:
            [ScriptedPurchaseStore.transaction(
                .yearly, id: 1, purchasedAt: now.addingTimeInterval(-expiredTrialAge),
                expiresAt: now.addingTimeInterval(-expiredTrialAge + ScriptedPurchaseStore.trialLength), trial: true
            )]
        case .unlocked, .unlockedWithHistory, .homeCalibrated, .homeBodyAgeCalibrating, .homeFirstRun, .homeFirstRunPainted, .homeAppleWatchOnly, .homeSteepRain,
             .homeLongValues, .homeOldTimer, .homeGoDownhill:
            [ScriptedPurchaseStore.transaction(.lifetime, id: 2, purchasedAt: now.addingTimeInterval(-unlockAge))]
        case .subscribedTrial:
            [ScriptedPurchaseStore.transaction(
                .yearly, id: 3, purchasedAt: now.addingTimeInterval(-runningTrialAge),
                expiresAt: now.addingTimeInterval(-runningTrialAge + ScriptedPurchaseStore.trialLength), trial: true
            )]
        }
    }

    /// The running free trial of `subscribedTrial` started three days ago.
    static let runningTrialAge: TimeInterval = 3 * 86_400

    /// 按场景写库：`lockedExpired` 与 `unlockedWithHistory` 有快照，后者另有周报；首页场景不写（样例来源答）。
    static func seed(_ scenario: UITestScenario, store: VitalsStore, at now: Date) async throws {
        switch scenario {
        case .fresh, .unlocked, .subscribedTrial, .homeCalibrated, .homeBodyAgeCalibrating, .homeFirstRun, .homeFirstRunPainted, .homeAppleWatchOnly,
             .homeSteepRain, .homeLongValues, .homeOldTimer, .homeGoDownhill:
            return
        case .lockedExpired:
            try await saveSnapshot(store: store, at: now)
        case .unlockedWithHistory:
            try await saveSnapshot(store: store, at: now)
            try await store.appendEvent(
                cycleID: "", kind: AppCoreConstants.Notification.sentEventKind,
                detail: try CanonicalJSON.encode(weeklyRecord(at: now)), at: now
            )
        }
    }

    /// 一张普通的画：Steady 的平地、晴、走在半路（`SceneSamples` 的样例参数，不另造数值）。Since LP4 Step C (SceneEngine 3.11.0) it carries
    /// a steady energy estimated from the body (no answer today), so the Energy entry reads "Steady energy · Estimated" and the
    /// figure keeps the Steady vector it drew before: the picture of every scenario is unchanged.
    static func snapshot(at now: Date) -> SceneSnapshot {
        let sample = SceneSamples.parameters(slope: .steady, position: 0.45, projectedPosition: 0.7, weather: .clear, posture: .walking)
        let energy = CurrentEnergyInputs(
            reports: [], knownSleepStarts: [], horizon: now.addingTimeInterval(12 * 3_600),
            predicted: [SpiritTransition(at: now.addingTimeInterval(-4 * 3_600), band: .steady)]
        )
        let reading: SpiritReading = energy.drawnReading(at: now)
        let base = SceneParameters(
            slopeTier: sample.slopeTier, position: sample.position, projectedPosition: sample.projectedPosition, weather: sample.weather,
            body: sample.body, spirit: reading.spirit, posture: sample.posture, keyframePhase: sample.keyframePhase, sketch: sample.sketch,
            figureOpacity: sample.figureOpacity, subtitle: sample.subtitle, ageLine: sample.ageLine, sceneVersion: sample.sceneVersion,
            spiritReading: reading
        )
        return SceneSnapshot(
            base: base, generatedAt: now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil,
            eveningSubtitle: nil, currentEnergyInputs: energy
        )
    }

    /// 一小时前送出的周报：长期层，睡眠静息心率回落。
    static func weeklyRecord(at now: Date) -> NotificationRecord {
        NotificationRecord(
            id: weeklyNotificationID, kind: .weekly, cycleID: nil, dayIndex: nil, deliverAt: now.addingTimeInterval(-3_600),
            channel: .push,
            facts: NotificationFacts(
                layer: .longTerm, featureKey: FeatureKey.sleepRHR.rawValue, worsening: false, consecutiveNights: nil, windowWeeks: 8,
                cause: nil, action: nil
            )
        )
    }

    private static func saveSnapshot(store: VitalsStore, at now: Date) async throws {
        let payload = try SceneSnapshotCodec.encode(snapshot(at: now))
        try await store.saveSceneSnapshot(SceneSnapshotSnapshot(cycleID: "uitest", generatedAt: now, reason: "uitest", payload: payload))
    }
}
#endif
