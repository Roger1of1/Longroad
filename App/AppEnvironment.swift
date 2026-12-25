import ActionEngine
import AgeEngine
import AppCore
import AppPresentation
import Experiment
import Foundation
import HealthKit
import HealthKitSource
import Ingestion
import ModelEngine
import Observation
import os
import SceneEngine
import Storage
import SwiftData
import UIKit
import VitalsCore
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
///
/// 首次启动回填（规格 11.3，`BackfillService`）不随档案重建，只在夜间来源变了时换一个（阶段 7 车道 I：Apple Watch 来源读 Apple 夜）：
/// 它的 WHOOP（或 Apple 夜）与 HealthKit 两步不依赖档案，进度在库里；
/// 只有最后的全量重放要引擎，由每次运行时传入当前的引擎（档案缺失时停在那一步等）。WHOOP 连接成功后、每次触发 2 / 3 之后
/// 另起任务接着做（`startBackfill()`，不挡首屏），触发 4 由 `TriggerHub.backgroundRefresh` 在结算之后限时做；它同时是编排器的
/// 追赶闸（未完成时不追赶、不补拉）。
///
/// 阶段 4 Task 10：周任务运行器（`WeeklyJobRunner`，注册实验周分析 `ExperimentAnalysisJob`）只建一次、交给每次重建的触发中枢，
/// 结算成功后按周跑；会话的每档节奏走 `PersonalRhythm.resolve`（设置页覆盖优先，否则表节奏 + 实验已定案的赢家）。
///
/// 实验数据通路（阶段 4 Task 8 / 10 / 11 的收口接线，装配在 `ExperimentWiring`）：`ExperimentUnitService` 只建一次、不随档案重建，
/// 作会话服务的 `planner`（开会话前按计划写单元、收尾写段结局、自评按归属写进单元），迟到补填交给每次重建的触发中枢；
/// 它的生命周期、休息日（居住地假日表，与引擎同一条解析链）、HR_base 与预报输入闭包都每次现读。
///
/// 阶段 4 Task 11：周任务运行器另注册精神预报校准（`ForecastCalibrationJob`，每 4 周）；场景服务每次刷新从 App Group 读校准后的
/// 个人参数（`ForecastCalibrationState`，没校准过即规格初值）。会话结束的自评由会话服务落精神预报标签，分段自评由实验单元服务落。
///
/// 阶段 4 Task 12：检测器通知的协调器（`NotificationCoordinator`：急性红色、周报、R3 改写、PPV 反馈）随引擎服务一起重建（它读引擎的
/// 跨源一致性与改标），交给触发中枢；急性日闸（`AcuteNotificationGate`，计数在 App Group）只建一次。「有用 / 无关」动作经
/// `NotificationResponseAdapter` → `recordNotificationFeedback`：协调器还没建好（锁屏时从通知动作冷启动、档案未就绪）时直接落反馈事件。
/// 前台与否记在 `ForegroundFlag`（触发 2 置 true，`scenePhase` 离开 `.active` 置 false），协调器据它选横幅通道。
///
/// 阶段 4b Task 16：动作引擎（`ActionWiring`）。字幕行的读取器（`ActionLineReader`）随场景服务建一次、不依赖档案，场景服务每次写快照
/// 经它取此刻的动作行与 20:00 起的行；`ActionService`（结算后的决定、采纳、校准与周候选）随档案重建，交给触发中枢（结算后、场景刷新前
/// 决定）与通知协调器（周报的「一件事」W）。
///
/// 阶段 4b 收口尾项：代际闸（`PipelineGate`）只建一次、交给每一代触发中枢。档案重建时旧一代只是被换掉引用，它在飞的流水线（后台刷新
/// 结算到一半、引擎重放到一半、首次回填）照样跑完；闸让新一代的第一段流水线等它交还（有上限，见 `AppCoreConstants.Pipeline`），
/// 旧一代在新一代建好之后不再开始新的流水线——两个 `EngineService` / `SettlementCoordinator` 实例不会交错写引擎状态与结算。
///
/// 阶段 5 B 线（购买与数据权利）：权益服务（`EntitlementService`，StoreKit 2）与数据删除服务（`DataErasureService`）只建一次；代际闸的
/// 准入 = 权益放行（试用中或已解锁）且没有删除在做（墓碑）——锁定时 WHOOP 拉取、结算、引擎、回填、场景刷新全停（R-P5-B5），入口只有闸这一处
///（中枢的各入口，与没有中枢时的回填经 `PipelineGate.perform`）。转换回调（`entitlementChanged`）做锁定与放行的副作用；删除之后内存状态
/// 回到首启（`resetAfterErasure`）。接线与入口在 `AppEnvironment+Entitlement.swift` / `AppEnvironment+DataRights.swift`。
///
/// 阶段 5 收尾：备份与 journal 导入经闸的本机维护（`PipelineGate.performLocalMaintenance`，R-P5-B15：独占、删除排空等它、墓碑在时拒绝、
/// 锁定不拦）；不经闸的场景写入（专注会话、组件按钮）经数据删除的写入栅栏（`ErasureWriteFence`，R-P5-B16）。
///
/// 阶段 6 Task 3（裁定 R-P6-17、R-P6-30）：凭据、档案读取、通知授权、WHOOP 与 HealthKit 的授权一步、撤销授权的网络、DEBUG 权益覆盖、
/// App Group 的 suite 名与诊断目录都经 `init` 注入——`production()` 传与改前逐一相同的实现，DEBUG 的 `uiTest(_:)`（`App/Debug/UITest/`）
/// 传桩与临时目录，UI 测试碰不到 App Group 真数据与真钥匙串。`shared()` 在 DEBUG 且带 `-DVUITest` 时建后者。
@Observable @MainActor
final class AppEnvironment {
    /// 经期回看窗口（天）——只给旧相位规则（`MenstrualTuning.PhaseRule.legacyModulo`，T12 未采纳时的生产）。裁定值，规格未给：约 6 个周期。
    /// 阶段 7 Task 12（裁定 R-P7-M4）：锚定相位规则下不设回看窗，锚点与档案周期长都读全部历史的起点（相对今天的窗会让旧夜的相位随日期变）；
    /// 旧规则保留 180 天——旧锚点按周期长取模、没有「过期」，读全部历史会让很久以前的一次起点一直外推下去（缺陷 6 的另一半）。
    static let legacyMenstrualLookbackDays = 180

    /// 经期起点从哪天读起（`MenstrualTuning.production` 的相位规则决定，见上）。
    private func menstrualLookbackStart(end: Date) -> Date {
        switch MenstrualTuning.production.phaseRule {
        case .anchoredCycle: .distantPast
        case .legacyModulo: calendar.date(byAdding: .day, value: -Self.legacyMenstrualLookbackDays, to: end) ?? end
        }
    }

    /// 进程内唯一实例：前台 `.task` 与 BGTask 处理器都经这里拿，谁先到谁建（BG 唤醒时 UI 场景可能根本不存在）。
    private static var sharedInstance: AppEnvironment?
    /// The build in flight (D4, 8 November 2026): building awaits the store's creation off the main actor, so a caller that
    /// arrives meanwhile (the root view's `.task`, a HealthKit delivery at launch, a BGTask) waits for the same build.
    private static var sharedBuild: Task<AppEnvironment, any Error>?

    /// 进程内唯一实例。只做不碰 HealthKit 的装配与解锁监听；建不起来（App Group 缺失）抛错且不缓存失败，下一次调用重试。
    /// Concurrent callers share one build (`sharedBuild`); a failed build is forgotten, so the next call tries again.
    static func shared() async throws -> AppEnvironment {
        if let sharedInstance { return sharedInstance }
        if let sharedBuild { return try await sharedBuild.value }
        let build = Task { try await makeShared() }
        sharedBuild = build
        defer { sharedBuild = nil }
        return try await build.value
    }

    /// `shared()`'s one build.
    private static func makeShared() async throws -> AppEnvironment {
        // The build variant (public, beta or internal) is read here, once, and passed down as plain Bools (`BuildVariant`).
        let whoopAvailable = BuildVariant.whoopAvailable
        let purchasesAvailable = BuildVariant.purchasesAvailable
        let built: AppEnvironment
        #if DEBUG
        // The app's clock (`AppClock`): the device's, or under `-DVClock` the pinned moment's (`DebugClock`, the UI tests).
        let clock: @Sendable () -> Date = { AppClock.now() }
        if let scenario = UITestScenario.current {
            built = try await uiTest(scenario, whoopAvailable: whoopAvailable, purchasesAvailable: purchasesAvailable, now: clock)
        } else {
            built = try await production(whoopAvailable: whoopAvailable, purchasesAvailable: purchasesAvailable, now: clock)
        }
        #else
        built = try await production(whoopAvailable: whoopAvailable, purchasesAvailable: purchasesAvailable)
        #endif
        if !SceneHome.isChosen {
            // Its Home has no sample day: "Look around first", said in a beta on this phone, ends here.
            built.updatePreferences { $0.healthChoice = HealthConsent.choice(withoutSampleDay: $0.healthChoice) }
        }
        built.startLifecycleObservation()
        built.startEntitlementsAndDataRights()
        sharedInstance = built
        return built
    }

    #if DEBUG
    /// D4: logs a fault when the store's work runs on the main thread (`VitalsStore.makeOffMainActor` should prevent it; DEBUG
    /// builds only, so a device run in Xcode shows it in the console).
    static func reportStoreThread(_ store: VitalsStore) {
        Task.detached {
            guard await store.executesOnMainThread() else { return }
            Logger(subsystem: "com.longroad.app", category: "app-environment")
                .fault("VitalsStore's work runs on the main thread: every store call blocks the UI (D4)")
        }
    }
    #endif

    /// WHOOP is part of this build (public release scope, docs/plans/2026-10-22-public-release-apple-watch-only.md): false in the
    /// public build (Release), true in the Internal and Debug builds (`BuildVariant`). When false the WHOOP slots below hold
    /// placeholders (`WhoopUnavailable`), the night source is always Apple Watch (`NightSourceResolution`), and no screen offers WHOOP.
    @ObservationIgnored let whoopAvailable: Bool
    /// The App Store purchase (the free trial and the one-time unlock) is part of this build: false in the Beta and Internal builds
    /// (`BuildVariant`; decision of 27 October 2026). When false there is no purchase store (`EntitlementService.purchaseFree`), the
    /// entitlement is `.unlocked` from the start and for good, and no screen offers a trial, a price, an unlock or a restore.
    @ObservationIgnored let purchasesAvailable: Bool
    let store: VitalsStore
    let health: HealthKitSource
    let scene: SceneService
    let reloadBudget: ReloadBudget
    /// 会话服务不依赖档案：只建一次，档案重建不丢 Live Activity 与收尾的内存状态。
    let focus: FocusSessionService
    /// 实验数据通路（规格 9.2）：会话服务的 `planner`；只建一次（种子与闭包都不依赖档案）。分段自评（app 内自评条、走动提醒通知、Live Activity 三处，阶段 6 T10）经它 `segmentRated`。
    @ObservationIgnored let experiments: ExperimentUnitService
    /// 档案；nil = 缺性别或生日，或还没读到（见 `needsProfile`）。
    private(set) var profile: UserProfile?
    /// 依赖 HealthKit 的一半已完成（档案已读、来源缓存已刷、观察者已注册）。
    private(set) var healthReady = false
    /// 档案缺性别或生日：app 屏显示「请在健康 app 设置生日与性别」，引擎不跑。只在真正读过档案之后成立——锁屏读不到不算缺失。
    var needsProfile: Bool { healthReady && profile == nil }

    /// WHOOP 令牌的唯一持有者（规格 11.3「只有主 app 进程内的单一 actor 可调用令牌端点」）：API 读取与设置页的授权共用这一个实例——
    /// 授权换来的令牌与「需要重新授权」标志都记在它身上，另建一个实例会让 API 那边一直以为要重新授权。
    let whoopSession: WhoopSession
    /// client ID / secret / 令牌（设置页粘贴凭据、判断连接状态）：生产是 Keychain，UI 测试是内存。
    @ObservationIgnored let credentials: any WhoopCredentialStore & WhoopClientCredentialWriting
    /// 设置页与引擎无关的偏好（隐藏年龄行、自评、节奏表覆盖、首启完成）。Set through `adoptPreferences(_:)`.
    private(set) var preferences: AppPreferences
    /// What Home's text reads of `preferences` (`SettingsPort.homePreferences`), set only when it changes (`adoptPreferences(_:)`).
    private(set) var homePreferences: HomePreferences
    /// 设置页的档案项（训练者、寿命表地区、VO2 校准、RHR 参照）；改了要重建引擎服务（`updateProfileSettings`）。
    private(set) var profileSettings: ProfileSettings
    /// 最近一次从 HealthKit 读到的性别、生日、经期中位间隔（设置页显示；nil = 还没读过）。
    private(set) var healthFacts: HealthProfileFacts?
    /// Whether this run's request was answered, as iOS says once Apple's sheet has gone (`learnHealthAnswer()`); false: it would still ask,
    /// the sheet was swiped away, or the phone was locked under it. Nil: not asked yet, the sheet is up, or iOS could not say.
    private(set) var healthRequestAnswered: Bool?
    /// Nothing of the person's own is on its way, as far as they know: "Look around first", or Apple's sheet went away without an answer.
    /// The sample day then stands with "Use my data" (`SceneScreenContent`), and so does the You page in Settings.
    var isHealthPutOff: Bool { homePreferences.isLookingAround || healthRequestAnswered == false }
    /// WHOOP 连接状态（`refreshWhoopState()` 更新）。
    private(set) var whoopState: WhoopConnectionState = .notConfigured
    /// HealthKit 里检测到 WHOOP 来源的步数写入（规格 4.4、10.7 第四步）；来源缓存刷上之后才知道。
    private(set) var hasWhoopStepWrites = false
    /// 每完成一次触发 2（结算 + 场景刷新）加一：app 屏据此重读最新场景快照。Since 30 October 2026 also after every scene refresh while
    /// the app is in the foreground (HealthKit deliveries, the live refresh, a check-in), so Home redraws at once
    /// (`docs/research/2026-10-30-update-latency.md`).
    private(set) var sceneRevision = 0
    /// The live refresh loop while the app is in the foreground (`startLiveRefresh()`).
    @ObservationIgnored private var liveRefreshTask: Task<Void, Never>?
    /// 这个进程里「删除全部数据」没做完（阶段 6 收口跟进）：删除抛错之前组合根已回到首启状态，根路由同一进程切回引导——
    /// 不说的话本人会以为删干净了。根视图据此弹一次说明（墓碑还在，下次启动续删，在那之前流水线都被拒）；本人点「好」清掉。只在内存里。
    private(set) var erasureIncomplete = false

