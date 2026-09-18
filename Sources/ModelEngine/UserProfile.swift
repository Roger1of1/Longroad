import Foundation

/// 引擎需要的最小用户画像。只影响状态布局与先验（Task 4）和月经相位（Task 5）。
/// 引擎内不做任何日历运算，`ageYears` 由调用方在构建行时算好传入。
public struct UserProfile: Sendable, Equatable, Codable {
    public let sex: Sex
    /// 年龄（年），可带小数。规格 5.6 先验表按 5 岁锚点线性插值。必须是有限非负数。
    public let ageYears: Double
    /// 用户自述规律训练者。规格 5.6：可选 +0.25 ln 上移 ln rMSSD 先验中心。
    public let isRegularlyTrained: Bool
    /// HealthKit 有月经记录时非 nil，取用户实际中位周期长度（天）；构建画像的一方在有记录但算不出中位周期时
    /// 填 `EngineParameters.FeatureModel.defaultMenstrualCycleLengthDays`（规格 5.1 默认 28）。
    /// nil 表示无记录，不加 Fourier 周期项；≤ 0 也按无记录处理。
    public let menstrualCycleLengthDays: Double?

    /// 非法年龄是调用方编程错误（NaN 无法插值），与 R-3-7「维度不匹配一律 precondition」同一原则。
    public init(sex: Sex, ageYears: Double, isRegularlyTrained: Bool, menstrualCycleLengthDays: Double?) {
        precondition(ageYears.isFinite && ageYears >= 0, "ageYears 必须是有限非负数")
        self.sex = sex
        self.ageYears = ageYears
        self.isRegularlyTrained = isRegularlyTrained
        self.menstrualCycleLengthDays = menstrualCycleLengthDays
    }
}
