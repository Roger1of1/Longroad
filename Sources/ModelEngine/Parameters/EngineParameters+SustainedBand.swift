import Foundation
import VitalsCore

/// 阶段 7 Task 16：坡度档滞回（持续带位置，裁定 R-P7-26）与睡眠 RHR 的个人范围（C5 联合解读变体与 T20 的贡献因素共用，裁定 R-P7-27）。
/// 规格 5.5 / 6.5 没给这些数；每条带裁定编号，进计划第 9 节校准清单第 61 条。
extension EngineParameters {

    /// 持续带位置（`SustainedBandState`）：7 日均值越过带沿外 m 个半宽、连续 n 个可评估日才换档；回带内同理对称。
    public enum SustainedBand {
        /// m（越沿的半宽倍数）= 0.1。裁定值，规格未给：预注册网格（计划 T16：m ∈ {0, 0.1, 0.2, 0.3} × n ∈ {1, 2, 3}，目标 = 空跑翻档次数 /
        /// 激活人年最少，约束 (i) 缓慢下降爬坡期 Care 占比差 ≥ 现行 − 1 个百分点、(ii) 首次进入 Care 的延迟中位 ≤ 现行 + 3 夜、(iii) 看到的
        /// Care→Go ≤ 现行，平局取更小的 m、n）在调参种子上选定、留出种子上确认（`docs/replay-results.md` 第 22 节，裁定 R-P7-H7）。
        /// 调参种子上翻档 63.2 → 52.4 / 激活人年；n ≥ 2 与 m ≥ 0.2 的点翻档更少，但都过不了 (ii)（进入 Care 晚 3.5 夜以上）。
        public static let marginHalfWidths: Double = 0.1
        /// n（连续可评估日数）= 1。裁定值，同上：选中的点只有带沿两侧 0.1 个半宽的回滞区，不加日数门槛。
        public static let requiredEvaluableDays: Int = 1

        /// 预注册网格（计划 T16，裁定 R-P7-26）。(0, 1) = 2.12.0 的逐日带位置。
        public static let gridMargins: [Double] = [0, 0.1, 0.2, 0.3]
        public static let gridDays: [Int] = [1, 2, 3]
        /// 网格的 m 步长（平局规则按「离 (0, 1) 的步数」，裁定 R-P7-H4）。
        public static let gridMarginStep: Double = 0.1
    }

    /// 睡眠 RHR 的个人范围（`RollingPersonalRange`）：最近 28 行（不含当夜）合格夜的中位 ± max(0.5 × 样本 SD, 1 bpm)，≥ 14 个值才有。
    /// C5 联合解读的实验室变体（计划 T16 的 J1 / J2）与 T20 的贡献因素「睡眠 RHR vs 你的范围」共用（裁定 R-P7-27、R-P7-H5）。
    public enum SleepRHRRange {
        /// 裁定值，规格未给：窗 = 最近 28 行 `rows[t−28..<t]`，与 SWC 带的重算窗同长同口径（R-F1「今天相对最近 4 周」）。
        public static let windowCycles: Int = SWC.recomputeWindowCycles
        /// 裁定值，规格未给：半宽 = 0.5 × 样本 SD，与 SWC 带同一倍数（规格 5.5 的 0.5 × SD；计划 T16「28 行滚动中位 ± 0.5 × SD」）。
        public static let halfWidthSDMultiplier: Double = SWC.sdMultiplier
        /// 裁定值，规格未给：半宽下限 1 bpm。WHOOP API 的睡眠 RHR 是整数，0.5 × SD 在作息极规律的人身上可以不到 1 bpm，
        /// 那样差 1 bpm 就出范围——与 SWC 带宽下限 0.06「带宽不应窄于设备误差」同一理由（裁定 R-P7-H5）。
        public static let minimumHalfWidth: Double = 1.0
        /// 裁定值，规格未给：窗内合格值 ≥ 14 才给范围，与 SWC 带建立的最少合格夜同一个数（`SWC.baselineMinimumValidNights`）。
        public static let minimumCount: Int = SWC.baselineMinimumValidNights
        /// 合格夜：检测器可用（已打分、非校准夜）、有效标签与 SWC 带的剔除标签（EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE）不相交。
        public static let excludedLabels: Set<ContextLabel> = SWC.excludedLabels
    }
}
