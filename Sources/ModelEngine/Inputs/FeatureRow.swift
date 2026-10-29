import Foundation
import VitalsCore

/// 一个周期的全部特征。全部可选，缺失即 nil，绝不插值（规格 4.4）。
///
/// 行的顺序 = 周期时间顺序 = 引擎的"第 t 天"。缺失周期用 `missing(cycleID:cycleStart:timezoneOffset:)` 占位，
/// 保证下标连续（Global Constraints「时间用周期序号，不用日历日」）。
///
/// # 周期、恢复、劳损的对齐 —— 单一事实来源
///
/// 承接 `docs/history/phase2-carryover.md` 第二节第 3 条。阶段 1 的三处代码各持一种理解，这里一次写死；
/// 阶段 2 所有任务（协变量、急性层、行为层、行构建器）只许引用本注释，不许另起一套。
///
/// 采用 WHOOP 官方模型（起草期裁定 R-1-1；2026-09-17 控制者独立核对 developer.whoop.com 三处原文）：
/// - Sleep 文档："the sleep activity that **starts** a Cycle"——主睡眠是周期的开头。
/// - Recovery 文档："The Recovery represents how recovered the user is **for** this physiological cycle"——
///   recovery 由周期开头那一夜算出，起床后 SCORED，属于**本**周期。
/// - Sleep 文档："Naps reduce the amount of sleep needed by a member for the **next** Cycle"——小睡落在本周期白天。
///
/// 于是一个周期内的时间顺序固定为：主睡眠 → 醒来（recovery 打分）→ 白天（strain 累积）→ 下次入睡（周期结束）。
///
///           row[t−1] = 周期 N−1                              row[t] = 周期 N
///     ┌──────────────┬──────────────────────────┐┌──────────────┬──────────────────────────┐
///     │ 主睡眠 N−1    │ 白天 N−1                 ││ 主睡眠 N      │ 白天 N                   │
///     │ sleepOnset …  │ strain[t−1]              ││ sleepOnset …  │ strain[t]                │
///     │ … sleepEnd    │ steps / standHours …     ││ … sleepEnd    │ steps / standHours …     │
///     └──────────────┴──────────────────────────┘└──────────────┴──────────────────────────┘
///     ▲ cycleStart[t−1]  ▲ recovery[t−1]          ▲ cycleStart[t]  ▲ recovery[t]            ▲ cycle.end[t]
///       = 入睡时刻          醒来时打分                = 入睡时刻         醒来时打分              = 下次入睡
///                                                                                            = cycleStart[t+1]
///
/// 由图得出四条规则：
/// 1. **`row[t].strain` 是周期 N 自己那个白天的劳损**，它发生在 `row[t]` 的 recovery **之后**；进行中的周期
///    （`cycle.end == nil`）还没有它 —— 恒为 nil，即使 API 把 `score_state` 标成了 SCORED（R-1-13：WHOOP
///    文档没写开放周期的 score 形态；若实机是 SCORED + 半天累积值，那不是这条规则要的「自己那个完整白天」，
///    详见 `init(cycle:mainSleep:recovery:...)` 的 `!cycle.isOpen` 守卫）。
///    `steps` / `walkingSpeed` / `standHours` / `vo2Max` 同理，Apple 白天窗 = `[sleepEnd, min(cycle.end, sleepEnd + 18 h))`（`DayBoundary.daytimeWindow`，只含一个清醒日）。
/// 2. **紧挨在 `row[t]` 那一夜之前的白天是 `row[t−1]` 的白天。** 规格 5.3 的 `Strain_{t−1}`、规格 5.2 TRAINING 的
///    「当夜」都取 `row[t−1].strain`；TRAINING 的「次夜」取 `row[t−2].strain`（R-17-3）。
///    可执行形式是 `precedingDaytimeStrain(rows:at:)`。
/// 3. **`row[t]` 的 recovery 字段与主睡眠字段属于同一夜**（周期 N 开头那一夜）；`recovery.sleep_id` 指向的就是
///    这条主睡眠。两者标识不一致时睡眠字段视为缺失，不混两夜。
/// 4. **日历锚点**（R-1-13，2026-09-18 地基闸修正）：夜间特征（入睡时刻、WEEKEND、工作日 indicator、月经相位、
///    周分组）用 `cycleStart − 12 小时` 所在的当地日，**不是** `cycleStart` 直接的当地日 —— `cycleStart` 是
///    入睡时刻，凌晨入睡时直接取其当地日会把这一夜系统性错记到下一天（周六 00:30 入睡的当地日期是周日，
///    漏打 WEEKEND；周四 00:30 入睡的当地日期是周五，误打）。往回移 12 小时再取当地日，与 R-4-7
///    「`sleepOnsetShift` 以正午为零点」是同一个约定：23:00 与次日 00:30 入睡都归到同一个「夜」。
///    可执行形式是 `nightAnchorDate(calendar:)`，Task 5/13/17 直接调它，不许各自再算。
///    白天特征（steps、standHours、walkingSpeed、vo2Max）用 `sleepEnd` 的当地日历日 ——
///    入睡多在午夜前，用 `cycleStart` 会把白天记到前一天。
///
/// 清晨 08:00 结算时，「进行中周期」就是今天这个周期：它的 recovery 是今早这份、主睡眠是昨夜那觉、strain 今天才开始
/// 累积（R-1-1；Task 0 已把阶段 1 的 `CycleSelection` / `DayBoundary` 改到这个模型）。
/// 若实机验证第 0 项结果与 WHOOP 文档相反（极不可能），只改三处：本注释与图、`precedingDaytimeStrain` 的偏移
///（t−1 → t）、Task 0 的三个函数。字段与签名不动。
public struct FeatureRow: Sendable, Equatable, Codable {
    public let cycleID: CycleID
    /// 周期开始时刻 = `cycle.start`，WHOOP 以主睡眠**入睡**时刻划界（见上图）。只用于日历特征（星期、月份），
    /// 不做算术；白天特征的日历日取 `sleepEnd`（规则 4）。
    public let cycleStart: Date
    /// `cycle.timezone_offset`，秒。引擎内所有日历运算用 `Calendar.deterministic(offset:)` 带上它。
    public let timezoneOffset: TimeInterval
    /// 由 Ingestion 层的 ContextLabeler 打的标签；急性层会在运行时追加 EXOGENOUS / TRANSIENT_IMMUNE（`adding(labels:)`）。
    public let labels: Set<ContextLabel>

