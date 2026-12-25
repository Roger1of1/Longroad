import Foundation

/// 阶段 3 年龄引擎的全部规格常量 —— 换算框架（规格 6.2、15）。
/// HR 表在 `AgeParameters+Metrics.swift`，the fitness reference (FRIEND) 与一致性检查的相关矩阵在 `AgeParameters+Norms.swift`。
/// What AgeEngine 3.7.1 used instead (the discount w, the HUNT means) stands beside it under `Legacy`, for comparison only.
///
/// 规则（阶段 3 计划 Global Constraints「常量集中」）：
/// - 每条带规格章节号、来源与日期。规格版本 2026-09-12；核对日期 2026-09-19。「置信」照抄规格第 15 节。
/// - 规格没给数值的加 `// 裁定值，规格未给：<理由>`，让规格值与工程裁定一眼可分。
/// - 简报标「回忆值」的常量（HUNT 常模）已对照原文核对，核对结果写在各自条目；the FRIEND medians were read from the paper twice by
///   script and compared cell by cell (docs/research/2026-12-24-fitness-reference-check.md).
/// - 改变数值结果的改动升 `AgeEngine.version` 的 minor。
public enum AgeParameters {

    // MARK: - 规格 6.2 Gompertz 斜率

    /// 等效年龄偏移 = ln(HR) / b。来源：成人死亡率每年上升 8–10%（倍增期 7–9 年）；Spiegelhalter 2012 与 WHOOP 取 0.10，
    /// PhenoAge（Levine 2018）取 0.0917，历史 Gompertz 0.08；规格取中值。置信 高。
    public enum Gompertz {
        /// b = 0.09 / 年（规格 6.2、15）。
        public static let b: Double = 0.09
        /// 区间敏感性 b ∈ [0.085, 0.10]（规格 6.2；Task 4 区间传播的两端）。
        public static let bRange: ClosedRange<Double> = 0.085...0.10
    }

    // MARK: - 规格 6.2 收缩系数 s(age)

    /// 年龄偏移是剩余寿命差的上界，随年龄收缩（Pang & Hanley 2021）。置信 高。
    ///
    /// Only microlives read it since AgeEngine 3.8.0 (`MicrolifeConverter`, spec 6.6: k = 17,532 × s / RLE): it turns a difference in
    /// age into years of life left. Until 3.7.1 it also multiplied the whole body-age sum, which is a difference in age and stays one:
    /// under proportional hazards the shift in effective age is about the same at every age (Spiegelhalter 2016).
    public enum Shrinkage {
        /// 分段常数，按年龄下界升序：<45 岁 1.0；45–54 岁 0.9；55–64 岁 0.8；≥65 岁 0.7（规格 6.2、15）。
        /// 段内不插值；边界取「≥ 下界」进入该段（44.99 → 1.0，45 → 0.9）。
        public static let byAge: [(lowerAge: Double, factor: Double)] = [
            (0, 1.0),
            (45, 0.9),
            (55, 0.8),
            (65, 0.7),
        ]
    }

    // MARK: - 规格 6.2 总偏移截断

    /// 总偏移硬截断 ±10 岁（规格 6.2、15「总偏移截断」，产品判断）。置信 中。
    public enum Clamp {
        public static let totalDeltaYears: ClosedRange<Double> = -10...10
    }

    // Spec 6.3's last row, the hypertension notification (+2 years on the range's upper end for 90 days), was removed in
    // AgeEngine 3.7.0 (Roger, 2 November 2026): Apple Watch's hypertension notifications are no longer read.
}
