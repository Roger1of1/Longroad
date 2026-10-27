import SwiftUI

/// 首页唯一的专注按钮（A1，例外 E1；样稿 `.primary`）：空闲时「Start focus」（打开的书），会话中原地变「End focus」（方块）——同一个位置、
/// 同一个视图。按下即开始，不留 1.5 秒的取消窗（D-UI-10 第 2 条）；类型由会话服务按此刻的识别结果定（与组件的按钮同一条规则）。
/// A pen outline in both appearances (D-UI-15 mock S1; `NotebookPrimaryButtonStyle(outlined: true)`), on Home's actions strip.
///
/// 标识随状态换（计划第 4 节）：空闲 `scene.startFocusButton`，会话中 `focus.endButton`（UI 测试与旧的结束按钮同一个锚点）。
struct FocusToggleButton: View {
    let isSessionActive: Bool
    let onStart: () -> Void
    let onEnd: () -> Void

    var body: some View {
        if isSessionActive {
            Button(action: onEnd) {
                Label {
                    Text("focus.end")
                } icon: {
                    MarkImage(.end)
                }
            }
            .buttonStyle(NotebookPrimaryButtonStyle(outlined: true))
            .accessibilityIdentifier(AccessibilityID.Focus.endButton)
        } else {
            Button(action: onStart) {
                Label {
                    Text("focus.start")
                } icon: {
                    MarkImage(.focus)
                }
            }
            .buttonStyle(NotebookPrimaryButtonStyle(outlined: true))
            .accessibilityIdentifier(AccessibilityID.Scene.startFocusButton)
        }
    }
}

#if DEBUG
/// 预览：空闲与会话中；浅色与深色各一份。
private struct FocusToggleButtonPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FocusToggleButton(isSessionActive: false, onStart: {}, onEnd: {})
            FocusToggleButton(isSessionActive: true, onStart: {}, onEnd: {})
        }
        .padding(.leading, NotebookMetrics.textLeading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(.top, 24)
        .notebookPage()
    }
}

#Preview("Focus button, light") {
    FocusToggleButtonPreview()
}

#Preview("Focus button, dark") {
    FocusToggleButtonPreview()
        .preferredColorScheme(.dark)
}
#endif