    // recovery（清晨，周期开头那一夜醒来时打分）
    /// ln(rMSSD)，单位 ln(ms)。`hrv_rmssd_milli` 取自然对数；非正数视为缺失。
    public let lnRMSSD: Double?
    /// 睡眠期静息心率，bpm。
    public let sleepRHR: Double?
    /// 百分比。
    public let spo2: Double?
    /// 皮温绝对值，°C。
    public let skinTemp: Double?
    /// `recovery.score.user_calibrating`。未打分时 false。
    public let isCalibrating: Bool
    /// `recovery.score_state == SCORED`。规格 5.7：只有 SCORED 才入模。
    public let isScored: Bool

    // 主睡眠（周期开头那一夜；与上面的 recovery 同一夜）
    /// 秒。作为 DLM 特征时换成分钟（R-4-7，Task 6）。
    public let totalSleepTime: TimeInterval?
    public let remTime: TimeInterval?
    public let slowWaveTime: TimeInterval?
    /// rpm。
    public let respiratoryRate: Double?
    /// 主睡眠 start（= 本周期的 `cycleStart`）。
    public let sleepOnset: Date?
    /// 主睡眠 end（= 醒来时刻，白天从这里开始）。
    public let sleepEnd: Date?

    // 周期
    /// 该周期**自己那个白天**（本行 recovery 之后）的 strain。注意：作为协变量时用的是 `row[t−1].strain`
    /// （规则 2）。周期未打分时 nil。
    public let strain: Double?

    // Apple 日聚合（白天窗：`sleepEnd` 到 `cycle.end`）
    public let steps: Double?
    /// m/s，当日均值。
    public let walkingSpeed: Double?
    /// 仅当日有新估计时非 nil。
    public let vo2Max: Double?
    /// 小时（R-16-2）。
    public let standHours: Double?

