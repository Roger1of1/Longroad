import Foundation
import VitalsCore

/// 主 app 服务层的全部常量（规格 7.4、10.4、10.5、10.6、11.4、11.5、15；核对日期 2026-09-19，规格版本 2026-09-12）。
///
/// 规则（阶段 3 计划 Global Constraints「常量集中」）：每条带规格章节号；规格没给数值的加 `// 裁定值，规格未给：<理由>`。
/// 实机验证（规格 18 节第 12–15 项）只改这里的数值与退回路径，不改任务结构。
public enum AppCoreConstants {

    // MARK: - 规格 10.6「刷新」、15「组件刷新」：显式 reload 预算

    /// 显式 `reloadTimelines` 的预算。timeline 条目（天气转换、会话读 / 走交替、20:00、年龄行收回）预先算好，不消耗预算；
    /// `Button(intent:)` 触发的 reload 不计预算（组件侧，Task 14）。
    public enum Reload {
        /// 姿态或位置变化的 reload 至少间隔 10 分钟（规格 10.6「≥ 10 分钟一次」）。
        public static let minimumIntervalForPostureOrPosition: TimeInterval = 600
        /// 姿态或位置变化每日 ≤ 24 次（规格 10.6）。
        public static let dailyPostureOrPositionCap = 24
        /// 结算引起的 reload 每日 ≤ 3 次（规格 10.6 / 15「结算 1–3 次/日」；Task 12 把上限做成硬预算，超出的结算只写快照不 reload，
        /// 下一次放行的姿态刷新自然带上新快照）。
        public static let dailySettlementCap = 3
        /// Reloads after a check-in with an energy answer, at most 3 per local day (LP4-D16, Step C, 10 November 2026; spec 10.6):
        /// the figure's spirit follows the answer, so the widget gets it at once. Over the cap the snapshot is still written (the app
        /// redraws at once) and the next permitted posture or settlement reload carries it to the widget.
        public static let dailyCheckInCap = 3
        /// 合计目标 ≤ 33 次/日（规格 10.6「合计 ≤ 33 次/日，在 WidgetKit 40–70 次/日预算内」; 30 until LP4 Step C added the check-in's 3）。会话开始 / 结束、运动结束、
        /// 年龄行不设单项上限（一天不会有几十场会话），超过合计目标只记日志，不阻断——会话的 reload 不能丢。
        public static let dailyTotalTarget = 33
        /// App Group UserDefaults 里预算计数的键。
        public static let defaultsKey = "scene.reloadBudget"
        /// Ruled value, the spec gives none (30 October 2026, `docs/research/2026-10-30-update-latency.md`): a posture or position
        /// refresh reloads the widget only when the picture differs from the one of the last reload; position and the dashed
        /// projection count as changed from this share of the road (`u ∈ [0, 1]`, about 200 steps in the middle of the ladder,
        /// a few points along the widget's path). Smaller moves add up against the last reload until they reach it.
        public static let visiblePositionChange = 0.02
        /// The local hour at which the widget's timeline ends (the stale placeholder after it): the same value as
        /// `WidgetCoreConstants.horizonHour` (AppCore does not link WidgetCore; `WidgetCoreTests` checks the two). A widget last
        /// reloaded before the latest such hour shows the placeholder, so the next refresh reloads whatever it draws.
        public static let widgetHorizonHour = 4
        /// App Group UserDefaults key of the snapshot the widget was last reloaded with (`WidgetReloadRecord`).
        public static let lastReloadDefaultsKey = "scene.widgetLastReload"
    }

    // MARK: - Live refresh while the app is open (30 October 2026, update latency)

    /// `docs/research/2026-10-30-update-latency.md`: while the app is in the foreground the composition root asks for one
    /// position / posture refresh after each completed 5-minute bucket (`TriggerHub.liveRefresh()`, `LiveSceneRefresh`).
    public enum Live {
        /// Ruled value, the spec gives none: how long after a bucket's end the live refresh runs, so the samples written at
        /// the end of the bucket are in (the Watch's later syncs are re-read anyway, `Intraday.recognitionRereadWindow`).
        public static let delayAfterBucket: TimeInterval = 20
    }

