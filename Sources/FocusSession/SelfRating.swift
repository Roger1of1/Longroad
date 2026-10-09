import Foundation

/// 结束时一到五的自评（规格 10.5「自评」）：一次点击，默认开、可在设置关。
/// 它是规格第 9 节实验唯一可靠的结果指标，也是 10.3 校准标签的来源之一（另一来源是感觉打卡，阶段 7 Task 26）；缺席不影响成本四量。
public struct SelfRating: RawRepresentable, Sendable, Equatable, Codable, Hashable {
    public let rawValue: Int

    /// 只接受 1…5（`FocusConstants.ratingRange`）；其余返回 nil。解码到范围外的值抛 `DecodingError`（RawRepresentable 默认实现）。
    public init?(rawValue: Int) {
        guard FocusConstants.ratingRange.contains(rawValue) else { return nil }
        self.rawValue = rawValue
    }
}
