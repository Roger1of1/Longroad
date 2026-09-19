import Foundation

/// 年龄引擎的命名空间与版本（规格第 6 节：基准年龄与微生命）。
///
/// 计划「命名与版本」表：`AgeEngine.version = "3.0.0"`；改变数值结果的改动升 minor。
/// 依赖边界：只 import Foundation、VitalsCore、ModelEngine（`UserProfile`、`Sex`）；不读时钟、日历、随机数。
/// Task 3：`AgeParameters` 常量表、`BaselineAgeCalculator` 中心值、`RetentionConsistencyCheck`；Task 4 区间与周更；Task 5 微生命。
public enum AgeEngine {
    public static let version = "3.0.0"
}
