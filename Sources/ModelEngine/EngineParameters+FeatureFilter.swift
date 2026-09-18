import Foundation

// Task 6（FeatureFilter）裁定的常量。按 R-1-2：规格没给数值的常量由消费任务在 `extension EngineParameters.X` 里裁定。
// 规格给了数值的 `hardwareChangeProcessNoiseMultiplier = 10`、`hardwareChangeDurationDays = 14` 在 Task 1 顶层。
extension EngineParameters.FeatureModel {

    /// 入睡钟点特征（`FeatureKey.sleepOnsetShift`）的日内零点：正午（43 200 秒）。
    /// 裁定值，规格未给：R-4-7（2026-09-17）。入睡时刻集中在 21:00–03:00，按午夜为零点取钟点会在午夜两侧
    /// 产生约 24 h 的伪跳变（23:50 → 23.8，00:10 → 0.2），DLM 水平会来回跳；以正午为零点把这段映射到连续的
    /// 9–15 h：23:00 → 11.0，00:30 → 12.5。Task 4 的先验与观测噪声按同一约定（小时）。
    public static let sleepOnsetDayAnchor: TimeInterval = 12 * 3600

    /// 总睡眠时长的单位换算：`FeatureRow.totalSleepTime` 是秒，`FeatureKey.totalSleepTime` 的观测是**分钟**。
    /// 裁定值，规格未给：R-4-7；规格 5.6 观测噪声初值「TST 33 min」是分钟。
    public static let secondsPerMinute: TimeInterval = 60

    /// 有回归块（规格 5.3 协变量）的特征。
    /// 裁定值，规格未给：R-6-1（2026-09-17）。规格 5.3 只对 ln rMSSD 与睡眠 RHR 建协变量模型，
    /// 所以 TRAINING 的「只允许更新 β」只对这两个键有意义；其它特征在 TRAINING 夜照常更新。
    /// 必须与 `FeatureModelSpecs.spec(for:profile:)` 的块布局一致（`FeatureFilterTests` 交叉核对）。
    public static let covariateFeatureKeys: Set<FeatureKey> = [.lnRMSSD, .sleepRHR]

    /// CUSUM 统计量 > 0 期间冻结水平更新的特征（规格 7.1 确认层「冻结第 5 节 DLM 的水平更新」）。
    /// 裁定值，规格未给：R-6-1。只冻结生理特征——CUSUM 监测的是睡眠 RHR 的疑似漂移，行为特征与
    /// vo2Max / walkingSpeed 与它无关。没有回归块的三个键（呼吸率、皮温、SpO2）在 `.regressionOnly` 下退化为不更新。
    public static let cusumFrozenFeatureKeys: Set<FeatureKey> = [.lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2]
}
