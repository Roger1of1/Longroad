import Foundation
import ModelEngine
import VitalsCore

extension AppCoreConstants.Notification {

    // MARK: - 规格 7.1 / 7.4：通知决策（阶段 4 Task 12）

    /// 急性红色通知的 id 前缀：`"acute.<cycleID>"`。同一周期（临时 → 正式、修正）永远是同一个 id，永不重推。
    public static let acuteIDPrefix = "acute."
    /// 周报的 id 前缀：`"weekly.<WeekIndex>"`（送达那个周日所在周的 `WeekIndex`）。每次重算覆盖同一个 id。
    public static let weeklyIDPrefix = "weekly."

    /// 急性推送的当地时段下界（含）：07:00。时段外的决定顺延到下一个 07:00。
    // 裁定值，规格未给：规格 7.4 只说「急性随时」；夜里推送叫醒人得不偿失（红色是隔夜结算出来的，晚几小时不改变处置）。
    // 起床中位数按 Roger 作息再改（校准清单第 13 条）。（2026-09-24）
    public static let acuteWindowStartHour = 7
    /// 急性推送的当地时段上界（不含）：22:00。22:00 整及之后的决定顺延到次日 07:00。
    // 裁定值，规格未给：同上；入睡中位数按 Roger 作息再改（校准清单第 13 条）。（2026-09-24）
    public static let acuteWindowEndHour = 22

    /// 事件分段：红夜与上一个红夜相隔超过这么多天（按行下标）即新事件；也是升级窗的长度（以首推日为锚，每窗至多一条升级）。
    /// 规格 7.1「红色后同一事件 7 天内最多再报 1 次升级」，与引擎侧的 `EngineParameters.AcuteRules.redEscalationWindowDays` 同一常量。
    public static let acuteEventWindowDays = EngineParameters.AcuteRules.redEscalationWindowDays

    /// 急性通知「最可能的原因」按当夜标签的优先级取第一个；都没有时给「常见外因」（规格 7.4 四要素之三）。
    /// CLOCK_SHIFT 排第一：规格 7.1「2.17.0 起当夜带 CLOCK_SHIFT 时最可能的原因说『时钟拨动 / 夏令时』」不带条件（2026-10-08 接上；
    /// T15 只加了文案，没进这张表，带这个标签的红夜一直落到训练 / 晚睡 / 周末或常见外因）。
    // 其余是裁定值，规格未给：规格 7.1 列了良性原因但没排序；训练当夜 / 次夜的 RHR 抬升最确定（+1–3 bpm），晚睡次之（+1.1 bpm/h），
    // 周末是作息与饮酒的混合代理。TRAVEL 与 LUTEAL 不单列：前者已在文案的良性原因清单里，后者只对有经期记录的用户出现。（2026-09-24）
    // FEELING_UNWELL 不列：带它的红夜不推（规格 7.4「抑制」）。
    public static let acuteCauseLabels: [ContextLabel] = [.clockShift, .training, .late, .weekend]

    /// 急性决定读 `engineRun` 事件的回看天数（按记录时刻）：事件分段与首推日只要最近一段红夜链。
    // 裁定值，规格未给：每条 engineRun 约 10 KB，整表解码一年约 4 MB；90 天远长于任何合理的红夜链（感染簇 4–9 夜、
    // 持续病程每 3–4 天再红一次也只在几周内），链超过 90 天时最早的首推会被看漏、多发一条「首推」。（2026-09-24）
    public static let acuteHistoryLookbackDays = 90

    // MARK: - 规格 7.4：「有用 / 无关」两个通知动作

    /// 带两个反馈动作的通知类别（`UNNotificationCategory` 的 identifier；app target 注册）。急性与周报都用它。
    public static let feedbackCategoryID = "notification.feedback"
    /// 「有用」动作的 identifier。
    public static let usefulActionID = "notification.feedback.useful"
    /// 「无关」动作的 identifier。
    public static let irrelevantActionID = "notification.feedback.irrelevant"
    /// 「有用」动作的标题（阶段 6 Task 9：原先在 app target 里写死中文；类别在 `NotificationResponseAdapter.install()` 时按 app 语言注册）。
    /// 与落点卡片的同名按钮（目录键 `landing.useful`）同一个词。
    public static let usefulActionTitle = LocalizedCopy(en: "Useful", zhHans: "有用")
    /// 「无关」动作的标题（同上；落点卡片的 `landing.notRelevant`）。
    public static let irrelevantActionTitle = LocalizedCopy(en: "Not Relevant", zhHans: "无关")

