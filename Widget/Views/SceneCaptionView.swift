import SceneRendering
import SwiftUI
import WidgetCore

/// 场景底部那一行字（规格 10.6「字幕行」）：年龄行、字幕或占位句。叠在画上，衬一块纸色让它在任何天空上都读得出。
/// 年龄行与字幕 `.privacySensitive()`（锁屏隐藏敏感内容时被遮住）。字幕已按家族截断；年龄行与占位句不截，放不下就缩小。
struct SceneCaptionView: View {
    let caption: SceneWidgetCaption

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let theme = SceneTheme.resolve(colorScheme)
        Text(caption.text)
            .font(.caption2)
            .bold()
            .lineLimit(caption.isPrivacySensitive ? 1 : 2)
            .minimumScaleFactor(0.7)
            .foregroundStyle(theme.ink.color)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(theme.paper.color.opacity(0.85), in: .capsule)
            .privacySensitive(caption.isPrivacySensitive)
            .invalidatableContent()
    }
}