    // 日历（阶段 4 Task 3，ModelEngine 2.4.0）
    /// 夜锚点日 D（`nightAnchorDate`，规则 4）是否工作日——规格 5.1 行为特征工作日二值项的来源
    ///（`CovariateBuilder.workdayIndicator`：true → 1，false → 0）。Ingestion 的 `FeatureRowBuilder` 按居住地假日表
    ///（`HolidayCalendar.dayKind`：调休上班日算工作日、法定假日算休息日）填；**nil = 旧规则**（D 为周一至周五），
    /// 与 2.3.0 逐位相同——测试直接构造的行、2.3.0 及以前编码的行都是 nil。与规格 5.2 的 WEEKEND 同源（那一个看 D + 1）。
    public let isWorkday: Bool?

    // 设备（阶段 4 Task 4，ModelEngine 2.5.0）
    /// 本行是用户登记的 WHOOP 硬件更换后的第一行（规格 5.7）。Ingestion 的 `FeatureRowBuilder` 按设置里的更换日期标记：
    /// 每个日期标记 `cycleStart ≥ 该日期` 的第一行；那一行若是库里第一行（日期不晚于第一行的开始）则不标：库里没有旧设备的夜，
    /// 没有要适应的阶跃。
    /// 引擎第 0 步据此把 WHOOP 五个生理特征的水平过程噪声 ×10 持续 14 天、重置急性检测器与 SWC 带；滞后基线与 SWC 带的回看窗
    /// 以最近一个标记行为下界（`HardwareChangeFloor`）。
    /// 缺省 false：测试直接构造的行、2.4.0 及以前编码的行（没有这个键）都是 false，
    /// 与 2.4.0 逐位相同。
    public let hardwareChanged: Bool

    // Apple 旧表（阶段 7 车道 I T38 第二部分，ModelEngine 2.16.0）
    /// 只有 SDNN 的表那一夜的 ln(SDNN)（`RecoveryRecord.hrvSDNN`，只在打分夜）：**只进坡度**——SWC 带在 `lnRMSSD` 为 nil 时读它
    ///（`swcHRV`），并把带的半宽下限提到 `EngineParameters.SWC.sdnnMinimumHalfWidth`；不进主滤波、长期层与急性层。
    /// WHOOP 与写 RMSSD 的表恒 nil（编码缺键，行摘要也不写它），与 2.15.0 逐位相同。
    public let lnSDNN: Double?

    // 白天零步心率（阶段 7 Task 13，裁定 R-P7-38）
    /// 这一夜**之前**那个白天（上一周期的白天窗）的零步心率，bpm（`AppleDailyRecord.zeroStepHeartRate`，只在白天窗是单个清醒日时取）；
    /// 上一行是占位行或没有 Apple 日聚合时 nil（规格 4.4 不插值）。与 `precedingDaytimeStrain` 同一配对（夜 t 前的白天 = 周期 t − 1 的白天）。
    /// 只作辅助通道 `AuxiliaryChannel.daytimeRestingHeartRate`（辅助基线、门的变体）；WHOOP 单持或手表不记白天心率时恒 nil，编码缺键。
    public let precedingDaytimeZeroStepHR: Double?

    // 心肺适能长期通道（阶段 7 Task 18，审计第 12 项，ModelEngine 2.18.0）
    /// 这一周期白天窗的 Apple 步行平均心率，bpm（`AppleDailyRecord.walkingHeartRateAverage`，与 `vo2Max` 同一配对）；高温日
    ///（`AppleDailyRecord.maxWorkoutTemperatureCelsius` ≥ 30 °C）由 `FeatureRowBuilder` 置 nil（剔除）。**只进长期层**，低为好。
    /// 没有 Apple 日聚合或手表不记时 nil，编码缺键、行摘要不写。
    public let walkingHeartRate: Double?
    /// 这一周期白天窗的一分钟心率恢复，bpm（`AppleDailyRecord.heartRateRecovery`，稀疏：只在有锻炼的日子）。**只进长期层**，高为好。
    public let heartRateRecovery: Double?

