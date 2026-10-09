import Foundation

/// 选定日的结果（阶段 4 Task 5，ModelEngine 2.6.0）：只在那一天出现在 `DailyEngineOutput.discountReselection`，
/// `EngineService` 另落一条 `discountReselection` 事件（detail 即本类型的 JSON），调试页可见。
public struct DiscountReselection: Sendable, Equatable, Codable {
    /// 选定发生的行下标（首个打分日 + 84 天）。
    public let dayIndex: Int
    /// 每个重选键的判定（`EngineParameters.FeatureModel.reselectedFeatureKeys`；布局不符而没有累计量的键缺席）。
    public let choices: [FeatureKey: DiscountChoice]

    public init(dayIndex: Int, choices: [FeatureKey: DiscountChoice]) {
        self.dayIndex = dayIndex
        self.choices = choices
    }
}
