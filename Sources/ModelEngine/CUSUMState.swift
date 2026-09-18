import Foundation

/// 确认层 CUSUM 的全部状态（规格 7.1）。随 `EngineSnapshot.cusum` 持久化，编解码往返后 `==` 成立。
///
/// 由 `UnivariateCUSUM.step` 维护的不变式：
/// - `statistic >= 0`；
/// - `alarmDay != nil` 当且仅当最近一个**观测夜**越阈，且 `alarmDay` 就是那一夜的 `dayIndex`；
/// - `consecutiveMissing` 是自最近一个观测夜以来连续传入 `residual == nil` 的夜数。
///
/// 激活期内（`ActiveLayers.acuteCUSUM`，规格 7.5 第 9 周起）每个周期含缺失占位行都由 `step` 推进一次，`dayIndex` 逐周期连续（R-9-5）。
public struct CUSUMState: Sendable, Equatable, Codable {
    /// 单边统计量 S_t ≥ 0。> 0 期间冻结 DLM 的水平更新（规格 7.1）。
    public var statistic: Double
    /// 决策阈 h（未乘 R0 倍数）。初值为校准前起点 `EngineParameters.CUSUM.iidInitialThreshold`（3.0，R-9-2）；
    /// Task 10 校准后由 Task 14 写入 `ARCalibrationResult.threshold`。
    public var threshold: Double
    /// 连续缺失夜数。观测夜归零；严格大于 `EngineParameters.ColdStart.detectorResetMissingDays`（14）时 `resetDetector()`。
    public var consecutiveMissing: Int
    /// 最近一个越阈**观测夜**的 dayIndex。次夜再越阈即确认红色（规格 7.1 推送规则）。
    /// 不越阈的观测夜清空；缺失夜不动（R-9-1）；`resetDetector()` 清空。
    public var alarmDay: Int?

    public init(statistic: Double, threshold: Double, consecutiveMissing: Int, alarmDay: Int?) {
        self.statistic = statistic
        self.threshold = threshold
        self.consecutiveMissing = consecutiveMissing
        self.alarmDay = alarmDay
    }

    /// 冷启动初值：统计量 0、无缺失、无报警记忆，阈值默认取校准前起点（规格 7.1，数值按 R-9-2）。
    public static func initial(threshold: Double = EngineParameters.CUSUM.iidInitialThreshold) -> CUSUMState {
        CUSUMState(statistic: 0, threshold: threshold, consecutiveMissing: 0, alarmDay: nil)
    }

    /// 清零统计量与报警记忆，保留阈值与缺失计数。
    ///
    /// 调用点：
    /// - `UnivariateCUSUM.step` 在连续缺失 >14 夜时（规格 7.1「缺失 >14 天重置基线」、规格 5.7「连续缺失 >14 天重置检测器统计量」）；
    /// - Task 14 在 R3 把簇改标 TRANSIENT_IMMUNE 时（规格 7.1：该簇「不进长期层、不更新 β」，确认层也不该带着它的统计量继续）；
    /// - Task 14 在 `ColdStartGate.resetKind == .detectors` 时；
    /// - Task 14 在确认红色当夜（一次事件报一次；Task 14 裁定）。
    /// `step` 自己在红色当夜**不**调用它：规格 7.1 没有规定报警后重置，`CUSUMStep.statistic` 是归零前的值。
    public mutating func resetDetector() {
        statistic = 0
        alarmDay = nil
    }
}
