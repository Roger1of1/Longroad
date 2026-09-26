import Foundation

/// 只进判据与标签、不做检测的辅助通道（阶段 7 Task 10；计划第 4.7 节）。与急性四通道（`AcuteChannel`）用同一个滞后窗与同一个刻度来源
///（`RobustBaseline.assess` 的 `BaselineScale`），给出 `BaselineAssessment.auxiliaryZ` / `auxiliaryMedian`；不进 R2、CUSUM 与门。
///
/// 第一个消费方是 R1「睡眠变差」的 z 基判据（裁定 R-P7-16：REM 或 SpO₂ 的滞后基线 z ≤ −1.5 之一）。T13 加白天零步心率。
/// `CaseIterable` 的顺序就是遍历顺序；rawValue 是编码契约。
public enum AuxiliaryChannel: String, Sendable, Codable, CaseIterable, CodingKeyRepresentable {
    /// WHOOP 夜间 SpO₂（%）。恶化方向 ↓。
    case bloodOxygen
    /// WHOOP REM 时长（行里以秒计，`FeatureRow.remTime`；z 与单位无关）。恶化方向 ↓。
    case remMinutes
}

extension AuxiliaryChannel {
    /// 从特征行取该通道的原始观测；nil 即缺失。
    public func value(in row: FeatureRow) -> Double? {
        switch self {
        case .bloodOxygen: row.spo2
        case .remMinutes: row.remTime
        }
    }
}
