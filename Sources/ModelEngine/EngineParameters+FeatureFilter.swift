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

// 阶段 4 Task 4（硬件更换触发，ModelEngine 2.5.0）裁定的常量。
extension EngineParameters {

    /// 规格 5.7：WHOOP 硬件更换时水平过程噪声 ×10 的特征——WHOOP 来源的五个生理特征。行为特征与 Apple 特征不受设备更换影响。
    /// 裁定值，规格未给：规格 5.7 只说「水平项过程噪声临时 ×10」，没列哪些特征。换的是 WHOOP 传感器，受影响的只有 WHOOP 测的
    /// 夜间生理量：ln rMSSD、睡眠 RHR、呼吸率、皮温、SpO2（`FeatureRow` 的 recovery 与主睡眠字段）。入睡时刻与睡眠时长虽来自
    /// WHOOP 睡眠记录，却是行为量（规格 5.1 按行为特征建模），设备只改分期不改作息，不放宽；步数、站立、步速、VO2 max 来自
    /// Apple，与 WHOOP 无关。与 `cusumFrozenFeatureKeys` 同一组键（CUSUM 冻结的也正是这五个 WHOOP 生理通道）。
    /// 顺序按 `FeatureKey.allCases`。录入 2026-09-24。
    public static let hardwareChangeFeatureKeys: [FeatureKey] = [.lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2]

    /// 更换行起这么多天内，长期层（规格 7.2）不评估 `hardwareChangeFeatureKeys` 里的键（长期层对象里只有睡眠 RHR）。
    /// 裁定值，规格未给：长期层用趋势块斜率推 56 日累计变化，而 ×10（R-3-1 施加在整个首块上，趋势块的斜率方差一并放大）让斜率
    /// 吸收了一部分阶跃——合成平静序列上 ±8 bpm 的设备偏差会让「56 日累计变化」判定在更换后第 10–56 天逐日成立（±4 bpm 到第 34 天、
    /// ±15 bpm 到第 83 天），用户会在换设备后收到「静息心率 8 周升高 8 bpm」。取「56 日累计窗整个落在 14 天 ×10 期之后」：
    /// 56 + 14 = 70 天。设备偏差超过约 10 bpm 时第 70 天后仍可能漏一次（见 `HardwareChangeEngineTests`）。录入 2026-09-24。
    public static let hardwareChangeLongTermQuietDays: Int =
        EngineParameters.LongTerm.cumulativeWindowDays + hardwareChangeDurationDays
}
