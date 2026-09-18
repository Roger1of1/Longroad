import Foundation
import VitalsCore

// 规格 7.1 没给数值、由 Task 7 裁定的基线常量（骨架 R-1-2）。
// 规格给了数值的七个 `Baseline` 常量在 Task 1 的 `EngineParameters+Detection.swift`，这里不重复。
extension EngineParameters.Baseline {

    /// 基线窗与皮温趋势窗里剔除的标签。
    /// 裁定值，规格未给：规格 7.1 只说基线是「滞后稳健」的，没列剔除哪些标签。
    /// EXOGENOUS / TRANSIENT_IMMUNE 是急性层自己判定过的异常夜，进窗会抬高中位数；
    /// TRAVEL 按骨架 R-7-1 一并剔除——旅行后 RHR/HRV 偏离可持续 4–12 天（规格 16.16），进窗同样抬高基线。
    /// TRAINING / LATE / WEEKEND 不剔除：它们归 R0 调阈，且剔除会让规律训练者的窗口常年不足。录入 2026-09-18。
    public static let excludedLabels: Set<ContextLabel> = [.exogenous, .transientImmune, .travel]

    /// 皮温 60 日滚动中位数（去趋势用）各自最少的有效值个数。
    /// 裁定值，规格未给：骨架 R-7-2「皮温趋势各需 ≥14 个有效值」。60 个下标里 14 个有效值约 23%，
    /// 再少的中位数更像噪声而不是趋势。与基线窗的 `minimumValidNights`（R-1-3 改为 10）是两个不同的量：
    /// 前者管「某一天的 60 日趋势值是否可信」，后者管「基线窗里可用的夜数是否够」。录入 2026-09-18。
    public static let skinTempTrendMinimumValidNights: Int = 14
}
