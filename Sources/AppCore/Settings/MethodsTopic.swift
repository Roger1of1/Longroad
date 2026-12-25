import Foundation

/// 方法页必须讲到的主题（规格 10.6「方法页与免责」、第 16 节诚实清单；阶段 3 计划 Task 15 方法页清单）。
/// 测试逐个核对每个主题都有一节（`MethodsContent.sections`），漏写一条就红。
public enum MethodsTopic: String, Sendable, Equatable, CaseIterable {
    /// 画面怎么读（坡度、位置、天气、小人三个轴、线稿）。
    case readingTheScene
    /// The figure's age each morning (the daily age's phase 2, 11 November 2026): what it reads, against the person's own recent
    /// days, the fixed line of the first three weeks, the cycle recorded in Health.
    case figureAge
    /// 数字从哪来（WHOOP、Apple 健康、全部在设备端算）。
    case dataSources
    /// 身体年龄怎么算：四个慢信号、每个值几岁、公式、什么时候有数字（Field Notebook 例外 E7、A10；样稿 § 10；AgeEngine 3.7.1）, how long a
    /// cardio fitness reading counts, and the one time the formula changed (3.8.0).
    case howBodyAgeIsFigured
    /// 每个系数的文献与 Gompertz 斜率 b, and c, the factor for how well a watch reading stands for the true value.
    case coefficients
    /// 收缩系数 s(age): of microlives only, since AgeEngine 3.8.0.
    case shrinkage
    /// 保留比 r 与指标重叠（年龄引擎 3.2.0 按贡献符号逐项取端）。
    case retentionAndOverlap
    /// 参照人群（VO2 max 是 FRIEND 的同龄同性别中位数；RHR 参照点来自 WHOOP 阈值）。
    case referencePopulation
    /// 不确定度（存下但不显示的区间怎么来、整数滞后；校准期的早期估计在 `howBodyAgeIsFigured`）。
    case uncertainty
    /// A measured VO2 max corrects for the watch; without one the stored range is wider.
    case vo2Calibration
    /// 剩余寿命期望（RLE）与寿命表。
    case remainingLifeExpectancy
    /// Spiegelhalter 微生命六条限制的通俗版。
    case microlifeLimits
    /// 急性层的良性原因清单。
    case acuteBenignCauses
    /// R3 短暂免疫撤销的代价。
    case transientImmuneCost
    /// 饮酒未记录。
    case alcohol
    /// 精力预报是人群模型经个人睡眠调制。
    case forecastModel
    /// 活动识别在手机端有分钟级延迟。
    case activityRecognitionLag
    /// 换机需手动导入。
    case deviceMigration
    /// 个人随机化实验的功效预期（置信序列口径）、四态显示与定案回写规则（阶段 4 Task 10；阶段 7 Task 8、9 起分段自评与四态）。
    case experimentPower
    /// 夜班用户的睡眠中点折返点。
    case nightShift
    /// SRI 由整段睡眠区间近似，略高估。
    case sleepRegularityApproximation
}
