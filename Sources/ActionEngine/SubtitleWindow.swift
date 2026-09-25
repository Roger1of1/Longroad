import Foundation

/// 字幕行上的一段显示：[from, until) 内显示决定的那一行（规格 10.6；时窗规则见 `ActionConstants.Subtitle`）。
///
/// 阶段 5 copy-en（裁定 R-P5-A4）起时窗不存文字：显示什么由决定的语言中立的一行（`DailyActionDecision.line`）按显示时的语言渲染。
/// 旧事件里的时窗带 `"text"` 键，解码时忽略（旧文字在决定的 `legacyText` 里）。
public struct SubtitleWindow: Sendable, Equatable, Codable {
    public let from: Date
    public let until: Date

    public init(from: Date, until: Date) {
        self.from = from
        self.until = until
    }

    /// `date` 落在 [from, until) 内（左闭右开）。
    public func contains(_ date: Date) -> Bool {
        date >= from && date < until
    }
}