    /// 删除抛错时由 `AppEnvironment+DataRights` 调（`private(set)` 的 setter 在别的文件里不可见）。
    func markErasureIncomplete() {
        erasureIncomplete = true
    }

    func acknowledgeErasureIncomplete() {
        erasureIncomplete = false
    }

    /// A scene refresh outside the triggers above wrote a new snapshot (a check-in, `AppEnvironment+CheckInPort`): Home re-reads it.
    func sceneRefreshed() {
        sceneRevision += 1
    }

    /// 点开急性 / 周报通知留下的落点（阶段 6 裁定 R-P6-12）：`AppEnvironment+ScenePort` 的 `receiveNotificationTap(id:)` 写、
    /// `consumeLanding()` 取走；进观察，场景屏据它即时取走。存储属性不能放进扩展，故在这里。
    var pendingLanding: NotificationLanding?

    /// profile 变化时重建（`EngineService.profile` 是 `let`）。装配引用不是视图状态，不进观察。
    @ObservationIgnored private(set) var engine: EngineService?
    @ObservationIgnored private(set) var coordinator: SettlementCoordinator?
    /// The trigger hub `apply(_:settings:force:)` built last. Only `hub` hands it out.
    @ObservationIgnored private var builtHub: TriggerHub?
    /// The current trigger hub, while Health may be read (`admitsHealthReading`). The foreground, the live refresh, an observer's delivery, an
    /// unlock, a new time zone, the entitlement, a check-in: whatever wakes it comes in here, so the consent holds for all of them
    /// (`HealthConsentGuardTests`).
    var hub: TriggerHub? { admitsHealthReading ? builtHub : nil }
    @ObservationIgnored private(set) var backgroundRefresh: BackgroundRefreshRunner?
    /// 首次启动回填。夜间来源为 Apple Watch 时读 Apple 夜（`AppleNightlyReader`），否则读 WHOOP；来源变了随之重建（车道 I Task 32）。
    @ObservationIgnored private(set) var backfill: BackfillService
    /// The last answer of the first day's probe and when it was read (`probeNightHistory()`, AppEnvironment+FirstDay.swift).
    @ObservationIgnored var nightHistoryProbe: (summary: NightHistorySummary, at: Date)?
    /// Get started's replay while it runs (`completeOnboarding()`), or the history of a person who allowed Health late
    /// (`readHistoryAllowedLate()`); a foreground trigger waits for it.
    @ObservationIgnored private var firstDayReplay: Task<Void, Never>?
    /// 当前生效的夜间来源（阶段 7 车道 I，裁定 R-P7-I10；规则见 `resolveNightSource`）。启动时先按档案设置（没选过按 WHOOP），
    /// 申请授权、HealthKit 就绪、连上与断开 WHOOP、设置里换来源之前都重算一次（`refreshNightSource`）。
    /// 进观察（阶段 6 裁定 R-P6-38）：设置页与场景屏的「连接 WHOOP」提示、底部入口随它变。
    private(set) var nightSource: NightSource
    /// 周任务（阶段 4 Task 10：实验周分析与生命周期；Task 11：精神预报校准）：只建一次、不随档案重建，每次重建的触发中枢都拿同一个；
    /// 上次成功的周序号在 App Group defaults 里，前台与后台、跨进程共用。Rebuilt with the new calendar when the device's time zone
    /// changes (`adoptCalendar`).
    @ObservationIgnored private(set) var weeklyJobs: WeeklyJobRunner
    /// 此刻这一代的数据产品服务（阶段 7 Task 24）：周报的周任务只建一次，从这里取随档案重建的服务。
    @ObservationIgnored let insightsSlot: InsightsServiceSlot
    /// 「我的感觉」的两个服务（2026-10-08：感觉打卡裁定 R-P7-40、身体不适裁定 R-P7-25；后端早就写好、之前组合根没建）：只建一次、
    /// 不依赖档案（`CheckInPort`）。打卡的精力与自评同一个预报标签落点；准备度解释按此刻这一代的数据产品服务重给。
    @ObservationIgnored let feelCheckIns: FeelCheckInService
    @ObservationIgnored let userStateTags: UserStateTagService
    /// 标签改了之后经此刻这一代的触发中枢让引擎续跑（`UserStateTagChangeRelay`）。
    @ObservationIgnored let userStateTagChanges: UserStateTagChangeRelay
    /// 检测器通知的协调器（阶段 4 Task 12）：随引擎服务重建；档案缺失时 nil。
    @ObservationIgnored private(set) var notificationCoordinator: NotificationCoordinator?
    /// 急性红色的日上限（规格 7.4 ≤ 1 条 / 日）：只建一次，计数在 App Group。Rebuilt with the new calendar when the device's time
    /// zone changes (`adoptCalendar`).
    @ObservationIgnored private(set) var acuteGate: AcuteNotificationGate
    /// 触发流水线的代际闸：只建一次，每一代触发中枢构造时在它上面签发新的一代（见类型注释）；准入见类型注释「阶段 5」。
    @ObservationIgnored let pipelineGate: PipelineGate
    /// 一次性购买的权益（阶段 5 B 线）：只建一次，StoreKit 的更新流在启动时开一次（`startEntitlementsAndDataRights`）。
    @ObservationIgnored let entitlements: EntitlementService
    /// 最近一次判定的权益（app 屏与付费墙读；nil = 本进程还没判定过）。只由转换回调写。The purchase-free build starts at `.unlocked`
    /// (never pending, so no screen waits on a judgement that has only one answer).
    private(set) var entitlement: EntitlementState?
    /// 数据权利：断开 WHOOP、删除全部数据（阶段 5 B 线）。只建一次。
    @ObservationIgnored let erasure: DataErasureService
    /// 系统里由 app 留下的通知、Live Activity、BG 请求、组件时间线（锁定与删除时清）。
    @ObservationIgnored let systemCleaner: any SystemDataClearing
    /// 导出文件（加密备份、健康导出）写到这里；与 `DataErasureService` 删除时清的是同一个目录（生产是临时目录，UI 测试是临时容器）。
    @ObservationIgnored let exportDirectory: URL
    /// Research BG-2: the background time of "Import backup" and "Export encrypted backup" (`AppEnvironment+Data.swift`).
    @ObservationIgnored let dataJobs: DataJobBackground
    @ObservationIgnored var entitlementUpdates: Task<Void, Never>?
    /// app 此刻是否在前台（通知协调器选横幅通道; the scene service sends widget reloads as foreground ones, which WidgetKit does
    /// not count).
    @ObservationIgnored let foreground: ForegroundFlag

    @ObservationIgnored private let whoop: any WhoopReading & WhoopBackfillReading
    /// WHOOP 的退避闸与轮询节制（阶段 5 C 线）：结算编排器（每一代）与首次回填共用一个；nil = 不节制（预览、测试组合）。
    @ObservationIgnored let whoopTraffic: WhoopTrafficGovernor?
    /// Rebuilt with the new calendar when the device's time zone changes (`adoptCalendar`).
    @ObservationIgnored private(set) var profileReader: any HealthProfileReading
    @ObservationIgnored let healthStore: HKHealthStore?
    @ObservationIgnored let defaults: SharedDefaults
    @ObservationIgnored let notifications: any NotificationScheduling & NotificationAuthorizing
    /// WHOOP 的 OAuth 一步（生产：系统浏览器）。
    @ObservationIgnored let whoopAuthorizer: any WhoopAuthorizing
    /// HealthKit 读权限的申请与「请求过没有」（生产：`HKHealthStore`）。
    @ObservationIgnored let healthAuthorizer: any HealthAuthorizing
    /// MetricKit 载荷存档（诊断报告读它；生产是 App Group 下的 `MetricKitAdapter.shared.archive`，UI 测试没有）。
    @ObservationIgnored let metricKitArchive: DiagnosticsArchive?
    @ObservationIgnored private let backgroundScheduler: any BackgroundTaskScheduling
    @ObservationIgnored let now: @Sendable () -> Date
    /// The backend calendar (`production`). Replaced, with every holder the pipelines use, when the device's time zone changes
    /// (`AppEnvironment+TimeZone.swift`, `adoptCalendar`).
    @ObservationIgnored private(set) var calendar: Calendar
    /// The scene's action-line reader, rebuilt with the new calendar by `adoptCalendar` (the scene's closure reads it here).
    @ObservationIgnored let actionLineReader: ValueSlot<ActionLineReader>
    /// The time-zone swap in flight (`adoptTimeZoneIfChanged`); the notifications that may report a change
    /// (`startTimeZoneObservation`).
    @ObservationIgnored var timeZoneSwap: Task<Bool, Never>?
    /// A swap deferred because pipelines were busy, waiting for the gate to be idle (`retryTimeZoneSwapWhenIdle`).
    @ObservationIgnored var timeZoneRetry: Task<Void, Never>?
    @ObservationIgnored var timeZoneObservation: [Task<Void, Never>] = []
    @ObservationIgnored private let healthGate = HealthReadinessGate { UIApplication.shared.isProtectedDataAvailable }
    @ObservationIgnored private var authorization: Task<Void, Never>?
    /// 这个进程的授权页按哪个夜间来源申请的（`requestHealthAuthorizationOnce`）；设置里换成 Apple Watch 时据此补申请（R-P6-35）。
    @ObservationIgnored private var authorizedNightSource: NightSource?
    /// 本进程已为哪个档案性别补申请过读权限（阶段 7 Task 34：女性档案的生殖健康三类，`requestProfileAdditionsOnce`）。
    @ObservationIgnored private var profileAdditionsRequested: Sex?
    @ObservationIgnored private var deferredStartupScheduled = false
    @ObservationIgnored private var lifecycleTask: Task<Void, Never>?
    @ObservationIgnored let logger = Logger(subsystem: "com.longroad.app", category: "app-environment")