    // MARK: - 走动提醒的一键自评（阶段 6 裁定 R-P6-11；阶段 7 Task 8，裁定 R-P7-9）

    /// 带五个自评动作的走动提醒类别（`UNNotificationCategory` 的 identifier；app target 注册，动作都是后台动作、不需要解锁）。
    /// 只挂在提示决定抽中的那些走动通知上（`NotificationPlan.requests(promptedReadings:)`）。
    public static let walkCategoryID = "notification.walk"
    /// 自评动作的 identifier 前缀：`"notification.walk.rate.<1…5>"`（`SegmentRatingTarget.actionID(for:)`）。
    public static let walkRateActionIDPrefix = "notification.walk.rate."

    // MARK: - 事件种类与 App Group 键（阶段 4 计划「命名与版本」表）

    /// 一条通知已送出（detail = `NotificationRecord`，`CanonicalJSON`）：急性在决定时落，周报在过了送达时刻后的下一次运行落。
    public static let sentEventKind = "notificationSent"
    /// 周报已预约或改约（detail = `NotificationRecord`）：只在内容变了时落，作审计。
    public static let scheduledEventKind = "notificationScheduled"
    /// 已推送的急性通知被 R3 改写为短暂扰动（detail = `NotificationRevision`）。
    public static let revisedEventKind = "notificationRevised"
    /// 一次「有用 / 无关」反馈（detail = `NotificationFeedback`）。
    public static let feedbackEventKind = "notificationFeedback"
    /// 哪些层可以推送（`NotificationReadiness`；Roger 看过真实数据回放后在调试页关掉不达标的层，规格 13 / 校准清单第 5 条）。
    public static let readinessDefaultsKey = "notification.readiness"
    /// 当前预约着、还没确认送达的那条周报（`NotificationRecord`，`CanonicalJSON`）。取消时删掉，确认送达后删掉。
    public static let weeklyPendingDefaultsKey = "notification.weeklyPending"

    // MARK: - 规格 6.3：「建议测血压」（2026-10-08）

    /// 「建议测血压」的通知 id 前缀：`"bloodPressure.<事件结束时刻的整秒>"`。没有落点卡片、不带反馈动作、不进 PPV。
    public static let bloodPressureIDPrefix = "bloodPressure."
    /// 已提示过的最近一次 Apple Watch 血压提示事件（App Group，`BloodPressurePromptMarker`）：同一次事件只提示一次。
    /// 设备本地、不进备份（同 `acuteBudgetDefaultsKey`：通知送达的是这台设备）。
    public static let bloodPressurePromptDefaultsKey = "notification.bloodPressurePrompted"
    /// 事件结束超过这么多天才读到（升级后第一次结算读到几周前的旧事件、手表很久没同步）：只记下、不提。
    // 裁定值，规格未给：一周之内的提示还算「刚收到」；年龄区间照样按近 90 天加宽（规格 6.3），只是不为旧事件补发通知。
    public static let bloodPressurePromptMaxAgeDays = 7

    // MARK: - 规格 7.4：PPV 收紧（`DetectorTightening`）

