import Foundation
import HealthKit
import HealthKitSource
import os

/// HealthKit 观察者与后台交付的注册（规格 11.5），每次交付交给 `onUpdate`（组合根把它送进**当前**的触发中枢）。
///
/// 不直接捕获某个 `TriggerHub`：档案变化时组合根会重建中枢，捕获旧中枢会让交付继续进旧的编排器与会话服务、并发结算的合并失效。
/// `HealthKitBackgroundDelivery.observers` 已保证每条路径都调 `completionHandler`（`defer`）；本类型只负责持有查询对象
///（`HKObserverQuery` 不持有就会被释放、停止交付）。读权限由组合根与档案三项合在一张授权页里申请。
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
    private let onUpdate: @Sendable (String) async -> Void
    private let delivery = HealthKitBackgroundDelivery()
    private var queries: [HKObserverQuery] = []
    /// 已开始注册：`start` 在开后台交付时会挂起，重入的调用不能再建一套查询。
    private var started = false
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "hk-observer")

    init(store: HKHealthStore, onUpdate: @escaping @Sendable (String) async -> Void) {
        self.store = store
        self.onUpdate = onUpdate
    }

    /// 开后台交付并执行观察者。重复调用（含挂起期间重入）无副作用。
    func start() async {
        guard !started else { return }
        started = true
        do {
            try await delivery.enable(store: store)
        } catch {
            logger.error("后台交付注册失败：\(String(describing: error), privacy: .public)")
        }
        queries = delivery.observers(store: store, onUpdate: onUpdate)
        for query in queries {
            store.execute(query)
        }
        logger.info("已执行 \(self.queries.count) 个 HealthKit 观察者")
    }
}
