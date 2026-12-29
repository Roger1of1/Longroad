#if canImport(CoreText)
import CoreText
import Foundation

/// 字幕行的排版宽度（阶段 5 copy-en，裁定 R-P5-A1）：组件字幕是 `caption2` + `.bold()`（SF Pro Bold 11 pt，默认字号），
/// 这里用 CoreText 按同一字体量一行字的宽度。英文的字符预算是宽度换算来的代理，测试直接比宽度：任何字幕模板（最坏参数）
/// 不宽于 12 个汉字（小号，规格 10.6）。CoreText 对系统字体里没有的字形（中文）自动回退到 PingFang，与设备上一致。
public enum SubtitleWidth {
    /// `caption2` 在默认动态字号下的磅值。
    public static let fontSize: CGFloat = 11

    /// How far a line may run past the twelve characters: a point in 131, which the small widget takes by drawing the line 1% smaller
    /// (`SceneCaptionView`, down to 0.7). "Wear your watch to bed" is half a point past them (28 December 2026).
    public static let slack: Double = 1

    /// `text` 在字幕字体下的宽度（pt）；取不到字体为 nil。
    public static func width(of text: String) -> Double? {
        guard let bold = CTFontCreateCopyWithSymbolicTraits(
            CTFontCreateUIFontForLanguage(.system, fontSize, nil) ?? CTFontCreateWithName("Helvetica" as CFString, fontSize, nil),
            fontSize, nil, .traitBold, .traitBold
        ) else { return nil }
        let attributed = NSAttributedString(
            string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): bold]
        )
        return CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attributed), nil, nil, nil)
    }
}
#endif
