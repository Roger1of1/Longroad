import Foundation
import VitalsCore

/// 规格 5.5「HRV 决策带」里规格**没给数值**的常量（R-1-2）。规格给了数值的十三个常量在 Task 1 的
/// `EngineParameters.SWC` 本体里（含 `excludedLabels` 与 `earlyPhaseCycles = 56`），这里不重复声明。
/// 全部按周期下标（`FeatureRow` 数组下标）计数，不按日历日。
extension EngineParameters.SWC {
    /// 裁定值，规格未给：规格 5.5 只说「SD 取 4 周基线期每日值」，没说基线期最少要几个有效夜。
    /// 取 14：与规格 5.6「前 14 个 SCORED 夜只累积」及 Task 5 的 z 化门槛（14 个值）一致；建立窗 28 个下标的一半，
    /// 再少样本 SD 没有意义。建立窗与每日重算窗（都是最近 28 行，R-F1）共用。（R-11-1，2026-09-17）
    public static let baselineMinimumValidNights: Int = 14

    /// 裁定值，规格未给：Kiviniemi 均值分支的 10 日窗内最少有效夜。取 5（窗长一半，与规格 5.5「前 8 周 7 日窗 ≥5」
    /// 同量级）；不足时均值分支为 false，下降分支不受影响。（R-11-1，2026-09-17）
    public static let kiviniemiMinimumValidNights: Int = 5
}
