import Foundation

/// 计时进度的三档定性说法（阶段 6 裁定 R-P6-4）：旁白不读度量数字，专注计时的 `accessibilityValue` 读这三档，
/// 覆盖 `ProgressView(timerInterval:)` 自带的百分比读法。视图把它映射成键（`App/Chrome/QualitativeProgressValue`）。
public enum ProgressBucket: String, Sendable, CaseIterable {
    case justStarted
    case midway
    case almostDone

    /// [0, 1/3) → 刚开始；[1/3, 2/3) → 过半；[2/3, 1] → 快结束。越界钳住（负数按刚开始，超过 1 按快结束；NaN 按刚开始）。
    public static func bucket(fraction: Double) -> ProgressBucket {
        guard fraction >= 1.0 / 3.0 else { return .justStarted }
        return fraction < 2.0 / 3.0 ? .midway : .almostDone
    }
}
