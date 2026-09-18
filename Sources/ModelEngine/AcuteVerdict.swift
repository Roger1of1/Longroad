import Foundation

/// 急性层（规格 7.1）对单夜的判定。一夜只有一个判定：
/// R4 热夜优先；R1 成立的夜不进 R2（规格「退回 R1」）；否则看 R2；都不成立为 none。
public enum AcuteVerdict: String, Sendable, Codable {
    /// 无判定。
    case none
    /// R1：单夜外源扰动，待次夜确认（饮酒 / 晚睡 / 训练模式）。
    /// 当夜不打标签；Task 14 按本判定给当夜临时 EXOGENOUS 掩码（骨架 R-8-4）；
    /// 次夜 RHR 回落后才通过 `AcuteStepOutput.relabelDays` 给这一夜永久改标 EXOGENOUS。
    case exogenousSingleNight
    /// R2：疑似疾病候选。当夜为黄，只记录、写组件第三行，不推送。
    case illnessCandidate
    /// R4：热夜。皮温↑ 且 RHR↑ / HRV↓ 但呼吸率正常，卧室过热即可产生，只记录不通知。
    case hotNight
}
