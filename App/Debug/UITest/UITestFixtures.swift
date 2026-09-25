#if DEBUG
import AppCore
import Foundation
import ModelEngine
import SceneEngine
import SceneRendering
import Storage
import VitalsCore

/// UI 测试的夹具（裁定 R-P6-17）：按场景给交易表，往临时库里写一张场景快照（`SceneSamples.parameters`，经 `SceneSnapshotCodec`）
/// 与一条已送出的周报（`notificationSent`）。WHOOP 桩没有数据、库里没有结算，场景服务不会用新快照盖掉夹具（没有结算就不写快照）。
enum UITestFixtures {

    /// 试用在 20 天前开始（14 天试用已结束）。
    static let expiredTrialAge: TimeInterval = 20 * 86_400
    /// 解锁在 30 天前买的。
    static let unlockAge: TimeInterval = 30 * 86_400
    /// 夹具周报的通知 id（`weekly.<周序号>` 的形状）。
    static let weeklyNotificationID = AppCoreConstants.Notification.weeklyIDPrefix + "1"

    static func transactions(for scenario: UITestScenario, at now: Date) -> [EntitlementTransaction] {
        switch scenario {
        case .fresh:
            []
        case .lockedExpired:
            [ScriptedPurchaseStore.transaction(.trial, id: 1, purchasedAt: now.addingTimeInterval(-expiredTrialAge))]
        case .unlocked, .unlockedWithHistory:
            [ScriptedPurchaseStore.transaction(.unlock, id: 2, purchasedAt: now.addingTimeInterval(-unlockAge))]
        }
    }

    /// 按场景写库：`lockedExpired` 与 `unlockedWithHistory` 有快照，后者另有周报。
    static func seed(_ scenario: UITestScenario, store: VitalsStore, at now: Date) async throws {
        switch scenario {
        case .fresh, .unlocked:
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

    /// 一张普通的画：缓坡、晴、走在半路（`SceneSamples` 的样例参数，不另造数值）。
    static func snapshot(at now: Date) -> SceneSnapshot {
        SceneSnapshot(
            base: SceneSamples.parameters(slope: .gentle, position: 0.45, projectedPosition: 0.7, weather: .clear, posture: .walking),
            generatedAt: now, weatherTimeline: [], postureTimeline: [], eveningEntryAt: nil, ageLineUntil: nil, eveningSubtitle: nil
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