    init(
        whoopAvailable: Bool,
        store: VitalsStore,
        health: HealthKitSource,
        healthStore: HKHealthStore?,
        whoop: any WhoopReading & WhoopBackfillReading,
        whoopSession: WhoopSession,
        credentials: any WhoopCredentialStore & WhoopClientCredentialWriting,
        profileReader: any HealthProfileReading,
        defaults: SharedDefaults,
        reloader: any WidgetReloading,
        activityPresenter: any LiveActivityPresenting,
        notifications: any NotificationScheduling & NotificationAuthorizing,
        backgroundScheduler: any BackgroundTaskScheduling,
        dataJobBackground: any DataJobBackgroundProviding,
        pipelineAssertions: (any PipelineAssertionProviding)?,
        purchases: (any PurchaseStoreProviding)?,
        systemCleaner: any SystemDataClearing,
        privateDefaults: UserDefaults,
        whoopAuthorizer: any WhoopAuthorizing,
        healthAuthorizer: any HealthAuthorizing,
        revokeTransport: any APIDeleteTransport,
        entitlementOverride: EntitlementState?,
        appGroupSuiteName: String,
        exportDirectory: URL,
        diagnosticsDirectory: URL?,
        metricKitArchive: DiagnosticsArchive?,
        now: @escaping @Sendable () -> Date,
        calendar: Calendar,
        whoopTraffic: WhoopTrafficGovernor? = nil
    ) {
        self.whoopAvailable = whoopAvailable
        purchasesAvailable = purchases != nil
        self.store = store
        self.health = health
        self.healthStore = healthStore
        self.whoop = whoop
        self.whoopTraffic = whoopTraffic
        self.whoopSession = whoopSession
        self.credentials = credentials
        self.profileReader = profileReader
        self.defaults = defaults
        self.notifications = notifications
        self.backgroundScheduler = backgroundScheduler
        dataJobs = DataJobBackground(provider: dataJobBackground, now: now)
        self.whoopAuthorizer = whoopAuthorizer
        self.healthAuthorizer = healthAuthorizer
        self.metricKitArchive = metricKitArchive
        self.now = now
        self.calendar = calendar
        let loadedPreferences: AppPreferences = AppPreferences.load(from: defaults)
        preferences = loadedPreferences
        homePreferences = HomePreferences(loadedPreferences)
        let loadedSettings = ProfileSettings.load(from: defaults.defaults)
        profileSettings = loadedSettings
        let initialNightSource = NightSourceResolution.initial(whoopAvailable: whoopAvailable, settings: loadedSettings)
        nightSource = initialNightSource
        backfill = AppEnvironment.makeBackfill(
            nightSource: initialNightSource, whoop: whoop, store: store, health: health, now: now, traffic: whoopTraffic
        )
        reloadBudget = ReloadBudget(defaults: defaults, now: now, calendar: calendar)
        acuteGate = AcuteNotificationGate(defaults: defaults, now: now, calendar: calendar)
        let insightsSlot = InsightsServiceSlot()
        self.insightsSlot = insightsSlot
        weeklyJobs = Self.makeWeeklyJobs(store: store, defaults: defaults, now: now, calendar: calendar, insightsSlot: insightsSlot)
        // 阶段 5 收尾（R-P5-B16）：数据删除的墓碑与写入栅栏先建——场景服务（不经闸的会话写入）与数据删除服务共用这一个栅栏。
        let tombstone = ErasureTombstone(defaults: privateDefaults)
        let writeFence = ErasureWriteFence { tombstone.pending?.purgesData ?? false }
        // 字幕行上的动作（阶段 4b Task 16）：只读最新结算周期的决定，不依赖档案，随场景服务建一次。
        let actionLines = ValueSlot(ActionWiring.lineReader(store: store, calendar: calendar, language: AppLanguage.current))
        actionLineReader = actionLines
        let foreground = ForegroundFlag()
        self.foreground = foreground
        let scene = SceneService(
            store: store, health: health, reloader: reloader, budget: reloadBudget,
            defaults: defaults, now: now, calendar: calendar,
            protectedDataAvailable: { await MainActor.run { UIApplication.shared.isProtectedDataAvailable } },
            // 精神预报的个人参数（阶段 4 Task 11）：每次刷新读一次，校准周任务改了下一次刷新就生效。
            forecastParameters: { ForecastCalibrationState.load(from: defaults).parameters },
            actionLines: { await actionLines.current.lines(at: $0) },
            // What the day's numbers are set beside, for the widget's line (SceneEngine 3.15.0): nothing until this generation's
            // insights service is in place.
            usualDay: { await insightsSlot.current?.usualDay(today: $0) },
            writeFence: writeFence,
            language: AppLanguage.current,
            // LP4 Step C (SceneEngine 3.11.0, Roger's go of 10 November 2026): the figure's spirit follows current energy, the
            // latest valid energy answer or else the body's prediction. `.morningTier` here is the rollback.
            spiritPolicy: .currentEnergy,
            // WidgetKit does not count reloads while the app is in the foreground (`ReloadBudget`, reason `.foreground`).
            appInForeground: { foreground.isActive }
        )
        self.scene = scene
        let experiments = ExperimentWiring.unitService(
            store: store, health: health, scene: scene, defaults: defaults,
            seed: EngineSeed.loadOrCreate(defaults: defaults.defaults) { UInt64.random(in: .min ... .max) },
            now: now, calendar: calendar, locale: .current
        )
        self.experiments = experiments
        let focus = FocusSessionService(
            store: store, scene: scene, health: health, activity: activityPresenter,
            notifications: notifications, now: now, idGenerator: { UUID() },
            // 每档节奏（阶段 4 Task 10）：设置页的覆盖（规格 10.5「可在设置页改」）优先，否则规格表 + 实验已定案因子的赢家
            //（`PersonalRhythm.resolve`）。每次开会话时读，改了设置或周任务定了案，下一场就生效。
            rhythmForTier: { tier in
                PersonalRhythm.resolve(
                    tier: tier,
                    userOverrides: AppPreferences.load(from: defaults).rhythmOverrides,
                    modes: ExperimentLifecycleState.load(from: defaults).modes
                )
            },
            planner: experiments,
            language: AppLanguage.current
        )
        self.focus = focus
        // Research EV-2: each check-in also records the steps of the last 10 minutes and a workout ended in the last 90.
        let checkInContext = CheckInContextReader(health: health)
        feelCheckIns = FeelCheckInService(
            store: store, labels: ForecastLabelRecorder(store: store, inputs: { await scene.currentForecastInputs() }),
            calendar: calendar, insightsProvider: { insightsSlot.current },
            contextProvider: { time in await checkInContext.context(at: time) }
        )
        let tagChanges = UserStateTagChangeRelay()
        userStateTagChanges = tagChanges
        userStateTags = UserStateTagService(store: store, calendar: calendar, now: now, onChange: { tagChanges.fire() })
        // 阶段 5 B 线：权益与数据删除只建一次；闸的准入 = 没有删除在做且权益放行（类型注释「阶段 5」）。
        let gate = PipelineGate()
        pipelineGate = gate
        self.systemCleaner = systemCleaner
        self.exportDirectory = exportDirectory
        // `purchases` nil = the purchase-free build: no App Store, unlocked from the start (`purchasesAvailable`).
        let entitlements: EntitlementService = purchases.map {
            EntitlementService(store: $0, defaults: defaults, now: now, override: entitlementOverride)
        } ?? EntitlementService.purchaseFree(defaults: defaults, now: now)
        self.entitlements = entitlements
        let revoker = WhoopAccessRevoker(tokenProvider: whoopSession, transport: revokeTransport)
        let erasure = DataErasureService(
            store: store, appGroup: defaults, appGroupSuiteName: appGroupSuiteName,
            tombstone: tombstone, system: systemCleaner,
            exportDirectory: exportDirectory,
            diagnostics: diagnosticsDirectory.map(DiagnosticsArchive.init(directory:)),
            whoopTraffic: whoopTraffic, writeFence: writeFence, now: now,
            hooks: DataErasureService.Hooks(
                drainPipelines: { await gate.drain(timeout: AppCoreConstants.Pipeline.handoverTimeout) },
                revokeWhoopAccess: { _ = await revoker.revoke() },
                deleteWhoopCredentials: { try await whoopSession.disconnect() },
                forgetFocusSession: { await focus.forgetAfterErasure() }
            )
        )
        self.erasure = erasure
        gate.installAdmission {
            guard !erasure.isPending else { return false }
            return await entitlements.admitsPipelines()
        }
        // 本机维护（备份与 journal 导入，R-P5-B15）只认删除、不认权益：锁定时照导入、照重放（不产出呈现，解锁时引擎状态已对）。
        gate.installLocalMaintenanceAdmission { !erasure.isPending }
        // D9: every pass holds a background-task assertion from its admission to its release (`PipelineBackgroundAssertions`).
        if let pipelineAssertions {
            gate.installBackgroundAssertions(pipelineAssertions)
        }
        // 全部存储属性都有了：「身体不适」标签改了 → 经此刻这一代的触发中枢让引擎续跑。
        tagChanges.install { [weak self] in await self?.userStateTagsChanged() }
        // The purchase-free build has one answer and needs no judgement first: unlocked from the start (`purchasesAvailable`).
        if purchases == nil {
            entitlement = .unlocked
        }
    }

    /// 「身体不适」标签改了之后（`UserStateTagChangeRelay`）：经此刻这一代的触发中枢（代际闸、准入照常）让引擎推进到最新已结算的周期。
    /// 档案缺失（没有中枢）时什么也不做，等下一次结算。
    func userStateTagsChanged() async {
        await hub?.userStateTagsChanged()
    }

    /// 生产组合。App Group 容器拿不到（entitlement 缺失或标识符配错）直接抛错，不退回无保护路径
    /// （`VitalsStoreLocation` 的原则）。
    ///
    /// `calendar`：设备日历。后端（档案年龄、周序号、周任务、HealthKit 锚点、各日闸）一律拿它的公历版本（`CivilCalendar`：只取时区、
    /// 地区与周规则）——手机设成和历、佛历时直接拿设备日历取年月日，档案年龄成负数或差出几百岁、周序号落到别的世纪。只有通知调度器
    /// 拿设备日历本身：`UNCalendarNotificationTrigger` 按设备日历读触发器的年月日。
    ///
    /// `whoopAvailable` (`BuildVariant.whoopAvailable`): false = the public build. Then the WHOOP reader, the authorizer, the keychain
    /// credential store, the traffic governor and the revoke transport are not constructed (`WhoopUnavailable` placeholders), so the
    /// public build makes no WHOOP network call and never opens the WHOOP keychain items.
    ///
    /// `purchasesAvailable` (`BuildVariant.purchasesAvailable`): false = the Beta and Internal builds. Then the StoreKit purchase store
    /// is not constructed, so nothing reads transactions, observes `Transaction.updates` or otherwise contacts StoreKit.
    static func production(
        whoopAvailable: Bool,
        purchasesAvailable: Bool,
        now: @escaping @Sendable () -> Date = { Date() },
        calendar device: Calendar = .current
    ) async throws -> AppEnvironment {
        let calendar = CivilCalendar.gregorian(from: device)
        // 三步：容器 URL → 专用子目录（目录级排除 iCloud 备份）→ 开库 → 主文件与 WAL/SHM 逐文件补一道。
        // 逐文件那一步放在开库之后：文件在 `container(at:)` 之前还不存在，`excludeFromBackup(at:)` 对不存在的
        // 文件是跳过，先调等于没调。iOS 模拟器上目录级标志不会传播到之后新建文件的 `isExcludedFromBackup`
        // 属性（`VitalsStoreLocationTests` 在模拟器上红），所以这第二道在 iOS 上不是可有可无的。
        let containerURL = try VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier)
        let storeURL = try VitalsStoreLocation.prepareStoreDirectory(inContainer: containerURL)
        let container = try VitalsSchema.container(at: storeURL)
        try VitalsStoreLocation.excludeFromBackup(at: storeURL)
        // 迁移完成后写 schema 标记（Task 10）：widget 的只读容器先比对标记再开库，不让 SwiftData 在 widget 进程里推断迁移。
        // D16 (8 November 2026): best effort, as `container(at:)` itself writes it: the store is open and migrated, so a full
        // disk or a file error here no longer turns a working store into the startup-failed page. The widget shows its
        // placeholder until a later launch writes the marker. (The backup exclusion above still fails the launch: it keeps the
        // store out of iCloud backups.)
        do {
            try VitalsStoreLocation.writeSchemaMarker(
                inStoreDirectory: storeURL.deletingLastPathComponent(), version: VitalsSchema.schema.version
            )
        } catch {
            Logger(subsystem: "com.longroad.app", category: "app-environment")
                .error("The schema marker could not be written; the widget waits for a later launch: \(String(describing: error), privacy: .public)")
        }

