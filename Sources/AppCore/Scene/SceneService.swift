import ActionEngine
import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import Insights
import os
import SceneEngine
import Storage
import VitalsCore

/// 场景服务（规格 11.2 数据流 Settlement → SceneEngine → SceneSnapshot → WidgetKit；10.6「刷新」）。
///
/// 每次刷新都走同一条路：读最新结算与 35 日睡眠 → 天气时刻表（Task 6）→ 日内桶与活动识别（Task 7，状态持久化在 App Group
/// defaults、只推进新桶）→ `SceneComposer.compose`（Task 8）→ 写一行 `SceneSnapshot`（含当日天气时刻表、会话姿态时刻表、
/// 20:00 晚间条目）→ 按预算 reload。快照每次都是**完整**的：widget 只读最新一行。
///
/// - 设备锁定（受保护数据不可读）时抛 `AppCoreError.healthDataLocked`：不写快照、不 reload、不落 `degraded`——规格 11.5 与第 12 节
///   故障表「设备锁定时后台唤醒 → 静默退出」。解锁后触发 3 补一次刷新。开头检查时还解锁、读到一半才锁上的竞态同样归到这里：
///   HealthKit 那时抛 `HealthSourceError.protectedDataUnavailable`（日内桶、HR_base 的 14 天桶、锻炼任一处），不当「读不到」处理。
/// - 其它 HealthKit 读不到不让刷新失败——步数 nil 让小人线稿（规格 10.6 线稿态表第三行），并落 `degraded` 事件。
/// - 库里还没有任何结算（新装第一天、只戴 Apple Watch 还没打过分、WHOOP 未连接、审核员）也画（阶段 7 车道 I T36）：位置与姿态照常来自
///   Apple 白天数据，位置用参照阶梯（35 岁男的近似，第一份结算后换成本人的），事实位是「还不知道」的线稿（坡面虚线、小人线稿、体型锁、没有档位与年龄行，
///   天空看库里有没有今晨主睡眠）；快照与事件挂 `AppCoreConstants.Scene.unsettledCycleID`。
/// - 场景路径的 `degraded` 事件（HealthKit 读不到、HR_base 不可得、reload 超预算）每个键每个当地日只落一行
///  （`SceneDegradationLedger`），其余只记日志：条件持续时每次刷新都会成立，逐次落行会让 `degraded` 表每天多几十行。
/// - **Last night** (SceneEngine 3.15.0, `LastNight`): what the picture says of the settled night (his age, its reason, the night's
///   hours beside the usual) stays with it for twenty hours after that night's main sleep ended. The road's freshness lasts longer, so
///   a day without the watch keeps its hill and its sky and is silent about the night.
/// - 精神预报的参数（阶段 4 Task 11）：每次刷新从注入的 `forecastParameters` 读一次个人参数（组合根读 App Group 里校准后的
///   `ForecastCalibrationState`），天气时刻表与 E(t) 都用它；没注入时用规格初值。
/// - 字幕行上的动作（阶段 4b Task 16 规则 D）：每次写快照调一次注入的 `actionLines(now)`（组合根接 `ActionLineReader`）：
///   `base.subtitle` = 系统状态句优先、否则此刻的动作行；`eveningSubtitle`（20:00 晚间条目起）= 有系统状态句时 nil（沿用基准），
///   否则动作的晚间行（"" = 20:00 清空）。没注入时字幕只有系统状态句、`eveningSubtitle` 恒 nil。
///   Before the first settled night the two carry another change (25 December 2026, D-UI-25): the sentence that waits for last night
///   gives way to the one that asks for tonight's at 14:00 (`SubtitleComposer.AwaitedNight.beforeTheFirst`), without a refresh.
/// - 数据删除的写入栅栏（阶段 5 收尾，R-P5-B16，`ErasureWriteFence`）：每个会写的入口在读任何东西之前取票，场景快照与 HR_base 缓存
///   只在票还有效时写——读过删除之前的库、删除开始之后才写的那一次丢掉（抛 `AppCoreError.erasureFenced`，不 reload）。专注会话的写入
///   不经代际闸，删除的排空等不到它们，靠这一道。没注入时的栅栏没人推进，恒放行。
/// - **Widget reloads** (30 October 2026, `docs/research/2026-10-30-update-latency.md`): a posture or position refresh reloads the
///   widget only when it would draw something other than at the last reload (`WidgetReloadRecord`; position moves below
///   `AppCoreConstants.Reload.visiblePositionChange` add up until visible), so no reload is spent on a refresh nobody can see.
///   Settlements, sessions, exercise ends and the age line always reload: each marks an event. While the app is in the foreground
///   (`appInForeground`) a settlement or posture / position reload goes as `ReloadBudget.Reason.foreground`, which WidgetKit does not
///   count either (`ReloadBudget`). Every reload sent records the latest written snapshot as the last reload's.
/// - **Recognition re-reads the last hour** (same date): complete buckets that ended within
///   `AppCoreConstants.Intraday.recognitionRereadWindow` are advanced again on every refresh from the state through the older,
///   final ones (`ActivityRecognitionSnapshot`), so heart rate and steps the Watch syncs late correct the posture.
/// - **Poses that change with time** (SceneEngine 3.9.0, same date): each snapshot carries the pose's own changes while the user
///   sits, to the end of the widget's timeline (`SceneSnapshot.basePostureTimeline`), so the widget and Home change the pose on
///   time with no refresh.
public actor SceneService {
    private let store: VitalsStore
    private let health: HealthKitSource
    private let reloader: any WidgetReloading
    private let budget: ReloadBudget
    private let recognition: ActivityRecognitionStore
    private let degradations: SceneDegradationLedger
    /// 正在落行的 `degraded`（账本键 @ 当地日键）：见 `recordDegradationOncePerDay`。
    private var degradationsInFlight: Set<String> = []
    private let protectedDataAvailable: @Sendable () async -> Bool
    /// 精神预报的个人参数（类型注释）；每次刷新读一次。
    private let forecastParameters: @Sendable () -> ForecastParameters
    /// 字幕行上的动作（类型注释）；nil = 没有动作引擎（测试用）。
    private let actionLines: (@Sendable (Date) async -> ActionLines)?
    /// What is usual for the person seen from a day (SceneEngine 3.15.0): what the picture sets the day's numbers beside (`DayReadout`).
    private let usualDay: (@Sendable (LocalDay) async -> UsualDay?)?
    /// The last usual day read, and what it was read for: one read a day and settlement, since the read goes through five weeks of
    /// the store and a refresh comes every few minutes.
    private var usualDayRead: (day: LocalDay, settledAt: Date, usual: UsualDay)?
    private let now: @Sendable () -> Date
    /// Replaced when the device's time zone changes (`adopt(calendar:)`).
    private var calendar: Calendar
    /// 快照里的字（字幕系统状态句、年龄行）的语言（阶段 5 copy-en，裁定 R-P5-A3；动作行由 `actionLines` 按同一语言给）。
    /// 快照存的是渲染好的字，widget 照着显示。
    private let language: CopyLanguage
    /// 数据删除的写入栅栏（类型注释）。
    private let writeFence: ErasureWriteFence
    /// 偏好（阶段 7 Task 7：每次合成读一次 `bodyAgeOptOut`，设置页改了下一次刷新即生效）。
    private let defaults: SharedDefaults
    /// LP3: saves the forecast each written snapshot issues (`recordIssuedForecast`).
    private let issuedForecasts: IssuedForecastRecorder
    /// LP4: how the figure's spirit is chosen (`SceneInputs.spiritPolicy`). The composition root passes `.currentEnergy` since
    /// Step C (SceneEngine 3.11.0, 10 November 2026); `.morningTier` (the parameter's default, kept for tests and as the rollback)
    /// is the coupled picture of 3.10.0.
    private let spiritPolicy: SpiritPolicy
    /// LP4 Step B: the current-energy reading of the last written snapshot's inputs (`SceneComposer.spiritReading`, before the
    /// strain-day ceiling), computed under every policy; drawn (capped) under `.currentEnergy`. In memory only; nil before the first
    /// write.
    private var lastShadowSpiritReading: SpiritReading?
    /// Whether the app is in the foreground now (type doc "Widget reloads").
    private let appInForeground: @Sendable () -> Bool
    /// The snapshot of the last widget reload (type doc "Widget reloads").
    private let lastReload: WidgetReloadRecord
    /// The latest snapshot this service wrote: what the widget reads after a reload.
    private var latestWritten: SceneSnapshot?
    private let logger = Logger(subsystem: "com.longroad.app", category: "scene")
    private static let reloadEventEncoder = JSONEncoder()
    private static let bodyShapeDecoder = JSONDecoder()

    /// - `protectedDataAvailable`：设备是否已解锁（受保护数据可读）。生产由组合根传 `UIApplication.isProtectedDataAvailable`；
    ///   默认恒为 true（测试与没有锁屏概念的组合）。
    /// - `forecastParameters`：精神预报的个人参数（阶段 4 Task 11）。生产由组合根传「读 App Group 里的 `ForecastCalibrationState`」；
    ///   默认规格初值。
    /// - `actionLines`：此刻的动作行与 20:00 起的行（阶段 4b Task 16）。生产由组合根传 `ActionLineReader.lines(at:)`；缺省 nil，
    ///   nil 时字幕只有系统状态句（`eveningSubtitle` 恒 nil）。
    /// - `usualDay`: what is usual for the person seen from a day (`InsightsService.usualDay(today:)`, of the generation of services
    ///   in place then); nil from it: not to be read now, asked again at the next refresh. Default nil: no picture carries the
    ///   night's hours or the walk's steps.
    /// - `writeFence`：数据删除的写入栅栏（类型注释）；生产由组合根与数据删除服务共用一个。缺省一个没人推进的（恒放行）。
    /// - `language`：快照里的字的语言（没有缺省值：漏传是编译错误）。
    /// - `spiritPolicy` (LP4): how spirit is chosen; default `.morningTier` (the 3.10.0 picture, the rollback). The composition root
    ///   passes `.currentEnergy` since Step C.
    /// - `appInForeground`: whether the app is in the foreground (type doc "Widget reloads"); production passes the composition
    ///   root's foreground flag. Default false (every reload counted as in the background).
    public init(
        store: VitalsStore, health: HealthKitSource, reloader: any WidgetReloading, budget: ReloadBudget,
        defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar,
        protectedDataAvailable: @escaping @Sendable () async -> Bool = { true },
        forecastParameters: @escaping @Sendable () -> ForecastParameters = { .initial },
        actionLines: (@Sendable (Date) async -> ActionLines)? = nil,
        usualDay: (@Sendable (LocalDay) async -> UsualDay?)? = nil,
        writeFence: ErasureWriteFence = ErasureWriteFence(),
        language: CopyLanguage,
        spiritPolicy: SpiritPolicy = .morningTier,
        appInForeground: @escaping @Sendable () -> Bool = { false }
    ) {
        self.store = store
        self.health = health
        self.reloader = reloader
        self.budget = budget
        self.recognition = ActivityRecognitionStore(defaults: defaults)
        self.degradations = SceneDegradationLedger(defaults: defaults)
        self.protectedDataAvailable = protectedDataAvailable
        self.forecastParameters = forecastParameters
        self.actionLines = actionLines
        self.usualDay = usualDay
        self.now = now
        self.calendar = calendar
        self.writeFence = writeFence
        self.language = language
        self.defaults = defaults
        self.issuedForecasts = IssuedForecastRecorder(store: store)
        self.spiritPolicy = spiritPolicy
        self.appInForeground = appInForeground
        self.lastReload = WidgetReloadRecord(defaults: defaults)
    }

    /// The device's time zone changed (29 October 2026): the composition root swaps the calendar while no pipeline runs
    /// (`AppEnvironment`), so later refreshes take the bucket grid, local days, the evening entry and the forecast's zone offset
    /// from `calendar`. The reload budget is swapped on its own (`ReloadBudget.adopt(calendar:)`).
    public func adopt(calendar: Calendar) {
        self.calendar = calendar
    }

    // MARK: - 公开入口

    /// 结算后：算天气时刻表、合成基参数、写 `SceneSnapshot`（reason "settlement"）、reload(.settlement)。
    public func refreshAfterSettlement() async throws {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval("sceneRefresh", id: signposter.makeSignpostID(), "settlement")
        defer { signposter.endInterval("sceneRefresh", interval) }
        let ticket = writeFence.ticket()
        let context = try await loadContext(at: now(), ticket: ticket)
        let reason = ReloadBudget.Reason.settlement.rawValue
        let snapshot = try await writeSnapshot(context, reason: reason, ageLineUntil: nil, ticket: ticket)
        await reload(.settlement, cycleID: context.cycleID)
        await recordAfterSnapshot(context, snapshot: snapshot, reason: reason, ticket: ticket)
    }

    /// 位置 / 姿态刷新：查日内桶、推进识别状态（final buckets once, the last hour again, type doc）、合成、写快照、按预算 reload,
    /// for `postureOrPosition` only when the widget would draw something else (type doc "Widget reloads"). After a check-in with an
    /// energy answer the hub passes `.checkIn` (LP4 Step C, LP4-D16): the reload always goes through the check-in's own daily cap
    /// (`ReloadBudget`), and over it the snapshot is still written, so the app redraws at once.
    /// 识别判定的运动结束记在识别状态的 `lastExerciseEnd` 里（`ActivityRecognizer.advance`），会话服务的兜底检查读它收尾，
    /// 这里不另设返回值——两条收尾路径只剩一条，且那一条带「晚于会话开始」守卫。
    public func refreshPosition(reason: ReloadBudget.Reason) async throws {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval("sceneRefresh", id: signposter.makeSignpostID(), "\(reason.rawValue, privacy: .public)")
        defer { signposter.endInterval("sceneRefresh", interval) }
        let ticket = writeFence.ticket()
        let context = try await loadContext(at: now(), ticket: ticket)
        let snapshot = try await writeSnapshot(context, reason: reason.rawValue, ageLineUntil: nil, ticket: ticket)
        if reason == .postureOrPosition, !lastReload.changes(to: snapshot, at: context.now, calendar: calendar) {
            logger.debug("Posture / position refresh: the widget would draw the same picture, no reload")
            AppCoreSignposts.widget.emitEvent("reloadUnchanged")
        } else {
            await reload(reason, cycleID: context.cycleID)
        }
        await recordAfterSnapshot(context, snapshot: snapshot, reason: reason.rawValue, ticket: ticket)
    }

    /// 会话开始 / 结束：姿态时刻表 + 走动段 Δu 进快照（reason "session"）。不 reload——会话服务按状态机的 effect 调
    /// `reload(_:cycleID:)`。返回合成所用结算的周期号，会话服务记事件、reload 时直接用，不再各取一次最新结算。
    @discardableResult
    public func refreshForSession(_ session: FocusSessionState?) async throws -> String {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval("sceneRefresh", id: signposter.makeSignpostID(), "session")
        defer { signposter.endInterval("sceneRefresh", interval) }
        let ticket = writeFence.ticket()
        let context = try await loadContext(at: now(), session: .given(session), ticket: ticket)
        let snapshot = try await writeSnapshot(context, reason: "session", ageLineUntil: nil, ticket: ticket)
        await recordAfterSnapshot(context, snapshot: snapshot, reason: "session", ticket: ticket)
        return context.cycleID
    }

    /// 运动结束（HealthKit `workoutType` 交付或识别判定）：记下结束时刻让 E(t) 从这一刻回落，重算、写快照、reload(.exerciseEnd)。
    public func exerciseEnded(at end: Date) async throws {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval("sceneRefresh", id: signposter.makeSignpostID(), "exerciseEnd")
        defer { signposter.endInterval("sceneRefresh", interval) }
        let ticket = writeFence.ticket()
        var snapshot = recognition.load()
        var changed = false
        if snapshot.state.lastExerciseEnd.map({ end > $0 }) ?? true {
            snapshot.state.lastExerciseEnd = end
            changed = true
        }
        if var recent = snapshot.recent, recent.lastExerciseEnd.map({ end > $0 }) ?? true {
            recent.lastExerciseEnd = end
            snapshot.recent = recent
            changed = true
        }
        if changed {
            recognition.save(snapshot)
        }
        let context = try await loadContext(at: now(), ticket: ticket)
        let reason = ReloadBudget.Reason.exerciseEnd.rawValue
        let written = try await writeSnapshot(context, reason: reason, ageLineUntil: nil, ticket: ticket)
        await reload(.exerciseEnd, cycleID: context.cycleID)
        await recordAfterSnapshot(context, snapshot: written, reason: reason, ticket: ticket)
    }

    /// 点小人：年龄行显示到 `until`（3 秒收回条目由时间线展开自补），写快照、reload(.ageLine)。
    public func showAgeLine(until: Date) async throws {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval("sceneRefresh", id: signposter.makeSignpostID(), "ageLine")
        defer { signposter.endInterval("sceneRefresh", interval) }
        let ticket = writeFence.ticket()
        let context = try await loadContext(at: now(), ticket: ticket)
        let reason = ReloadBudget.Reason.ageLine.rawValue
        let snapshot = try await writeSnapshot(context, reason: reason, ageLineUntil: until, ticket: ticket)
        await reload(.ageLine, cycleID: context.cycleID)
        await recordAfterSnapshot(context, snapshot: snapshot, reason: reason, ticket: ticket)
    }

    /// 经预算的 reload：放行 → 真 reload + `sceneReload` 事件（当日各原因计数取放行那一刻的）；超预算 → 跳过 + `degraded` 事件
    ///（每个原因每个当地日一行）。`cycleID` 是事件挂的周期号（调用方手里的结算）。While the app is in the foreground a settlement or
    /// posture / position reload is permitted as `.foreground` (type doc "Widget reloads"; the event's reason gets a `.foreground`
    /// suffix).
    public func reload(_ reason: ReloadBudget.Reason, cycleID: String) async {
        let at = now()
        let budgeted = Self.budgetReason(for: reason, appInForeground: appInForeground())
        guard let countsToday = await budget.permit(budgeted) else {
            logger.notice("reload(\(reason.rawValue, privacy: .public)) 超预算，跳过")
            AppCoreSignposts.widget.emitEvent("reloadOverBudget", "\(reason.rawValue, privacy: .public)")
            try? await recordDegradationOncePerDay(
                cycleID: cycleID, key: AppCoreConstants.Events.reloadBudgetExceededKey,
                ledgerKey: AppCoreConstants.Events.reloadBudgetExceededKey + "." + reason.rawValue,
                reason: "reload 超预算跳过：\(reason.rawValue)", at: at
            )
            return
        }
        await signpostedReload(budgeted.rawValue)
        recordReloadedSnapshot()
        let eventReason = budgeted == reason ? reason.rawValue : reason.rawValue + "." + budgeted.rawValue
        await recordReloadEvent(reason: eventReason, countsToday: countsToday, cycleID: cycleID, at: at)
    }

    /// The budget reason a reload for `reason` goes through: a settlement or posture / position reload while the app is in the
    /// foreground goes as `.foreground` (type doc "Widget reloads"); every other one as itself.
    static func budgetReason(for reason: ReloadBudget.Reason, appInForeground: Bool) -> ReloadBudget.Reason {
        switch reason {
        case .settlement, .postureOrPosition: appInForeground ? .foreground : reason
        case .sessionStart, .sessionEnd, .exerciseEnd, .ageLine, .foreground, .checkIn: reason
        }
    }

    /// `reloader.reloadAll()` within a `widgetReload` signpost interval (research BG-1); `reason` (the budget reason it went as, or
    /// `widgetButton`) is the interval's message.
    private func signpostedReload(_ reason: String) async {
        let signposter = AppCoreSignposts.widget
        let interval = signposter.beginInterval("widgetReload", id: signposter.makeSignpostID(), "\(reason, privacy: .public)")
        await reloader.reloadAll()
        signposter.endInterval("widgetReload", interval)
    }

    /// A reload was sent: the widget now reads the latest written snapshot (type doc "Widget reloads").
    private func recordReloadedSnapshot() {
        guard let latestWritten else { return }
        lastReload.save(latestWritten)
    }

    /// 组件按钮（`Button(intent:)`）路径的 reload：WidgetKit 不把按钮 intent 带来的刷新计入它的预算（规格 10.6），所以**不经
    /// `ReloadBudget`、不计数**。仍显式 reload 一次：`ToggleFocusIntent` 是 `LiveActivityIntent`、在 app 进程执行，系统在它之后是否
    /// 自动重排组件时间线待实机第 15 项核对，显式这一次保证组件立刻换成会话画面（多出的一次同样在按钮 intent 的豁免里）。
    /// 事件照落，原因带 `.widgetButton` 后缀，计数是当日原样（不因这次变化）。
    public func reloadForWidgetButton(_ reason: ReloadBudget.Reason, cycleID: String) async {
        let at = now()
        await signpostedReload("widgetButton")
        recordReloadedSnapshot()
        let countsToday = await budget.countsToday()
        await recordReloadEvent(reason: reason.rawValue + ".widgetButton", countsToday: countsToday, cycleID: cycleID, at: at)
    }

    private func recordReloadEvent(reason: String, countsToday: [ReloadBudget.Reason: Int], cycleID: String, at: Date) async {
        let counts = countsToday.reduce(into: [String: Int]()) { $0[$1.key.rawValue] = $1.value }
        let event = SceneReloadEvent(reason: reason, at: at, countsToday: counts)
        do {
            try await store.appendEvent(
                cycleID: cycleID, kind: AppCoreConstants.Events.sceneReloadKind,
                detail: try Self.reloadEventEncoder.encode(event), at: at
            )
        } catch {
            logger.error("sceneReload 事件写入失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// LP4 Step B (shadow): the current-energy reading of the last written snapshot's inputs — what the figure's spirit would show
    /// under `.currentEnergy` (a valid energy answer, else the prediction from the body marked `.predicted`, else unknown). It
    /// writes nothing, requests no reload and reads no store; nothing the snapshot draws changes under `.morningTier` (it carries the
    /// inputs undrawn, `SceneSnapshot.currentEnergyInputs`, from which the check-in's exposure takes the reading at its opening). nil
    /// before the first snapshot of this process. For the debug page (`DebugDigest.spiritReadingRows`).
    public func shadowSpiritReading() -> SpiritReading? {
        lastShadowSpiritReading
    }

    /// 当前持久化的识别状态（会话服务判运动收尾用）: through the latest complete bucket (`ActivityRecognitionSnapshot.current`).
    public func recognitionState() -> ActivityRecognizerState {
        recognition.load().current
    }

    /// 设备此刻是否已解锁（受保护数据可读）：场景刷新开头的同一个判定。触发中枢的 BG 入口与会话服务的收尾据此在锁屏时
    /// 静默推迟（规格 11.5 与第 12 节故障表「设备锁定时后台唤醒 → 静默退出」），与场景刷新共用一个来源。
    public func isProtectedDataAvailable() async -> Bool {
        await protectedDataAvailable()
    }

    /// 此刻的结算事实，新鲜度已改写（今晨待打分、结算陈旧 → 未 SCORED）：会话节奏选档与组件坡度出自同一个判断
    ///（规格 10.6「绝不用旧值冒充今日值」）。库里没有结算为 nil。
    public func currentFacts() async throws -> SettlementFacts? {
        let at = now()
        guard let settlement = try await store.latestSettlement() else { return nil }
        return try await settlementFacts(settlement, at: at).facts
    }

    /// 当前 HR_base（成本四量用）；今日尚未算出 → 现算（走三级回退），都不可得 → nil。现算时撞上锁屏也给 nil（不缓存，解锁后再算）。
    public func heartRateBaseline() async -> Double? {
        let ticket = writeFence.ticket()
        let at = now()
        if case .resolved(let cached) = recognition.loadBaseline(dayKey: ReloadBudget.dayKey(for: at, calendar: calendar), cycleID: nil) {
            return cached.value
        }
        // 还没有结算时照样算（T36）：HR_base 只要桶与睡眠，结算只是缓存的键。
        let cycleID = (try? await store.latestSettlement())?.cycleID ?? AppCoreConstants.Scene.unsettledCycleID
        let sleeps = (try? await store.sleeps(from: at.addingTimeInterval(-Double(AppCoreConstants.Scene.sleepLookbackDays) * 86_400), to: at.addingTimeInterval(86_400))) ?? []
        // `resolveBaseline` 只在读到一半锁屏时抛（已记日志、没缓存）：这次给 nil，解锁后再算。
        return try? await resolveBaseline(cycleID: cycleID, sleeps: sleeps, at: at, ticket: ticket)?.value
    }

    /// 此刻的精神预报输入（阶段 4 Task 11：自评落 `forecastLabel` 时带上「当时场景用的」输入）。
    ///
    /// 与刷新同一口径（`wakeSleep`、`habitualWakeSecondsOfDay`、`SceneInputsBuilder.forecastInputs` 共用）：今晨主睡眠定起床；
    /// 没有时用当天第一个有心率的日内桶、S₀ 取稳态。两者都没有 → nil（天空本该空白，规格 10.3「输入缺失」）——刷新时时刻表的
    /// 06:00 兜底只为画面不空，不是观测，不拿来作标签。最近运动结束 = 识别状态记下的与已结束的 Apple 锻炼取较晚者。
    ///
    /// 只读、不落任何东西（不推进识别状态、不落 `degraded`）。锁屏时不读 HealthKit：主睡眠（库里）照样定起床、识别记下的运动结束
    /// 照样带上，只少了 Apple 锻炼与心率桶——Live Activity 上的自评常在锁屏时点，不能因此丢标签。库里没有结算或读库失败 → nil。
    public func currentForecastInputs() async -> ForecastInputs? {
        let at = now()
        do {
            guard let settlement = try await store.latestSettlement() else { return nil }
            let (sleeps, freshness, _, _, _) = try await settlementFacts(settlement, at: at)
            let wakeSleep = Self.wakeSleep(settlement: settlement, sleeps: sleeps, freshness: freshness, now: at)
            let intradayStart = wakeSleep?.end ?? calendar.startOfDay(for: at)
            let unlocked = await protectedDataAvailable()
            var firstHeartRateAt: Date?
            if wakeSleep == nil, unlocked {
                let buckets = (try? await health.intradayBuckets(from: bucketGridStart(for: intradayStart), to: at)) ?? []
                firstHeartRateAt = buckets.first { $0.heartRate != nil }?.start
            }
            var workouts: [WorkoutRecord] = []
            let lookback = at.addingTimeInterval(-AppCoreConstants.Intraday.intermittentWorkoutLookback)
            if unlocked {
                workouts = (try? await health.appleWorkouts(from: min(intradayStart, lookback), to: at)) ?? []
            }
            let lastWorkoutEnd = Self.lastWorkoutEnd(
                workouts, since: intradayStart, until: at, recognized: recognition.load().current.lastExerciseEnd
            )
            let whoop = await whoopWorkouts(since: min(intradayStart, lookback), until: at)
            return SceneInputsBuilder.forecastInputs(
                sleeps: sleeps, mainSleep: wakeSleep, firstHeartRateAt: firstHeartRateAt,
                habitualWakeSecondsOfDay: habitualWakeSecondsOfDay(sleeps: sleeps, wakeSleep: wakeSleep, now: at),
                lastWorkoutEnd: lastWorkoutEnd,
                lastWorkoutIntensity: SceneInputsBuilder.lastWorkoutIntensity(workouts: workouts + whoop, lastWorkoutEnd: lastWorkoutEnd),
                timezoneOffset: TimeInterval(calendar.timeZone.secondsFromGMT(for: at)),
                issuedAt: at
            )
        } catch {
            logger.error("预报输入读库失败，按没有：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// 今天的步数与天气右端（Field Notebook「Today's road」与天气图，例外 E5）：与刷新同一套读法——`sceneBasis` 的阶梯与今晨主睡眠、
    /// 对齐当地日的 5 分钟桶、`SceneInputsBuilder` 的步数、步速、习惯入睡与时刻表右端，投影步数与画面的 û 同一个式子
    ///（`SceneInputsBuilder.projectedSteps`）。**只读**：不推进识别状态、不落 `degraded`、不写快照与 HR_base 缓存、不 reload，所以不取写入栅栏的票。
    /// 设备锁定（受保护数据不可读，或读桶时才锁上）或读库失败 → nil；日内桶别的读不到 → 空桶（步数 nil），与刷新同一取舍、只是不落行。
    public func todayDetail(at now: Date) async -> SceneTodayDetail? {
        guard await protectedDataAvailable() else { return nil }
        do {
            let settlement = try await store.latestSettlement()
            let basis = try await sceneBasis(settlement: settlement, at: now)
            let since = basis.wakeSleep?.end ?? calendar.startOfDay(for: now)
            let buckets: [ActivityBucket]
            do {
                buckets = try await health.intradayBuckets(from: bucketGridStart(for: since), to: now)
            } catch HealthSourceError.protectedDataUnavailable {
                return nil
            } catch {
                buckets = []
            }
            let stepsNow = SceneInputsBuilder.stepsNow(buckets: buckets)
            let rate = SceneInputsBuilder.stepRatePerMinute120(buckets: buckets, now: now)
            // The scene day's bedtime, as the picture has it (`loadContext`): between midnight and 04:00 the evening just gone, so that a
            // late reader is not told how many steps they will have by the next evening (25 December 2026).
            let bedtime: Date? = SceneInputsBuilder.habitualBedtimeSecondsOfDay(sleeps: basis.sleeps, now: now, calendar: calendar)
                .map { SceneInputsBuilder.habitualBedtimeOfSceneDay(secondsOfDay: $0, now: now, calendar: calendar) }
            var projected: Double?
            if let stepsNow, let rate, let bedtime {
                projected = SceneInputsBuilder.projectedSteps(
                    ladder: basis.ladder, steps: stepsNow, ratePerMinute: rate, minutesRemaining: bedtime.timeIntervalSince(now) / 60
                )
            }
            let wake = basis.wakeSleep?.end ?? firstHeartRateOrFallback(buckets: buckets, now: now)
            return SceneTodayDetail(
                at: now, since: since, buckets: buckets, stepsNow: stepsNow, stepRatePerMinute120: rate, projectedSteps: projected,
                stepCap: basis.ladder.stepCap, habitualBedtime: bedtime,
                forecastEnd: SceneInputsBuilder.forecastEnd(
                    wakeTime: wake, habitualBedtime: habitualBedtimeToday(sleeps: basis.sleeps, now: now)
                )
            )
        } catch {
            logger.error("今天的步数细节读库失败：\(String(describing: error), privacy: .public)")
            return nil
        }
    }

    // MARK: - 上下文

    /// 一次刷新读到的全部东西。
    struct Context {
        /// nil = 库里还没有任何结算（T36）；事实位与阶梯走「还不知道」的线稿。
        var settlement: DailySettlementSnapshot?
        /// 快照与事件挂的周期号：结算的，或 `AppCoreConstants.Scene.unsettledCycleID`。
        var cycleID: String
        /// 这行结算自己的报告（阶段 7 Task 19）；nil = 旧周期或报告核心没建成（按结算画）。
        var report: DailyReport?
        var freshness: SettlementFreshness
        var facts: SettlementFacts
        /// The record the facts' `figureAge` comes from; nil without one (SceneEngine 3.15.0).
        var figureAge: FigureAgeShadow?
        /// Whether the morning before had the same age for the same reason (`FigureAgeShadow.repeatsTheMorningBefore`).
        var isAgeRepeated: Bool
        /// Whether the settled night is still last night (`LastNight`), so that the picture may speak of it.
        var speaksOfLastNight: Bool
        /// Until when it is; nil: the picture is not of today's cycle, or that night's main sleep is not on record.
        var lastNightUntil: Date?
        /// What is usual for the person; nil: not known, or the picture does not speak of last night.
        var usual: UsualDay?
        var ladder: MicrolifeLadder
        var forecast: ForecastInputs?
        /// 这次刷新用的精神预报参数（时刻表与 E(t) 同一份）。
        var forecastParameters: ForecastParameters
        var weatherTimeline: [WeatherTransition]
        /// LP3: the `until` the weather timeline was computed to; nil without forecast inputs.
        var forecastTimelineEnd: Date?
        /// LP3: where `forecast.wakeTime` came from (main sleep, first heart-rate sample, or the 06:00 clock fallback).
        var forecastWakeSource: IssuedForecast.WakeSource
        /// The scene day's (`SceneInputsBuilder.habitualBedtimeOfSceneDay`): after midnight still the evening just gone.
        var habitualBedtime: Date?
        /// LP4: the scene day's energy answers, recorded sleep starts, its 04:00 end and the predicted spirit timeline
        /// (`SceneInputsBuilder+CurrentEnergy`).
        var currentEnergy: [CurrentEnergyReport]
        var knownSleepStarts: [Date]
        var spiritHorizon: Date
        var predictedSpirit: [SpiritTransition]
        var buckets: [ActivityBucket]
        var activity: ActivityRecognizerState
        var body: BodyShapeState
        var needsReauth: Bool
        var session: FocusSessionState?
        var now: Date
    }

    /// 快照里的会话从哪来：库里进行中的那场，或调用方直接给（会话服务开始 / 结束时手里就有，省一次 fetch 与段表解码）。
    enum SessionSource {
        case stored
        case given(FocusSessionState?)
    }

    /// `ticket`：调用方在读任何东西之前取的写入栅栏票（HR_base 缓存按它写）。
    private func loadContext(
        at now: Date, session sessionSource: SessionSource = .stored, ticket: ErasureWriteFence.Ticket
    ) async throws -> Context {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval("sceneContext", id: signposter.makeSignpostID())
        defer { signposter.endInterval("sceneContext", interval) }
        guard await protectedDataAvailable() else {
            logger.notice("设备锁定，HealthKit 读不到：场景刷新静默跳过")
            throw AppCoreError.healthDataLocked
        }
        let settlement = try await store.latestSettlement()
        let cycleID = settlement?.cycleID ?? AppCoreConstants.Scene.unsettledCycleID
        let (sleeps, freshness, facts, figureAge, report, ladder, wakeSleep) = try await sceneBasis(settlement: settlement, at: now)
        // SceneEngine 3.15.0: what the day's numbers are set beside, only for a picture that speaks of last night (`LastNight`).
        var usual: UsualDay?
        var speaksOfLastNight = false
        var lastNightUntil: Date?
        if let settlement, freshness == .current {
            speaksOfLastNight = wakeSleep != nil
            lastNightUntil = Self.mainSleep(settlement: settlement, sleeps: sleeps, freshness: freshness, now: now)
                .map { LastNight.ends(wake: $0.end) }
            if speaksOfLastNight { usual = await readUsualDay(settledAt: settlement.settledAt, at: now) }
        }
        let isAgeRepeated: Bool = await repeatsTheMorningBefore(figureAge)

        // 日内桶：从主睡眠 end（或当地日零点）到现在，栅格对齐当地日的 5 分钟格（不随起床时刻平移）。读不到 → 空桶 + degraded，不中断。
        let intradayStart = wakeSleep?.end ?? calendar.startOfDay(for: now)
        var buckets: [ActivityBucket] = []
        do {
            buckets = try await health.intradayBuckets(from: bucketGridStart(for: intradayStart), to: now)
        } catch HealthSourceError.protectedDataUnavailable {
            throw lockedDuringRead("日内桶")
        } catch {
            logger.error("日内桶读不到：\(String(describing: error), privacy: .public)")
            try await recordDegradationOncePerDay(
                cycleID: cycleID, key: AppCoreConstants.Events.sceneRefreshFailedKey,
                reason: "日内桶读不到，小人按线稿：\(String(describing: error))", at: now
            )
        }

        // 识别要的外部读数先取齐：HR_base（当日缓存）与 Apple 锻炼（一次查询同时答「断续」与「最近结束」）。
        let baseline = try await resolveBaseline(cycleID: cycleID, sleeps: sleeps, at: now, ticket: ticket)
        let lookback = now.addingTimeInterval(-AppCoreConstants.Intraday.intermittentWorkoutLookback)
        let workouts: [WorkoutRecord]
        do {
            workouts = try await health.appleWorkouts(from: min(intradayStart, lookback), to: now)
        } catch HealthSourceError.protectedDataUnavailable {
            throw lockedDuringRead("Apple 锻炼")
        } catch {
            workouts = []
        }

        // 识别状态的读 → 逐桶推进 → 存回之间没有 await：actor 内原子执行，挂起期间并发的 `exerciseEnded(at:)` 或另一次刷新
        // 不会被旧快照覆盖。Final buckets are advanced once, the last hour's again on every refresh (type doc); 没有变化时不写。
        var activity = recognition.load()
        // No buckets (the read failed, or an empty range) leave the stored snapshot as it is: advancing over nothing would only
        // clear `recent` and put the picture, the widget and the session service back on the final state, up to an hour behind.
        if let baseline, !buckets.isEmpty {
            let advanced = Self.advanceRecognition(
                activity, buckets: buckets, now: now, baseline: baseline.value,
                isIntermittentWorkout: Self.isIntermittent(workouts, since: lookback)
            )
            if advanced != activity {
                if let end = advanced.current.lastExerciseEnd, end != activity.current.lastExerciseEnd {
                    logger.info("识别判定运动结束于 \(end, privacy: .private)")
                }
                activity = advanced
                recognition.save(activity)
            }
        }
        let lastWorkoutEnd = Self.lastWorkoutEnd(workouts, since: intradayStart, until: now, recognized: activity.current.lastExerciseEnd)
        if baseline == nil {
            logger.notice("HR_base 三级回退都不可得，识别状态不推进")
            try await recordDegradationOncePerDay(
                cycleID: cycleID, key: AppCoreConstants.Events.baselineUnavailableKey,
                reason: "14 天 / 7 天静止桶不足且无睡眠 RHR，活动识别本轮不推进", at: now
            )
        }

        // 预报：起床时刻、习惯起床 / 入睡、最近运动结束与它的类别（阶段 7 Task 26：Apple 与库里的 WHOOP 锻炼定长 / 高强度）。
        // SceneEngine 3.8.0 (LP1): naps already in the store that ended by `now` enter as daytime sleep issued at `now`.
        // 没有主睡眠也没有心率时起床按当地 06:00 兜底（画面不空；不作标签，见 `currentForecastInputs`）。参数是个人参数（阶段 4 Task 11），
        // 一次刷新只读一次。
        let whoop = await whoopWorkouts(since: min(intradayStart, lookback), until: now)
        let forecast = SceneInputsBuilder.forecastInputs(
            sleeps: sleeps, mainSleep: wakeSleep,
            firstHeartRateAt: firstHeartRateOrFallback(buckets: buckets, now: now),
            habitualWakeSecondsOfDay: habitualWakeSecondsOfDay(sleeps: sleeps, wakeSleep: wakeSleep, now: now),
            lastWorkoutEnd: lastWorkoutEnd,
            lastWorkoutIntensity: SceneInputsBuilder.lastWorkoutIntensity(workouts: workouts + whoop, lastWorkoutEnd: lastWorkoutEnd),
            timezoneOffset: TimeInterval(calendar.timeZone.secondsFromGMT(for: now)),
            issuedAt: now
        )
        let parameters = forecastParameters()
        let bedtimeClock: TimeInterval? = SceneInputsBuilder.habitualBedtimeSecondsOfDay(sleeps: sleeps, now: now, calendar: calendar)
        var timeline: [WeatherTransition] = []
        var timelineEnd: Date?
        if let forecast {
            let end = SceneInputsBuilder.forecastEnd(
                wakeTime: forecast.wakeTime, habitualBedtime: habitualBedtimeToday(sleeps: sleeps, now: now)
            )
            timeline = WeatherForecaster.timeline(
                from: forecast.wakeTime, until: end, step: SceneConstants.Forecast.timelineStep,
                inputs: forecast, parameters: parameters
            )
            timelineEnd = end
        }
        let wakeSource: IssuedForecast.WakeSource = Self.forecastWakeSource(mainSleep: wakeSleep, buckets: buckets)
        // LP4: spirit's inputs from the same forecast, parameters and window as the sky, and the scene day's answers.
        let predictedSpirit = SceneInputsBuilder.predictedSpirit(forecast: forecast, timelineEnd: timelineEnd, parameters: parameters)
        let energy = await currentEnergyInputs(sleeps: sleeps, at: now)

        let body = try await loadBodyShape()
        // O(1) 读标志行（审查第三步 S1 第 4 条）；旧库没有这一行时 store 回退扫描一次并写回。
        let needsReauth = try await store.whoopReauthorizationNeeded()
        let session: FocusSessionState?
        switch sessionSource {
        case .stored: session = try await store.activeFocusSession().flatMap(FocusSessionRecordMapper.state)
        case .given(let given): session = given
        }

        return Context(
            settlement: settlement, cycleID: cycleID, report: report, freshness: freshness, facts: facts, figureAge: figureAge,
            isAgeRepeated: isAgeRepeated, speaksOfLastNight: speaksOfLastNight, lastNightUntil: lastNightUntil, usual: usual, ladder: ladder,
            forecast: forecast,
            forecastParameters: parameters,
            weatherTimeline: timeline,
            forecastTimelineEnd: timelineEnd,
            forecastWakeSource: wakeSource,
            habitualBedtime: bedtimeClock.map {
                SceneInputsBuilder.habitualBedtimeOfSceneDay(secondsOfDay: $0, now: now, calendar: calendar)
            },
            currentEnergy: energy.reports, knownSleepStarts: energy.sleepStarts, spiritHorizon: energy.horizon,
            predictedSpirit: predictedSpirit,
            buckets: buckets, activity: activity.current,
            body: body, needsReauth: needsReauth, session: session, now: now
        )
    }

    /// 一次刷新的「底」：睡眠、新鲜度、事实位、报告、阶梯、今晨主睡眠。有结算按结算；没有结算（T36）时
    /// 睡眠照读、今晨主睡眠取库里最新的已结束主睡眠（起床超过一个清醒日的不算）、事实位是「还不知道」的线稿、阶梯是参照阶梯、
    /// 新鲜度按陈旧（没有可信的当日值）、没有报告。
    private func sceneBasis(settlement: DailySettlementSnapshot?, at now: Date) async throws -> (
        sleeps: [SleepRecord], freshness: SettlementFreshness, facts: SettlementFacts, figureAge: FigureAgeShadow?, report: DailyReport?,
        ladder: MicrolifeLadder, wakeSleep: SleepRecord?
    ) {
        if let settlement {
            let (sleeps, freshness, facts, figureAge, report) = try await settlementFacts(settlement, at: now)
            // 今晨主睡眠（`wakeSleep`）：结算的那一觉，或待打分 / 陈旧时库里最新的；起床超过一个清醒日的不当今晨的。
            let wakeSleep = Self.wakeSleep(settlement: settlement, sleeps: sleeps, freshness: freshness, now: now)
            // A row without a ladder (no age settlement wrote it) draws with the reference ladder for this sleep, as below.
            let ladder = try SceneInputsBuilder.ladder(settlement: settlement, totalSleepTime: wakeSleep?.totalSleepTime)
            return (sleeps, freshness, facts, figureAge, report, ladder, wakeSleep)
        }
        let lookback = now.addingTimeInterval(-Double(AppCoreConstants.Scene.sleepLookbackDays) * 86_400)
        let sleeps = try await store.sleeps(from: lookback, to: now.addingTimeInterval(86_400))
        let wakeSleep = Self.unsettledWakeSleep(sleeps: sleeps, now: now)
        let bodyAgeOptOut = AppPreferences.load(from: defaults).bodyAgeOptOut
        let facts = SceneInputsBuilder.unsettledFacts(hasSleepRecord: wakeSleep != nil, bodyAgeOptOut: bodyAgeOptOut)
        let ladder = try SceneInputsBuilder.referenceLadder(totalSleepTime: wakeSleep?.totalSleepTime)
        return (sleeps, .stale, facts, nil, nil, ladder, wakeSleep)
    }

    /// 还没有结算时的今晨主睡眠：库里最新的已结束非小睡记录，起床超过一个清醒日（`maximumAwakeSpan`）的不算（与有结算时同一口径）。
    static func unsettledWakeSleep(sleeps: [SleepRecord], now: Date) -> SleepRecord? {
        let latestMainSleep = sleeps.filter { !$0.isNap && $0.end <= now }.max { $0.end < $1.end }
        return latestMainSleep.flatMap { LastNight.holds(wake: $0.end, at: now) ? $0 : nil }
    }

    /// 今晨主睡眠（`loadContext` 与 `currentForecastInputs` 共用）：结算的那一觉；待打分 / 陈旧时取库里最新的非小睡记录（已结束的）。
    /// 起床已超过一个清醒日（> 20 h）的主睡眠不当今晨的：新一夜还没进库时，昨天的起床不能让昨天的步数算进今天——
    /// 起床时刻交给首个心率样本，日内桶从当地零点起。The same twenty hours end "last night" (`LastNight`).
    static func wakeSleep(
        settlement: DailySettlementSnapshot, sleeps: [SleepRecord], freshness: SettlementFreshness, now: Date
    ) -> SleepRecord? {
        mainSleep(settlement: settlement, sleeps: sleeps, freshness: freshness, now: now)
            .flatMap { LastNight.holds(wake: $0.end, at: now) ? $0 : nil }
    }

    /// The main sleep the picture's night is known by, however long ago it ended: the settled one, or while a newer cycle waits for its
    /// score the latest on record. nil: none is.
    static func mainSleep(
        settlement: DailySettlementSnapshot, sleeps: [SleepRecord], freshness: SettlementFreshness, now: Date
    ) -> SleepRecord? {
        let settledSleep = sleeps.first { $0.sleepID.rawValue == settlement.sleepID }
        let latestMainSleep = sleeps.filter { !$0.isNap && $0.end <= now }.max { $0.end < $1.end }
        switch freshness {
        case .current: return settledSleep ?? latestMainSleep
        case .pendingNewerCycle(let hasSleep): return hasSleep ? latestMainSleep : nil
        case .stale: return nil
        }
    }

    /// 今天的习惯入睡时刻（`loadContext` 与 `todayDetail(at:)` 共用）：近 28 日入睡钟点的中位落到今天；没有睡眠记录为 nil。
    private func habitualBedtimeToday(sleeps: [SleepRecord], now: Date) -> Date? {
        SceneInputsBuilder.habitualBedtimeSecondsOfDay(sleeps: sleeps, now: now, calendar: calendar)
            .map { SceneInputsBuilder.habitualBedtime(secondsOfDay: $0, now: now, calendar: calendar) }
    }

    /// LP3: where the scene forecast's wake time came from, in the order `loadContext` picks it: today's main sleep
    /// (`SceneInputsBuilder.forecastInputs`), else the first heart-rate bucket, else the 06:00 clock fallback (`firstHeartRateOrFallback`).
    static func forecastWakeSource(mainSleep: SleepRecord?, buckets: [ActivityBucket]) -> IssuedForecast.WakeSource {
        if mainSleep != nil { return .mainSleep }
        return buckets.contains { $0.heartRate != nil } ? .firstHeartRate : .clockFallback
    }

    /// 没有今晨主睡眠时起床时刻的退路（`loadContext` 与 `todayDetail(at:)` 共用）：当天第一个有心率的日内桶；也没有时当地 06:00
    ///（画面不空；不作标签，见 `currentForecastInputs`）。
    private func firstHeartRateOrFallback(buckets: [ActivityBucket], now: Date) -> Date {
        buckets.first { $0.heartRate != nil }?.start
            ?? calendar.startOfDay(for: now).addingTimeInterval(TimeInterval(AppCoreConstants.Scene.fallbackWakeHour) * 3_600)
    }

    /// 习惯起床钟点（`loadContext` 与 `currentForecastInputs` 共用）：28 日中位；没有记录时取今晨起床的钟点，再没有取 06:00。
    private func habitualWakeSecondsOfDay(sleeps: [SleepRecord], wakeSleep: SleepRecord?, now: Date) -> TimeInterval {
        SceneInputsBuilder.habitualWakeSecondsOfDay(sleeps: sleeps, now: now, calendar: calendar)
            ?? wakeSleep.map { SceneInputsBuilder.sleepClock($0.end, of: $0) }
            ?? TimeInterval(AppCoreConstants.Scene.fallbackWakeHour) * 3_600
    }

    /// LP4: the current-energy inputs of a refresh (`SceneInputsBuilder+CurrentEnergy`): the scene day's stored check-ins with an
    /// energy answer, the recorded sleep starts that can cut them, and the day's 04:00 end, all with the service's calendar. A failed
    /// read gives no answers and only logs: under `.morningTier` nothing is drawn from them, and under `.currentEnergy` the
    /// prediction stands in.
    private func currentEnergyInputs(
        sleeps: [SleepRecord], at now: Date
    ) async -> (reports: [CurrentEnergyReport], sleepStarts: [Date], horizon: Date) {
        let dayStart = SceneHorizon.dayStart(containing: now, calendar: calendar)
        var checkIns: [FeelCheckIn] = []
        do {
            checkIns = try await store.events(kind: FeelCheckIn.eventKind, from: dayStart, to: now.addingTimeInterval(1))
                .compactMap { try? CanonicalJSON.decode(FeelCheckIn.self, from: $0.detail) }
        } catch {
            logger.error("Reading check-ins for the spirit reading failed, using none: \(String(describing: error), privacy: .public)")
        }
        return (
            SceneInputsBuilder.currentEnergyReports(checkIns: checkIns, dayStart: dayStart, now: now),
            SceneInputsBuilder.knownSleepStarts(sleeps: sleeps, dayStart: dayStart, now: now),
            SceneHorizon.after(now, calendar: calendar)
        )
    }

    /// 35 日睡眠 + 最近周期 → 新鲜度 → 改写后的事实位（`loadContext` 与 `currentFacts` 共用）。阶段 7 Task 19：档位与线稿态按这行结算
    /// 自己的报告取（`DailyReportLog.current`、`SceneInputsBuilder.facts(settlement:report:…)`，裁定 R-P7-3），没有报告照旧按结算。
    private func settlementFacts(
        _ settlement: DailySettlementSnapshot, at now: Date
    ) async throws -> (
        sleeps: [SleepRecord], freshness: SettlementFreshness, facts: SettlementFacts, figureAge: FigureAgeShadow?, report: DailyReport?
    ) {
        let lookback = now.addingTimeInterval(-Double(AppCoreConstants.Scene.sleepLookbackDays) * 86_400)
        let sleeps = try await store.sleeps(from: lookback, to: now.addingTimeInterval(86_400))
        let latestCycle = try await store.cycles(from: now.addingTimeInterval(-3 * 86_400), to: now.addingTimeInterval(86_400)).last
        let freshness = SceneInputsBuilder.freshness(settlement: settlement, latestCycle: latestCycle, sleeps: sleeps, now: now)
        let bodyAgeOptOut = AppPreferences.load(from: defaults).bodyAgeOptOut
        let report = try await DailyReportLog.current(store: store, settlement: settlement)
        // Only while the settled night is last night (`LastNight`): the hill and the sky of a day without the watch stay, his age goes.
        let isLastNight: Bool = freshness == .current
            && Self.wakeSleep(settlement: settlement, sleeps: sleeps, freshness: freshness, now: now) != nil
        let figureAge = isLastNight ? await recordedFigureAge(cycleID: settlement.cycleID) : nil
        // Without an age of today he stays who he was last (SceneEngine 3.16.0, D-UI-35).
        let lastFigureAge: FigureAgeLevel? = figureAge == nil ? await newestFigureAge(at: now) : nil
        let facts = SceneInputsBuilder.facts(
            settlement: settlement, report: report, freshness: freshness, language: language, bodyAgeOptOut: bodyAgeOptOut,
            figureAge: figureAge?.level, figureAgeCause: figureAge?.reason.cause, lastFigureAge: lastFigureAge
        )
        return (sleeps, freshness, facts, figureAge, report)
    }

    /// The figure's age the morning's settlement recorded for `cycleID` (the daily age's phase 2, SceneEngine 3.12.0): the cycle's
    /// `figureAgeShadow` record (`FigureAgeShadowLog.records`, the earliest per cycle), whose level the figure is drawn at, whose
    /// reason the widget says and whose time ends the morning it leads with that reason (3.15.0), none recomputed here; nil when the
    /// cycle has none. A failed read draws the reference figure for this refresh and only logs: the record is the picture's detail,
    /// not its basis.
    private func recordedFigureAge(cycleID: String) async -> FigureAgeShadow? {
        do {
            let events = try await store.events(kind: FigureAgeShadow.eventKind, cycleIDs: [cycleID])
            return FigureAgeShadowLog.records(in: events).first { $0.cycleID.rawValue == cycleID }
        } catch {
            logger.error("Reading the figure's age record failed, drawing the reference figure: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// The level of the newest morning on record (SceneEngine 3.16.0): who the person was last. By the day of the record, not by when it was
    /// written, because the week strip writes missed mornings later (`FigureAgeShadowLog.backfill`); that day may be tomorrow's for somebody
    /// who has flown west over the date line. The last weeks are read first, and everything only where they have none (months without the
    /// watch). nil: no morning ever had a level, or the read failed, which only logs and draws the reference figure for this refresh.
    private func newestFigureAge(at now: Date) async -> FigureAgeLevel? {
        let kind: String = FigureAgeShadow.eventKind
        let since = now.addingTimeInterval(-Double(AppCoreConstants.Scene.sleepLookbackDays) * 86_400)
        let until = now.addingTimeInterval(1)
        do {
            var events = try await store.events(kind: kind, from: since, to: until)
            if events.isEmpty { events = try await store.events(kind: kind, from: .distantPast, to: until) }
            let mornings: [FigureAgeShadow] = FigureAgeShadowLog.records(in: events)
            return mornings.max { ($0.day, $0.recordedAt) < ($1.day, $1.recordedAt) }?.level
        } catch {
            logger.error("Reading who the figure was last failed, drawing the reference figure: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Whether the morning before had `record`'s age for the same reason (`FigureAgeShadow.repeatsTheMorningBefore`, SceneEngine
    /// 3.15.0), from the records of the days its rule may look back. false without a record, on a grown-up's day (nothing is read then)
    /// and after a read that failed, which only logs.
    private func repeatsTheMorningBefore(_ record: FigureAgeShadow?) async -> Bool {
        guard let record, record.level != .middle else { return false }
        let lookback = Double(FigureAgeShadow.longestGapDays + 1) * 86_400
        do {
            let events = try await store.events(
                kind: FigureAgeShadow.eventKind, from: record.recordedAt.addingTimeInterval(-lookback), to: record.recordedAt
            )
            return record.repeatsTheMorningBefore(in: FigureAgeShadowLog.records(in: events))
        } catch {
            logger.error("Reading the morning before's age failed: \(String(describing: error), privacy: .public)")
            return false
        }
    }

    /// What is usual for the person, seen from today (SceneEngine 3.15.0; the insights service's). Read once a day and settlement; a
    /// read that failed, or that came before the service was built, is asked again at the next refresh.
    private func readUsualDay(settledAt: Date, at now: Date) async -> UsualDay? {
        guard let usualDay else { return nil }
        let today = LocalDay(date: now, calendar: calendar)
        if let read = usualDayRead, read.day == today, read.settledAt == settledAt { return read.usual }
        guard let usual = await usualDay(today) else { return nil }
        usualDayRead = (day: today, settledAt: settledAt, usual: usual)
        return usual
    }

    /// 开头检查时还解锁、读 `what` 时才锁上：与开头就锁着同一条静默退出路径（不写快照、不 reload、不落 degraded、不缓存 HR_base）。
    private func lockedDuringRead(_ what: String) -> AppCoreError {
        logger.notice("读\(what, privacy: .public)时设备锁定，HealthKit 读不到：静默跳过，解锁后再来")
        return .healthDataLocked
    }

    /// 日内桶的栅格起点：`start` 向下取整到当地日零点起的 5 分钟格。起床时刻落在任意分秒、锚定它的睡眠行每天都换，若以它为锚，
    /// 栅格会随之平移，`lastProcessedBucketStart` 就跨着两套栅格比较、同一段数据被推进两次。对齐当地日后栅格全天稳定；
    /// 代价是 stepsNow 可能多算起床前 < 5 分钟（睡着，约 0 步）。
    private func bucketGridStart(for start: Date) -> Date {
        let dayStart = calendar.startOfDay(for: start)
        let length = HealthBuckets.length
        return dayStart.addingTimeInterval((start.timeIntervalSince(dayStart) / length).rounded(.down) * length)
    }

    // MARK: - 合成与写入

    /// 写入栅栏（类型注释）：票已失效就不写、抛 `AppCoreError.erasureFenced`（调用方不 reload）。Returns the snapshot written.
    @discardableResult
    private func writeSnapshot(
        _ context: Context, reason: String, ageLineUntil: Date?, ticket: ErasureWriteFence.Ticket
    ) async throws -> SceneSnapshot {
        let signposter = AppCoreSignposts.pipeline
        let interval = signposter.beginInterval("sceneSnapshot", id: signposter.makeSignpostID())
        defer { signposter.endInterval("sceneSnapshot", interval) }
        let now = context.now
        let stepsNow = SceneInputsBuilder.stepsNow(buckets: context.buckets)
        let sessionPhase = context.session.map { FocusSessionMachine.phase(of: $0, at: now) }
        let override = sessionPhase.flatMap(SessionOverride.init(phase:))
        // 字幕行（类型注释「字幕行上的动作」）：系统状态句优先；有它时 20:00 条目沿用基准，否则换成动作的晚间行。
        let lines = await actionLines?(now)
        let (awaited, tonightFrom) = try await awaitedNight(context)
        let systemState = SubtitleComposer.systemState(
            isProvisional: context.facts.isProvisional, needsReauth: context.needsReauth, awaited: awaited, language: language
        )
        var laterSubtitle: String? = systemState == nil ? lines?.fromEvening : nil
        if tonightFrom != nil {
            laterSubtitle = SubtitleComposer.systemState(
                isProvisional: context.facts.isProvisional, needsReauth: context.needsReauth, awaited: .tonight, language: language
            )
        }
        // SceneEngine 3.15.0: what the line asks for, never beside a sentence about the system, and the day's numbers.
        let advice: DayAdvice? = systemState == nil ? lines?.nowAdvice : nil
        let readout = DayReadout(
            report: context.speaksOfLastNight ? context.report : nil, usual: context.usual, advice: advice,
            isAgeRepeated: context.isAgeRepeated && !context.facts.bodyAgeOptOut
        )
        let inputs = SceneInputs(
            facts: context.facts,
            ladder: context.ladder,
            stepsNow: stepsNow,
            stepRatePerMinute120: SceneInputsBuilder.stepRatePerMinute120(buckets: context.buckets, now: now),
            activity: context.activity,
            exerciseRecovery: exerciseRecovery(context, at: now),
            weather: context.weatherTimeline.last { $0.at <= now }?.weather,
            body: context.body,
            session: override,
            subtitle: SubtitleComposer.subtitle(
                isProvisional: context.facts.isProvisional, needsReauth: context.needsReauth, awaited: awaited,
                action: lines?.now, language: language
            ),
            now: now,
            habitualBedtime: context.habitualBedtime,
            spiritPolicy: spiritPolicy,
            currentEnergy: context.currentEnergy,
            knownSleepStarts: context.knownSleepStarts,
            spiritHorizon: context.spiritHorizon,
            predictedSpirit: context.predictedSpirit,
            advice: advice,
            readout: readout
        )
        let base = SceneComposer.compose(inputs)
        // SceneEngine 3.13.0: when the base's `recovering` ends, to the end of the widget's timeline, from the same E(t).
        var recoveringUntil: Date? = nil
        if base.recovering {
            let horizon: Date = WidgetReloadRecord.widgetHorizon(after: now, calendar: calendar)
            recoveringUntil = BasePostureSchedule.recoveryEnd(
                exerciseRecovery: { exerciseRecovery(context, at: $0) }, from: now, until: horizon
            )
        }
        let snapshot = SceneSnapshot(
            base: base,
            generatedAt: now,
            weatherTimeline: context.weatherTimeline,
            postureTimeline: postureTimeline(
                session: context.session, ended: sessionPhase?.isEnded ?? true, ladder: context.ladder, stepsNow: stepsNow, now: now
            ),
            eveningEntryAt: tonightFrom ?? SceneInputsBuilder.eveningEntry(on: now, calendar: calendar),
            ageLineUntil: ageLineUntil,
            eveningSubtitle: laterSubtitle,
            // SceneEngine 3.9.0: the pose's own changes while the user sits, to the end of the widget's timeline (type doc
            // "Widget reloads"; `BasePostureSchedule`), with the inputs the composer gave the pose now.
            basePostureTimeline: BasePostureSchedule.intervals(
                activity: context.activity, statusTier: context.facts.effectiveStatusTier, habitualBedtime: context.habitualBedtime,
                session: override, exerciseRecovery: { exerciseRecovery(context, at: $0) },
                from: now, until: WidgetReloadRecord.widgetHorizon(after: now, calendar: calendar)
            ),
            // LP4 (31 October 2026): the current-energy reading's inputs, undrawn under `.morningTier`; the check-in's exposure
            // takes the shadow reading from them at the check-in's opening (`SceneSnapshot.spiritReading(at:)`).
            currentEnergyInputs: CurrentEnergyInputs(inputs),
            recoveringUntil: recoveringUntil,
            eveningAdvice: systemState == nil ? lines?.eveningAdvice : nil,
            figureAgeSetAt: context.figureAge?.recordedAt,
            lastNightUntil: context.lastNightUntil
        )
        let row = SceneSnapshotSnapshot(
            cycleID: context.cycleID, generatedAt: now, reason: reason,
            payload: try SceneSnapshotCodec.encode(snapshot)
        )
        let fence = writeFence
        guard try await store.saveSceneSnapshot(row, admittedBy: { fence.admits(ticket) }) else {
            logger.notice("数据删除在这次刷新读库之后开始过（或正在做）：场景快照不写（写入栅栏，R-P5-B16）")
            throw AppCoreError.erasureFenced
        }
        lastShadowSpiritReading = SceneComposer.spiritReading(inputs)
        // The latest row is the one generated last (`VitalsStore.latestSceneSnapshot`): a refresh that finishes after a later one
        // does not replace it here.
        if latestWritten.map({ $0.generatedAt <= now }) ?? true {
            latestWritten = snapshot
        }
        return snapshot
    }

    /// Which night the day's words wait for, and from when on this day they ask for tonight's instead (nil: no such change). A settled
    /// cycle's own name tells whose night it is. Before the first one it is the person's source, by the app's one rule
    /// (`NightSourceResolution`) and as far as it can be told here: their choice, else the latest cycle on record. Whether this build
    /// offers WHOOP and whether one is connected only the app knows; without a choice and without a cycle nobody is told about WHOOP.
    private func awaitedNight(
        _ context: Context
    ) async throws -> (now: SubtitleComposer.AwaitedNight, tonightFrom: Date?) {
        guard context.settlement == nil else {
            return (AppleNightRecord.isAppleNight(CycleID(context.cycleID)) ? .health : .whoop, nil)
        }
        let latest: CycleRecord? = try await store.latestCycle(before: .distantFuture)
        let source: NightSource = NightSourceResolution.resolve(
            whoopAvailable: true, settings: ProfileSettings.load(from: defaults.defaults),
            latestCycleIsAppleNight: latest.map { AppleNightRecord.isAppleNight($0.cycleID) }, whoopConnected: false
        )
        return SubtitleComposer.AwaitedNight.beforeTheFirst(
            fromWhoop: source == .whoop, hasThisMornings: context.facts.hasSleepRecord, at: context.now, calendar: calendar
        )
    }

    /// What a written snapshot leaves in the store besides itself: the forecast it issues (LP3, with the C1 shadow block) and the
    /// report-shown mark (R-P7-3, with EV-1's record). Every entry calls it after its widget reload (D2, 8 November 2026): the C1
    /// shadow can read the whole history of answers once per process and week, and it used to delay the reload that shows the
    /// new picture; in a background refresh that could push the reload past the time left. Same writes, same times
    /// (`context.now`), same fence; only after the reload instead of before it. A session refresh, which never reloads, calls it
    /// at once.
    private func recordAfterSnapshot(
        _ context: Context, snapshot: SceneSnapshot, reason: String, ticket: ErasureWriteFence.Ticket
    ) async {
        await recordIssuedForecast(context, snapshot: snapshot, reason: reason, ticket: ticket)
        await markReportShown(context, reason: reason, ticket: ticket)
    }

    /// LP3 (docs/plans/2026-10-22-lp3-issued-forecast-evaluation.md): the forecast this just-written snapshot issues, saved before its
    /// outcome exists. At most one per 30-minute slot and cycle (evaluation keeps the earliest per slot), never rewritten
    /// (`IssuedForecastRecorder`); behind the same erasure fence as the snapshot. Nothing is issued without forecast inputs, with a
    /// blank sky, or past the timeline end (`IssuedForecast.issue`). The snapshot row's `reason` is recorded as the issue trigger (LP6).
    /// Failures only log: this never changes the snapshot, the reload, or what anyone sees.
    private func recordIssuedForecast(
        _ context: Context, snapshot: SceneSnapshot, reason: String, ticket: ErasureWriteFence.Ticket
    ) async {
        guard let end = context.forecastTimelineEnd else { return }
        let issued: IssuedForecast? = IssuedForecast.issue(
            snapshot: snapshot, inputs: context.forecast, parameters: context.forecastParameters,
            timelineEnd: end, wakeSource: context.forecastWakeSource, trigger: reason
        )
        guard let issued else { return }
        let fence = writeFence
        // LP6: the C1 week starts on Monday 00:00 in the zone the forecast was issued in (the zone its inputs' offset came from).
        await issuedForecasts.record(issued, cycleID: context.cycleID, timeZone: calendar.timeZone, admit: { fence.admits(ticket) })
    }

    /// 阶段 7 Task 19（裁定 R-P7-3「上过屏」，R-P7-E2）：这张快照按报告画出了档（报告有显示档、结算是今天的）就记下这个周期的档
    /// 上过屏——每个周期只记第一次，查重在库的 actor 里原子地做。不在本实例里另记「记过了」：数据删除之后
    /// 同一个周期号重新连上还要再记（风险名单审查第 3 条）。落不成只记日志：少一条记号只会让之后的修正直接替换而不是粘住，不能让场景刷新失败。
    ///
    /// EV-1 (1 November 2026): the mark goes with the cycle's issued-readiness record, in the same store call
    /// (`IssuedReadinessLog.markShown`): the tier as drawn, its provenance and the inputs known now, saved once and never rewritten,
    /// so the tier can be scored later. The mark is written exactly as before; the record also needs this refresh's erasure-fence
    /// ticket to be admitted (asked inside that call). `reason` (the snapshot row's) is the record's issue trigger. Nothing that
    /// draws reads the record.
    private func markReportShown(_ context: Context, reason: String, ticket: ErasureWriteFence.Ticket) async {
        guard let report = context.report, report.displayTier != nil, context.freshness == .current else { return }
        let fence = writeFence
        do {
            try await IssuedReadinessLog.markShown(
                report, at: context.now, trigger: reason, store: store, admit: { fence.admits(ticket) }
            )
        } catch {
            logger.error("记报告上屏失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// E(now)：预报输入存在时按两过程模型算（`lastWorkoutEnd` 已含识别到的运动结束；E₀ 按运动类别取这次刷新的个人参数——
    /// 长或高强度 +0.20、一般锻炼 `e0General`，阶段 7 Task 26），否则 0。
    private func exerciseRecovery(_ context: Context, at now: Date) -> Double {
        guard let forecast = context.forecast else { return 0 }
        return TwoProcessModel.exerciseRecovery(
            at: now, lastWorkoutEnd: forecast.lastWorkoutEnd, intensity: forecast.lastWorkoutIntensity, parameters: context.forecastParameters
        )
    }

    /// 库里与 `[since, now]` 重叠的 WHOOP 锻炼（通用记录，只用来定最近一次运动的类别；阶段 7 Task 26）。库里按开始时刻存，往前放宽
    /// `MergedWorkoutReader.whoopLookback`。读库失败按没有（只少了类别信息，不挡刷新与标签）。
    private func whoopWorkouts(since: Date, until now: Date) async -> [WorkoutRecord] {
        do {
            return try await store.whoopWorkouts(from: since.addingTimeInterval(-MergedWorkoutReader.whoopLookback), to: now)
                .filter { $0.end > since }
                .map(\.workoutRecord)
        } catch {
            logger.error("读 WHOOP 锻炼失败，运动类别只看 Apple 锻炼：\(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// 会话的读 / 走交替段 → 姿态区间；走动段 Δu 按节奏表的预期步数（80 步/分）经阶梯换算，逐段累积起点步数。
    ///
    /// 起点步数从 `stepsNow` 起，只累积 `now` 之后才结束的走动段：会话中途写快照时，已走完的段实走步数已经在 `stepsNow` 里，
    /// 再加一遍预期步数会把后面各段的起点推高（阶梯非线性下 Δu 就错了）。这些已走完的段在时间线展开时也不再累积 Δu
    ///（`SceneTimelineBuilder` 以快照生成时刻为原点）。会话开始时写的快照所有段都在 `now` 之后，结果与逐段全累积相同。
    private func postureTimeline(
        session: FocusSessionState?, ended: Bool, ladder: MicrolifeLadder, stepsNow: Double?, now: Date
    ) -> [PostureInterval] {
        guard let session, !ended else { return [] }
        var steps = stepsNow ?? 0
        return session.plannedSegments.map { segment in
            switch segment.kind {
            case .reading:
                return PostureInterval(start: segment.start, end: segment.end, posture: .reading, positionDelta: 0)
            case .exercising:
                return PostureInterval(start: segment.start, end: segment.end, posture: .running, positionDelta: 0)
            case .walking:
                let minutes = Int(segment.minutes.rounded())
                let delta = FocusSessionMachine.walkPositionDelta(walkingMinutes: minutes, ladder: ladder, stepsAtStart: steps)
                if segment.end > now {
                    steps += FocusConstants.walkStepsPerMinute * Double(minutes)
                }
                return PostureInterval(start: segment.start, end: segment.end, posture: .walking, positionDelta: delta)
            }
        }
    }

    // MARK: - degraded 事件

    /// 同一个 `ledgerKey`（默认就是事件键）每个当地日只落一行 `degraded`；已落过的只记日志。
    ///
    /// 检查账本与记入账本之间隔着一次 VitalsStore 的 actor 跳转，而本服务可重入：并发的刷新（workoutType 交付的 `exerciseEnded`
    /// 不经触发中枢的场景刷新合并、会话服务的 `refreshForSession`）会都看到「今日未记」而各落一行（跨组核验第 8 条）。所以写之前
    /// 先在内存里占位（账本键 @ 当地日），占着的只记日志；写完无论成败撤占位，成功才进账本——写失败下一次刷新再试。
    private func recordDegradationOncePerDay(
        cycleID: String, key: String, ledgerKey: String? = nil, reason: String, at: Date
    ) async throws {
        let dayKey = ReloadBudget.dayKey(for: at, calendar: calendar)
        let entry = ledgerKey ?? key
        let slot = entry + "@" + dayKey
        guard !degradations.isRecorded(entry, dayKey: dayKey), !degradationsInFlight.contains(slot) else {
            logger.debug("degraded \(entry, privacy: .public) 今日已记（或正在记），这次只记日志")
            return
        }
        degradationsInFlight.insert(slot)
        defer { degradationsInFlight.remove(slot) }
        try await store.recordDegradation(cycleID: CycleID(cycleID), key: key, reason: reason, at: at)
        degradations.markRecorded(entry, dayKey: dayKey)
    }

    // MARK: - 私有：HR_base、锻炼、体型

    /// HR_base：当地日缓存命中直接用；上次同一结算周期算出「不可得」也直接回 nil（14 天 × 2 列的桶查询不该每次刷新都重跑，
    /// 结算换了——例如今晨 recovery 打完分——才重算）。
    ///
    /// 桶读不到按空桶走回退链（照旧）；但读到一半锁屏时抛 `AppCoreError.healthDataLocked`、**不缓存**：空桶会把回退链推到睡眠 RHR
    /// 并把这个结果记一整天（或把「不可得」记到结算换了为止），解锁后本该算得出的桶基线就再也用不上。
    ///
    /// 缓存经写入栅栏写（`ticket`，类型注释）：票失效时这次照样返回算出的值、不缓存。
    private func resolveBaseline(
        cycleID: String, sleeps: [SleepRecord], at now: Date, ticket: ErasureWriteFence.Ticket
    ) async throws -> HeartRateBaselineResolver.Resolution? {
        let dayKey = ReloadBudget.dayKey(for: now, calendar: calendar)
        switch recognition.loadBaseline(dayKey: dayKey, cycleID: cycleID) {
        case .resolved(let cached): return cached
        case .unavailable: return nil
        case .miss: break
        }
        let windowStart = now.addingTimeInterval(-Double(SceneConstants.Activity.Baseline.windowDays) * 86_400)
        let buckets: [ActivityBucket]
        do {
            buckets = try await health.intradayBuckets(from: windowStart, to: now)
        } catch HealthSourceError.protectedDataUnavailable {
            throw lockedDuringRead("HR_base 的 14 天桶")
        } catch {
            buckets = []
        }
        let rhr = await latestScoredRestingHeartRate(at: now)
        let resolution = HeartRateBaselineResolver.resolve(
            buckets: buckets, sleeps: sleeps, now: now, sleepRestingHeartRate: rhr, calendar: calendar
        )
        let cached = writeFence.write(ifAdmitted: ticket) {
            recognition.saveBaseline(resolution, dayKey: dayKey, cycleID: cycleID)
        }
        if !cached {
            logger.notice("数据删除在这次读库之后开始过（或正在做）：HR_base 不缓存（写入栅栏）")
        }
        if let resolution {
            logger.info("HR_base = \(resolution.value, privacy: .private)（\(resolution.source.rawValue, privacy: .public)）")
        }
        return resolution
    }

    /// 回退链最后一级要的睡眠 RHR：近 `restingHeartRateLookbackDays` 天周期里最晚一个 SCORED 且带 RHR 的 recovery
    ///（`HeartRateBaselineResolver` 的参数契约「最近一次 SCORED recovery」）。临时结算日今晨 recovery 未打分，就用昨天的。一次 fetch。
    private func latestScoredRestingHeartRate(at now: Date) async -> Double? {
        let from = now.addingTimeInterval(-Double(AppCoreConstants.Intraday.restingHeartRateLookbackDays) * 86_400)
        guard let cycles = try? await store.cycles(from: from, to: now.addingTimeInterval(86_400)), !cycles.isEmpty,
              let recoveries = try? await store.recoveries(forCycles: cycles.map(\.cycleID)) else { return nil }
        for cycle in cycles.reversed() {
            if let recovery = recoveries[cycle.cycleID], recovery.scoreState.hasScore, let rhr = recovery.restingHeartRate {
                return rhr
            }
        }
        return nil
    }

    /// The recognition after this refresh's buckets (type doc "Recognition re-reads the last hour"; `ActivityRecognitionSnapshot`):
    /// `state` advances over the complete buckets after `lastProcessedBucketStart` that ended at least
    /// `AppCoreConstants.Intraday.recognitionRereadWindow` before `now` (final, never read again); `recent` is `state` advanced
    /// over the newer complete buckets as they are now, recomputed on every refresh (nil when there are none). Without late data
    /// the passes see the same buckets in the same order as a single pass. `buckets` in ascending order (the bucket grid).
    static func advanceRecognition(
        _ snapshot: ActivityRecognitionSnapshot, buckets: [ActivityBucket], now: Date, baseline: Double, isIntermittentWorkout: Bool
    ) -> ActivityRecognitionSnapshot {
        let finalBy = now.addingTimeInterval(-AppCoreConstants.Intraday.recognitionRereadWindow)
        var state = snapshot.state
        var finalThrough = snapshot.lastProcessedBucketStart
        var recentBuckets: [ActivityBucket] = []
        for bucket in buckets {
            let end = bucket.start.addingTimeInterval(HealthBuckets.length)
            guard end <= now, snapshot.lastProcessedBucketStart.map({ bucket.start > $0 }) ?? true else { continue }
            if end <= finalBy {
                _ = ActivityRecognizer.advance(&state, bucket: bucket, baseline: baseline, isIntermittentWorkout: isIntermittentWorkout)
                finalThrough = bucket.start
            } else {
                recentBuckets.append(bucket)
            }
        }
        var recent: ActivityRecognizerState?
        if !recentBuckets.isEmpty {
            var advanced = state
            for bucket in recentBuckets {
                _ = ActivityRecognizer.advance(&advanced, bucket: bucket, baseline: baseline, isIntermittentWorkout: isIntermittentWorkout)
            }
            recent = advanced
        }
        return ActivityRecognitionSnapshot(
            state: state, lastProcessedBucketStart: finalThrough, recent: recent, recentThrough: recentBuckets.last?.start
        )
    }

    /// 最近 20 分钟内结束（或仍在进行）的 Apple 锻炼里有断续活动（高尔夫、网球、球类）。
    /// `workouts` 是 `[min(日内起点, since), now]` 一次查询的结果（与 HealthKit 按区间重叠取样同口径），这里只挑与 `[since, now]` 重叠的。
    static func isIntermittent(_ workouts: [WorkoutRecord], since: Date) -> Bool {
        workouts.contains { workout in
            workout.end >= since && (workout.sport.map { SceneConstants.Activity.intermittentSports.contains($0) } ?? false)
        }
    }

    /// 最近一次运动结束：识别到的与 `(since, now]` 内已结束的 Apple 锻炼取较晚者（只取已结束的，Task 6 传下）。
    static func lastWorkoutEnd(_ workouts: [WorkoutRecord], since: Date, until now: Date, recognized: Date?) -> Date? {
        let fromHealth = workouts.filter { $0.end > since && $0.end <= now }.map(\.end).max()
        return [recognized, fromHealth].compactMap { $0 }.max()
    }

    private func loadBodyShape() async throws -> BodyShapeState {
        guard let row = try await store.loadState(featureKey: AgeService.bodyShapeFeatureKey) else { return BodyShapeState() }
        do {
            return try Self.bodyShapeDecoder.decode(BodyShapeState.self, from: row.data)
        } catch {
            logger.error("体型状态行解不开，按初值：\(String(describing: error), privacy: .public)")
            return BodyShapeState()
        }
    }
}
