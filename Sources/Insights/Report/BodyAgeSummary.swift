import AgeEngine
import Foundation

/// 身体年龄（C8；T7）。关闭或校准中报告里没有它。呈现类别的类型 `BodyAgePresentation` 在 AgeEngine（T7 在那里加分类规则；裁定 R-P7-54）。
public struct BodyAgeSummary: Sendable, Equatable, Codable {
    public let displayDelta: Int
    public let interval: ClosedRange<Double>
    public let presentation: BodyAgePresentation
    public let weekIndex: Int
    /// 标低置信的项的键（如 activityEquivalentsForWheelchair）。
    public let lowConfidenceItems: [String]

    public init(
        displayDelta: Int, interval: ClosedRange<Double>, presentation: BodyAgePresentation, weekIndex: Int,
        lowConfidenceItems: [String]
    ) {
        self.displayDelta = displayDelta
        self.interval = interval
        self.presentation = presentation
        self.weekIndex = weekIndex
        self.lowConfidenceItems = lowConfidenceItems
    }
}
