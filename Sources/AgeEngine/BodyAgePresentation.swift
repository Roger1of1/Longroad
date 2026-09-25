import Foundation

/// 身体年龄的呈现类别（阶段 7 计划第 4.2 节 `Insights.BodyAgeSummary.presentation`，裁定 R-P7-33：|显示 Δ| ≤ 4 为「与同龄人持平」，
/// ≥ 5 才说年轻 / 偏老——Oura ±5）。Task 3 冻结数据产品契约时先立这个类型（计划第 4.7 节它属于 AgeEngine，T7 在这里加分类规则与阈值；
/// 裁定 R-P7-54）；它只是呈现口径，不进年龄换算、不改 AgeEngine 的任何数值（版本号不动）。rawValue 是契约。
public enum BodyAgePresentation: String, Sendable, Codable, CaseIterable {
    case onParWithPeers
    case youngerThanPeers
    case olderThanPeers
}
