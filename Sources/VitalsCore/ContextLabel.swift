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
    /// 周五、周六夜及公共假日。
    case weekend = "WEEKEND"
    /// 急性层规则 R1 判定的单夜外源扰动（饮酒模式）。
    case exogenous = "EXOGENOUS"
    /// 急性层规则 R3 事后改标的短暂免疫反应（疫苗模式）。
    case transientImmune = "TRANSIENT_IMMUNE"
}

extension ContextLabel {
    /// 该标签是否让当日退出模型的水平更新。规格 5.2。
    public var suppressesLevelUpdate: Bool {
        switch self {
        case .travel, .training, .exogenous, .transientImmune: true
        case .late, .weekend: false
        }
    }

    /// 该标签是否让当日不计入动作引擎的派生触发计数。规格 8.1 禁忌。
    public var pausesActionTriggerCounting: Bool {
        switch self {
        case .travel, .training, .exogenous, .transientImmune: true
        case .late, .weekend: false
        }
    }
}
