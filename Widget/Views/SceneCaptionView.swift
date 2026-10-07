import SceneRendering
import SwiftUI
import WidgetCore

/// 场景底部那一行字（规格 10.6「字幕行」）：年龄行、字幕、占位句或锁定句。叠在画上，衬一块纸色让它在任何天空上都读得出。
/// 年龄行与字幕 `.privacySensitive()`（锁屏隐藏敏感内容时被遮住）。字幕已按家族截断；年龄行、占位句与锁定句不截，放不下就缩小。
/// 锁定句前带一把锁（`SceneWidgetPlaceholder.symbol`，阶段 6 Task 11）；锁只是装饰，旁白读那句话就够了。
struct SceneCaptionView: View {
    let caption: SceneWidgetCaption
    /// 句前的 SF Symbol；nil = 只有字。
    var symbol: String?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let theme = SceneTheme.resolve(colorScheme)
        HStack(spacing: 3) {
            if let symbol {
                Image(systemName: symbol)
                    .accessibilityHidden(true)
            }
            Text(caption.text)
                .lineLimit(caption.isPrivacySensitive ? 1 : 2)
                .minimumScaleFactor(0.7)
        }
        .font(.caption2)
        .bold()
        .foregroundStyle(theme.ink.color)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(theme.paper.color.opacity(0.85), in: .capsule)
        .privacySensitive(caption.isPrivacySensitive)
        .invalidatableContent()
    }
}
