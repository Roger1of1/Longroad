import Foundation

/// 年龄引擎的命名空间与版本（规格第 6 节：基准年龄与微生命）。
///
/// 计划「命名与版本」表：`AgeEngine.version = "3.0.0"` 起步；改变数值结果的改动升 minor。
/// - 3.1.0：步数当量（`MicrolifeConverter.stepsYears`）改走 VitalsCore `PiecewiseLinear` 的 fraction 形式，
///   段内值末位变化（绝对差 ≤ 4.4 × 10⁻¹⁶），`DailyMicrolives.value` 随之在末位变化；节点与两端逐位不变。
/// 依赖边界：只 import Foundation、VitalsCore、ModelEngine（`UserProfile`、`Sex`）；不读时钟、日历、随机数。
/// Task 3：`AgeParameters` 常量表、`BaselineAgeCalculator` 中心值、`RetentionConsistencyCheck`；Task 4 区间与周更；Task 5 微生命。
public enum AgeEngine {
    public static let version = "3.1.0"
}
