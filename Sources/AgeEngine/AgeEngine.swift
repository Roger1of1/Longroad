import Foundation

/// 年龄引擎的命名空间与版本（规格第 6 节：基准年龄与微生命）。
///
/// 计划「命名与版本」表：`AgeEngine.version = "3.0.0"` 起步；改变数值结果的改动升 minor。
/// - 3.1.0：步数当量（`MicrolifeConverter.stepsYears`）改走 VitalsCore `PiecewiseLinear` 的 fraction 形式，
///   段内值末位变化（绝对差 ≤ 4.4 × 10⁻¹⁶），`DailyMicrolives.value` 随之在末位变化；节点与两端逐位不变。
///   同一版：`IntegerLag.update` 对同一或更早的 `weekIndex` 不再推进（版本升级让 `_ageWeekly` 过期后的同周重算
///   原先会把本周候选当成上一周的，一周内就绕过连续两周的滞后）；正常周更节拍下显示逐周不变。
/// - 3.2.0：区间系统项的 r 由「五个 r 同时取 low / high 的四角 + 与中心取凸包」改为 r 盒子极值（各 r_i 按贡献符号逐项取端）：
///   贡献正负混合时区间变宽（例：40 岁男 VO2 55、RHR 66、SRI 70 已校准，系统项 [−0.707, −0.568] → [−0.957, −0.355]），
///   各项同号时逐位不变。
///   同一版：`IntegerLag` 的「连续两次同侧」按规格 6.4 字面——上周与本周的候选都出了带、在显示整数同一侧即改成本周候选，
///   不再要求两次是同一个整数（显示 3 时候选先 4 后 5，原先要等到 MDC95 才改）。
///   同一版：「校准中」锁存——已经显示过年龄的用户（`DisplayLagState.displayedDelta != nil`）不再因窗内计数跌破门槛回到
///   校准中（`WeeklyAgeUpdater`）；VO2 max 门改为「近 8 周窗内 ≥1 条且累计 ≥3 条」（`CalibrationGate`）。
///   同一版（Ingestion 侧，随本版号让 `_ageWeekly` 过期重算）：`AgeInputsBuilder` 的 SRI 后验 SD 与平滑均值同窗
///  （最近 4 个周值），不再用最多 5 个周值、除以 √5。
/// - 3.3.0（实地核对 1，2026-09-24；Ingestion 侧，随本版号让 `_ageWeekly` 过期重算）：`AgeInputsBuilder` 只把**观测过**的 DLM 水平交给年龄。
///   实地数据上步速从没观测过（来源分类错了，见 `HealthKitSource.SourceAllowlist`），DLM 照样逐日输出它的水平——那只是冷启动先验，
///   却以「未标灰、贡献 0 年」进了年龄。现在：一次观测都没有 → 不出现（标灰，不进中心与区间）；有过但不够（步速近 8 周不足 4 周有样本，
///   规格 6.3「样本 ≥4 周」；睡眠 RHR 近 28 行无观测）→ `isStale`（标灰、years = 0、不进区间）。观测充足的用户逐位不变。
/// - 3.4.0（阶段 7 Task 6，裁定 R-P7-7、R-P7-8，审计第 1 项、缺陷 1）：SRI 漏戴按缺失——`SleepRegularityIndex.weekly` 改以睡眠日（当地正午到次日正午）
///   为栅格，某睡眠日有非小睡记录（按它自己的时区，夜锚点日）才算覆盖，只比较两日都覆盖的相邻对，可比对 < 4 → nil（原「有效日 ≥ 5」）；
///   规律者漏 1 晚不再 100 → 81。SRI 剂量由「每 +10 分 HR 0.87、参照 80」的线性改为 Windred 2024 五分位节点的分段对数线性、
///   Q1 中位以下与 Q5 中位以上平坦、参照队列中位 81.0（`SleepRegularityDose`）；区间多一维处理方式平移（节点 ±5 分）、HR CI 用
///   Table 2 的 CI 曲线、后验项按有限差分。其余四项的中心与区间式子逐位不变：没有 SRI、或 SRI 恰在各自参照（3.3.0 的 80、3.4.0 的 81）
///   时中心 Δ 与 3.3.0 逐位相同。周更年龄与区间会变，`AgeService` 按版本让 `_ageWeekly` 过期重算（显示整数受整数滞后保护）。
/// - 3.5.0（阶段 7 Task 7，裁定 R-P7-33、R-P7-34，缺陷 16）：微生命步数项读「活动步数」（`ActivityEquivalents`：骑行、游泳、划船、椭圆机、
///   滑雪、手摇车与轮椅锻炼按 MET 折 100 / 130 步每分钟，扣去锻炼窗内已计的步；轮椅使用者以推动次数 + 当量代替步数、标低置信），与动作触发 2
///   同一口径；没有可折锻炼的日子与 3.4.0 逐位相同。Ingestion 侧随本版号让 `_ageWeekly` 过期重算：VO2 max 高温锻炼（气温 ≥ 30 °C）结束前后
///   2 小时内的样本剔除（留痕，不改样本值），单样本 SD 按人估（近 180 天相邻样本差的 1.4826 × MAD / √2，≥ 8 个样本才用，夹 [1.2, 3.0]，
///   否则 1.2——只影响区间）。呈现类别 `BodyAgePresentation.classify`（|显示 Δ| ≤ 4 持平）不进换算。
/// - 3.6.0（阶段 7 Task 16，裁定 R-P7-26、R-P7-H1…）：状态项的四档读引擎的持续带（`DailyEngineOutput.sustainedBand`，坡度档滞回：7 日均值越过
///   带沿外 m 个半宽、连续 n 个可评估日才换档；ModelEngine 2.13.0），nil（旧输出）退回逐日的 `band`（`StatusItem.tier(output:isScored:)`）；
///   急性黄 / 确认红照旧直接 Recover、不经滞回。逐日档另有 `StatusItem.rawTier` 供审计。年数、年龄中心与区间一个数不变；
///   持续带与逐日带相同的输入上（(m, n) = (0, 1)，或没有换档候选的日子）四档与 3.5.0 逐位相同。`StatusTierStability` 是 Z 表与
///   lr-inspect 共用的翻档 / 段长计数，不进换算。
/// - 3.7.0 (Roger, 2 November 2026; wellness wording audit F6 and the hypertension read, EU launch research): body age no longer
///   uses blood pressure. Systolic blood pressure from a cuff (HR 1.4 per +20 mmHg after Lewington 2002, w 0.5) is no longer a
///   metric (`AgeMetric.retiredRawValues`), and an Apple Watch hypertension notification no longer adds 2 years to the range's
///   upper end (`AgeInputs.hasRecentHypertensionEvent` and `AgeInterval.hypertensionUpperExtension` are gone). The centre, the
///   range and the display change only for a person who had at least 3 cuff readings in 30 days or a notification in 90 days,
///   or one the next change reaches; for everyone else they are bit for bit 3.6.0's, and an estimate has four contributions
///   instead of five (the fifth was always greyed for them). Stored estimates, lag states and events from 3.6.0 and earlier still
///   decode, without the blood pressure entries.
///   Same version (open decision 11, Roger, 1 November 2026): the weekly SRI compares only minutes observed on both days. After a
///   night that was not recorded, the minutes into which the next night's sleep runs past noon are left out of that pair on both
///   days (`SleepRegularityIndex`), so a regular night-shift sleeper (06:00–14:00) with a missed night scores 100, not 96.7
///   (95.8 with two). A week without a sleep running past noon after a missed night is bit for bit 3.6.0's;
///   `SleepRegularityIndex.legacySleepDayWeekly` keeps the old rule for the replay lab's preregistered variant.
///   The version change expires `_ageWeekly`, so the current week is recomputed at the next settlement, and `IntegerLag` leaves
///   the displayed number as it is until the next week (the existing version-bump path).
/// - 3.7.1 (25 December 2026, D-UI-25, the plan of 24 December 2026, 4.3): when there is a body age. No arithmetic changes.
///   Without a counted cardio fitness, without a counted sleeping heart rate or with fewer than 7 scored nights there is no number, for
///   a person who has been shown one before too (`BaselineAgeEstimate.missing`, a new optional field of the stored estimate). Until
///   3.7.0 a person whose last fitness reading was too old kept a number, which without fitness is their own age give or take a year.
///   Same version: `CalibrationGate` no longer waives cardio fitness after 8 weeks without a sample, and asks for walking speed only
///   from age 50.
///   Same version, on the Ingestion side: while there is no number, every settlement works the estimate out again instead of the next
///   week's first (`AgeService`), so the first number comes on the day there is enough for it; and the sleeping heart rate of the
///   first weeks is the plain mean of at least 7 nights, because the trend level has no night of its own before the 15th
///   (`AgeInputsBuilder.sleepRHRObservation`). A person with a settled trend and a recent fitness reading: bit for bit 3.7.0's.
/// - 3.8.0 (25 December 2026, D-UI-25, the plan of 24 December 2026, section 4; preregistered in
///   docs/plans/2026-12-25-age-engine-3-8-preregistration.md): the body-age formula itself. Four changes, all or none:
///   the second factor beside r is c = 0.8, 0.9, 0.8 (how well a watch reading stands for the true value) instead of the discount
///   w = 0.6, 0.6, 0.5; the sum is no longer multiplied by s(age), which only microlives read now, bit for bit as before; cardio fitness
///   is compared with the FRIEND treadmill medians (Kaminsky 2015) instead of the HUNT means; and a fitness reading counts for 90 days
///   instead of 28 (`AgeInputsBuilder`, on the Ingestion side: the mean of the last 60 days, else the latest of the last 90). The centre
///   and the range change for everybody; r, b, every hazard ratio, the sleep-regularity curve, the heart-rate references, walking speed's
///   weight by age, the caps on the inputs and the cap of ±10 do not. 3.7.1's arithmetic stays as `BaselineAgeCalculator.Legacy`, for
///   comparison.
///   Same version: the number shown never makes a body age under 18 (`BodyAgeFloor`); and the first settlement that finds a lag state
///   stored by an older formula shows the new number at once, one time (`IntegerLag.commitAtOnce`). Stored weeks are not rewritten; the
///   weekly chart joins only weeks of one formula (`usesCurrentFormula`).
/// 依赖边界：只 import Foundation、VitalsCore、ModelEngine（`UserProfile`、`Sex`）；不读时钟、日历、随机数。
/// Task 3：`AgeParameters` 常量表、`BaselineAgeCalculator` 中心值、`RetentionConsistencyCheck`；Task 4 区间与周更；Task 5 微生命。
public enum AgeEngine {
    public static let version = "3.8.0"

    /// The first version with the body-age formula in force. It moves only when the formula changes again, not with `version`: numbers from
    /// this version on can stand side by side in one chart, and a lag state from before it holds another formula's number.
    static let currentFormulaSince = "3.8.0"

    /// Whether a stored body age was worked out with the formula in force. `version` is the engine version stored beside it; the empty
    /// string (rows from before the version was stored) is an older formula's.
    public static func usesCurrentFormula(_ version: String) -> Bool {
        version.compare(currentFormulaSince, options: .numeric) != .orderedAscending
    }
}