        guard let groupDefaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) else {
            throw AppEnvironmentError.appGroupDefaultsUnavailable(identifier: VitalsSchema.appGroupIdentifier)
        }
        // D4: the store actor is created off the main actor, so its work does not run on the main thread (`VitalsStore+Executor`).
        let store = await VitalsStore.makeOffMainActor(modelContainer: container)
        #if DEBUG
        reportStoreThread(store)
        #endif

        // The process's one store, the HealthKit observers' too (they are executed at launch, before this runs: D1).
        let healthStore = HealthObserverAdapter.processStore
        // Research HK-2: Apple asks apps to check `isHealthDataAvailable()` before authorization. Where Health data is unavailable
        // (an iPhone app run on a Mac or on Apple Vision Pro, while its availability there is left on), the authorizer and the
        // observers get nil: the app shows the unsupported state instead of failing the request, and reads fail as unauthorized ones.
        let availableHealthStore: HKHealthStore? = HKHealthStore.isHealthDataAvailable() ? healthStore : nil
        let credentials: any WhoopCredentialStore & WhoopClientCredentialWriting =
            whoopAvailable ? KeychainCredentialStore() : WhoopUnavailable.Credentials()
        // 阶段 5 R-P5-B13：全新安装先删上一次安装留在 Keychain 里的 WHOOP 凭据（iOS 删 app 不删 Keychain），在任何读凭据的代码之前。
        let sharedDefaults = SharedDefaults(groupDefaults)
        let marker = InstallMarker.run(
            defaults: sharedDefaults, onboardingCompleted: AppPreferences.load(from: sharedDefaults).onboardingCompleted, at: now()
        ) { try credentials.removeAll() }
        Logger(subsystem: "com.longroad.app", category: "app-environment")
            .info("安装标记：\(String(describing: marker), privacy: .public)")
        let session = WhoopSession(credentials: credentials, now: now)
        // 阶段 5 C 线：WHOOP 限额整个 app 共用——退避闸、轮询节制与限流头观察共用一个，抖动由引擎种子派生（确定、按安装不同）。
        // The public build has no WHOOP traffic to govern (nil = no governor, as in previews and tests).
        let whoopTraffic: WhoopTrafficGovernor? = whoopAvailable
            ? WhoopTrafficGovernor(
                store: UserDefaultsWhoopTrafficStore(defaults: groupDefaults),
                installSeed: EngineSeed.loadOrCreate(defaults: groupDefaults) { UInt64.random(in: .min ... .max) },
                now: now, calendar: calendar
            )
            : nil
        let whoopReader: any WhoopReading & WhoopBackfillReading = whoopAvailable
            ? WhoopAPIAdapter(api: WhoopAPI(tokenProvider: session, observer: whoopTraffic))
            : WhoopUnavailable.Reader()
        let whoopAuthorizer: any WhoopAuthorizing = whoopAvailable ? WebWhoopAuthorizer() : WhoopUnavailable.Authorizer()
        let revokeTransport: any APIDeleteTransport = whoopAvailable
            ? URLSessionAPIDeleteTransport(timeout: AppCoreConstants.DataRights.revokeTimeout)
            : WhoopUnavailable.RevokeTransport()
        return AppEnvironment(
            whoopAvailable: whoopAvailable,
            store: store,
            health: HealthKitSource(querying: HealthKitQuerying(store: healthStore, calendar: calendar), calendar: calendar),
            healthStore: availableHealthStore,
            whoop: whoopReader,
            whoopSession: session,
            credentials: credentials,
            profileReader: HealthKitProfileReader(store: healthStore, now: now, calendar: calendar),
            defaults: sharedDefaults,
            reloader: WidgetCenterReloader(),
            activityPresenter: ActivityKitPresenter(now: now),
            notifications: UserNotificationScheduler(calendar: device),
            backgroundScheduler: BackgroundTaskAdapter(),
            dataJobBackground: DataJobBackgroundAdapter(),
            pipelineAssertions: PipelineBackgroundAssertions(),
            purchases: purchasesAvailable ? StoreKitPurchaseStore() : nil,
            systemCleaner: SystemDataCleaner(),
            privateDefaults: .standard,
            whoopAuthorizer: whoopAuthorizer,
            healthAuthorizer: HealthKitAuthorizer(store: availableHealthStore),
            revokeTransport: revokeTransport,
            entitlementOverride: DebugEntitlementOverride.current,
            appGroupSuiteName: VitalsSchema.appGroupIdentifier,
            exportDirectory: FileManager.default.temporaryDirectory,
            diagnosticsDirectory: containerURL.appendingPathComponent(AppCoreConstants.Diagnostics.directoryName, isDirectory: true),
            metricKitArchive: MetricKitAdapter.shared.archive,
            now: now,
            calendar: calendar,
            whoopTraffic: whoopTraffic
        )
    }

    // MARK: - 入口

    /// 触发 2：前台（`scenePhase == .active`，含首屏）。第一次先申请 HealthKit 读权限（一张授权页），再补齐依赖 HealthKit 的一半，
    /// 然后结算与刷新；通知授权与后台刷新提交放到独立任务里，不挡首屏与首次结算。
    func appBecameActive() async {
        foreground.set(true)
        forgetNightHistoryWithoutNights()
        // 阶段 5：回前台重读一次交易（在别处退款、别的设备上买了、家长批准），闸的准入与付费墙随之更新。本机缓存，很快。
        await entitlements.refresh()
        // A time zone changed while suspended: swap the calendar before this trigger's pipeline (`AppEnvironment+TimeZone.swift`).
        await adoptTimeZoneIfChanged()
        // 首启引导（规格 10.7）走完之前不自动弹 HealthKit 与通知授权：两张授权页由引导的第二、五步按顺序请求。
        guard preferences.onboardingCompleted else { return }
        // The first day (UI plan lane 3): Get started's replay first, when it is running (`completeOnboarding()`).
        if let firstDayReplay { await firstDayReplay.value }
        await requestHealthAuthorizationOnce()
        await ensureHealthReady()
        // 档案缺失（健康 app 里没填生日或性别）时每次回前台重读一次：用户去健康 app 填完回来，不必重启 app。
        if needsProfile { await reloadHealthFacts() }
        // 阶段 7 Task 34：读到女性档案之后，前台补申请生殖健康三类（只在前台，不在后台刷新里）。
        await requestProfileAdditionsOnce()
        scheduleDeferredStartupWork()
        await refreshWhoopState()
        let hasReadHistory: Bool = await readHistoryAllowedLate()
        let signpost = WorkSignpost.begin("foregroundSettle")
        await hub?.appBecameActive()
        signpost.end()
        sceneRevision += 1
        if !hasReadHistory { startBackfill() }
        startLiveRefresh()
    }

    /// Health allowed late (D-UI-25; `BackfillService` type doc): a finished read that found no night that counts looks again at every
    /// trigger, and in a foreground one before the settlement (`OnboardingPipelineHold.foregroundReadsFirst`), so that a person who comes
    /// back from the Health app gets their first picture as on the first day, once, against their whole history. Registered as
    /// `firstDayReplay`: another foreground trigger waits for it. Returns whether the backfill has run; with nothing in Health that is
    /// one query.
    private func readHistoryAllowedLate() async -> Bool {
        guard OnboardingPipelineHold.foregroundReadsFirst(progress: await backfill.progress()) else { return false }
        let reading = Task { @MainActor in
            await self.continueBackfill()
        }
        firstDayReplay = reading
        await reading.value
        if firstDayReplay == reading {
            firstDayReplay = nil
        }
        return true
    }

    /// The live refresh while the app is in the foreground (`TriggerHub` type doc "Live refresh while the app is open"): after each
    /// 5-minute bucket ends (`LiveSceneRefresh.nextDue(after:)`) the current hub refreshes the position and posture when nothing
    /// else did, and Home redraws. One loop at a time; it ends when the app leaves the foreground (the flag is checked on every
    /// wake; a suspended process does not run it) and the next foreground trigger starts it again.
    private func startLiveRefresh() {
        liveRefreshTask?.cancel()
        let now = self.now
        liveRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                let wait = LiveSceneRefresh.nextDue(after: now()).timeIntervalSince(now())
                try? await Task.sleep(for: .seconds(max(1, wait)))
                guard !Task.isCancelled, let self, self.foreground.isActive else { return }
                if await self.hub?.liveRefresh() == true {
                    self.sceneRevision += 1
                }
            }
        }
    }

    /// BGTask 处理器入口（`LongroadApp` 注册时绑定）。不申请权限；锁屏冷启动读不到 HealthKit 时引擎未就绪，也要提交下一次，链不能断。
    ///
    /// 以闸门此刻是否就绪为准，不只看 `backgroundRefresh` 在不在：`prepareHealth` 可能已 `apply`（中枢与后台刷新都建好了）、
    /// 却在刷来源缓存时撞上锁屏而返回 false——带着空的来源缓存照跑结算，Apple 日聚合抛 `sourceCacheNotReady`，落下一条降级结算。
    /// 已就绪的热进程在锁屏时唤醒，由 `TriggerHub.backgroundRefresh` 静默退出。
    ///
    /// `spent`: seconds the task handler spent before this call (building the composition root). The task's one deadline
    /// (`AppCoreConstants.Background.taskBudget` from the handler's entry, `TriggerHub` type doc "Background time budget") is set
    /// here, so the wait for the authorization sheet and the readiness work below count against it.
    ///
    /// `grant` (research BG-1, 1 November 2026): the system's grant of this run. Its start, its expiration and the ends decided
    /// here (`paused`, `notReady`) are recorded in `BackgroundRefreshStats`, the others by the runner with the hub's result.
    /// Nothing is recorded while a deletion is in progress: its purge of the App Group could otherwise be followed by a record.
    func runBackgroundRefresh(grant: BackgroundTaskGrant, spent: TimeInterval = 0) async -> Bool {
        let deadline = now().addingTimeInterval(AppCoreConstants.Background.taskBudget - spent)
        // 阶段 5 R-P5-B5：锁定或删除进行中时不跑、也不续链（锁定转换已取消 BG 请求；放行时重新提交）。
        guard !erasure.isPending else {
            logger.notice("A deletion is in progress: the background refresh neither runs nor resubmits")
            return false
        }
        // The record's local days follow the calendar at the grant (a time zone adopted below does not move this run's day).
        let defaults = self.defaults
        let statsCalendar = calendar
        let startedAt = grant.startedAt
        BackgroundRefreshStats.recordGrant(in: defaults, startedAt: startedAt, calendar: statsCalendar)
        grant.onExpiration { expiredAt in
            BackgroundRefreshStats.recordExpiration(in: defaults, startedAt: startedAt, at: expiredAt, calendar: statsCalendar)
        }
        guard await entitlements.admitsPipelines() else {
            logger.notice("The entitlement is locked: the background refresh neither runs nor resubmits")
            let result = BackgroundRefreshResult(ending: .paused)
            BackgroundRefreshStats.recordFinish(in: defaults, startedAt: startedAt, at: now(), result: result, calendar: statsCalendar)
            return false
        }
        // 前台正在等用户点授权页时（首次启动），先等它：授权前读档案只会读到错误。
        if let authorization { await authorization.value }
        let ready = await ensureHealthReady()
        // A warm process woken after a flight: the calendar follows the zone before the pipeline (`AppEnvironment+TimeZone.swift`),
        // waiting for pipelines in flight no longer than leaves the settlement its time before `deadline`.
        await adoptTimeZoneIfChanged(deadline: deadline)
        guard ready, let backgroundRefresh else {
            logger.notice("依赖 HealthKit 的一半未就绪（档案缺失、锁屏冷启动或来源缓存没刷上），后台刷新跳过；重新提交下一次")
            await BackgroundRefreshRunner.submitNext(
                scheduler: backgroundScheduler, store: store, now: now, calendar: calendar, statsDefaults: defaults
            )
            let result = BackgroundRefreshResult(ending: .notReady)
            BackgroundRefreshStats.recordFinish(in: defaults, startedAt: startedAt, at: now(), result: result, calendar: statsCalendar)
            return false
        }
        let signpost = WorkSignpost.begin("backgroundRefresh")
        let succeeded = await backgroundRefresh.run(deadline: deadline, grantedAt: startedAt)
        signpost.end()
        return succeeded
    }

    /// 专注 intent 的冷启动准备（`FocusIntentHandler` → `FocusIntentExecution`：组件按钮、Live Activity、快捷指令）：intent 在 app
    /// 进程执行，可能是后台冷启动（没有 UI 场景、没走触发 2）。会话开始写的场景快照要读日内桶、收尾的成本四量要读心率桶，
    /// 两者都要来源缓存——先补齐依赖 HealthKit 的一半。
    /// 不申请权限、不结算、不刷新场景；前台正在等授权页时先等它。锁屏读不到时照常往下走（会话照开，快照写不成只记日志，解锁后触发 3 补）。
    func prepareForIntent() async {
        if let authorization { await authorization.value }
        await ensureHealthReady()
    }

    // MARK: - 检测器通知的反馈（规格 7.4，阶段 4 Task 12）

    /// 「有用 / 无关」动作（`NotificationResponseAdapter` 转来）。组合根建不起来只记日志。
    static func recordNotificationFeedback(notificationID: String, useful: Bool) async {
        do {
            try await shared().recordNotificationFeedback(notificationID: notificationID, useful: useful)
        } catch {
            Logger(subsystem: "com.longroad.app", category: "app-environment")
                .error("通知反馈到达时组合根启动失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 有协调器经它（与结算后的通知决定排队）；还没有（锁屏冷启动、档案缺失）直接落反馈事件——反馈只要库与 App Group，不要引擎。
    func recordNotificationFeedback(notificationID: String, useful: Bool) async {
        if let notificationCoordinator {
            await notificationCoordinator.recordFeedback(notificationID: notificationID, useful: useful)
            return
        }
        do {
            try await NotificationCoordinator.recordFeedback(
                store: store, defaults: defaults, notificationID: notificationID, useful: useful, at: now()
            )
        } catch {
            logger.error("记录通知反馈失败：\(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - 设置页与首启引导的入口（规格 10.6「设置页」、10.7、11.3）

    /// 改偏好（隐藏年龄行、自评、急性预警交给 WHOOP、节奏表覆盖、首启完成）：立即存 App Group，不碰引擎。
    /// "Look around first" alone reaches the engine: what an earlier "Use my data" has built and read goes (`forgetHealth()`).
    func updatePreferences(_ change: (inout AppPreferences) -> Void) {
        var updated = preferences
        change(&updated)
        guard updated != preferences else { return }
        let admittedHealth: Bool = admitsHealth
        updated.save(to: defaults)
        adoptPreferences(updated)
        if admittedHealth, !admitsHealth {
            forgetHealth()
        }
    }

    /// Sets `preferences`, and `homePreferences` only when what Home reads of them changed (8 November 2026, UI review U15):
    /// Observation tracks each stored property as a whole, so a stepper in the walk-rhythm table no longer re-evaluates Home's
    /// text under the Settings sheet.
    private func adoptPreferences(_ new: AppPreferences) {
        preferences = new
        let home = HomePreferences(new)
        if home != homePreferences {
            homePreferences = home
        }
    }

    /// 改档案项：存 App Group，并按新设置重建引擎一侧（年龄服务持有设置；训练者还会改 `UserProfile`）。
    /// 还没读过 HealthKit 时只存，下一次读档案时自然用上。
    func updateProfileSettings(_ settings: ProfileSettings) {
        guard settings != profileSettings else { return }
        settings.save(to: defaults.defaults)
        let sourceChoiceChanged = settings.nightSource != profileSettings.nightSource
        profileSettings = settings
        // 阶段 6 裁定 R-P6-35（车道 I T32 缺口 ①）：设置里换了夜间来源——重算来源（库里记换来源、换回填服务）之后再重建，
        // 不等下一次读健康档案才生效。
        if sourceChoiceChanged {
            Task { await self.applyNightSourceChoice() }
            return
        }
        if let healthFacts {
            rebuildEngine(facts: healthFacts, force: true)
        }
    }

    /// 设置里换了夜间来源之后（R-P6-35）：重算来源（`refreshNightSource`：库里记一次换来源、回填服务换成新来源的），重建引擎与触发中枢，
    /// 观察者照旧开着；换成 Apple Watch 而这个进程申请授权时还是 WHOOP 来源 → 补申请 Apple 夜间读项（HealthKit 只为没决定过的类型弹页；
    /// 从设置页的前台操作进来，不在后台弹）。最后照前台进入跑一遍结算，新来源的夜尽快进来。
    private func applyNightSourceChoice() async {
        await refreshNightSource()
        if admitsHealth, authorization != nil, nightSource == .appleWatch, authorizedNightSource != .appleWatch {
            authorizedNightSource = .appleWatch
            await healthAuthorizer.requestAuthorization(sex: nil, nightSource: .appleWatch)
        }
        if let healthFacts {
            rebuildEngine(facts: healthFacts, force: true)
        }
        if hub != nil {
            await startObserversIfNeeded()
        }
        await appBecameActive()
    }

    /// 填 VO2 max 校准值（规格 6.3）：偏置按填入这一刻手表算进身体年龄的读数一次算好存下（`ProfileSettingsEditor`，Task 11 的要求）。
    /// 读不到手表样本（未授权、锁屏）按「没有样本」处理：先存校准值，之后第一次有样本时补存偏置。
    func applyVO2Calibration(_ value: Double?) async -> VO2CalibrationOutcome {
        let at = now()
        let samples = await vo2MaxSamples(until: at)
        let result = ProfileSettingsEditor.applyingVO2Calibration(value, to: profileSettings, samples: samples, now: at)
        if result.outcome != .outOfRange {
            updateProfileSettings(result.settings)
        }
        return result.outcome
    }

    /// 填校准值时手表还没有估计的，之后第一次有了就补存偏置（HealthKit 就绪后调）。
    func resolvePendingVO2Offset() async {
        guard profileSettings.vo2MaxCalibration != nil, profileSettings.vo2MaxCalibrationOffset == nil else { return }
        let at = now()
        let samples = await vo2MaxSamples(until: at)
        if let resolved = ProfileSettingsEditor.resolvingPendingVO2Offset(profileSettings, samples: samples, now: at) {
            logger.info("VO2 max 校准偏置在手表有了估计后补存")
            updateProfileSettings(resolved)
        }
    }

    private func vo2MaxSamples(until at: Date) async -> [(date: Date, value: Double)] {
        guard admitsHealthReading else { return [] }
        do {
            return try await health.vo2MaxSamples(from: .distantPast, to: at)
        } catch {
            logger.notice("读取 VO2 max 样本失败，按无样本处理：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// 重读健康 app 里的性别、生日与经期（设置页「重新读取」、档案缺失时回前台）。锁屏或读失败保留上次的读数。
    /// A lock met by any of the reads (after the check at the start, research HK-1, 1 November 2026) keeps the last readings
    /// too: a cycle length or wheelchair use read as absent would rebuild the engine on another profile.
    func reloadHealthFacts() async {
        guard admitsHealthReading, UIApplication.shared.isProtectedDataAvailable else { return }
        let sex: Sex?
        let dateOfBirth: DateComponents?
        do {
            sex = try profileReader.biologicalSex()
            dateOfBirth = try profileReader.dateOfBirthComponents()
        } catch {
            logger.notice("重读性别 / 生日失败：\(String(describing: error), privacy: .public)")
            return
        }
        let cycleLength: Double?
        let usesWheelchair: Bool?
        do {
            cycleLength = try await optionalMenstrualCycleLength()
            usesWheelchair = try readWheelchairUse()
        } catch {
            logger.notice("Protected data unavailable (locked) while re-reading the health facts: the last readings stay")
            return
        }
        let facts = HealthProfileFacts(
            sex: sex, dateOfBirth: dateOfBirth, menstrualCycleLengthDays: cycleLength, usesWheelchair: usesWheelchair
        )
        // 阶段 7 Task 7：轮椅使用不在档案里、却进年龄服务（推动次数代替步数）；它变了档案不变也要重建。
        let wheelchairChanged = healthFacts.map { $0.usesWheelchair != facts.usesWheelchair } ?? false
        healthFacts = facts
        let nightSourceChanged = await refreshNightSource()
        rebuildEngine(facts: facts, force: wheelchairChanged || nightSourceChanged)
        await refreshWhoopStepWrites()
        if hub != nil {
            await startObserversIfNeeded()
        }
    }

    /// 首启引导走完（规格 10.7）：记下，然后走一次触发 2（申请授权已在引导里做过，这里系统直接返回）。
    ///
    /// The first day (UI plan lane 3, 21 November 2026): when the backfill is unfinished (the early read still reading, at
    /// `.whoop` or `.health`, or waiting for its replay; `readHistoryDuringOnboarding()`) and the hub exists, the backfill runs
    /// first: it joins the read in flight and runs once more with the engine (`continueBackfill()`), then the full replay and its one
    /// `.backfill` settlement, so the first picture is drawn once, against the whole history. Home is already on screen (the root
    /// route follows the flag), showing "Getting your history" with the backfill's rule until the settlement's scene revision.
    /// A run that stops short (a locked phone, the source lists not ready) returns, and the foreground trigger follows as before.
    /// Otherwise (no hub, the backfill completed with nights or not needed; not yet decided, unless "Use my data" asked for Health a moment
    /// ago, `OnboardingPipelineHold.backfillUnfinished`) today's order; a failed replay leaves the progress at the replay and the foreground
    /// trigger's `startBackfill()` tries again, so nothing is lost.
    ///
    /// The decision and the replay run as one task, `firstDayReplay`, registered in the same main-actor turn as the flag is set (no
    /// suspension between them): a foreground trigger from the scene phase that arrives meanwhile (the person leaves the app and
    /// comes back while the replay runs) waits for it in `appBecameActive()`, so the foreground settlement never runs before or
    /// beside the replay. This call's own `appBecameActive()` follows; two foreground triggers of one hub are merged or find the
    /// day settled, as before.
    func completeOnboarding() async {
        updatePreferences { $0.onboardingCompleted = true }
        await beginFirstDay().value
    }

    /// The one way to begin with the person's own data (D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, 3.1): "Use my data" on
    /// the sample day's page, before onboarding is completed and after, and "Allow access" in Settings while Health is put off. The
    /// choice is stored, Apple's sheet comes up, and this returns once it is answered.
    ///
    /// Before onboarding is completed the history is then read early, as after the tour's Health page (`readHistoryAhead()`), and
    /// `completeOnboarding()` replays it. Afterwards the first day's order runs from here, and nobody waits for it: the history and its
    /// replay, then the foreground trigger. It is registered (`firstDayReplay`) in the same main-actor turn as the choice is stored, so
    /// the return to the app when Apple's sheet closes waits for it, instead of settling a first picture without a history.
    func startUsingHealth() async {
        askForHealthAgain()
        updatePreferences {
            $0.healthChoice = .requested
            $0.notificationChoice = HealthConsent.notificationChoice(keeping: $0.notificationChoice)
        }
        guard preferences.onboardingCompleted else {
            await requestHealthAuthorizationOnce()
            await ensureHealthReady()
            readHistoryAhead()
            return
        }
        _ = beginFirstDay {
            await self.requestHealthAuthorizationOnce()
            await self.ensureHealthReady()
        }
        await requestHealthAuthorizationOnce()
    }

    /// The first day's order (`completeOnboarding()`, `startUsingHealth()`): `preparation`, then, where the backfill still owes the first
    /// picture its history, the backfill and its replay, as the one task `firstDayReplay`, registered before this returns; after it the
    /// foreground trigger. The returned task ends with that trigger. A person who has left the app meanwhile gets it on coming back
    /// (`AppRootView`): run here, it would mark the app as in the foreground.
    private func beginFirstDay(after preparation: @escaping @MainActor () async -> Void = {}) -> Task<Void, Never> {
        let replay = Task { @MainActor in
            await preparation()
            let progress: BackfillProgress? = await self.backfill.progress()
            let unfinished: Bool = OnboardingPipelineHold.backfillUnfinished(
                progress: progress, asksForHealthNow: self.preferences.healthChoice == .requested
            )
            let order = OnboardingPipelineHold.completion(hasHub: self.hub != nil, backfillUnfinished: unfinished)
            if order == .replayFirst {
                await self.continueBackfill()
            }
        }
        firstDayReplay = replay
        return Task { @MainActor in
            await replay.value
            if self.firstDayReplay == replay {
                self.firstDayReplay = nil
            }
            guard self.foreground.isActive else { return }
            await self.appBecameActive()
        }
    }

    /// 首启第五步「允许通知」与设置页的手动入口：记下选择再申请通知权限（急性红色与周通知、「起身走走」，时间敏感级别靠 entitlement）。
    func requestNotificationAuthorization() async {
        updatePreferences { $0.notificationChoice = NotificationConsent.choice(allowTapped: true) }
        await notifications.requestAuthorization()
    }

    /// 首启第五步「稍后」：只记下选择，不申请；引导结束后的启动工作据此不再弹授权窗（`NotificationConsent`），设置页可手动开启。
    func deferNotificationAuthorization() {
        updatePreferences { $0.notificationChoice = NotificationConsent.choice(allowTapped: false) }
    }

    /// 系统里此刻的通知授权（设置页「通知」一节）。
    func notificationPermission() async -> NotificationPermission {
        await notifications.permission()
    }

    /// HealthKit 读权限是否已经请求过（读权限的授予与否 HealthKit 不告诉 app，只能知道「请求过没有」）。
    /// nil = 设备不支持健康数据。While Health is put off ("Look around first"), and before the first screen is answered, it reads as not
    /// requested (`HealthConsent.wasRequested`).
    func healthAuthorizationRequested() async -> Bool? {
        let bySystem: Bool? = await healthAuthorizer.authorizationRequested(nightSource: nightSource)
        return HealthConsent.wasRequested(bySystem: bySystem, admitsReading: admitsHealthReading)
    }

    // MARK: - WHOOP 连接（规格 11.3：凭据粘贴一次存 Keychain，授权走 ASWebAuthenticationSession）

    /// 重新合成连接状态：Keychain 两项 + 令牌 actor 的判定 + 库里的「需要重新授权」标志行。
    func refreshWhoopState() async {
        // Public build: never connected; the keychain and the store's re-authorization flag are not read.
        guard whoopAvailable else {
            whoopState = .notConfigured
            return
        }
        var hasClientID = false
        do {
            _ = try credentials.clientID()
            hasClientID = true
        } catch WhoopError.missingCredentials {
            hasClientID = false
        } catch {
            logger.notice("读取 WHOOP client ID 失败：\(String(describing: error), privacy: .public)")
        }
        var hasTokens = false
        do {
            hasTokens = try credentials.tokens() != nil
        } catch {
            logger.notice("读取 WHOOP 令牌失败：\(String(describing: error), privacy: .public)")
        }
        let sessionNeedsReauth = await whoopSession.needsReauthorization
        let storeFlag = (try? await store.whoopReauthorizationNeeded()) ?? false
        whoopState = WhoopConnectionState.resolve(
            hasClientID: hasClientID, hasTokens: hasTokens,
            sessionNeedsReauthorization: sessionNeedsReauth, storeFlagNeedsReauthorization: storeFlag
        )
    }

    /// 设置页粘贴的凭据存 Keychain（`AfterFirstUnlockThisDeviceOnly`）。secret 为空 = 公共客户端（规格 11.3 并行动作通过后）。
    /// 代码库与安装包里没有任何凭据。
    func saveWhoopCredentials(clientID: String, clientSecret: String) async throws {
        guard whoopAvailable else { throw WhoopUnavailable.NotInThisBuild() }
        let id = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = clientSecret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { throw WhoopError.missingCredentials }
        try credentials.storeClientCredentials(id: id, secret: secret.isEmpty ? nil : secret)
        await refreshWhoopState()
    }

    /// 走一次 OAuth（`WebAuthenticator`：`ASWebAuthenticationSession` + `longroad://whoop/callback`，ephemeral 会话），
    /// 换到的令牌由同一个 `WhoopSession` 存 Keychain 并清掉「需要重新授权」。成功后立即结算一次：编排器拿到可用令牌就把库里的
    /// 标志行写回 false（`SettlementCoordinator.resolveReauthorizationIfNeeded`），组件字幕随下一次场景刷新恢复；同时开始首次回填。
    func connectWhoop() async throws {
        guard whoopAvailable else { throw WhoopUnavailable.NotInThisBuild() }
        try await whoopAuthorizer.authorize(credentials: credentials, session: whoopSession)
        await refreshWhoopState()
        // 车道 I：库里还没有 Apple 夜时，连上 WHOOP 就回到 WHOOP 来源（回填随之换成读 WHOOP）。
        if await refreshNightSource(), let healthFacts {
            rebuildEngine(facts: healthFacts, force: true)
        }
        // 首次启动回填立即开始（规格 11.3）：首启引导中 `appBecameActive` 什么也不做，回填不能等引导走完才开始拉 WHOOP。
        startBackfill()
        Task { await self.appBecameActive() }
    }

    /// 断开 WHOOP（设置页「断开 WHOOP」；隐私政策承诺「在设置里断开 WHOOP 会删除手机上的 WHOOP 凭据」）。阶段 5 B 线起经数据删除服务
    ///（`DataErasureService`，墓碑 + 先停流水线）：尽力撤销 WHOOP 授权（`DELETE /v2/user/access`）→ 令牌 actor 删掉 Keychain 里的令牌与
    /// client ID / secret、清进程内令牌副本与「需要重新授权」→ `deleteWhoopData` 时再删 WHOOP 来源的记录与由它算出的一切（R-P5-B10）。
    /// `keepHistory`（缺省，设置页原来的按钮）不删历史。删了 WHOOP 数据时按同一档案重建引擎一侧（新的一代，内存里不留旧状态）。
    /// 随后走一次触发 2：编排器读到「未连接」（`WhoopReadError.notConnected`）会把库里挂着的「需要重新授权」标志解除，场景刷新据此把组件
    /// 字幕里的「需要重新连接 WHOOP」换掉。某一步失败（Keychain 删不掉）照样重读状态再抛出，设置页如实说没删干净；墓碑留着，下次启动续做。
    func disconnectWhoop(mode: WhoopDisconnectMode = .keepHistory) async throws {
        // Public build: no screen offers this, and stored WHOOP history from an internal build stays untouched.
        guard whoopAvailable else { throw WhoopUnavailable.NotInThisBuild() }
        do {
            try await erasure.perform(mode.request)
        } catch {
            logger.error("断开 WHOOP 没做完（下次启动续做）：\(String(describing: error), privacy: .public)")
            await refreshWhoopState()
            throw error
        }
        await afterWhoopDisconnect(deletedData: mode == .deleteWhoopData)
        Task { await self.appBecameActive() }
    }

    /// 断开之后的内存状态（设置页与启动续做共用；不触发流水线——设置页之后自己走一次触发 2，启动续做由正常的启动流程接着走）。
    func afterWhoopDisconnect(deletedData: Bool) async {
        await refreshWhoopState()
        // 车道 I：删了 WHOOP 数据、又没有令牌 → 夜间来源按 R-P7-I10 变成 Apple Watch（没选过来源时）。
        let nightSourceChanged = await refreshNightSource()
        if deletedData || nightSourceChanged, let healthFacts {
            rebuildEngine(facts: healthFacts, force: true)
        }
        sceneRevision += 1
    }

    // MARK: - 首次启动回填（规格 11.3）

    /// 回填未完成就接着做。有触发中枢时经它跑（在代际闸里）：完成且改变了历史的那一次，中枢按 `.backfill` 重结算并刷新场景，
    /// app 屏随之重读；中枢已被新一代取代时它什么也不做（nil），不在闸外另跑——新一代的触发会接着做。
    /// 档案或 HealthKit 还没就绪（首启引导中刚连上 WHOOP）时没有中枢、也没有引擎（两者在 `apply` 里一起建、一起清）：直接跑，
    /// WHOOP 一步照拉，做到需要 HealthKit 或引擎的那一步停下，就绪之后的触发接着做。并发进来的由回填服务合并成一次。
    /// WHOOP's nights are not Health's: connected on the tour's first page they come before the Health page is answered, up to the step that
    /// reads Health, which finds no source lists.
    func continueBackfill() async {
        guard admitsHealthReading || (admitsHealth && nightSource == .whoop) else { return }
        let signpost = WorkSignpost.begin("backfill")
        defer { signpost.end() }
        var result: BackfillRunResult?
        if let hub {
            result = await hub.continueBackfill()
            // The run may have joined the early read in flight (`BackfillService.run` merges concurrent calls into the one in
            // flight, which runs without the engine) and come back paused at the replay: run once more, with the engine.
            if case .inProgress(let progress)? = result,
               OnboardingPipelineHold.runsAgainAfterJoining(
                   pausedAtReplayWithoutEngine: progress.phase == .replay && progress.issue == .engineUnavailable, hasHub: true
               ) {
                result = await hub.continueBackfill()
            }
        } else {
            // 阶段 5：没有中枢时也经代际闸（锁定、删除进行中不拉 WHOOP；删除的排空也等得到它）。
            let backfill = self.backfill
            result = await pipelineGate.perform { await backfill.run(engine: nil) }
        }
        if result?.requiresResettlement == true {
            sceneRevision += 1
        }
    }

    /// 另起任务接着回填，不挡调用方（首屏、设置页的连接按钮）。
    func startBackfill() {
        Task { await self.continueBackfill() }
    }

    // MARK: - 依赖 HealthKit 的一半

    /// "Look around first" (D-UI-25) keeps every door to Health shut until "Use my data" (`HealthConsent`): no request
    /// (`requestHealthAuthorizationOnce()`, `requestProfileAdditionsOnce()`), and nothing of what `admitsHealthReading` holds.
    var admitsHealth: Bool {
        HealthConsent.admitsHealth(choice: preferences.healthChoice)
    }

    /// Whether Health may be read now (`HealthConsent.admitsReading`): also not before the first screen, or the tour's Health page, is
    /// answered. No reading and no observer (`ensureHealthReady()`, `reloadHealthFacts()`, `vo2MaxSamples(until:)`), no history
    /// (`continueBackfill()`, `probeNightHistory()`), no trigger (`hub`). The doors ask, so whoever comes through them, a launch, an unlock,
    /// a widget button or a background task, is held alike.
    var admitsHealthReading: Bool {
        HealthConsent.admitsReading(
            choice: preferences.healthChoice, onboardingCompleted: preferences.onboardingCompleted, hasAsked: authorization != nil
        )
    }

    /// What this process holds of Health goes: the trigger hub with the engine side (a new generation, so what still runs of the old one
    /// is refused at the gate), the profile, the request, the probe's answer and the source lists, which a focus session begun from the
    /// widget would read the day through without passing a door. "Delete all data" (`resetAfterErasure()`), and "Look around first" said
    /// after an earlier "Use my data" (`updatePreferences(_:)`: the app ended between the two).
    private func forgetHealth() {
        _ = pipelineGate.issueGeneration()
        engine = nil
        coordinator = nil
        notificationCoordinator = nil
        insightsSlot.set(nil)
        builtHub = nil
        backgroundRefresh = nil
        profile = nil
        healthFacts = nil
        healthReady = false
        healthGate.reset()
        hasWhoopStepWrites = false
        authorization = nil
        authorizedNightSource = nil
        healthRequestAnswered = nil
        nightHistoryProbe = nil
        let health = self.health
        Task { await health.forgetSources() }
    }

    /// 一张授权页申请全部读权限（每个进程只在前台申请一次；已授权过系统直接返回）。并发进来的等同一个请求。
    /// A sheet that went away without an answer comes back by a button (`askForHealthAgain()`) or at the next launch, not by the return to
    /// the app that its going away is.
    func requestHealthAuthorizationOnce() async {
        guard admitsHealth, healthRequestAnswered != false else { return }
        if let authorization {
            await authorization.value
            await learnHealthAnswer()
            return
        }
        // 车道 I：任务里先定夜间来源——Apple Watch 来源多申请 Apple 夜间读项（首启引导跳过 WHOOP 的人在这一步就申请齐）。
        // 检查与登记之间不能有挂起点，否则并发进来的会各弹一次。
        let healthAuthorizer = self.healthAuthorizer
        let task = Task { @MainActor in
            await self.refreshNightSource()
            self.authorizedNightSource = self.nightSource
            await healthAuthorizer.requestAuthorization(sex: nil, nightSource: self.nightSource)
            await self.learnHealthAnswer()
        }
        healthRequestAnswered = nil
        authorization = task
        await task.value
    }

    /// Asks iOS, once Apple's sheet has gone, whether it was answered. Where it would still ask, the request is forgotten: kept, "Drawing your
    /// own day now" stood until the next launch, and no button asked again (a review, 25 December 2026). Reading is not held by it: iOS says
    /// the same of a person with a year of their own days when one kind of data was added since. Where it cannot say (a locked phone), the
    /// next foreground trigger comes by here again (`requestHealthAuthorizationOnce()`).
    private func learnHealthAnswer() async {
        guard healthRequestAnswered == nil else { return }
        healthRequestAnswered = await healthAuthorizer.authorizationRequested(nightSource: nightSource)
        guard healthRequestAnswered == false else { return }
        authorization = nil
        authorizedNightSource = nil
    }

    /// "Use my data" and "Allow access" ask anew after a sheet that went away without an answer. What was read meanwhile was read without one
    /// (no birthday, no source lists): it goes, so that this is a first day like any other. Not where an engine runs, whose person has
    /// answered before.
    func askForHealthAgain() {
        guard healthRequestAnswered == false else { return }
        if builtHub == nil {
            forgetHealth()
        }
        healthRequestAnswered = nil
    }

    /// 知道档案性别之后比首启那张授权页多出来的读项（阶段 7 Task 34，裁定 R-P7-I4）：女性档案是生殖健康三类（避孕、妊娠、哺乳，
    /// `HealthReadItem.additions(for:)`），其余档案没有、不申请。首启那张授权页时性别未知（性别本身要先读），所以只能读到档案之后再申请一次；
    /// HealthKit 只为还没决定过的类型弹页，已决定过的直接返回。每个进程每个性别只申请一次；只从前台入口调（`appBecameActive`），后台不弹页。
    /// 读不读得到由周期来源判（`ReproductiveStatusWiring`：请求过才算读到）。生产月经规则还用不到区间时不申请（`ReproductiveStatusWiring.isActive`）。
    func requestProfileAdditionsOnce() async {
        guard admitsHealth, ReproductiveStatusWiring.isActive, let sex = healthFacts?.sex, profileAdditionsRequested != sex,
              !HealthReadItem.additions(for: sex).isEmpty else { return }
        // 检查与登记之间不能有挂起点，否则并发进来的会各弹一次。
        profileAdditionsRequested = sex
        await healthAuthorizer.requestAuthorization(sex: sex, nightSource: nightSource)
    }

    /// 补齐依赖 HealthKit 的一半；返回此刻是否就绪（闸门的判定）。
    @discardableResult
    func ensureHealthReady() async -> Bool {
        guard admitsHealthReading else { return false }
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
    /// Since D1 (8 November 2026) the queries themselves are normally executed at launch by the app delegate
    /// (`HealthObserverAdapter.executeAtLaunch`); this step then only (re-)enables background delivery.
    ///
    /// 性别 / 生日读不到（未填、未授权）是档案缺失；撞上锁屏（`HealthSourceError.protectedDataUnavailable`，profile reader 与查询层都把
    /// `errorDatabaseInaccessible` 归一成它）不是——返回 false，不 apply，稍后再读。
    /// 经期查询失败只是周期项为 nil（锁屏同样稍后再读，轮椅使用也是）。来源缓存刷不上也返回 false：之后的日内桶、锻炼、Apple 日聚合都要它。
    private func prepareHealth() async -> Bool {
        var sex: Sex?
        var dateOfBirth: DateComponents?
        do {
            sex = try profileReader.biologicalSex()
            dateOfBirth = try profileReader.dateOfBirthComponents()
        } catch HealthSourceError.protectedDataUnavailable {
            logger.notice("受保护数据不可读（锁屏），档案稍后再读")
            return false
        } catch {
            logger.error("读取性别 / 生日失败，档案缺失：\(String(describing: error), privacy: .public)")
        }

        let cycleLength: Double?
        let usesWheelchair: Bool?
        do {
            cycleLength = try await optionalMenstrualCycleLength()
            usesWheelchair = try readWheelchairUse()
        } catch {
            logger.notice("受保护数据不可读（锁屏），经期与轮椅使用稍后再读")
            return false
        }

        let facts = HealthProfileFacts(
            sex: sex, dateOfBirth: dateOfBirth, menstrualCycleLengthDays: cycleLength, usesWheelchair: usesWheelchair
        )
        // 阶段 7 Task 7：轮椅使用不在档案里、却进年龄服务（推动次数代替步数）；它变了档案不变也要重建。
        let wheelchairChanged = healthFacts.map { $0.usesWheelchair != facts.usesWheelchair } ?? false
        healthFacts = facts
        let nightSourceChanged = await refreshNightSource()
        rebuildEngine(facts: facts, force: wheelchairChanged || nightSourceChanged)

        do {
            try await health.refreshSourceCache()
        } catch {
            logger.error("来源缓存刷新失败，稍后再试：\(String(describing: error), privacy: .public)")
            return false
        }
        await refreshWhoopStepWrites()
        // The consent ended while this read ("Look around first", a deletion): nothing of it stays.
        guard admitsHealthReading else {
            forgetHealth()
            return false
        }
        Task { await self.startObserversIfNeeded() }
        Task { await self.resolvePendingVO2Offset() }
        return true
    }

    /// 健康 app 里的轮椅使用（阶段 7 Task 4）。只进档案事实、不进引擎档案；读不到（未授权、没设置）就是 nil，
    /// 不挡档案的其余部分。Throws only on a locked device (`HealthSourceError.protectedDataUnavailable`, research HK-1): read
    /// as nil, the lock would rebuild the age side as if the person used no wheelchair.
    private func readWheelchairUse() throws -> Bool? {
        do {
            return try profileReader.wheelchairUse()
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("读取轮椅使用失败，按没设置处理：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// The profile's cycle length (`menstrualCycleLength()`), a failed read taken as no record. Throws only on a locked device
    /// (`HealthSourceError.protectedDataUnavailable`, research HK-1): the caller keeps its last readings instead of a profile
    /// without a cycle.
    private func optionalMenstrualCycleLength() async throws -> Double? {
        do {
            return try await menstrualCycleLength()
        } catch HealthSourceError.protectedDataUnavailable {
            throw HealthSourceError.protectedDataUnavailable
        } catch {
            logger.notice("读取经期记录失败，周期项按无记录处理：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 按 HealthKit 读数 + 当前设置合成档案并装配引擎一侧（`force`：设置变了但档案没变时也重建——年龄服务持有设置）。
    func rebuildEngine(facts: HealthProfileFacts, force: Bool) {
        let built = UserProfileBuilder.profile(
            sex: facts.sex, dateOfBirth: facts.dateOfBirth, settings: profileSettings,
            menstrualCycleLengthDays: facts.menstrualCycleLengthDays, on: now(), calendar: calendar, nightSource: nightSource
        )
        apply(built, settings: profileSettings, force: force)
    }

    /// The device's time zone changed (29 October 2026; `adoptTimeZoneIfChanged` calls this inside the pipeline gate's exclusive
    /// section, so no pipeline is in flight and none starts): every calendar holder takes `fresh`. The holders built once are
    /// swapped in place (HealthKit, the scene and its reload budget, the action lines, and since 30 October 2026 the experiment
    /// unit service, the check-in and unwell-tag services and the WHOOP traffic governor) or rebuilt (acute daily cap, weekly jobs,
    /// the profile reader); the per-profile side (settlement with its 14:00 cutoff, age, actions, notifications, hub, background
    /// refresh) is rebuilt through the usual path, a new generation.
    func adoptCalendar(_ fresh: Calendar) async {
        calendar = fresh
        await health.adopt(calendar: fresh)
        await reloadBudget.adopt(calendar: fresh)
        await scene.adopt(calendar: fresh)
        actionLineReader.set(ActionWiring.lineReader(store: store, calendar: fresh, language: AppLanguage.current))
        acuteGate = AcuteNotificationGate(defaults: defaults, now: now, calendar: fresh)
        weeklyJobs = Self.makeWeeklyJobs(store: store, defaults: defaults, now: now, calendar: fresh, insightsSlot: insightsSlot)
        // The user's own entries (30 October 2026): a session's rest day and zone offset, a check-in's slot and offset, an unwell
        // tag's local day, the 429 day count and the profile reader's local days follow the zone from now on.
        await ExperimentWiring.adopt(calendar: fresh, in: experiments, defaults: defaults, locale: .current)
        await feelCheckIns.adopt(calendar: fresh)
        await userStateTags.adopt(calendar: fresh)
        whoopTraffic?.adopt(calendar: fresh)
        profileReader = profileReader.adopting(calendar: fresh)
        if let healthFacts {
            rebuildEngine(facts: healthFacts, force: true)
        }
    }

    /// A notification reported a time-zone or significant time change (`startTimeZoneObservation`): swap the calendar when the
    /// zone differs; with the app in front no foreground trigger follows, so run trigger 3 once more and re-read the scene.
    func timeZoneMayHaveChanged() async {
        guard await adoptTimeZoneIfChanged(), foreground.isActive else { return }
        await hub?.protectedDataAvailable()
        sceneRevision += 1
    }

    /// 来源缓存刷上之后才读得出（`HealthKitSource.hasWhoopStepWrites` 读缓存，不查询）。
    func refreshWhoopStepWrites() async {
        // Public build: the duplicate-steps hint names WHOOP, so it is never shown (onboarding step and Apple Health page).
        guard whoopAvailable else {
            hasWhoopStepWrites = false
            return
        }
        do {
            hasWhoopStepWrites = try await health.hasWhoopStepWrites()
        } catch {
            logger.notice("WHOOP 步数写入检测失败（来源缓存未就绪）：\(String(describing: error), privacy: .public)")
        }
    }

    /// 有触发中枢（档案齐全）才开后台交付：没有引擎时后台交付只会白白唤醒 app。The observer queries themselves are usually executed
    /// already, at launch (`HealthObserverAdapter.executeAtLaunch`, D1); `start` executes them first when they are not (onboarding
    /// completed in this process). One adapter per process; its deliveries reach the **current** hub (`healthObserverDelivered`).
    private func startObserversIfNeeded() async {
        guard hub != nil, let healthStore else { return }
        await HealthObserverAdapter.process(store: healthStore).start()
    }

    /// A HealthKit observer's delivery (`HealthObserverAdapter`, D1, 8 November 2026). The queries are executed at launch, so on a
    /// background launch this is often the first thing to ask for the composition root: it is built here, as for a BGTask or a
    /// notification action. A root that cannot be built answers nothing (logged); the observer's completion handler runs anyway.
    static func healthObserverDelivered(_ identifier: String) async {
        let environment: AppEnvironment
        do {
            environment = try await shared()
        } catch {
            Logger(subsystem: "com.longroad.app", category: "app-environment")
                .error("HealthKit 交付到达时组合根启动失败：\(String(describing: error), privacy: .public)")
            return
        }
        await environment.observerDelivered(identifier)
    }

    /// Completes the HealthKit half first when this process has not yet (a background launch: nothing else read the profile),
    /// as the BGTask handler does: no authorization sheet, and on a locked phone the readiness gate answers at once, so the
    /// delivery returns without a hub and the unlock trigger settles. Not before onboarding is completed or while a deletion is in
    /// progress (the deletion left the profile unread on purpose). Then the delivery goes to the current hub, if any.
    ///
    /// Before onboarding is completed the delivery is counted and answered, and drives nothing (UI plan lane 3, 21 November 2026,
    /// `OnboardingPipelineHold.deliveryDrivesHub`): the hub exists from the Health page on, and a sleep delivery would settle, and a
    /// step delivery refresh the scene and reload the widgets, while onboarding is on screen. Get started's foreground trigger
    /// settles anyway.
    private func observerDelivered(_ identifier: String) async {
        guard OnboardingPipelineHold.deliveryDrivesHub(onboardingCompleted: preferences.onboardingCompleted) else {
            if !erasure.isPending {
                ObserverDeliveryCounts.record(identifier, in: defaults, at: now(), calendar: calendar)
            }
            logger.notice("HealthKit delivery \(identifier, privacy: .public) before onboarding is completed: counted, nothing run")
            return
        }
        if !erasure.isPending {
            // 前台正在等用户点授权页时（首次启动），先等它：授权前读档案只会读到错误。
            if let authorization { await authorization.value }
            await ensureHealthReady()
        }
        if hub == nil {
            logger.notice("HealthKit delivery \(identifier, privacy: .public) with no trigger hub (locked, no profile or onboarding not done): answered, nothing run")
        }
        await healthObserverFired(identifier)
    }

    private func healthObserverFired(_ identifier: String) async {
        // Research BG-1: how often each type wakes the app, per day (`ObserverDeliveryCounts`, in the diagnostics report); not
        // while a deletion is in progress (its purge of the App Group could otherwise be followed by a count).
        if !erasure.isPending {
            ObserverDeliveryCounts.record(identifier, in: defaults, at: now(), calendar: calendar)
        }
        let signpost = WorkSignpost.begin("healthObserver")
        await hub?.healthObserverFired(identifier: identifier)
        signpost.end()
        // In the foreground the delivery's refresh redraws Home at once (it used to wait for Home's minute reload).
        if foreground.isActive {
            sceneRevision += 1
        }
    }

    /// 首屏之后的一次性工作：后台刷新提交（14 天睡眠 fetch + submit），以及——只在没有记录本人选择时（这版之前走完的引导）——
    /// 补申请一次通知授权。引导里选了「稍后」不申请（`NotificationConsent.requestsAtStartup`），设置页「通知」一节可手动开启。
    private func scheduleDeferredStartupWork() {
        guard !deferredStartupScheduled else { return }
        deferredStartupScheduled = true
        let requestsNotifications = NotificationConsent.requestsAtStartup(choice: preferences.notificationChoice)
        if requestsNotifications {
            updatePreferences { $0.notificationChoice = .requested }
        }
        let notifications = self.notifications
        let backgroundRefresh = self.backgroundRefresh
        Task {
            if requestsNotifications {
                await notifications.requestAuthorization()
            }
            await backgroundRefresh?.submitNext()
        }
    }

    // MARK: - 阶段 5 B 线：权益转换与删除之后的内存状态

    /// 权益的转换回调（`EntitlementService` 串行调）。锁定：撤未发出的通知（结算不跑，不会有新的；预约着的周报也撤）、取消 BG 请求、
    /// reload 组件（组件读 App Group 的访问缓存换成锁定条目）。放行：锁定一天以上就重开首次回填（R-P5-B7，按锁定起点定窗口），重新提交 BG、
    /// reload 组件，结算、刷新场景并接着回填。本进程的第一次判定（`from == nil`）只做幂等的那部分：锁定的清理、需要时重开回填（之后的
    /// 流水线由正常的启动流程走）。
    func entitlementChanged(_ transition: EntitlementTransition) async {
        entitlement = transition.to
        if transition.becameLocked {
            logger.notice("权益锁定：流水线暂停，撤未发出的通知、取消后台刷新")
            await systemCleaner.removePendingNotifications()
            await systemCleaner.cancelBackgroundTasks()
            if transition.from != nil {
                await systemCleaner.reloadWidgets()
            }
        } else if transition.becameAdmitted {
            if transition.requiresCatchUpBackfill {
                let rearmed = await backfill.rearm(lockedSince: transition.lockedSince)
                logger.notice("锁定一天以上后放行：\(rearmed ? "重开回填补齐缺口" : "回填本来就没完成，照常接着做", privacy: .public)")
            }
            guard transition.from != nil else { return }
            await systemCleaner.reloadWidgets()
            await backgroundRefresh?.submitNext()
            // 不走 `appBecameActive`：转换可能在后台到达（家长批准经更新流），不能把前台标志置真。按触发 3 的语义「重跑一次」结算与刷新，
            // 再接着回填（重开的回填从这里开始拉）。
            Task {
                await self.hub?.protectedDataAvailable()
                self.startBackfill()
                self.sceneRevision += 1
            }
        }
    }

    /// 删除全部数据之后（设置页与启动续做共用，R-P5-B11）：签发新的一代让旧中枢全部失效，清掉引擎一侧、档案与 HealthKit 就绪状态
    ///（`forgetHealth()`），偏好与档案项的内存副本重读（已清空 → 引导）；下一次建引擎生成新种子。权益重读（访问缓存随 App Group 一起清了）。
    /// iOS still allows Health after it; nothing reads before the first screen is answered (`admitsHealthReading`).
    ///
    /// 已知的余量（与导入备份同一类，见 `importEncryptedBackup`）：实验单元服务只建一次、持有启动时的种子，删除之后到下次启动之前的会话
    /// 仍按旧种子抽签——种子是随机数不是用户数据，抽签与结局独立，不影响实验的有效性。
    func resetAfterErasure() async {
        forgetHealth()
        deferredStartupScheduled = false
        // 删除之前点开的通知落点不再有意义（那条通知的记录也删了）。
        pendingLanding = nil
        // What the interface keeps in this app's own user defaults, where the erasure's steps do not reach: the widget card's close mark
        // and the scene Home's hint. Here, because every deletion ends here: done, failed half way, or finished at a later launch.
        WidgetOffer.isClosed = false
        SceneHome.touchHint = .new
        adoptPreferences(AppPreferences.load(from: defaults))
        profileSettings = ProfileSettings.load(from: defaults.defaults)
        await refreshWhoopState()
        await entitlements.refresh()
        sceneRevision += 1
        logger.notice("删除全部数据之后：内存状态回到首启")
    }

    // MARK: - 私有

    /// 重算夜间来源；变了就换回填服务（结算编排器与触发中枢随调用方接着的重建一起换），返回是否变了。授权每个进程申请一次、
    /// 申请前先重算（`requestHealthAuthorizationOnce`），所以进程中途才换成 Apple Watch 的（断开 WHOOP 并删数据）下次启动补申请。
    ///
    /// 车道 I T32 缺口 ②：每次重算都让库对一遍（`VitalsStore.recordNightSourceSwitch`，幂等）——库里数据现在的来源与重算的不同
    /// （设置里换了来源），就记一次换来源：读的一侧从此按时间线只留当时生效来源的记录，换的那一夜进硬件更换（R-P7-I10）；
    /// 库里数据本来就是这个来源、或还没有周期，它什么也不记。不只在内存里的来源变了时才对：设置改了之后进程没来得及重算就被杀、
    /// 或上次记失败，下次启动照样补上（之后引擎读到硬件更换变了，全量重放）。记失败只记日志，来源照换。
    @discardableResult
    private func refreshNightSource() async -> Bool {
        let resolved = await Self.resolveNightSource(
            whoopAvailable: whoopAvailable, settings: profileSettings, credentials: credentials, store: store
        )
        do {
            try await store.recordNightSourceSwitch(to: resolved, at: now())
        } catch {
            logger.error("换夜间来源的记录没写成：\(String(describing: error), privacy: .public)")
        }
        guard resolved != nightSource else { return false }
        logger.notice("夜间来源 \(self.nightSource.rawValue, privacy: .public) → \(resolved.rawValue, privacy: .public)")
        nightSource = resolved
        backfill = Self.makeBackfill(nightSource: resolved, whoop: whoop, store: store, health: health, now: now, traffic: whoopTraffic)
        return true
    }

    /// 裁定 R-P7-I10：档案设置里选过就用选的；没选过先看库里最新的周期——WHOOP 的 → WHOOP，Apple 合成的（`aw-`）→ Apple Watch；
    /// 库里还没有周期时看 WHOOP 连没连上（Keychain 里有令牌）。于是 WHOOP 用户逐位照旧；首启跳过 WHOOP 的人按 Apple Watch 读，
    /// 在还没有 Apple 夜落库之前连上 WHOOP 就回到 WHOOP；已有 Apple 历史之后再连 WHOOP 不自动换（换来源 = 换设备，基线不混，
    /// 得是本人在设置里的决定）。不落盘：每次从库与 Keychain 现算。
    /// The rule itself is the pure `NightSourceResolution.resolve`; the public build (`whoopAvailable == false`) is always Apple Watch
    /// and reads neither the store nor the credentials for it.
    private static func resolveNightSource(
        whoopAvailable: Bool, settings: ProfileSettings, credentials: any WhoopCredentialStore, store: VitalsStore
    ) async -> NightSource {
        var latestCycleIsAppleNight: Bool?
        if whoopAvailable, settings.nightSource == nil, let latest = try? await store.latestCycle(before: .distantFuture) {
            latestCycleIsAppleNight = AppleNightRecord.isAppleNight(latest.cycleID)
        }
        return NightSourceResolution.resolve(
            whoopAvailable: whoopAvailable, settings: settings, latestCycleIsAppleNight: latestCycleIsAppleNight,
            whoopConnected: (try? credentials.tokens()) != nil
        )
    }

    /// 回填服务：Apple Watch 来源读 Apple 夜、不接 WHOOP 流量闸；WHOOP 来源照旧。
    private static func makeBackfill(
        nightSource: NightSource, whoop: any WhoopReading & WhoopBackfillReading, store: VitalsStore, health: HealthKitSource,
        now: @escaping @Sendable () -> Date, traffic: WhoopTrafficGovernor?
    ) -> BackfillService {
        let summaries = HealthKitSummaryAdapter(source: health, now: now)
        switch nightSource {
        case .appleWatch:
            return BackfillService(
                whoop: AppleNightlyReader(health: health, store: store, now: now), store: store, health: summaries, now: now, traffic: nil
            )
        case .whoop:
            return BackfillService(whoop: whoop, store: store, health: summaries, now: now, traffic: traffic)
        }
    }

    /// 档案不变则不重建：重建会丢掉几个 actor 里的在飞状态。
    private func apply(_ newProfile: UserProfile?, settings: ProfileSettings, force: Bool = false) {
        guard force || newProfile != profile || engine == nil else { return }
        profile = newProfile
        guard let newProfile else {
            engine = nil
            coordinator = nil
            notificationCoordinator = nil
            insightsSlot.set(nil)
            builtHub = nil
            backgroundRefresh = nil
            logger.notice("档案缺性别或生日，引擎不启动")
            return
        }
        let seed = EngineSeed.loadOrCreate(defaults: defaults.defaults) { UInt64.random(in: .min ... .max) }
        // 阶段 4 Task 3：居住地假日表，与寿命表同一条解析链（设置页 > 设备「地区」> WORLD）；设置页改地区会走到这里重建。
        let holidays = HolidayRegion.calendar(settings: settings, locale: .current)
        // 阶段 4 Task 4：设置里登记的 WHOOP 换设备时刻（规格 5.7）；改了它设置页走 updateProfileSettings 重建到这里，
        // 下一次运行发现已处理过的行上标记变了即全量重放。
        let hardwareChanges = settings.whoopHardwareChanges
        let engine = EngineService(
            store: store, profile: newProfile, seed: seed, now: now,
            cycleProvider: cycleProvider(for: newProfile),
            holidays: { holidays },
            hardwareChanges: { hardwareChanges }
        )
        self.engine = engine
        let summaries = HealthKitSummaryAdapter(source: health, now: now)
        let lifeTable: LifeTable?
        do {
            lifeTable = try LifeTableRegion.table(settings: settings, locale: .current)
        } catch {
            // 内置寿命表缺失是资源级故障：结算退回骨架（微生命 0、「校准中」），不让 app 起不来。
            logger.error("寿命表加载失败，年龄结算退回骨架：\(String(describing: error), privacy: .public)")
            lifeTable = nil
        }
        // 阶段 7 Task 7：Apple 锻炼（非步数当量、VO2 max 高温剔除）与轮椅使用（推动次数代替步数）进年龄服务。
        let usesWheelchair = UserProfileBuilder.usesWheelchair(healthFacts?.usesWheelchair)
        let age: (any AgeSettling)? = lifeTable.map {
            AgeService(
                store: store, profile: newProfile, settings: settings, lifeTable: $0, health: summaries, calendar: calendar,
                activity: summaries, usesWheelchair: usesWheelchair
            )
        }
        let backfill = self.backfill
        // 阶段 7 车道 I Task 32：夜间来源为 Apple Watch 时结算读 Apple 夜（按 WHOOP 的形状），WHOOP 专有的请求预算与流量闸不接。
        let nightSource = self.nightSource
        let nightly: any WhoopReading = nightSource == .appleWatch ? AppleNightlyReader(health: health, store: store, now: now) : whoop
        let coordinator = SettlementCoordinator(
            whoop: nightly, store: store, health: summaries, engine: engine, age: age,
            budgetStore: nightSource == .whoop ? UserDefaultsRequestBudgetStore(defaults: defaults.defaults) : nil,
            backfill: backfill,
            traffic: nightSource == .whoop ? whoopTraffic : nil,
            now: now, calendar: calendar
        )
        self.coordinator = coordinator
        let foreground = self.foreground
        let experiments = self.experiments
        // 动作引擎（阶段 4b Task 16）：持有档案与引擎服务，随它们重建。寿命表与年龄结算同一张（校准重建回填日的微生命，R-A25）。
        let actions = ActionWiring.service(
            store: store, engine: engine, health: health, defaults: defaults, profile: newProfile, lifeTable: lifeTable, now: now,
            calendar: calendar
        )
        // 阶段 7 Task 19：数据产品的服务（补齐当天的报告、升版重算历史报告、详情层读口；Task 23 的图表序列按档案的基线选项与居住地假日表）。
        // 持有引擎服务，随它重建。
        let insights = InsightsService(
            store: store, engine: engine, preferences: defaults, now: now,
            baselineOptions: BaselineOptions.forProfile(newProfile), holidays: holidays, ageYears: newProfile.ageYears
        )
        insightsSlot.set(insights)
        // No blood pressure prompt (Roger, 1 November 2026, decision 12, F1), and since AgeEngine 3.7.0 (2 November 2026) Apple
        // Watch's hypertension notifications are not read at all.
        let notificationCoordinator = NotificationCoordinator(
            store: store, engine: engine, scheduler: notifications, gate: acuteGate, defaults: defaults,
            now: now, calendar: calendar, isForeground: { foreground.isActive },
            weeklyAction: { await actions.weeklyCandidate(deliverAt: $0, weekIndex: $1) },
            language: AppLanguage.current
        )
        self.notificationCoordinator = notificationCoordinator
        let hub = TriggerHub(
            coordinator: coordinator, scene: scene, health: health, focus: focus, now: now,
            backfill: { await backfill.run(engine: engine) },
            lateOutcomes: { await experiments.fillLateOutcomes() },
            weeklyJobs: weeklyJobs,
            notifications: notificationCoordinator,
            actions: actions,
            insights: insights,
            gate: pipelineGate,
            nightSource: nightSource,
            followUps: defaults
        )
        builtHub = hub
        let runner = BackgroundRefreshRunner(
            scheduler: backgroundScheduler, hub: hub, store: store, now: now, calendar: calendar, statsDefaults: defaults
        )
        backgroundRefresh = runner
        // 启动时那一次提交（`scheduleDeferredStartupWork`）若早于档案就绪——用户去健康 app 填完生日、性别回来，档案这时才有——那时还没有
        // 后台刷新、什么也没交，之后也没人再交：只有前台结算，没有清晨的后台结算与组件刷新，直到进程重启。这里补交；档案变了的重建再交一次
        // 也无妨（同一标识符只留最新的请求）。锁定或删除进行中不交（锁定转换取消了 BG 请求，放行时会重新提交）。
        if deferredStartupScheduled {
            let entitlements = self.entitlements
            let erasure = self.erasure
            Task {
                guard !erasure.isPending, await entitlements.admitsPipelines() else { return }
                await runner.submitNext()
            }
        }
        // 性别与年龄是个人健康信息，按 os_log 默认的 private 落日志。
        logger.info("引擎已就绪：\(newProfile.sex.rawValue)，\(Int(newProfile.ageYears)) 岁")
    }

    /// 触发 3：解锁后（`protectedDataDidBecomeAvailableNotification`）先补齐锁屏时没做成的依赖 HealthKit 的一半，再结算与刷新。
    /// Not before the first screen is answered, nor while Health is put off (`admitsHealthReading`): after "Delete all data" iOS still
    /// allows Health, and an unlock on the first screen read and stored 90 days of it.
    private func startLifecycleObservation() {
        guard lifecycleTask == nil else { return }
        lifecycleTask = Task { [weak self] in
            let notifications = NotificationCenter.default.notifications(named: UIApplication.protectedDataDidBecomeAvailableNotification)
            for await _ in notifications {
                guard let self else { return }
                guard self.admitsHealthReading else { continue }
                await self.ensureHealthReady()
                await self.hub?.protectedDataAvailable()
                // 锁屏时延后的回填 HealthKit 一步，解锁后接着做。
                self.startBackfill()
            }
        }
        startTimeZoneObservation()
    }

    /// 月经周期来源（阶段 3 Task 2；阶段 7 Task 12 改为周期模型，裁定 R-P7-M3、R-P7-M4）：女性且有经期记录的档案才有——每次引擎运行前查
    /// HealthKit 的经期起点（锚定规则读全部历史，旧规则 180 天，`menstrualLookbackStart`），档案周期长作后备，生殖健康区间取
    /// `ReproductiveStatusWiring`（阶段 7 Task 34：请求过生殖健康读权限才读，否则没读到）。其它档案 nil（引擎按无周期运行）。
    /// 读取失败照抛，`EngineService` 沿用快照里上次的模型。
    private func cycleProvider(for profile: UserProfile) -> EngineService.CycleProvider? {
        guard profile.sex == .female, let cycleLength = profile.menstrualCycleLengthDays else { return nil }
        let health = health
        let healthAuthorizer = healthAuthorizer
        let now = now
        let calendar = calendar
        let anchored = MenstrualTuning.production.phaseRule == .anchoredCycle
        let lookbackDays = Self.legacyMenstrualLookbackDays
        return {
            let end = now()
            let start = anchored ? .distantPast : calendar.date(byAdding: .day, value: -lookbackDays, to: end) ?? end
            let starts = try await health.menstrualPeriodStarts(from: start, to: end)
            let status = try await ReproductiveStatusWiring.reproductiveStatus(health: health, authorizer: healthAuthorizer, now: end)
            return CycleModel(periodStarts: starts, fallbackCycleLengthDays: cycleLength, reproductiveStatus: status)
        }
    }

    /// 档案周期长（阶段 7 Task 12，R-P7-M4）：锚定规则下 = 全部历史的经期起点 → `UserProfileBuilder.menstrualCycleLengthDays(periodStarts:)`
    ///（≥ 3 个已登记周期取中位，有起点但不足 3 个取 28，没有起点为 nil；与锚点同一组起点）；旧规则照旧取 HealthKit「周期开始」样本
    /// 180 天内的间隔中位（`HealthProfileReading.menstrualCycleLengthDays`）。
    private func menstrualCycleLength() async throws -> Double? {
        switch MenstrualTuning.production.phaseRule {
        case .anchoredCycle:
            let end = now()
            return UserProfileBuilder.menstrualCycleLengthDays(
                periodStarts: try await health.menstrualPeriodStarts(from: menstrualLookbackStart(end: end), to: end)
            )
        case .legacyModulo:
            return try await profileReader.menstrualCycleLengthDays(lookbackDays: Self.legacyMenstrualLookbackDays)
        }
    }
}
