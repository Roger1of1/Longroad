import AppCore
import Foundation
import HealthKit
import HealthKitSource
import os

/// HealthKit 观察者与后台交付的注册（规格 11.5），回调交给 `TriggerHub.healthObserverFired`。
///
/// `HealthKitBackgroundDelivery.observers` 已保证每条路径都调 `completionHandler`（`defer`）；本类型只负责持有查询对象
///（`HKObserverQuery` 不持有就会被释放、停止交付）与申请读权限。
actor HealthObserverAdapter {
    /// 场景与结算读的全部类型（档案三项在 `HealthKitProfileReader.readTypes`）。
    static var readTypes: Set<HKObjectType> {
        [
            HKQuantityType(.heartRate),
            HKQuantityType(.stepCount),
            HKQuantityType(.appleStandTime),
            HKQuantityType(.walkingSpeed),
            HKQuantityType(.vo2Max),
            HKQuantityType(.restingHeartRate),
            HKCategoryType(.sleepAnalysis),
            HKObjectType.workoutType(),
        ]
    }

    private let store: HKHealthStore
    private let hub: TriggerHub
    private let delivery = HealthKitBackgroundDelivery()
    private var queries: [HKObserverQuery] = []
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "hk-observer")

    init(store: HKHealthStore, hub: TriggerHub) {
        self.store = store
        self.hub = hub
    }

    /// 申请读权限（规格 11.5「授权时请求完整历史」由系统对话框决定；只给有限历史时冷启动期延长）。
    func requestAuthorization() async throws {
        try await store.requestAuthorization(toShare: [], read: Self.readTypes)
    }

    /// 开后台交付并执行观察者。重复调用无副作用（已在跑就不再建）。
    func start() async {
        guard queries.isEmpty else { return }
        do {
            try await delivery.enable(store: store)
        } catch {
            logger.error("后台交付注册失败：\(String(describing: error), privacy: .public)")
        }
        let hub = self.hub
        queries = delivery.observers(store: store) { identifier in
            await hub.healthObserverFired(identifier: identifier)
        }
        for query in queries {
            store.execute(query)
        }
        logger.info("已执行 \(self.queries.count) 个 HealthKit 观察者")
    }
}
