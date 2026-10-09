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
    /// 阶段 7 Task 15（R-P7-24、R-P7-25）：ALTITUDE 与 FEELING_UNWELL 一并剔除；CLOCK_SHIFT 轻度、不剔除。
    public static let excludedLabels: Set<ContextLabel> = [.exogenous, .transientImmune, .travel, .altitude, .feelingUnwell]

    /// 皮温 60 日滚动中位数（去趋势用）各自最少的有效值个数。
    /// 裁定值，规格未给：骨架 R-7-2「皮温趋势各需 ≥14 个有效值」。60 个下标里 14 个有效值约 23%，
    /// 再少的中位数更像噪声而不是趋势。与基线窗的 `minimumValidNights`（R-1-3 改为 10）是两个不同的量：
    /// 前者管「某一天的 60 日趋势值是否可信」，后者管「基线窗里可用的夜数是否够」。录入 2026-09-18。
    public static let skinTempTrendMinimumValidNights: Int = 14

    // MARK: - 阶段 3 Task 2（ModelEngine 2.1.0）：女性用户急性层

    /// 女性用户皮温通道 z 的分母下限（°C）：`z = (x − median) / max(1.4826 × MAD, 0.3)`。仅 `sex == .female`。
    /// 规格 7.1「女性用户皮温典型范围放宽到 ±0.3 °C」的可执行形式：把 ±0.3 °C 施加在 z 的尺度上，
    /// 黄体期 +0.3–0.5 °C 的生理性升温在 MAD 极小的用户身上不再单独凑成 z ≥ 2 的次要通道。
    /// 与 `femaleSkinTempMinimumHalfWidth`（`typicalRange` 的半宽下限，目前无消费方）同值、不同落点。录入 2026-09-18。
    public static let femaleSkinTempScaleFloor: Double = 0.3

    /// 黄体期分层基线的窗起点：`rows[max(0, t−49)...t−7]` 里同为 LUTEAL 的合格夜。
    /// 裁定值，规格未给：49 天 ≈ 1.75 个 28 日周期，任一黄体期夜往回看 42 个下标必含上一周期完整的黄体期
    /// （≈14 夜）加本周期已过的黄体期夜，够凑 ≥10 个同相位夜；再长会把两个月前的水平拉进来，与「滞后一周、
    /// 不吸收当前抬升」的用意相悖。历史不足 49 天时截到 0 而不整体放弃：门槛是绝对夜数，不像标准窗那样靠窗长
    /// 保证质量，否则第 2 个黄体期前半全部退回标准窗，正是要修的「每月红一次」。录入 2026-09-18。
    public static let lutealWindowStartDays: Int = 49

    /// 分层窗最少同相位夜；不足退回标准窗并由 R0（LUTEAL 已入 `AcuteRules.contextLabels`）把确认层阈值 ×1.5。
    /// 与 R-1-3 的 `minimumValidNights` 同为 10：同一个「窗内够不够」的门槛，不另设。录入 2026-09-18。
    public static let lutealMinimumValidNights: Int = 10
}
