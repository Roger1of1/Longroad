import Foundation
import HealthKit
import HealthKitSource
import Ingestion
import ModelEngine
import Observation
import os
import Storage
import SwiftData
import WhoopClient

/// 组合根：持有存储、HealthKit 入口、引擎档案与两个 actor（引擎服务、结算编排器）。
///
/// 档案（`UserProfile`）从 HealthKit 的性别 / 生日 + 设置页的自述项合成，年龄量化到整年
/// （`UserProfileBuilder`，承接清单第一节第 5 条）；`EngineService.profile` / `seed` 都是 `let`，
/// 档案变化时整个引擎服务与编排器一起重建（`apply(_:)`）。种子首次生成后持久化到 App Group 的
/// UserDefaults（`EngineSeed`），此后永不改变。
///
/// 生产组合走 `production(now:calendar:)`：App Group 容器三步（容器 URL → 专用目录 → 排除备份）→
/// `VitalsSchema.container(at:)` → schema 标记（Task 10）→ `VitalsStore`。`init` 只收现成的依赖，
/// 便于以后注入假对象。
@Observable @MainActor
final class AppEnvironment {
    /// 经期回看窗口（天）。裁定值，规格未给：约 6 个周期，够取中位数又不至于拉进一年前的记录。
    /// Task 12 建 `AppCoreConstants` 时搬过去。
    static let menstrualLookbackDays = 180

    let store: VitalsStore
    let health: HealthKitSource
    private(set) var profile: UserProfile?
    /// profile 变化时重建（`EngineService.profile` 是 `let`）。
    private(set) var engine: EngineService?
    private(set) var coordinator: SettlementCoordinator?
    /// 档案缺性别或生日：app 屏显示「请在健康 app 设置生日与性别」，引擎不跑。
    var needsProfile = false

    private let whoop: any WhoopReading
    private let profileReader: HealthKitProfileReader
    private let defaults: UserDefaults
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "app-environment")

    init(
        store: VitalsStore,
        health: HealthKitSource,
        whoop: any WhoopReading,
        profileReader: HealthKitProfileReader,
        defaults: UserDefaults,
        now: @escaping @Sendable () -> Date,
        calendar: Calendar
    ) {
        self.store = store
        self.health = health
        self.whoop = whoop
        self.profileReader = profileReader
        self.defaults = defaults
        self.now = now
        self.calendar = calendar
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
        // TODO(Task 10): 迁移完成后在这里写 schema 标记文件（`VitalsStoreLocation.writeSchemaMarker`），
        // widget 的只读容器先比对标记再开库，不让 SwiftData 在 widget 进程里推断迁移。

        guard let defaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) else {
            throw AppEnvironmentError.appGroupDefaultsUnavailable(identifier: VitalsSchema.appGroupIdentifier)
        }

        let healthStore = HKHealthStore()
        let session = WhoopSession(credentials: KeychainCredentialStore(), now: now)
        return AppEnvironment(
            store: VitalsStore(modelContainer: container),
            health: HealthKitSource(querying: HealthKitQuerying(store: healthStore, calendar: calendar)),
            whoop: WhoopAPIAdapter(api: WhoopAPI(tokenProvider: session)),
            profileReader: HealthKitProfileReader(store: healthStore, now: now, calendar: calendar),
            defaults: defaults,
            now: now,
            calendar: calendar
        )
    }

    /// 读档案 → 建引擎与编排器；档案缺失时两者保持 nil 并置 `needsProfile`。
    ///
    /// 性别 / 生日读不到（未填、未授权）与经期查询失败分开处理：前者档案缺失，后者只是周期项为 nil。
    /// Task 12 的触发中枢会在这里之后申请其余 HealthKit 类型的权限、刷新来源缓存并注册观察者。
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

        let settings = ProfileSettings.load(from: defaults)
        let built = UserProfileBuilder.profile(
            sex: sex, dateOfBirth: dateOfBirth, settings: settings,
            menstrualCycleLengthDays: cycleLength, on: now(), calendar: calendar
        )
        apply(built)
    }

    /// 档案不变则不重建：重建会丢掉两个 actor 里的在飞状态。
    private func apply(_ newProfile: UserProfile?) {
        guard newProfile != profile || engine == nil else { return }
        profile = newProfile
        guard let newProfile else {
            engine = nil
            coordinator = nil
            needsProfile = true
            logger.notice("档案缺性别或生日，引擎不启动")
            return
        }
        let seed = EngineSeed.loadOrCreate(defaults: defaults) { UInt64.random(in: .min ... .max) }
        let engine = EngineService(
            store: store, profile: newProfile, seed: seed, now: now,
            anchorProvider: anchorProvider(for: newProfile)
        )
        self.engine = engine
        coordinator = SettlementCoordinator(
            whoop: whoop, store: store,
            health: HealthKitSummaryAdapter(source: health, now: now),
            engine: engine, now: now, calendar: calendar
        )
        needsProfile = false
        // 性别与年龄是个人健康信息，按 os_log 默认的 private 落日志。
        logger.info("引擎已就绪：\(newProfile.sex.rawValue)，\(Int(newProfile.ageYears)) 岁")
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

/// 组合根自己的失败原因。存储侧的错误（App Group 容器拿不到）由 `VitalsStoreLocationError` 表达。
enum AppEnvironmentError: Error, Sendable, Equatable {
    /// `UserDefaults(suiteName:)` 返回 nil：App Group entitlement 缺失或标识符配错。
    case appGroupDefaultsUnavailable(identifier: String)
}
