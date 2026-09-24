import Foundation

/// 字幕行上的一段显示：[from, until) 内显示 `text`（规格 10.6；时窗规则见 `ActionConstants.Subtitle`）。
public struct SubtitleWindow: Sendable, Equatable, Codable {
    public let from: Date
    public let until: Date
    public let text: String

    public init(from: Date, until: Date, text: String) {
        self.from = from
        self.until = until
        self.text = text
    }

    /// `date` 落在 [from, until) 内（左闭右开）。
    public func contains(_ date: Date) -> Bool {
        date >= from && date < until
    }
}
