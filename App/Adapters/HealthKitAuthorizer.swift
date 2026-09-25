import Foundation
import HealthKit
import HealthKitSource
import os

/// `HealthAuthorizing` 的生产实现：一张授权页申请档案三项 + 场景与结算读的全部类型（`toShare: []`，只读）。阶段 6 Task 3 由
/// `AppEnvironment.requestHealthAuthorizationOnce` / `healthAuthorizationRequested` 原样搬出，行为不变。
struct HealthKitAuthorizer: HealthAuthorizing {
    /// nil = 设备不支持健康数据。
    let store: HKHealthStore?
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "app-environment")

    init(store: HKHealthStore?) {
        self.store = store
    }

    /// 一张授权页申请的全部读权限：档案三项 + 场景与结算读的类型。
    static var readTypes: Set<HKObjectType> {
        HealthKitProfileReader.readTypes.union(HealthObserverAdapter.readTypes)
    }

    func requestAuthorization() async {
        guard let store else { return }
        do {
            try await store.requestAuthorization(toShare: [], read: Self.readTypes)
        } catch {
            logger.error("HealthKit 读权限申请失败：\(String(describing: error), privacy: .public)")
        }
    }

    func authorizationRequested() async -> Bool? {
        guard let store else { return nil }
        do {
            let status = try await store.statusForAuthorizationRequest(toShare: [], read: Self.readTypes)
            return status == .unnecessary
        } catch {
            logger.notice("查询 HealthKit 授权请求状态失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