    /// 「有用 / 无关」反馈滚动估 PPV，PPV < 50% 的检测器收紧阈值（规格 7.4）。窗口、最少条数、间隔、级数与每级幅度规格都没给，
    /// 全部裁定值，进校准清单第 17 条（上线后按每月反馈条数调）。（2026-09-24）
    public enum Tightening {
        /// 窗口：上次收紧之后最近 10 条反馈。
        // 裁定值，规格未给：约 2–3 个月的推送量（急性 ≤ 3/年 + 周报 ≤ 52/年，反馈率按一半估）。
        public static let windowSize = 10
        /// 窗口里至少 6 条才判。
        // 裁定值，规格未给：6 条里 ≤ 2 条有用（< 0.5）的二项尾概率在真实 PPV = 0.6 时约 18%，再少就是抛硬币。
        public static let minimumFeedback = 6
        /// 有用率低于它就收紧一级（规格 7.4「PPV < 50%」）。
        public static let usefulRateFloor = 0.5
        /// 两次收紧至少隔 56 天：收紧后的效果要等新一批通知的反馈才看得出。
        // 裁定值，规格未给：与周报去重（`EngineParameters.Reporting.findingDedupDays`）同一时间尺度。
        public static let minimumIntervalDays = 56
        /// 最多两级；只收紧不自动放宽（放宽要人裁）。
        // 裁定值，规格未给：两级之后仍无用说明检测器本身不适合此人，交 Roger 在调试页关层（`NotificationReadiness`）。
        public static let maximumLevel = 2
        /// 急性层每级：统计量要达到 (1 + 0.25 L) × 当夜阈值才推。
        // 裁定值，规格未给：回放 K 表 h × 1.25 一档（`docs/replay-results.md` 9.3 / 10.3：红色事件 3.00 → 2.34 / 人年，感染检出 67% → 61%）。
        public static let acuteThresholdStep = 0.25
        /// 长期层每级：|Δ| ≥ (1 + 0.5 L) × MCID 才进周报。
        // 裁定值，规格未给：MCID 已是「有意义」的下限，半个 MCID 一档。
        public static let longTermMCIDStep = 0.5
        /// 行为层按级的 P(坏方向) 门：0 级 = 规格 7.3 的 0.95，之后 0.975、0.99（回放 J 表的「P > 0.99」一档）。
        public static let behaviorProbabilityByLevel: [Double] = [EngineParameters.Behavior.probabilityThreshold, 0.975, 0.99]
    }
}

extension AppCoreConstants {

    // MARK: - 规格 7.4：周报（阶段 4 Task 12）

    /// 周报「每周一条、固定星期日晚」的时刻与选题（`WeeklyDigestPolicy`）。
    public enum Weekly {
        /// 长期层发现进周报候选时**不收**的键（阶段 7 Task 18 计划「预注册验收（AD 表）」：新通道空跑发现 ≤ 0.2 / 人年、长期层合计 ≤ 2、
        /// 推送 ≤ 6.0 才进周报；不达标的通道照算、照记 `finding` 事件，只是不进周报，待真实数据）。
        /// 2026-10-02 起为空：第 34 节的 Linux 预览（非正式，`docs/replay-previews-linux.md`）两个心肺通道在调参与留出种子上三条都过
        ///（步行心率空跑 0.000 / 0.000、心率恢复 0.000 / 0.004；长期层合计 0.448 / 0.536；推送 4.91 / 5.20），按 R-P7-H11 进周报，
        /// 同时成为 W 的来源（T27）。macOS 正式回放若某通道不过，就把它加回这里。
        public static let longTermDigestExcludedKeys: Set<FeatureKey> = []
        /// 送达星期：周日（`Calendar` 的 weekday 1 = 星期日）。规格 7.4「固定星期日晚」。
        public static let deliveryWeekday = 1
        /// 送达钟点：当地 20:00（跨夏令时按当地钟点）。
        // 裁定值，规格未给：规格 7.4 只说「星期日晚」；20:00 与组件的晚间条目同一时刻，按 Roger 作息再改（校准清单第 13 条）。（2026-09-24）
        public static let deliveryHour = 20
        /// 候选超过 4 周仍未送出即作废（按送达时刻与发现所在周期开始时刻之差；阶段 4 收口前按记录时刻，首次回填会把旧发现当新的）。
        // 裁定值，规格未给：4 周 = 长期层评估间隔（规格 7.2），再旧的发现下一次评估已经覆盖。（2026-09-24）
        public static let candidateMaxAgeDays = 28
        /// 「最可能的原因」只指名这两个行为通道（规格 7.4 四要素之三「协变量」：同窗有 TST 或步数的行为发现且方向相符）。
        /// 行为层目前只产出步数与睡眠中点 SD；TST 留位。
        public static let covariateKeys: [FeatureKey] = [.steps, .totalSleepTime]
        /// 「8 周累计」：长期层累计窗（规格 7.2）与行为层斜率窗（`EngineParameters.Behavior.windowWeeks`）都是 8 周。
        public static let windowWeeks = EngineParameters.LongTerm.cumulativeWindowDays / 7
    }
}
