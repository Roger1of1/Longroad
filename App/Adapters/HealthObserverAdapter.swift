import AppCore
import Foundation
import HealthKit
import HealthKitSource
import os
import Storage

/// HealthKit 观察者与后台交付的注册（规格 11.5），每次交付交给 `onUpdate`（组合根把它送进**当前**的触发中枢）。
///
/// 不直接捕获某个 `TriggerHub`：档案变化时组合根会重建中枢，捕获旧中枢会让交付继续进旧的编排器与会话服务、并发结算的合并失效。
/// `HealthKitBackgroundDelivery.observers` 已保证每条路径都调 `completionHandler`（once, within `ObserverCompletion.limit` seconds）；本类型只负责持有查询对象
///（`HKObserverQuery` 不持有就会被释放、停止交付）。读权限由组合根按 `HealthReadItem` 一张授权页申请（`HealthKitAuthorizer`）。
///
/// **One adapter per process, executed at launch** (D1, 8 November 2026). HealthKit relaunches the app in the background for a
/// delivery and calls a handler only once a matching observer query has been executed in that process. A background launch
/// connects no UI scene, so the root view's `.task` never runs, and on a locked phone the Health profile cannot be read, so no
/// trigger hub exists either: observers that waited for the hub left such deliveries unanswered, and HealthKit stops sending
/// them after three. The app delegate therefore executes the queries in `application(_:didFinishLaunchingWithOptions:)`, before
/// anything awaits (`executeAtLaunch`), on the process's one health store (`processStore`, also the composition root's).
/// Every delivery goes to `AppEnvironment.healthObserverDelivered`, which builds the composition root on first use and forwards
/// to the current hub; with no hub (locked, no profile) it returns at once, so the completion handler runs within its limit.
/// Background delivery is (re-)enabled only later, once a hub exists (`start`, called by the composition root), so the order
/// rule of research HK-2 holds: the queries run before the registration's round trips.
@MainActor
final class HealthObserverAdapter {
    /// The process's one health store: the observers' and the composition root's (`AppEnvironment.production`). Apple asks for one
    /// long-lived store per app.
    static let processStore = HKHealthStore()
    /// The process's one adapter (`process(store:)`).
    private static var processAdapter: HealthObserverAdapter?

    private let store: HKHealthStore
    private let onUpdate: @Sendable (String) async -> Void
    private let delivery = HealthKitBackgroundDelivery()
    private var queries: [HKObserverQuery] = []
    /// The queries have been executed (`executeQueries`).
    private var executed = false
    /// 已开始注册：`start` 在开后台交付时会挂起，重入的调用不能再开一次。
    private var enabling = false
    private let logger = Logger(subsystem: "com.longroad.app", category: "hk-observer")

    init(store: HKHealthStore, onUpdate: @escaping @Sendable (String) async -> Void) {
        self.store = store
        self.onUpdate = onUpdate
    }

    /// The process's adapter, made on first use: its deliveries go to `AppEnvironment.healthObserverDelivered`. `store` is used
    /// only by the call that makes it (the launch passes `processStore`, as the composition root does).
    static func process(store: HKHealthStore) -> HealthObserverAdapter {
        if let processAdapter { return processAdapter }
        let made = HealthObserverAdapter(store: store) { identifier in
            await AppEnvironment.healthObserverDelivered(identifier)
        }
        processAdapter = made
        return made
    }

    /// The app delegate's launch step (type doc): executes the observer queries at once when this install has observers to
    /// answer. Not in a UI test (`-DVUITest`, which never touches HealthKit or the App Group), not where Health data is unavailable,
    /// and not before onboarding is completed: onboarding's second step asks for the read authorization, and an observer executed
    /// before it is answered may end with "authorization not determined" and would not be executed again in this process (the
    /// foreground path then executes them once the hub exists, as before). Nor while Health is put off ("Look around first",
    /// `HealthConsent`): the same path executes them after "Use my data".
    static func executeAtLaunch() {
        guard UITestScenario.current == nil, HKHealthStore.isHealthDataAvailable() else { return }
        guard let defaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) else { return }
        let preferences = AppPreferences.load(from: SharedDefaults(defaults))
        guard preferences.onboardingCompleted, HealthConsent.admitsHealth(choice: preferences.healthChoice) else { return }
        process(store: processStore).executeQueries()
    }

    /// Executes the observer queries once (later calls do nothing). Synchronous, so the app delegate runs it before launch ends.
    func executeQueries() {
        guard !executed else { return }
        executed = true
        queries = delivery.observers(store: store, onUpdate: onUpdate)
        for query in queries {
            store.execute(query)
        }
        logger.info("已执行 \(self.queries.count) 个 HealthKit 观察者")
    }

    /// 执行观察者（启动时没执行过的话）并开后台交付。重复调用（含挂起期间重入）无副作用。
    /// The observers run first (research HK-2): on a background launch HealthKit calls the matching handlers as soon as their
    /// queries execute, so they should not wait behind the registration's round trips (one per type, kept across launches by the
    /// system, so re-enabling here only refreshes it).
    func start() async {
        executeQueries()
        guard !enabling else { return }
        enabling = true
        do {
            try await delivery.enable(store: store)
        } catch {
            logger.error("后台交付注册失败：\(String(describing: error), privacy: .public)")
        }
    }
}
