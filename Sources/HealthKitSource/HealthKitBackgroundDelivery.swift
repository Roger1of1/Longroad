#if canImport(HealthKit)
import Foundation
import HealthKit
import os

/// 注册后台交付与观察者。
///
/// 三条硬规则：
/// 1. 每个 observer 的**所有分支**都必须调用 `completionHandler`，
///    否则系统退避 3 次后永久停止向本 app 交付。Called once, within `ObserverCompletion.limit` seconds of the delivery
///    (`ObserverCompletion`), not after the whole pipeline.
/// 2. 设备锁定时 HealthKit 存储加密，后台被唤醒也可能读不到，此时静默退出不重试。
/// 3. 用户强杀 app 后系统不再后台唤醒，直到用户手动打开 app。
public struct HealthKitBackgroundDelivery: Sendable {
    private let logger = Logger(subsystem: "com.longroad.app", category: "hk-background")

    public init() {}

    public func enable(store: HKHealthStore) async throws {
        for entry in BackgroundDeliveryPlan.entries {
            guard let type = Self.sampleType(entry.identifier) else { continue }
            do {
                try await store.enableBackgroundDelivery(
                    for: type, frequency: Self.frequency(entry.frequency)
                )
            } catch {
                // 单个类型失败不应阻断其余注册。
                logger.error(
                    "后台交付注册失败 \(entry.identifier, privacy: .public)：\(String(describing: error), privacy: .public)"
                )
            }
        }
        // 不再用的类型（`BackgroundDeliveryPlan.retiredIdentifiers`）：系统里的登记跨启动保留，之前开过的要显式关掉。
        for identifier in BackgroundDeliveryPlan.retiredIdentifiers {
            guard let type = Self.sampleType(identifier) else { continue }
            do {
                try await store.disableBackgroundDelivery(for: type)
            } catch {
                logger.notice("关闭不再用的后台交付失败 \(identifier, privacy: .public)：\(String(describing: error), privacy: .public)")
            }
        }
    }

    /// 返回创建好的观察者，调用方负责持有并 `store.execute`。
    public func observers(
        store: HKHealthStore,
        onUpdate: @escaping @Sendable (String) async -> Void
    ) -> [HKObserverQuery] {
        BackgroundDeliveryPlan.entries.compactMap { entry in
            guard let type = Self.sampleType(entry.identifier) else { return nil }
            return HKObserverQuery(sampleType: type, predicate: nil) { _, completionHandler, error in
                // 每条路径都必须调用 completionHandler，包括出错路径。
                if let error {
                    self.logger.error(
                        "观察者错误 \(entry.identifier, privacy: .public)：\(String(describing: error), privacy: .public)"
                    )
                    completionHandler()
                    return
                }
                // HKObserverQueryCompletionHandler 是 HealthKit 未标注 Sendable 的
                // 普通闭包类型，Swift 6 严格并发下不能直接把它捕获进 Task 的
                // sending 闭包（"risks causing data races"）。用一个
                // @unchecked Sendable 的薄包装转移所有权，行为与直接调用等价：
                // 系统只会在这一条 observer 回调里调用一次 completionHandler，
                // 不存在真实的并发访问。
                //
                // The handler is called when `onUpdate` returns or after `ObserverCompletion.limit` seconds, whichever comes
                // first, exactly once (29 October 2026): it used to wait for the whole pipeline with no limit, and an app
                // suspended before calling it gets its deliveries backed off. `onUpdate` runs on in its own task.
                let box = CompletionHandlerBox(completionHandler)
                ObserverCompletion.run(work: { await onUpdate(entry.identifier) }, complete: { box.call() })
            }
        }
    }

    private static func sampleType(_ identifier: String) -> HKSampleType? {
        switch identifier {
        case "sleepAnalysis": HKCategoryType(.sleepAnalysis)
        case "vo2Max": HKQuantityType(.vo2Max)
        case "stepCount": HKQuantityType(.stepCount)
        case "restingHeartRate": HKQuantityType(.restingHeartRate)
        case "heartRate": HKQuantityType(.heartRate)
        case "walkingSpeed": HKQuantityType(.walkingSpeed)
        case "workoutType": HKSampleType.workoutType()
        default: nil
        }
    }

    private static func frequency(_ frequency: DeliveryFrequency) -> HKUpdateFrequency {
        switch frequency {
        case .immediate: .immediate
        case .hourly: .hourly
        case .daily: .daily
        case .weekly: .weekly
        }
    }
}

/// 把 HealthKit 未标注 Sendable 的 `HKObserverQueryCompletionHandler`
/// 包一层，好安全地转移进 `Task`。系统对每次 observer 回调只调用一次，
/// 不存在真实并发访问，`@unchecked Sendable` 在这里是安全的。
private final class CompletionHandlerBox: @unchecked Sendable {
    private let handler: HKObserverQueryCompletionHandler

    init(_ handler: @escaping HKObserverQueryCompletionHandler) {
        self.handler = handler
    }

    func call() {
        handler()
    }
}
#endif