    /// 公开 memberwise 初始化器，参数顺序 = 字段声明顺序。测试与 Ingestion 层的构建器都靠它。
    /// `isWorkday` 缺省 nil（旧规则）、`hardwareChanged` 缺省 false，阶段 4 之前的调用点不必改。
    public init(
        cycleID: CycleID,
        cycleStart: Date,
        timezoneOffset: TimeInterval,
        labels: Set<ContextLabel>,
        lnRMSSD: Double?,
        sleepRHR: Double?,
        spo2: Double?,
        skinTemp: Double?,
        isCalibrating: Bool,
        isScored: Bool,
        totalSleepTime: TimeInterval?,
        remTime: TimeInterval?,
        slowWaveTime: TimeInterval?,
        respiratoryRate: Double?,
        sleepOnset: Date?,
        sleepEnd: Date?,
        strain: Double?,
        steps: Double?,
        walkingSpeed: Double?,
        vo2Max: Double?,
        standHours: Double?,
        isWorkday: Bool? = nil,
        hardwareChanged: Bool = false,
        lnSDNN: Double? = nil,
        precedingDaytimeZeroStepHR: Double? = nil,
        walkingHeartRate: Double? = nil,
        heartRateRecovery: Double? = nil
    ) {
        self.cycleID = cycleID
        self.cycleStart = cycleStart
        self.timezoneOffset = timezoneOffset
        self.labels = labels
        self.lnRMSSD = lnRMSSD
        self.sleepRHR = sleepRHR
        self.spo2 = spo2
        self.skinTemp = skinTemp
        self.isCalibrating = isCalibrating
        self.isScored = isScored
        self.totalSleepTime = totalSleepTime
        self.remTime = remTime
        self.slowWaveTime = slowWaveTime
        self.respiratoryRate = respiratoryRate
        self.sleepOnset = sleepOnset
        self.sleepEnd = sleepEnd
        self.strain = strain
        self.steps = steps
        self.walkingSpeed = walkingSpeed
        self.vo2Max = vo2Max
        self.standHours = standHours
        self.isWorkday = isWorkday
        self.hardwareChanged = hardwareChanged
        self.lnSDNN = lnSDNN
        self.precedingDaytimeZeroStepHR = precedingDaytimeZeroStepHR
        self.walkingHeartRate = walkingHeartRate
        self.heartRateRecovery = heartRateRecovery
    }

