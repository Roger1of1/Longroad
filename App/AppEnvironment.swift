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

/// 组合根：持有存储、HealthKit 入口、场景服务、专注会话服务，与随档案重建的引擎服务、结算编排器、触发中枢、后台刷新。
///
/// 档案（`UserProfile`）从 HealthKit 的性别 / 生日 + 设置页的自述项合成，年龄量化到整年
/// （`UserProfileBuilder`，承接清单第一节第 5 条）；`EngineService.profile` / `seed` 都是 `let`，
/// 档案变化时引擎服务、年龄服务、编排器、触发中枢、后台刷新一起重建（`apply(_:)`）；场景服务与会话服务不依赖档案，只建一次，
/// 重建不丢会话的内存状态。种子首次生成后持久化到 App Group 的 UserDefaults（`EngineSeed`），此后永不改变。
///
/// 启动分两半：`shared()` 只做不碰 HealthKit 的装配（容器、存储、服务）与解锁监听，立即返回；依赖 HealthKit 的一半（读档案 → 建引擎 →
/// 刷来源缓存 → 注册观察者）由各入口经 `HealthReadinessGate` 按需补齐——锁屏的 BG 冷启动读不到 HealthKit 时不把它定成「档案缺失」，
/// 解锁（触发 3）、回前台（触发 2）或下一次后台刷新再试。HealthKit 读权限（档案三项 + 场景与结算读的类型）合在一张授权页里，
/// 只在前台第一次申请；通知授权与后台刷新提交放到首屏之后的独立任务里，不挡首屏与首次结算。
///
/// 生产组合走 `production(now:calendar:)`：App Group 容器三步（容器 URL → 专用目录 → 排除备份）→
/// `VitalsSchema.container(at:)` → schema 标记（Task 10）→ `VitalsStore`。`init` 只收现成的依赖，
/// 便于以后注入假对象。阶段 3 Task 12：`AgeService` / `LifeTableRegion.table` / `UserDefaultsRequestBudgetStore` 接进编排器，
/// `SceneService` + `ReloadBudget`、`TriggerHub`、`FocusSessionService`、`BackgroundRefreshRunner` 与五个框架适配器在这里组合。
@Observable @MainActor
final class AppEnvironment {
    /// 经期回看窗口（天）。裁定值，规格未给：约 6 个周期，够取中位数又不至于拉进一年前的记录。
    static let menstrualLookbackDays = 180

    /// 一张授权页申请的全部 HealthKit 读权限：档案三项 + 场景与结算读的类型。
    static var healthReadTypes: Set<HKObjectType> {
        HealthKitProfileReader.readTypes.union(HealthObserverAdapter.readTypes)
    }

    /// 进程内唯一实例：前台 `.task` 与 BGTask 处理器都经这里拿，谁先到谁建（BG 唤醒时 UI 场景可能根本不存在）。
    private static var sharedInstance: AppEnvironment?

    /// 进程内唯一实例。只做不碰 HealthKit 的装配与解锁监听；建不起来（App Group 缺失）抛错且不缓存失败，下一次调用重试。
    static func shared() throws -> AppEnvironment {
        if let sharedInstance { return sharedInstance }
        let built = try production()
        built.startLifecycleObservation()
        sharedInstance = built
        return built
    }

    let store: VitalsStore
    let health: HealthKitSource
    let scene: SceneService
    let reloadBudget: ReloadBudget
    /// 会话服务不依赖档案：只建一次，档案重建不丢 Live Activity 与收尾的内存状态。
    let focus: FocusSessionService
    /// 档案；nil = 缺性别或生日，或还没读到（见 `needsProfile`）。
    private(set) var profile: UserProfile?
    /// 依赖 HealthKit 的一半已完成（档案已读、来源缓存已刷、观察者已注册）。
    private(set) var healthReady = false
    /// 档案缺性别或生日：app 屏显示「请在健康 app 设置生日与性别」，引擎不跑。只在真正读过档案之后成立——锁屏读不到不算缺失。
    var needsProfile: Bool { healthReady && profile == nil }

    /// profile 变化时重建（`EngineService.profile` 是 `let`）。装配引用不是视图状态，不进观察。
    @ObservationIgnored private(set) var engine: EngineService?
    @ObservationIgnored private(set) var coordinator: SettlementCoordinator?
    @ObservationIgnored private(set) var hub: TriggerHub?
    @ObservationIgnored private(set) var backgroundRefresh: BackgroundRefreshRunner?

