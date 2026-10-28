import SwiftUI
import WidgetCore

/// 组件上唯一的按钮：开始 / 结束专注（规格 10.5、10.6）。带着按下那一刻的字进 intent（`ToggleFocusIntent.buttonShowsEnd`），
/// app 侧按字执行、状态已变则只刷新。小号只放图标（旁白仍读全称），中号图标加字。
///
/// The app's Start focus in small (D-UI-15 mock S1, Roger 27 October 2026: the dark filled block was "a bit abrupt"; aligned on
/// 28 October 2026): a capsule of the cards' warm white (`piece`) with a 1.5-pt pen outline, the icon and the label in pen, in
/// both appearances, instead of an ink-filled capsule. The white keeps it readable on any sky; pen on it is 8.1:1 in light and
/// 5.8:1 in dark. Static colours, nothing per frame.
struct FocusButton: View {
    let focusActive: Bool
    /// 小号：只放图标。
    let compact: Bool

    var body: some View {
        Button(intent: ToggleFocusIntent(buttonShowsEnd: focusActive)) {
            Label(title, systemImage: focusActive ? "stop.fill" : "book.fill")
                .labelStyle(FocusButtonLabelStyle(compact: compact))
                .font(.caption)
                .bold()
                .foregroundStyle(NotebookColor.pen.color)
                .padding(.horizontal, compact ? 8 : 10)
                .padding(.vertical, 6)
                .background(NotebookColor.piece.color, in: .capsule)
                .overlay {
                    Capsule()
                        .strokeBorder(NotebookColor.pen.color, lineWidth: 1.5)
                }
                .invalidatableContent()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private var title: String {
        (focusActive ? WidgetCopy.endFocus : WidgetCopy.startFocus).text(WidgetLanguage.current)
    }
}
