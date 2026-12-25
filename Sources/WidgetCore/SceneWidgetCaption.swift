import Foundation

/// 场景底部那一行字（规格 10.6「字幕行」）：三种来源，决定要不要 `.privacySensitive()`。
public enum SceneWidgetCaption: Sendable, Equatable {
    /// 点小人出的年龄行（规格 10.2「画面上唯一会出现年龄数字的地方」）。
    case ageLine(String)
    /// 字幕：动作、中性观察句或系统状态句; while a focus session runs, the session's line.
    case subtitle(String)
    /// 占位的「打开 app」。
    case placeholder(String)

    public var text: String {
        switch self {
        case .ageLine(let text), .subtitle(let text), .placeholder(let text): text
        }
    }

    /// 年龄行与字幕行加 `.privacySensitive()`（规格 10.6）；占位句不含个人信息。
    public var isPrivacySensitive: Bool {
        switch self {
        case .ageLine, .subtitle: true
        case .placeholder: false
        }
    }

    /// 按字符（字素簇）截到 `limit` 个以内；截断时末位换成省略号，总数仍 ≤ `limit`。`limit` ≤ 0 给空串。
    public static func truncated(_ text: String, to limit: Int) -> String {
        guard limit > 0 else { return "" }
        guard text.count > limit else { return text }
        return String(text.prefix(limit - 1)) + "…"
    }
}
