## Task 12：AppCore——场景服务与 reload 预算、触发中枢与后台任务、专注会话服务与通知

**目标**：把 Settlement → SceneEngine → SceneSnapshot → WidgetKit 的编排、四级触发的注册（含承接第 7、8 条）、会话的开始/结束（Live Activity、本地通知、reload）做成可测试的 `AppCore`，app target 只留框架适配器。

**Files**
- `Sources/AppCore/AppCoreConstants.swift`、`SceneService.swift`、`SceneInputsBuilder.swift`、`ReloadBudget.swift`、`WidgetReloading.swift`（协议）、`BackgroundRefreshPolicy.swift`、`TriggerHub.swift`、`FocusSessionService.swift`、`LiveActivityPresenting.swift`（协议）、`NotificationPlan.swift`、`NotificationScheduling.swift`（协议）、`SubtitleComposer.swift`
- `Sources/HealthKitSource/HealthKitSource.swift`（`intradayBuckets`）、`HealthQuerying.swift`（`bucketStatistics`）
- `App/Adapters/WidgetCenterReloader.swift`、`BackgroundTaskAdapter.swift`、`ActivityKitPresenter.swift`、`UserNotificationScheduler.swift`、`HealthObserverAdapter.swift`

**Interfaces**

Consumes：Task 6 `ForecastInputs`、`WeatherForecaster`、`TwoProcessModel`；Task 7 `ActivityBucket`、`ActivityRecognizer`、`ActivityRecognizerState`；Task 8 `SceneInputs`、`SettlementFacts`、`SceneComposer`、`SceneSnapshot`、`BodyShapeState`；Task 9 `FocusSessionMachine`、`FocusSessionState`、`FocusCostCalculator`、`LiveActivityContentBuilder`、`HeartRateBucket`；Task 10 `VitalsStore.saveSceneSnapshot`、`latestSettlement`、`upsertFocusSession`、`activeFocusSession`；Task 11 `SettlementCoordinator.settle(trigger:)`、`HealthKitSource.hasRecentWhoopSleepWrite`；`SettlementTrigger`；`RetrySchedule`。

Produces：
```swift
public enum AppCoreConstants {
    public enum Reload { public static let minimumIntervalForPostureOrPosition: TimeInterval = 600; public static let dailyPostureOrPositionCap = 24; public static let dailyTotalTarget = 30 }
    public enum Background { public static let taskIdentifier = "com.thinkspace.dualvitals.refresh"; public static let earliestBeginLeadTime: TimeInterval = 20 * 60; public static let medianWindowDays = 14; public static let networkTimeout: TimeInterval = 20 }
    public enum Intraday { public static let bucketLength: TimeInterval = 300; public static let recentWindow: TimeInterval = 900; public static let rateWindow: TimeInterval = 7200 }
    public enum Subtitle { public static let awaitingScore = "等待 WHOOP 打分"; public static let needsReauth = "需要重新连接 WHOOP" }
}
public protocol WidgetReloading: Sendable { func reloadAll() async }
public protocol LiveActivityPresenting: Sendable { func start(sessionID: UUID, content: LiveActivityContent) async throws; func update(sessionID: UUID, content: LiveActivityContent) async; func end(sessionID: UUID, content: LiveActivityContent, retention: TimeInterval) async }
public struct NotificationRequestSpec: Sendable, Equatable { public let id: String; public let at: Date; public let title: String; public let body: String; public let isTimeSensitive: Bool }
public protocol NotificationScheduling: Sendable { func schedule(_ specs: [NotificationRequestSpec]) async; func cancel(ids: [String]) async }
public actor ReloadBudget {
    public init(defaults: UserDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar)
    public enum Reason: String, Sendable { case settlement, postureOrPosition, sessionStart, sessionEnd, exerciseEnd, ageLine }
    public func permit(_ reason: Reason) -> Bool                       // postureOrPosition 受 10 分钟与 24 次约束；其余总放行但计数
    public func countsToday() -> [Reason: Int]
}
public enum SceneInputsBuilder {
    public static func facts(settlement: DailySettlementSnapshot, needsReauth: Bool) -> SettlementFacts
    public static func forecastInputs(sleeps: [SleepRecord], mainSleep: SleepRecord?, firstHeartRateAt: Date?, habitualWakeSecondsOfDay: TimeInterval, lastWorkoutEnd: Date?, timezoneOffset: TimeInterval) -> ForecastInputs?
}
public enum SubtitleComposer { public static func subtitle(isProvisional: Bool, needsReauth: Bool) -> String }   // 阶段 3 只有系统句
public actor SceneService {
    public init(store: VitalsStore, health: HealthKitSource, reloader: any WidgetReloading, budget: ReloadBudget, now: @escaping @Sendable () -> Date, calendar: Calendar)
    /// 结算后：算天气时刻表、合成基参数、写 SceneSnapshot（reason "settlement"）、reload。
    public func refreshAfterSettlement() async throws
    /// 位置/姿态刷新：查日内桶（今日、从主睡眠 end 起）、推进识别状态（持久化在 App Group defaults）、合成、写快照、按预算 reload。
    public func refreshPosition(reason: ReloadBudget.Reason) async throws
    public func refreshForSession(_ session: FocusSessionState?) async throws          // 姿态时刻表 + Δu
    public func exerciseEnded(at: Date) async throws                                     // 重算 E、写快照、reload
    public func showAgeLine(until: Date) async throws
}
public enum BackgroundRefreshPolicy {
    public static func earliestBeginDate(mainSleepEnds: [Date], now: Date, calendar: Calendar) -> Date   // 14 天中位起床钟点 + 20 分钟的下一次；无历史 → now + 8 h
}
public actor TriggerHub {
    public init(coordinator: SettlementCoordinator, scene: SceneService, health: HealthKitSource, now: @escaping @Sendable () -> Date)
    public func appBecameActive() async                     // 触发 2 + refreshPosition(.postureOrPosition)
    public func protectedDataAvailable() async              // 触发 3
    public func healthObserverFired(identifier: String) async   // sleepAnalysis → 先 hasRecentWhoopSleepWrite(12 h)；workoutType → exerciseEnded；stepCount/heartRate → refreshPosition
    public func backgroundRefresh() async -> Bool           // 触发 4，网络超时 20 s；返回是否成功；调用方末尾必须重新 submit
}
public actor FocusSessionService {
    public init(store: VitalsStore, scene: SceneService, health: HealthKitSource, activity: any LiveActivityPresenting, notifications: any NotificationScheduling, now: @escaping @Sendable () -> Date, idGenerator: @escaping @Sendable () -> UUID)
    public func start(kind: FocusKind?) async throws -> FocusSessionState               // nil → 按识别/进行中锻炼自动选
    public func end(reason: EndReason) async throws -> (state: FocusSessionState, cost: FocusCost)?
    public func rate(_ rating: SelfRating) async throws                                 // 事件 selfRating + 记录列
    public func checkTimeout() async throws                                             // 3 h / 4 h 兜底与运动收尾判定
}
public enum NotificationPlan { public static func requests(for state: FocusSessionState) -> [NotificationRequestSpec] }   // 走动段起点"起身走走"，≤8，time-sensitive
extension HealthKitSource { public func intradayBuckets(from: Date, to: Date) async throws -> [ActivityBucket] }   // 步数和 + 心率均值，来源谓词
```

