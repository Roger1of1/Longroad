import AgeEngine
import AppCore
import Foundation
import HealthKit
import HealthKitSource
import Ingestion
import ModelEngine
import Observation
import os
import Storage
import SwiftData
import UIKit
import WhoopClient

/// 组合根：持有存储、HealthKit 入口、引擎档案、场景服务与四个 actor（引擎服务、结算编排器、触发中枢、专注会话服务）。
///
/// 档案（`UserProfile`）从 HealthKit 的性别 / 生日 + 设置页的自述项合成，年龄量化到整年
/// （`UserProfileBuilder`，承接清单第一节第 5 条）；`EngineService.profile` / `seed` 都是 `let`，
/// 档案变化时引擎服务、年龄服务、编排器、触发中枢、会话服务一起重建（`apply(_:)`）。种子首次生成后持久化到 App Group 的
/// UserDefaults（`EngineSeed`），此后永不改变。
///
/// 生产组合走 `production(now:calendar:)`：App Group 容器三步（容器 URL → 专用目录 → 排除备份）→
/// `VitalsSchema.container(at:)` → schema 标记（Task 10）→ `VitalsStore`。`init` 只收现成的依赖，
/// 便于以后注入假对象。阶段 3 Task 12：`AgeService` / `LifeTableRegion.table` / `UserDefaultsRequestBudgetStore` 接进编排器，
/// `SceneService` + `ReloadBudget`、`TriggerHub`、`FocusSessionService`、`BackgroundRefreshRunner` 与五个框架适配器在这里组合。
@Observable @MainActor
final class AppEnvironment {
    /// 经期回看窗口（天）。裁定值，规格未给：约 6 个周期，够取中位数又不至于拉进一年前的记录。
    static let menstrualLookbackDays = 180

    /// 进程内唯一实例：前台 `.task` 与 BGTask 处理器都经这里拿，谁先到谁建（BG 唤醒时 UI 场景可能根本不存在）。
    private static var sharedInstance: AppEnvironment?
    private static var sharedBootstrap: Task<AppEnvironment, any Error>?

    static func shared(now: @escaping @Sendable () -> Date = { Date() }, calendar: Calendar = .current) async throws -> AppEnvironment {
        if let sharedInstance { return sharedInstance }
        if let sharedBootstrap { return try await sharedBootstrap.value }
        let task = Task<AppEnvironment, any Error> { @MainActor in
            let built = try AppEnvironment.production(now: now, calendar: calendar)
            await built.bootstrap()
            sharedInstance = built
            return built
        }
        sharedBootstrap = task
        return try await task.value
    }

    let store: VitalsStore
    let health: HealthKitSource
    let scene: SceneService
    let reloadBudget: ReloadBudget
    private(set) var profile: UserProfile?
    /// profile 变化时重建（`EngineService.profile` 是 `let`）。
    private(set) var engine: EngineService?
    private(set) var coordinator: SettlementCoordinator?
    private(set) var hub: TriggerHub?
    private(set) var focus: FocusSessionService?
    private(set) var backgroundRefresh: BackgroundRefreshRunner?
    /// 档案缺性别或生日：app 屏显示「请在健康 app 设置生日与性别」，引擎不跑。
    var needsProfile = false

