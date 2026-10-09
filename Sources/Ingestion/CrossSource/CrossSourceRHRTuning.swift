import Foundation

/// 跨源偏移带的宽度（阶段 7 Task 5）：带 = 偏移 ± max(`bandFloor`, `bandMADMultiplier` × 1.4826 × MAD)。
///
/// `production` 是唯一的生产值（裁定 R-P7-22）；`preregisteredFallback` 是计划 Task 5 预注册的唯一备选，只给回放实验室的 X 表评估，
/// 生产代码不引用它（与 `AcuteTuning.production` 同一做法）。
public struct CrossSourceRHRTuning: Sendable, Equatable {
    /// 带半宽的下限，bpm。
    public let bandFloor: Double
    /// 学习窗 D_d 的稳健刻度（1.4826 × MAD）的倍数。
    public let bandMADMultiplier: Double

    public init(bandFloor: Double, bandMADMultiplier: Double) {
        self.bandFloor = bandFloor
        self.bandMADMultiplier = bandMADMultiplier
    }

    /// 裁定 R-P7-22（审计第 5 项：「中位 ± max(5 bpm, 3 × MAD)」）：5 bpm 是 Apple 日间 RHR 一天内被替换的幅度与 28 日均值的
    /// 残余抖动之和的量级，3 倍稳健刻度是「3 个标准差」。进校准清单第 58 条（shifted 天数 > 10% 且无设备更换 → 改备选）。（2026-09-25）
    public static let production = CrossSourceRHRTuning(bandFloor: 5, bandMADMultiplier: 3)
    /// 计划 Task 5「回放实验室验证」预注册的唯一备选：主设定不达标时再评一次；仍不达标停在收口闸裁定。（2026-09-25）
    public static let preregisteredFallback = CrossSourceRHRTuning(bandFloor: 6, bandMADMultiplier: 3.5)
}