**核心规则**
- **reload 预算**：`postureOrPosition` 只在距上次 ≥10 分钟且当日 <24 次时放行；其余原因放行并计数；每日计数按当地日重置；事件 `sceneReload` 记原因。`Button(intent:)` 的 reload 不经预算。
- **场景刷新**：`refreshAfterSettlement` 用最新结算 + 35 日睡眠算 `ForecastInputs`，`WeatherForecaster.timeline` 从起床到 28 日中位入睡；`SceneSnapshot.eveningEntryAt` = 当地 20:00；写快照后 reload(.settlement)。`refreshPosition`：`intradayBuckets(from: 主睡眠 end, to: now)`；stepsNow = Σ 桶步数；rate120 = 最近 120 分钟步数/120；识别状态从 defaults 载入、逐桶推进只处理新桶、存回；HR_base 逐级回退（14 天桶 → 7 天 → 睡眠 RHR + 8）。
- **触发中枢**：观察者回调里每条路径先 `completionHandler`（适配器层保证）；`sleepAnalysis` 过滤失败不结算；`workoutType` → `exerciseEnded`；BG 任务：`withTimeout(20 s)` 包裹 `settle(.backgroundRefresh)`，末尾适配器重新 submit（`defer`）。
- **会话服务**：start：写 `FocusSessionRecord`、`scene.refreshForSession`、`activity.start`、`notifications.schedule(NotificationPlan)`、reload(.sessionStart)；end：成本（`intradayBuckets` → `HeartRateBucket`）、`activity.end(retention: 15 min)`、取消剩余通知、reload(.sessionEnd)、事件 `focusSession`；`checkTimeout` 由前台与 BG 任务调用。运动会话的自动收尾用 `ActivityRecognizer.hasExerciseEnded` 或 `workoutType` 交付。
- 自评：事件是真相（`selfRating`），记录列是副本。

**测试清单**
- `预算：姿态刷新 9 分钟内第二次拒绝、10 分钟放行、第 25 次拒绝` —。
- `预算：结算与会话原因不受限但计数` —。
- `预算：跨当地日计数重置` —。
- `结算后快照含当日天气时刻表与 20:00 条目` — 假 store 记录。
- `位置刷新只推进新桶且识别状态持久化` —。
- `HR_base 三级回退` —。
- `字幕：临时结算 → 等待 WHOOP 打分；需重授权优先` —。
- `触发中枢：sleepAnalysis 无 WHOOP 12 小时内写入时不结算` —。
- `触发中枢：workoutType 交付触发 exerciseEnded` —。
- `BG 最早开始时刻 = 14 天中位起床 + 20 分钟的下一次` — 含无历史回退。
- `BG 任务超时 20 秒返回 false` — 慢假编排器。
- `会话开始：写记录、Live Activity、≤8 条通知、reload` —。
- `会话结束：成本句、15 分钟保留、取消通知、focusSession 事件` —。
- `自评写事件与记录列` —。
- `3 小时兜底 timeout 收尾` —。
- `运动会话由识别收尾判定自动结束` —。
- `intradayBuckets 步数与心率来源过滤` — 假 HealthQuerying。

**变异验证**
1. 把预算的 10 分钟改成 0 → "9 分钟内拒绝"红。
2. 去掉 `hasRecentWhoopSleepWrite` 判断 → 触发中枢测试红。

**提交信息**：`feat(app-core): 场景服务与 reload 预算、四级触发中枢与 BG 任务常量、专注会话服务（Live Activity、通知、自评事件）`

---

