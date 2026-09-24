import SceneRendering
import SwiftUI
import WidgetCore

/// 组件上唯一的按钮：开始 / 结束专注（规格 10.5、10.6）。带着按下那一刻的字进 intent（`ToggleFocusIntent.buttonShowsEnd`），
/// app 侧按字执行、状态已变则只刷新。小号只放图标（旁白仍读全称），中号图标加字。
struct FocusButton: View {
    let focusActive: Bool
    /// 小号：只放图标。
    let compact: Bool

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let theme = SceneTheme.resolve(colorScheme)
        Button(intent: ToggleFocusIntent(buttonShowsEnd: focusActive)) {
            Label(title, systemImage: focusActive ? "stop.fill" : "book.fill")
                .labelStyle(FocusButtonLabelStyle(compact: compact))
                .font(.caption)
                .bold()
                .foregroundStyle(theme.paper.color)
                .padding(.horizontal, compact ? 8 : 10)
                .padding(.vertical, 6)
                .background(theme.ink.color, in: .capsule)
                .invalidatableContent()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private var title: String {
        (focusActive ? WidgetCopy.endFocus : WidgetCopy.startFocus).text(WidgetLanguage.current)
    }
}
