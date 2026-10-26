import Foundation

/// 计时进度的三档定性说法（阶段 6 裁定 R-P6-4；A2「进度只用词」）：会话条目在计时形状下面印这三档词（屏上与读屏同一个词），
/// 首跑回填细线的读屏值也读它。视图把它映射成键（`App/Notebook/QualitativeProgressValue`）。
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