    /// 从一个周期自己的三条 WHOOP 记录落位。只做字段落位与量纲换算，不做任何跨周期推断 ——
    /// 主睡眠与 recovery 的配对（`DayBoundary.mainSleep(for:recovery:in:)`，Task 0）由 Ingestion 层的
    /// `FeatureRowBuilder`（Task 17）负责。
    ///
    /// 规则（规格 5.7：`score_state == SCORED` 才入模）：
    /// - 周期未打分 → `strain` 为 nil。
    /// - 周期进行中（`cycle.end == nil`）→ `strain` 恒为 nil，即使 `score_state` 已是 SCORED（R-1-13：
    ///   WHOOP 文档没写开放周期的 score 形态；若实机是 SCORED + 半天累积值，那不是规则 1 要的
    ///   「这一周期自己那个完整白天」，不能当半天值入模）。
    /// - recovery 未打分或缺失 → 四个清晨字段全 nil，`isScored == false`，`isCalibrating == false`。
    /// - `hrv_rmssd_milli` 非正数 → `lnRMSSD` 为 nil（不产生 −∞）。
    /// - 主睡眠是小睡、或与 recovery 的 `sleepID` 不一致（无论 recovery 是否打分）→ 六个睡眠字段全 nil（规则 3）。
    ///   不一致的 degraded 事件由 `EngineService` 记（R-17-4），这里不记日志。
    /// - 主睡眠未打分 → 时长与呼吸率为 nil，但 `sleepOnset` / `sleepEnd` 保留（时间戳不依赖打分）。
    /// - Apple 四个字段原样透传（Task 16 的 `AppleDailyRecord` 由 Ingestion 层拆开传入）；阶段 7 Task 18 的两个心肺字段同样透传（高温日的剔除在构建器里）。
    /// - `isWorkday` 原样存（阶段 4 Task 3；缺省 nil = 旧规则）。
    /// - `hardwareChanged` 恒为 false：更换标记跨周期（「日期之后的第一行」），由 `FeatureRowBuilder` 建完行后用
    ///   `withHardwareChanged(_:)` 打（阶段 4 Task 4）。
    public init(
        cycle: CycleRecord,
        mainSleep: SleepRecord?,
        recovery: RecoveryRecord?,
        steps: Double? = nil,
        walkingSpeed: Double? = nil,
        vo2Max: Double? = nil,
        standHours: Double? = nil,
        labels: Set<ContextLabel>,
        isWorkday: Bool? = nil,
        walkingHeartRate: Double? = nil,
        heartRateRecovery: Double? = nil
    ) {
        cycleID = cycle.cycleID
        cycleStart = cycle.start
        timezoneOffset = cycle.timezoneOffset
        self.labels = labels

        let scoredRecovery = recovery.flatMap { $0.scoreState.hasScore ? $0 : nil }
        isScored = scoredRecovery != nil
        isCalibrating = scoredRecovery?.userCalibrating ?? false
        lnRMSSD = scoredRecovery?.hrvRMSSD.flatMap { $0 > 0 ? log($0) : nil }
        lnSDNN = scoredRecovery?.hrvSDNN.flatMap { $0 > 0 ? log($0) : nil }
        // 夜前白天零步心率由 `FeatureRowBuilder` 按上一行配（阶段 7 Task 13）；单个周期落位时没有。
        precedingDaytimeZeroStepHR = nil
        sleepRHR = scoredRecovery?.restingHeartRate
        spo2 = scoredRecovery?.spo2Percentage
        skinTemp = scoredRecovery?.skinTempCelsius

        // 规则 3：小睡不是主睡眠；recovery 指向别的睡眠时不混两夜。
        let night: SleepRecord? = mainSleep.flatMap { sleep in
            if sleep.isNap { return nil }
            if let recovery, recovery.sleepID != sleep.sleepID { return nil }
            return sleep
        }
        sleepOnset = night?.start
        sleepEnd = night?.end
        let scoredNight = night.flatMap { $0.scoreState.hasScore ? $0 : nil }
        totalSleepTime = scoredNight?.totalSleepTime
        remTime = scoredNight?.remTime
        slowWaveTime = scoredNight?.slowWaveTime
        respiratoryRate = scoredNight?.respiratoryRate

        // R-1-13:开放周期(cycle.end == nil)恒不产出 strain,即使 score_state 已是 SCORED——
        // WHOOP 文档没写开放周期的 score 形态,若实机是 SCORED + 半天累积值,那不是规则 1 要的
        // "这一周期自己那个完整白天",不能把半天值当作协变量或 P90 窗的样本(Task 17)。
        strain = (cycle.scoreState.hasScore && !cycle.isOpen) ? cycle.strain : nil

        self.steps = steps
        self.walkingSpeed = walkingSpeed
        self.vo2Max = vo2Max
        self.standHours = standHours
        self.isWorkday = isWorkday
        hardwareChanged = false
        self.walkingHeartRate = walkingHeartRate
        self.heartRateRecovery = heartRateRecovery
    }