    private let whoop: any WhoopReading
    private let profileReader: HealthKitProfileReader
    private let healthStore: HKHealthStore?
    private let defaults: SharedDefaults
    private let activityPresenter: any LiveActivityPresenting
    private let notifications: UserNotificationScheduler
    private let backgroundScheduler: any BackgroundTaskScheduling
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private var observers: HealthObserverAdapter?
    private var lifecycleTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "app-environment")

    init(
        store: VitalsStore,
        health: HealthKitSource,
        healthStore: HKHealthStore?,
        whoop: any WhoopReading,
        profileReader: HealthKitProfileReader,
        defaults: SharedDefaults,
        reloader: any WidgetReloading,
        activityPresenter: any LiveActivityPresenting,
        notifications: UserNotificationScheduler,
        backgroundScheduler: any BackgroundTaskScheduling,
        now: @escaping @Sendable () -> Date,
        calendar: Calendar
    ) {
        self.store = store
        self.health = health
        self.healthStore = healthStore
        self.whoop = whoop
        self.profileReader = profileReader
        self.defaults = defaults
        self.activityPresenter = activityPresenter
        self.notifications = notifications
        self.backgroundScheduler = backgroundScheduler
        self.now = now
        self.calendar = calendar
        reloadBudget = ReloadBudget(defaults: defaults, now: now, calendar: calendar)
        scene = SceneService(
            store: store, health: health, reloader: reloader, budget: reloadBudget,
            defaults: defaults, now: now, calendar: calendar
        )
    }

    /// 生产组合。App Group 容器拿不到（entitlement 缺失或标识符配错）直接抛错，不退回无保护路径
    /// （`VitalsStoreLocation` 的原则）。
    static func production(
        now: @escaping @Sendable () -> Date = { Date() },
        calendar: Calendar = .current
    ) throws -> AppEnvironment {
        // 三步：容器 URL → 专用子目录（目录级排除 iCloud 备份）→ 开库 → 主文件与 WAL/SHM 逐文件补一道。
        // 逐文件那一步放在开库之后：文件在 `container(at:)` 之前还不存在，`excludeFromBackup(at:)` 对不存在的
        // 文件是跳过，先调等于没调。iOS 模拟器上目录级标志不会传播到之后新建文件的 `isExcludedFromBackup`
        // 属性（`VitalsStoreLocationTests` 在模拟器上红），所以这第二道在 iOS 上不是可有可无的。
        let containerURL = try VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier)
        let storeURL = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerURL)
        let container = try VitalsSchema.container(at: storeURL)
        try VitalsStoreLocation.excludeFromBackup(at: storeURL)
        // 迁移完成后写 schema 标记（Task 10）：widget 的只读容器先比对标记再开库，不让 SwiftData 在 widget 进程里推断迁移。
        try VitalsStoreLocation.writeSchemaMarker(
            inStoreDirectory: storeURL.deletingLastPathComponent(), version: VitalsSchema.schema.version
        )

        guard let groupDefaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) else {
            throw AppEnvironmentError.appGroupDefaultsUnavailable(identifier: VitalsSchema.appGroupIdentifier)
        }

        let healthStore = HKHealthStore()
        let session = WhoopSession(credentials: KeychainCredentialStore(), now: now)
        return AppEnvironment(
            store: VitalsStore(modelContainer: container),
            health: HealthKitSource(querying: HealthKitQuerying(store: healthStore, calendar: calendar)),
            healthStore: healthStore,
            whoop: WhoopAPIAdapter(api: WhoopAPI(tokenProvider: session)),
            profileReader: HealthKitProfileReader(store: healthStore, now: now, calendar: calendar),
            defaults: SharedDefaults(groupDefaults),
            reloader: WidgetCenterReloader(),
            activityPresenter: ActivityKitPresenter(now: now),
            notifications: UserNotificationScheduler(calendar: calendar),
            backgroundScheduler: BackgroundTaskAdapter(),
            now: now,
            calendar: calendar
        )
    }

    /// 读档案 → 建引擎、年龄服务、编排器、触发中枢与会话服务；档案缺失时全部保持 nil 并置 `needsProfile`。
    /// 之后申请其余 HealthKit 读权限、刷新来源缓存、注册观察者、申请通知权限、提交下一次后台刷新、监听前台 / 解锁。
    ///
    /// 性别 / 生日读不到（未填、未授权）与经期查询失败分开处理：前者档案缺失，后者只是周期项为 nil。
    func bootstrap() async {
        do {
            try await profileReader.requestAuthorization()
        } catch {
            logger.error("HealthKit 档案授权请求失败：\(String(describing: error), privacy: .public)")
        }

        var sex: Sex?
        var dateOfBirth: DateComponents?
        do {
            sex = try profileReader.biologicalSex()
            dateOfBirth = try profileReader.dateOfBirthComponents()
        } catch {
            logger.error("读取性别 / 生日失败，档案缺失：\(String(describing: error), privacy: .public)")
        }

        var cycleLength: Double?
        do {
            cycleLength = try await profileReader.menstrualCycleLengthDays(lookbackDays: Self.menstrualLookbackDays)
        } catch {
            logger.notice("读取经期记录失败，周期项按无记录处理：\(String(describing: error), privacy: .public)")
        }

        let settings = ProfileSettings.load(from: defaults.defaults)
        let built = UserProfileBuilder.profile(
            sex: sex, dateOfBirth: dateOfBirth, settings: settings,
            menstrualCycleLengthDays: cycleLength, on: now(), calendar: calendar
        )
        apply(built, settings: settings)
        await startServices()
    }

    /// 触发 2：前台（`scenePhase == .active`）。
    func appBecameActive() async {
        await hub?.appBecameActive()
    }

    /// BGTask 处理器入口（`DualVitalsApp` 注册时绑定）。触发中枢还没建（档案缺失）时也要提交下一次，链不能断。
    func runBackgroundRefresh() async -> Bool {
        guard let backgroundRefresh else {
            logger.notice("引擎未就绪，后台刷新跳过；重新提交下一次")
            let runner = BackgroundRefreshRunner(
                scheduler: backgroundScheduler,
                hub: TriggerHub(coordinator: IdleSettlement(), scene: scene, health: health, now: now),
                store: store, now: now, calendar: calendar
            )
            await runner.submitNext()
            return false
        }
        return await backgroundRefresh.run()
    }

    // MARK: - 私有

    /// 档案不变则不重建：重建会丢掉几个 actor 里的在飞状态。
    private func apply(_ newProfile: UserProfile?, settings: ProfileSettings) {
        guard newProfile != profile || engine == nil else { return }
        profile = newProfile
        guard let newProfile else {
            engine = nil
            coordinator = nil
            hub = nil
            focus = nil
            backgroundRefresh = nil
            needsProfile = true
            logger.notice("档案缺性别或生日，引擎不启动")
            return
        }
        let seed = EngineSeed.loadOrCreate(defaults: defaults.defaults) { UInt64.random(in: .min ... .max) }
        let engine = EngineService(
            store: store, profile: newProfile, seed: seed, now: now,
            anchorProvider: anchorProvider(for: newProfile)
        )
        self.engine = engine
        let summaries = HealthKitSummaryAdapter(source: health, now: now)
        let age: (any AgeSettling)?
        do {
            age = AgeService(
                store: store, profile: newProfile, settings: settings,
                lifeTable: try LifeTableRegion.table(settings: settings, locale: .current),
                health: summaries, calendar: calendar
            )
        } catch {
            // 内置寿命表缺失是资源级故障：结算退回骨架（微生命 0、「校准中」），不让 app 起不来。
            logger.error("寿命表加载失败，年龄结算退回骨架：\(String(describing: error), privacy: .public)")
            age = nil
        }
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: summaries, engine: engine, age: age,
            budgetStore: UserDefaultsRequestBudgetStore(defaults: defaults.defaults),
            now: now, calendar: calendar
        )
        self.coordinator = coordinator
        let focus = FocusSessionService(
            store: store, scene: scene, health: health, activity: activityPresenter,
            notifications: notifications, now: now, idGenerator: { UUID() }
        )
        self.focus = focus
        let hub = TriggerHub(coordinator: coordinator, scene: scene, health: health, focus: focus, now: now)
        self.hub = hub
        backgroundRefresh = BackgroundRefreshRunner(scheduler: backgroundScheduler, hub: hub, store: store, now: now, calendar: calendar)
        needsProfile = false
        // 性别与年龄是个人健康信息，按 os_log 默认的 private 落日志。
        logger.info("引擎已就绪：\(newProfile.sex.rawValue)，\(Int(newProfile.ageYears)) 岁")
    }

    /// HealthKit 权限与来源缓存、观察者、通知权限、后台刷新提交、前台 / 解锁监听。都是尽力而为：任一步失败记日志继续。
    private func startServices() async {
        if let healthStore, let hub {
            let adapter = observers ?? HealthObserverAdapter(store: healthStore, hub: hub)
            observers = adapter
            do {
                try await adapter.requestAuthorization()
            } catch {
                logger.error("HealthKit 读权限申请失败：\(String(describing: error), privacy: .public)")
            }
        }
        do {
            try await health.refreshSourceCache()
        } catch {
            logger.error("来源缓存刷新失败：\(String(describing: error), privacy: .public)")
        }
        await observers?.start()
        await notifications.requestAuthorization()
        await backgroundRefresh?.submitNext()
        startLifecycleObservation()
    }

    /// 触发 3：解锁后（`protectedDataDidBecomeAvailableNotification`）重跑一次结算。
    private func startLifecycleObservation() {
        guard lifecycleTask == nil else { return }
        lifecycleTask = Task { [weak self] in
            let notifications = NotificationCenter.default.notifications(named: UIApplication.protectedDataDidBecomeAvailableNotification)
            for await _ in notifications {
                guard let self else { return }
                await self.hub?.protectedDataAvailable()
            }
        }
    }

    /// 月经锚点来源（阶段 3 Task 2）：女性且有经期记录的档案才有——每次引擎运行前查 HealthKit 最近
    /// `menstrualLookbackDays` 天的经期起点，周期长度取档案值。其它档案 nil（引擎按无锚点运行）。
    private func anchorProvider(for profile: UserProfile) -> EngineService.AnchorProvider? {
        guard profile.sex == .female, let cycleLength = profile.menstrualCycleLengthDays else { return nil }
        let health = health
        let now = now
        let calendar = calendar
        let lookbackDays = Self.menstrualLookbackDays
        return {
            let end = now()
            let start = calendar.date(byAdding: .day, value: -lookbackDays, to: end) ?? end
            let starts = try await health.menstrualPeriodStarts(from: start, to: end)
            return MenstrualAnchor(periodStarts: starts, cycleLengthDays: cycleLength)
        }
    }
}
