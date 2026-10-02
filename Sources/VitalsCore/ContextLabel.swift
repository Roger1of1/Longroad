import Foundation

/// 被动上下文标签。全部由 API 字段判定，不需要用户记录任何东西。
///
/// 规格 5.2。存在的理由：饮酒 1 杯即让夜间 RHR +2.4–2.8 bpm、HRV −3.3–3.8 ms，
/// 与感染早期同量级；不打标签的话，一次周末聚会加一次大强度训练就能凑齐动作触发条件。
public enum ContextLabel: String, Sendable, Codable, CaseIterable {
    /// 时区偏移变化 ≥2 小时。旅行后 RHR/HRV 偏离可持续 4 到 12 天。
    case travel = "TRAVEL"
    /// 前一日或前两日 Strain ≥ 个人 90 分位（训练当夜与次夜，R-17-3）。高强度后副交感恢复需 ≥48 小时。
    case training = "TRAINING"
    /// 入睡晚于 28 日中位数 ≥60 分钟。晚睡 1 小时约 RHR +1.1 bpm。
    case late = "LATE"
    /// 周五、周六夜及公共假日（规格 5.2）。可执行形式（阶段 4 Task 3，ModelEngine 2.4.0）：**夜 D 打标签 ⇔ D + 1 是休息日**，
    /// D = 夜锚点日（`FeatureRow.nightAnchorDate`，`cycleStart − 12 h` 的当地日，R-1-13），休息日由居住地假日表判
    ///（`HolidayCalendar.dayKind`：调休上班日 → 工作日；法定假日 → 休息日；周六日 → 休息日）。推论：
    /// - 假期前夜打标签（次日放假，与周五夜一致）；
    /// - 假期最后一夜（次日上班）不打，与周日夜一致；
    /// - 调休上班的周六之前的周五夜不打（次日上班）。
    /// 无假日表（`.weekdayOnly`、或年份不在表内）时 D + 1 ∈ {周六, 周日} ⇔ D ∈ {周五, 周六}，与 2.3.0 逐日相同。
    case weekend = "WEEKEND"
    /// 急性层规则 R1 判定的单夜外源扰动（饮酒模式）。
    case exogenous = "EXOGENOUS"
    /// 急性层规则 R3 事后改标的短暂免疫反应（疫苗模式）。
    case transientImmune = "TRANSIENT_IMMUNE"
    /// 月经周期黄体期（相位 ∈ [π, 2π)，以 HealthKit 经期起点为锚，`MenstrualAnchor.isLuteal`）。
    /// 黄体期 RHR +2.7–3.9 bpm、皮温 +0.3–0.5 °C 是生理节律不是病：急性层对它做同相位分层基线，
    /// 退回标准窗时由 R0 调阈（阶段 3 Task 2，ModelEngine 2.1.0）。不是 DLM 的标签：水平更新照常
    ///（周期项由 Fourier 块吸收），也不暂停动作触发计数。只有女性且有经期记录的用户会带它。
    case luteal = "LUTEAL"
    /// 高原（阶段 7 Task 15，裁定 R-P7-24、R-P7-H8）：SpO₂ 比滞后基线降得多且睡眠 RHR 抬高、连续几夜——序列器按 `AltitudeSettings` 判，
    /// 从起段的第一夜打到回落后再 1 夜。按 R0（×1.5、不单独触发），并排出基线、校准、SWC 带与水平更新（同 TRAVEL）。
    case altitude = "ALTITUDE"
    /// 时钟拨动（阶段 7 Task 15，裁定 R-P7-24）：时区偏移恰好变了 ±1 小时（夏令时切换、或跨一个时区）的周期起 3 夜。
    /// 轻度 R0（×1.25、不单独触发），不排出基线、不停水平更新。与 TRAVEL（≥ 2 小时）互斥。
    case clockShift = "CLOCK_SHIFT"
    /// 用户标的「身体不适」（阶段 7 Task 15，裁定 R-P7-25）：`UserStateTag` 覆盖的夜。排出滞后基线、校准残差、SWC 带，
    /// HRV / RHR 观测按缺失（长期层与 β 不更新，同 TRANSIENT_IMMUNE）；急性规则照常评估（供「有点不对劲」），推送在 AppCore 里抑制。
    case feelingUnwell = "FEELING_UNWELL"
}

extension ContextLabel {
    /// 该标签是否让当日退出模型的水平更新。规格 5.2；阶段 7 Task 15：ALTITUDE 与 FEELING_UNWELL 退出，CLOCK_SHIFT 不退出（轻度）。
    public var suppressesLevelUpdate: Bool {
        switch self {
        case .travel, .training, .exogenous, .transientImmune, .altitude, .feelingUnwell: true
        case .late, .weekend, .luteal, .clockShift: false
        }
    }

    /// 该标签是否让当日不计入动作引擎的派生触发计数。规格 8.1 禁忌；阶段 7 Task 15 同上。
    public var pausesActionTriggerCounting: Bool {
        switch self {
        case .travel, .training, .exogenous, .transientImmune, .altitude, .feelingUnwell: true
        case .late, .weekend, .luteal, .clockShift: false
        }
    }
}