    /// 缺失周期的占位行：没有任何观测、不算已打分、没有标签。调用方用它保证行下标连续。
    /// `isWorkday` 与真实行同一口径（夜锚点日是否工作日），缺省 nil = 旧规则。
    public static func missing(
        cycleID: CycleID, cycleStart: Date, timezoneOffset: TimeInterval, isWorkday: Bool? = nil
    ) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: [],
            lnRMSSD: nil, sleepRHR: nil, spo2: nil, skinTemp: nil, isCalibrating: false, isScored: false,
            totalSleepTime: nil, remTime: nil, slowWaveTime: nil, respiratoryRate: nil,
            sleepOnset: nil, sleepEnd: nil, strain: nil,
            steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil, isWorkday: isWorkday
        )
    }

    /// 规则 2 的可执行形式：`row[t]` 那一夜之前紧挨着的白天劳损 = `rows[t−1].strain`。
    /// `t` 不是有效下标、`t == 0`（没有上一周期）或上一周期未打分时为 nil。
    public static func precedingDaytimeStrain(rows: [FeatureRow], at t: Int) -> Double? {
        guard t >= 1, t < rows.count else { return nil }
        return rows[t - 1].strain
    }

    /// 规则 4 的可执行形式（R-1-13）：夜间特征的日历锚点 = `cycleStart` 往回移 12 小时后，`calendar`
    /// 认定的当地日历日（当天零点）。`cycleStart` 是入睡时刻，直接取其当地日会把凌晨入睡的夜系统性
    /// 错记到下一天；往回移半天再取整日，与 R-4-7「`sleepOnsetShift` 以正午为零点」同一个约定——
    /// 23:00 与次日 00:30 入睡都落在同一个锚点日。
    /// Task 5（z 化窗口分组）、Task 13（行为层非重叠日历周）、Task 17（WEEKEND / 月经相位）都调用它，
    /// 不许各自再算。`calendar` 由调用方传入（应为 `Calendar.deterministic(offset: timezoneOffset)`），
    /// 这里不重复构造，避免每行都新建一次 `Calendar`。
    public func nightAnchorDate(calendar: Calendar) -> Date {
        calendar.startOfDay(for: nightAnchorInstant)
    }

    /// 规则 4 取当地日之前的那个时刻：`cycleStart − 12 小时`；`nightAnchorDate` 就是它所在当地日的零点。
    /// 行为层周分组的区间缓存用它判「与上一行是否同周」（周界在当地零点，与取零点后的判定等价），不必每行调 `startOfDay`。
    var nightAnchorInstant: Date {
        cycleStart.addingTimeInterval(-12 * 3600)
    }

    /// 返回并入了给定标签的副本，其余字段逐一相同（R-1-7）。Task 14 用它把急性层追加的
    /// EXOGENOUS / TRANSIENT_IMMUNE 并入行，再交给 `FeatureFilter`。并集语义：已有的标签不会被去掉。
    public func adding(labels newLabels: Set<ContextLabel>) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset,
            labels: labels.union(newLabels),
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: lnSDNN,
            precedingDaytimeZeroStepHR: precedingDaytimeZeroStepHR, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }

    /// 返回 `isWorkday` 换成给定值的副本，其余字段逐一相同（阶段 4 Task 3）。`FeatureRowBuilder` 先按周期落位、
    /// 再用行自己的 `nightAnchorDate` 查假日表后调它——锚点日只在 `nightAnchorDate` 一处算（R-1-13）。
    public func withWorkday(_ isWorkday: Bool?) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: lnSDNN,
            precedingDaytimeZeroStepHR: precedingDaytimeZeroStepHR, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }

    /// 返回 `hardwareChanged` 换成给定值的副本，其余字段逐一相同（阶段 4 Task 4）。`FeatureRowBuilder` 建完整段行后，
    /// 按设置里的更换日期给「日期之后的第一行」调它。
    public func withHardwareChanged(_ hardwareChanged: Bool) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: lnSDNN,
            precedingDaytimeZeroStepHR: precedingDaytimeZeroStepHR, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }

    /// 规格 5.7：`user_calibrating` 的夜只入滤波（×4 噪声），**不进任何检测器**——基线窗成员、CUSUM 喂入、
    /// R1–R4 的当夜观测、SWC 带的窗与 7 日均值、校准残差集合都只看这个值（阶段 3 Task 2，承接清单第 3 条）。
    /// 之前 `isCalibrating` 只用于噪声倍数，校准期 WHOOP 尚未收敛的 RHR/HRV 会进基线窗压低 MAD、进 CUSUM 累积假残差。
    /// 冷启动门控的打分夜计数仍看 `isScored`（校准夜是真实打分夜，只是检测器不信它）。
    public var isDetectorEligible: Bool {
        isScored && !isCalibrating
    }

    /// 坡度（SWC 带）读的 HRV：ln rMSSD，没有时退到只有 SDNN 的表的 ln SDNN（阶段 7 车道 I T38 第二部分）。
    public var swcHRV: Double? { lnRMSSD ?? lnSDNN }

    /// 这一夜坡度读的是 ln SDNN（没有 ln rMSSD、有 ln SDNN）。
    public var swcHRVIsSDNN: Bool { lnRMSSD == nil && lnSDNN != nil }

    /// 换掉 strain 的副本（车道 I T33b，裁定 R-P7-I24）：只戴 Apple Watch 时 `FeatureRowBuilder` 把白天负荷（活动能量）填进 Apple 夜间来源
    /// 那一行的 strain 槽——TRAINING 标签、动作 D 的 P90 与（L1 时）回归块都按人的相对量读它，单位无关。
    public func withStrain(_ value: Double?) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: value, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: lnSDNN,
            precedingDaytimeZeroStepHR: precedingDaytimeZeroStepHR, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }

    /// 换掉夜前白天零步心率的副本（`FeatureRowBuilder` 按上一行的白天窗填；阶段 7 Task 13）。
    public func withPrecedingDaytimeZeroStepHR(_ value: Double?) -> FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: lnSDNN,
            precedingDaytimeZeroStepHR: value, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }

    /// 检测器看到的行：`isDetectorEligible` 时是自身；否则四个清晨字段（lnRMSSD、sleepRHR、spo2、skinTemp）置 nil 的
    /// 副本，急性状态机据此看到「缺观测」（规格 5.7）。睡眠结构字段保留：它们来自睡眠记录，与 recovery 校准无关。
    /// `EngineRunner` 第 4 步对当夜与前一夜都用它，`SWCBand` / `RobustBaseline` 直接看 `isDetectorEligible`。
    public var detectorRow: FeatureRow {
        guard !isDetectorEligible else { return self }
        return FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: nil, sleepRHR: nil, spo2: nil, skinTemp: nil,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged, lnSDNN: nil,
            precedingDaytimeZeroStepHR: precedingDaytimeZeroStepHR, walkingHeartRate: walkingHeartRate,
            heartRateRecovery: heartRateRecovery
        )
    }

    /// 规格 5.6：慢波睡眠 <30 分钟的夜 HRV 观测噪声方差 ×4；规格 5.7：user_calibrating 再 ×4；可叠加为 ×16。
    /// 慢波时长未知（睡眠字段缺失）按不足处理——宁可降权不可过信。
    public var hrvNoiseMultiplier: Double {
        hrvNoiseMultiplier(nightSource: .whoop)
    }

    /// 同上，按夜间设备（阶段 7 车道 I T33a）：慢波规则只对 WHOOP——规格 5.6 的依据是 WHOOP 在慢波期测 HRV，Apple 的 RMSSD 与深睡分期
    /// 没有这层关系；校准夜 ×4 两种设备都有。
    public func hrvNoiseMultiplier(nightSource: NightSource) -> Double {
        var multiplier = 1.0
        if nightSource == .whoop, (slowWaveTime ?? 0) < EngineParameters.minimumSlowWaveForReliableHRV {
            multiplier *= EngineParameters.shortSlowWaveHRVNoiseVarianceMultiplier
        }
        if isCalibrating {
            multiplier *= EngineParameters.calibratingNoiseVarianceMultiplier
        }
        return multiplier
    }

    /// 规格 5.7：user_calibrating 时 RHR 观测噪声方差 ×4。
    public var rhrNoiseMultiplier: Double {
        isCalibrating ? EngineParameters.calibratingNoiseVarianceMultiplier : 1.0
    }
}