    // MARK: - 规格 11.4 触发 4、11.5：BGAppRefreshTask

    public enum Background {
        /// BGTask 标识（阶段 3 计划「命名与版本」表；`App/Info.plist` 的 `BGTaskSchedulerPermittedIdentifiers` 同值）。
        public static let taskIdentifier = "com.longroad.app.refresh"
        /// `earliestBeginDate` = 近 14 天主睡眠结束时刻中位数 **+ 20 分钟**（规格 11.4 触发 4、15「BGAppRefresh」；承接清单第一节第 8 条）。
        public static let earliestBeginLeadTime: TimeInterval = 20 * 60
        /// 中位数取近 **14 天**的主睡眠结束时刻（规格 11.4 触发 4）。
        public static let medianWindowDays = 14
        /// 任务内网络超时 **20 秒**（规格 11.4 触发 4）；超时按失败结束（下一次已在处理器开头提交，`BackgroundRefreshRunner.run`）。
        public static let networkTimeout: TimeInterval = 20
        /// 裁定值，规格未给：BG 任务里结算与场景刷新之后，留给首次启动回填（规格 11.3，未完成时）的时限。BGAppRefreshTask 的窗口约 30 秒，
        /// 结算占 20 秒上限，回填 8 秒，剩 2 秒给场景刷新与收尾。超时不等回填（它在后台接着跑，进度按页落库，进程被挂起也不丢）。（2026-09-23）
        public static let backfillTimeout: TimeInterval = 8
        /// Ruled value, the spec gives none (29 October 2026): a background refresh's whole budget, from the task handler's entry
        /// (`TriggerHub`, type doc "Background time budget"). The window is about 30 s; the rest is left for completing the task
        /// before the system's expiration handler. Each bounded step above is cut to the time left.
        public static let taskBudget: TimeInterval = 25
        /// Ruled value, the spec gives none (29 October 2026): in a background refresh the optional steps (late fill, weekly jobs,
        /// backfill) start only with at least this much of `taskBudget` left; with less they are skipped and the next trigger
        /// runs them. A late fill is a few HealthKit queries, Monday's weekly jobs and a backfill page take seconds.
        public static let optionalStepReserve: TimeInterval = 5
        /// 裁定值，规格未给：没有任何主睡眠历史（首次运行、回填未完成）时 `earliestBeginDate = now + 8 h`——
        /// 与「早晨起床后」同量级又不至于当天再唤醒一次（阶段 3 计划 Task 12 契约）。
        public static let fallbackLeadTime: TimeInterval = 8 * 3_600
    }

    // MARK: - 规格 10.4「输入」、10.1「虚线投影」：日内桶

    /// 桶长（5 min）只在 `VitalsCore.HealthBuckets.length` 一处；rate₁₂₀ 窗（120 min）、HR_base 的 14 / 7 天两级窗是规格 10.x 的数值，
    /// 只在 `SceneConstants` 一处（`Scene.Projection.rateWindowMinutes`、`Activity.Baseline.windowDays / fallbackWindowDays`），
    /// 这里不另抄一份。
    public enum Intraday {
        /// 裁定值，规格未给：HR_base 每个当地日只算一次并缓存（14 天 × 288 桶的统计查询不该每次姿态刷新都跑）。
        public static let baselineCacheKey = "scene.heartRateBaseline"
        /// 裁定值，规格未给：HR_base 回退链最后一级「最近一次 SCORED recovery 的睡眠 RHR」往回找 7 天的周期——临时结算日今晨
        /// recovery 未打分时用前几天的；再早的 RHR 不代表现在（与 7 天桶窗同一尺度）。
        public static let restingHeartRateLookbackDays = 7
        /// 裁定值，规格未给：断续活动的判定看最近 20 分钟内结束（或仍在进行）的 Apple 锻炼类型（规格 10.4「断续 = HealthKit 锻炼类型为 golf / tennis / 球类」，
        /// the same 20 minutes as the spec's window for its second, unimplemented criterion, `SceneConstants.Activity.intermittentSports`）。
        public static let intermittentWorkoutLookback: TimeInterval = 20 * 60
        /// 裁定值，规格未给：`workoutType` 交付到达时只认最近 1 小时内结束的 Apple Watch 锻炼为「刚结束」（WHOOP 的整批写入、
        /// 恢复备份时的旧锻炼不触发收尾）。
        public static let workoutDeliveryLookback: TimeInterval = 3_600
        /// App Group UserDefaults 里识别状态的键（`ActivityRecognitionStore`）。
        public static let recognitionDefaultsKey = "scene.activityRecognition"
        /// Ruled value, the spec gives none (30 October 2026, update latency): complete buckets that ended within this window are
        /// read again on every refresh, so samples the Watch syncs late (spec 11.5: up to about an hour) correct the posture;
        /// older buckets are final (`ActivityRecognitionSnapshot`). Twelve buckets of a pure state machine: no extra queries,
        /// the day's buckets are read anyway.
        public static let recognitionRereadWindow: TimeInterval = 60 * 60
    }

