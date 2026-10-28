import SwiftUI
import WidgetCore

/// 场景底部那一行字（规格 10.6「字幕行」）：年龄行、字幕、占位句或锁定句。叠在画上，衬一块卡片的白让它在任何天空上都读得出。
/// 年龄行与字幕 `.privacySensitive()`（锁屏隐藏敏感内容时被遮住）。字幕已按家族截断；年龄行、占位句与锁定句不截，放不下就缩小。
/// 锁定句前带一把锁（`SceneWidgetPlaceholder.symbol`，阶段 6 Task 11）；锁只是装饰，旁白读那句话就够了。
///
/// The chip is the app's card colour (`piece`, D-UI-15 v3) at .85 with the notebook's ink (aligned 28 October 2026; it was the
/// scene's paper and ink): the same warm white and ink as the words on Home's cards, in light and dark. Ink on it is 13.3:1 in
/// light and 10.0:1 in dark before the .85 lets the sky through.
struct SceneCaptionView: View {
    let caption: SceneWidgetCaption
    /// 句前的 SF Symbol；nil = 只有字。
    var symbol: String?

    var body: some View {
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
        .foregroundStyle(NotebookColor.ink.color)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(NotebookColor.piece.color.opacity(0.85), in: .capsule)
        .privacySensitive(caption.isPrivacySensitive)
        .invalidatableContent()
    }
}
