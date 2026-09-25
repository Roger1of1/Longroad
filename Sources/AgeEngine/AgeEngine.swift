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
/// 依赖边界：只 import Foundation、VitalsCore、ModelEngine（`UserProfile`、`Sex`）；不读时钟、日历、随机数。
/// Task 3：`AgeParameters` 常量表、`BaselineAgeCalculator` 中心值、`RetentionConsistencyCheck`；Task 4 区间与周更；Task 5 微生命。
public enum AgeEngine {
    public static let version = "3.3.0"
}
