import Foundation

/// 本场不随机化的原因（阶段 4 计划 Task 7「不随机化的情形」）。整场用 `explicitRhythm ?? userOverride ?? tableRhythm`，
/// 单元照常落库、带这个原因（规格 13「随机化日志：每个单位恰好一条」）。多条同时成立时的取舍见 `ExperimentPlanner.skipReason(for:)`。
public enum SkipReason: String, Sendable, Codable, CaseIterable {
    /// 设置里关了实验。
    case disabled
    /// 运动会话（没有读段，也就没有单元）。
    case exerciseSession
    /// 今晨急性候选（R2 黄）激活：身体有状况的日子不拿节奏做实验，也不合格（规格 9.2「急性层 R2 未激活」）。
    case acuteCandidate
    /// 用户在设置里覆盖了该档节奏：用户亲手定的节奏优先。
    case userOverride
    /// 显式传入节奏的开始（快捷指令）。
    case explicitRhythm
}