    // MARK: - 规格 10.6「字幕行」：系统状态句

    public enum Subtitle {
        /// 临时结算（recovery 尚未 SCORED）。
        public static let awaitingScore = LocalizedCopy(en: "Awaiting WHOOP score", zhHans: "等待 WHOOP 打分")
        /// 同一情形、结算的是只戴 Apple Watch 的夜（`aw-` 周期，车道 I：PENDING 到 14:00 转临时结算，R-P7-I15）：不点名设备。
        /// 英文 21 字符（字幕小号 ≤ 22）。
        public static let awaitingNightData = LocalizedCopy(en: "Waiting on sleep data", zhHans: "等待昨晚的数据")
        /// Before the first settled night, from the hour at which nothing is expected of last night any more
        /// (`SubtitleComposer.AwaitedNight`): what the person can do for a picture tomorrow. Home's sample day asks for the same: "Wear
        /// your watch tonight. Your own day comes tomorrow". Those first four words are 23 letters, and the small widget cuts a line
        /// after 22 (`CopyBudget.subtitleSmall`).
        public static let wearTonight = LocalizedCopy(en: "Wear your watch to bed", zhHans: "今晚戴着表睡")
        /// WHOOP 令牌需要重新授权（规格 11.3「组件第三行显示"WHOOP 需要重新授权"」）。
        public static let needsReauth = LocalizedCopy(en: "Reconnect WHOOP", zhHans: "需要重新连接 WHOOP")
    }

    // MARK: - 规格 10.3 / 10.6：场景刷新的窗口