    @ObservationIgnored private let whoop: any WhoopReading
    @ObservationIgnored private let profileReader: HealthKitProfileReader
    @ObservationIgnored private let healthStore: HKHealthStore?
    @ObservationIgnored private let defaults: SharedDefaults
    @ObservationIgnored private let notifications: UserNotificationScheduler
    @ObservationIgnored private let backgroundScheduler: any BackgroundTaskScheduling
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let healthGate = HealthReadinessGate { UIApplication.shared.isProtectedDataAvailable }
    @ObservationIgnored private var observers: HealthObserverAdapter?
    @ObservationIgnored private var authorization: Task<Void, Never>?
    @ObservationIgnored private var deferredStartupScheduled = false
    @ObservationIgnored private var lifecycleTask: Task<Void, Never>?
    @ObservationIgnored private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "app-environment")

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
        self.notifications = notifications
        self.backgroundScheduler = backgroundScheduler
        self.now = now
        self.calendar = calendar
        reloadBudget = ReloadBudget(defaults: defaults, now: now, calendar: calendar)
        let scene = SceneService(
            store: store, health: health, reloader: reloader, budget: reloadBudget,
            defaults: defaults, now: now, calendar: calendar,
            protectedDataAvailable: { await MainActor.run { UIApplication.shared.isProtectedDataAvailable } }
        )
        self.scene = scene
        focus = FocusSessionService(
            store: store, scene: scene, health: health, activity: activityPresenter,
            notifications: notifications, now: now, idGenerator: { UUID() }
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

    // MARK: - 入口

    /// 触发 2：前台（`scenePhase == .active`，含首屏）。第一次先申请 HealthKit 读权限（一张授权页），再补齐依赖 HealthKit 的一半，
    /// 然后结算与刷新；通知授权与后台刷新提交放到独立任务里，不挡首屏与首次结算。
    func appBecameActive() async {
        await requestHealthAuthorizationOnce()
        await ensureHealthReady()
        scheduleDeferredStartupWork()
        await hub?.appBecameActive()
    }

    /// BGTask 处理器入口（`DualVitalsApp` 注册时绑定）。不申请权限；锁屏冷启动读不到 HealthKit 时引擎未就绪，也要提交下一次，链不能断。
    ///
    /// 以闸门此刻是否就绪为准，不只看 `backgroundRefresh` 在不在：`prepareHealth` 可能已 `apply`（中枢与后台刷新都建好了）、
    /// 却在刷来源缓存时撞上锁屏而返回 false——带着空的来源缓存照跑结算，Apple 日聚合抛 `sourceCacheNotReady`，落下一条降级结算。
    /// 已就绪的热进程在锁屏时唤醒，由 `TriggerHub.backgroundRefresh` 静默退出。
    func runBackgroundRefresh() async -> Bool {
        // 前台正在等用户点授权页时（首次启动），先等它：授权前读档案只会读到错误。
        if let authorization { await authorization.value }
        let ready = await ensureHealthReady()
        guard ready, let backgroundRefresh else {
            logger.notice("依赖 HealthKit 的一半未就绪（档案缺失、锁屏冷启动或来源缓存没刷上），后台刷新跳过；重新提交下一次")
            await BackgroundRefreshRunner.submitNext(scheduler: backgroundScheduler, store: store, now: now, calendar: calendar)
            return false
        }
        return await backgroundRefresh.run()
    }

    /// 组件按钮 / Live Activity 的 intent 入口（`FocusIntentHandler`）：intent 在 app 进程执行，可能是后台冷启动（没有 UI 场景、
    /// 没走触发 2）。会话开始写的场景快照要读日内桶、收尾的成本四量要读心率桶，两者都要来源缓存——先补齐依赖 HealthKit 的一半。
    /// 不申请权限、不结算、不刷新场景；前台正在等授权页时先等它。锁屏读不到时照常往下走（会话照开，快照写不成只记日志，解锁后触发 3 补）。
    func prepareForIntent() async {
        if let authorization { await authorization.value }
        await ensureHealthReady()
    }

    // MARK: - 依赖 HealthKit 的一半

    /// 一张授权页申请全部读权限（每个进程只在前台申请一次；已授权过系统直接返回）。并发进来的等同一个请求。
    private func requestHealthAuthorizationOnce() async {
        if let authorization {
            await authorization.value
            return
        }
        guard let healthStore else { return }
        let logger = self.logger
        let task = Task {
            do {
                try await healthStore.requestAuthorization(toShare: [], read: Self.healthReadTypes)
            } catch {
                logger.error("HealthKit 读权限申请失败：\(String(describing: error), privacy: .public)")
            }
        }
        authorization = task
        await task.value
    }

    /// 补齐依赖 HealthKit 的一半；返回此刻是否就绪（闸门的判定）。
    @discardableResult
    private func ensureHealthReady() async -> Bool {
        let ready = await healthGate.ensureReady { [weak self] in
            await self?.prepareHealth() ?? false
        }
        if ready, !healthReady {
            healthReady = true
        }
        return ready
    }

    /// 读档案 → 建引擎、年龄服务、编排器、触发中枢与后台刷新（档案缺失时这些保持 nil）→ 刷来源缓存 → 注册观察者。全部成功返回 true。
    /// 观察者的注册（开后台交付约 7 次 IPC + 执行查询）放进独立任务，不挡首屏与首次结算；它首次执行时的即时交付由触发中枢合并。
    ///
    /// 性别 / 生日读不到（未填、未授权）是档案缺失；撞上锁屏（`errorDatabaseInaccessible`）不是——返回 false，不 apply，稍后再读。
    /// 经期查询失败只是周期项为 nil（锁屏同样稍后再读）。来源缓存刷不上也返回 false：之后的日内桶、锻炼、Apple 日聚合都要它。
    private func prepareHealth() async -> Bool {
        var sex: Sex?
        var dateOfBirth: DateComponents?
        do {
            sex = try profileReader.biologicalSex()
            dateOfBirth = try profileReader.dateOfBirthComponents()
        } catch let error as HKError where error.code == .errorDatabaseInaccessible {
            logger.notice("受保护数据不可读（锁屏），档案稍后再读")
            return false
        } catch {
            logger.error("读取性别 / 生日失败，档案缺失：\(String(describing: error), privacy: .public)")
        }

        var cycleLength: Double?
        do {
            cycleLength = try await profileReader.menstrualCycleLengthDays(lookbackDays: Self.menstrualLookbackDays)
        } catch let error as HKError where error.code == .errorDatabaseInaccessible {
            logger.notice("受保护数据不可读（锁屏），经期稍后再读")
            return false
        } catch {
            logger.notice("读取经期记录失败，周期项按无记录处理：\(String(describing: error), privacy: .public)")
        }

        let settings = ProfileSettings.load(from: defaults.defaults)
        let built = UserProfileBuilder.profile(
            sex: sex, dateOfBirth: dateOfBirth, settings: settings,
            menstrualCycleLengthDays: cycleLength, on: now(), calendar: calendar
        )
        apply(built, settings: settings)

        do {
            try await health.refreshSourceCache()
        } catch {
            logger.error("来源缓存刷新失败，稍后再试：\(String(describing: error), privacy: .public)")
            return false
        }
        Task { await self.startObserversIfNeeded() }
        return true
    }

    /// 有触发中枢（档案齐全）才注册观察者：没有引擎时后台交付只会白白唤醒 app。适配器只建一次，交付经闭包送进**当前**中枢。
    private func startObserversIfNeeded() async {
        guard hub != nil, let healthStore else { return }
        let adapter: HealthObserverAdapter
        if let observers {
            adapter = observers
        } else {
            adapter = HealthObserverAdapter(store: healthStore) { [weak self] identifier in
                await self?.healthObserverFired(identifier)
            }
            observers = adapter
        }
        await adapter.start()
    }

    private func healthObserverFired(_ identifier: String) async {
        await hub?.healthObserverFired(identifier: identifier)
    }

    /// 首屏之后的一次性工作：通知授权（首次启动要等用户点完弹窗）与后台刷新提交（14 天睡眠 fetch + submit）。
    private func scheduleDeferredStartupWork() {
        guard !deferredStartupScheduled else { return }
        deferredStartupScheduled = true
        let notifications = self.notifications
        let backgroundRefresh = self.backgroundRefresh
        Task {
            await notifications.requestAuthorization()
            await backgroundRefresh?.submitNext()
        }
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
            backgroundRefresh = nil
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
        let hub = TriggerHub(coordinator: coordinator, scene: scene, health: health, focus: focus, now: now)
        self.hub = hub
        backgroundRefresh = BackgroundRefreshRunner(scheduler: backgroundScheduler, hub: hub, store: store, now: now, calendar: calendar)
        // 性别与年龄是个人健康信息，按 os_log 默认的 private 落日志。
        logger.info("引擎已就绪：\(newProfile.sex.rawValue)，\(Int(newProfile.ageYears)) 岁")
    }

    /// 触发 3：解锁后（`protectedDataDidBecomeAvailableNotification`）先补齐锁屏时没做成的依赖 HealthKit 的一半，再结算与刷新。
    private func startLifecycleObservation() {
        guard lifecycleTask == nil else { return }
        lifecycleTask = Task { [weak self] in
            let notifications = NotificationCenter.default.notifications(named: UIApplication.protectedDataDidBecomeAvailableNotification)
            for await _ in notifications {
                guard let self else { return }
                await self.ensureHealthReady()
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