// MARK: - Codable（阶段 4 Task 4：`hardwareChanged` 缺键解出 false）

extension FeatureRow {
    /// The synthesized keys, written out: with both methods hand-written the compiler no longer derives them.
    private enum CodingKeys: String, CodingKey {
        case cycleID, cycleStart, timezoneOffset, labels, lnRMSSD, sleepRHR, spo2, skinTemp, isCalibrating, isScored
        case totalSleepTime, remTime, slowWaveTime, respiratoryRate, sleepOnset, sleepEnd, strain, steps, walkingSpeed, vo2Max
        case standHours, isWorkday, hardwareChanged, lnSDNN, precedingDaytimeZeroStepHR, walkingHeartRate, heartRateRecovery
    }

    /// 解码手写只为一件事：2.4.0 及以前编码的行没有
    /// `hardwareChanged` 键，解出 false（计划全局约束「新字段一律可选或带 decodeIfPresent 缺省；旧 JSON 必须能解」）。
    /// 可选字段的 `decodeIfPresent` 与合成解码同一语义（缺键与 null 都是 nil）。
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            cycleID: try container.decode(CycleID.self, forKey: .cycleID),
            cycleStart: try container.decode(Date.self, forKey: .cycleStart),
            timezoneOffset: try container.decode(TimeInterval.self, forKey: .timezoneOffset),
            labels: try container.decode(Set<ContextLabel>.self, forKey: .labels),
            lnRMSSD: try container.decodeIfPresent(Double.self, forKey: .lnRMSSD),
            sleepRHR: try container.decodeIfPresent(Double.self, forKey: .sleepRHR),
            spo2: try container.decodeIfPresent(Double.self, forKey: .spo2),
            skinTemp: try container.decodeIfPresent(Double.self, forKey: .skinTemp),
            isCalibrating: try container.decode(Bool.self, forKey: .isCalibrating),
            isScored: try container.decode(Bool.self, forKey: .isScored),
            totalSleepTime: try container.decodeIfPresent(TimeInterval.self, forKey: .totalSleepTime),
            remTime: try container.decodeIfPresent(TimeInterval.self, forKey: .remTime),
            slowWaveTime: try container.decodeIfPresent(TimeInterval.self, forKey: .slowWaveTime),
            respiratoryRate: try container.decodeIfPresent(Double.self, forKey: .respiratoryRate),
            sleepOnset: try container.decodeIfPresent(Date.self, forKey: .sleepOnset),
            sleepEnd: try container.decodeIfPresent(Date.self, forKey: .sleepEnd),
            strain: try container.decodeIfPresent(Double.self, forKey: .strain),
            steps: try container.decodeIfPresent(Double.self, forKey: .steps),
            walkingSpeed: try container.decodeIfPresent(Double.self, forKey: .walkingSpeed),
            vo2Max: try container.decodeIfPresent(Double.self, forKey: .vo2Max),
            standHours: try container.decodeIfPresent(Double.self, forKey: .standHours),
            isWorkday: try container.decodeIfPresent(Bool.self, forKey: .isWorkday),
            hardwareChanged: try container.decodeIfPresent(Bool.self, forKey: .hardwareChanged) ?? false,
            lnSDNN: try container.decodeIfPresent(Double.self, forKey: .lnSDNN),
            precedingDaytimeZeroStepHR: try container.decodeIfPresent(Double.self, forKey: .precedingDaytimeZeroStepHR),
            walkingHeartRate: try container.decodeIfPresent(Double.self, forKey: .walkingHeartRate),
            heartRateRecovery: try container.decodeIfPresent(Double.self, forKey: .heartRateRecovery)
        )
    }

    /// The synthesized encoding written out (every field, `hardwareChanged` always, nil optionals omitted), with `labels` sorted by
    /// raw value (29 October 2026): a `Set` iterates in an order that follows the per-process hash seed, so the same row had
    /// different bytes in two launches whenever it had two or more labels. Same JSON shape; decoding accepts any order.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(cycleID, forKey: .cycleID)
        try container.encode(cycleStart, forKey: .cycleStart)
        try container.encode(timezoneOffset, forKey: .timezoneOffset)
        try container.encode(labels.sorted { $0.rawValue < $1.rawValue }, forKey: .labels)
        try container.encodeIfPresent(lnRMSSD, forKey: .lnRMSSD)
        try container.encodeIfPresent(sleepRHR, forKey: .sleepRHR)
        try container.encodeIfPresent(spo2, forKey: .spo2)
        try container.encodeIfPresent(skinTemp, forKey: .skinTemp)
        try container.encode(isCalibrating, forKey: .isCalibrating)
        try container.encode(isScored, forKey: .isScored)
        try container.encodeIfPresent(totalSleepTime, forKey: .totalSleepTime)
        try container.encodeIfPresent(remTime, forKey: .remTime)
        try container.encodeIfPresent(slowWaveTime, forKey: .slowWaveTime)
        try container.encodeIfPresent(respiratoryRate, forKey: .respiratoryRate)
        try container.encodeIfPresent(sleepOnset, forKey: .sleepOnset)
        try container.encodeIfPresent(sleepEnd, forKey: .sleepEnd)
        try container.encodeIfPresent(strain, forKey: .strain)
        try container.encodeIfPresent(steps, forKey: .steps)
        try container.encodeIfPresent(walkingSpeed, forKey: .walkingSpeed)
        try container.encodeIfPresent(vo2Max, forKey: .vo2Max)
        try container.encodeIfPresent(standHours, forKey: .standHours)
        try container.encodeIfPresent(isWorkday, forKey: .isWorkday)
        try container.encode(hardwareChanged, forKey: .hardwareChanged)
        try container.encodeIfPresent(lnSDNN, forKey: .lnSDNN)
        try container.encodeIfPresent(precedingDaytimeZeroStepHR, forKey: .precedingDaytimeZeroStepHR)
        try container.encodeIfPresent(walkingHeartRate, forKey: .walkingHeartRate)
        try container.encodeIfPresent(heartRateRecovery, forKey: .heartRateRecovery)
    }
}