    public enum Scene {
        /// `ForecastInputs.episodes` 与习惯起床 / 入睡的回看：35 日睡眠（28 日中位数 + 一周余量，Task 12 简报「最新结算 + 35 日睡眠」）。
        public static let sleepLookbackDays = 35
        /// 习惯起床 / 入睡时刻取 28 日中位（规格 10.1「28 日中位入睡时刻」、10.3「习惯起床 = 28 日中位主睡眠 end」）。
        public static let habitualMedianDays = 28
        /// 裁定值，规格未给：最新结算距今超过 36 小时视为陈旧（WHOOP 断连、需重授权），按「未 SCORED + 无睡眠记录」画线稿——
        /// 规格 10.6「绝不用旧值冒充今日值」。36 h = 一个周期（24 h）+ 14:00 截止前的最长等待。只管结算，不管起床时刻（见下）。
        public static let settlementStaleAfter: TimeInterval = 36 * 3_600
        /// 裁定值，规格未给：主睡眠的 end 距今超过 20 小时就不再当「今晨起床」——新一夜还没进库（WHOOP 没同步、昨夜没戴）时，
        /// 昨天的起床不能让昨天的步数算进今天、让预报从昨天起算（规格 10.6「绝不用旧值冒充今日值」）；超出时日内桶从当地零点起、
        /// 起床交给首个心率样本。20 h：人很少连续醒着更久，同时覆盖熬夜到次日凌晨。不复用 36 h 的结算陈旧阈值——那是结算周期的尺度。
        /// Since 25 December 2026 also how long a settled night is "last night" for the words and for his age (`LastNight`).
        public static let maximumAwakeSpan: TimeInterval = 20 * 3_600
        /// 裁定值，规格未给：结算陈旧或缺失、又没有睡眠记录可定起床时，天气时刻表从当地 06:00 起算（预报的 `wakeTime` 由首个心率样本给，
        /// 连心率也没有时用这个钟点）。
        public static let fallbackWakeHour = 6
        /// 裁定值，规格未给：入睡中位数的圆周处理——把 12:00 之前的入睡时刻按次日（+24 h）计，避免 23:30 与 00:30 的中位数落到中午。
        public static let bedtimeWrapHour = 12
        /// 还没有任何结算时（阶段 7 车道 I T36：新装第一天、只戴 Apple Watch 还没打过分、WHOOP 未连接、审核员）场景快照与事件挂的周期号。
        /// 不会与真实周期撞：WHOOP 周期号是数字、Apple 合成的是 `aw-` 开头、占位行是 `missing-` 开头。
        public static let unsettledCycleID = "unsettled"
        /// 裁定值，规格未给（阶段 7 Task 26，R-P7-F3）：精神预报「最近一次运动」的类别按哪一次锻炼记录定——记录的
        /// [开始, 结束 + 30 分钟] 盖住 `lastWorkoutEnd` 就算同一次。活动识别记下的运动结束落在真实结束之后：退出宽限（一般 1 桶、
        /// 断续活动 4 桶 = 20 分钟）加整理活动的步数；30 分钟覆盖两者，更晚结束的识别运动算另一次（类别不可知 → 一般锻炼）。
        public static let workoutClassMatchGrace: TimeInterval = 30 * 60
    }

    // MARK: - 规格 10.5 / 7.4：本地通知

    public enum Notification {
        /// 走动通知的 id 前缀；同一会话的 ≤ 8 条按段序号编号，结束时按 id 取消。
        public static let walkIDPrefix = "focus.walk."
        /// 走动提醒的标题；两种语言（阶段 5 copy-en）。
        public static let walkTitle = LocalizedCopy(en: "Time for a walk", zhHans: "起身走走")
        /// 正文：「走 N 分钟」，N（`{minutes}`）为该走动段自己的分钟数（阶段 4 Task 8：实验会话每对节奏可以不同；规格 10.6：动作参数
        /// 不是度量，允许出现在字幕 / 通知里）。
        public static let walkBody = LocalizedCopy(en: "Walk {minutes} min", zhHans: "走 {minutes} 分钟")
        /// 急性红色通知每日 ≤ 1 条（规格 7.4「急性红色 ≤1 条/日且豁免周预算」）。
        public static let dailyAcuteRedCap = 1
        /// App Group UserDefaults 里急性通知计数的键。
        public static let acuteBudgetDefaultsKey = "notification.acuteBudget"
    }

    // MARK: - 事件种类（阶段 3 计划「命名与版本」表）

    public enum Events {
        /// 每次放行的 reload 落一条，`detail` 是 `SceneReloadEvent`。
        public static let sceneReloadKind = "sceneReload"
        /// 超预算跳过的 reload 落 `degraded` 事件的 key（每个原因每个当地日一行）。
        public static let reloadBudgetExceededKey = "sceneReload.budgetExceeded"
        /// 场景刷新失败（HealthKit 读不到、快照编码失败）落 `degraded` 事件的 key。
        public static let sceneRefreshFailedKey = "scene.refreshFailed"
        /// HR_base 三级回退都不可得时落 `degraded` 事件的 key。
        public static let baselineUnavailableKey = "scene.baselineUnavailable"
        /// App Group UserDefaults 里场景 `degraded` 当地日去重账本的键（`SceneDegradationLedger`）。
        public static let degradationLedgerDefaultsKey = "scene.degradationLedger"
    }
}
