import SwiftUI

/// 首页唯一的专注按钮（A1，例外 E1；样稿 `.primary`）：空闲时 "Focus 40 min" with a timer，会话中原地变「End focus」（方块）——同一个位置、
/// 同一个视图。按下即开始，不留 1.5 秒的取消窗（D-UI-10 第 2 条）；类型由会话服务按此刻的识别结果定（与组件的按钮同一条规则）。
/// A pen outline in both appearances (D-UI-15 mock S1; `NotebookPrimaryButtonStyle`), on Home's actions strip.
///
/// Since 25 December 2026 (Roger; D-UI-25) it says how long: `minutes` is the length of the stretch that begins with the press
/// (`FocusPort.focusMinutes`), and the timer stands where an open book was, which first-time users took for reading or a "do not
/// disturb". Without minutes (a workout is recognised, whose focus has no stretches) it says "Start focus" beside the same timer.
///
/// 标识随状态换（计划第 4 节）：空闲 `scene.startFocusButton`，会话中 `focus.endButton`（UI 测试与旧的结束按钮同一个锚点）。
struct FocusToggleButton: View {
    let isSessionActive: Bool
    /// The minutes it names while it starts a session; nil: "Start focus".
    var minutes: Int? = nil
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
            .buttonStyle(NotebookPrimaryButtonStyle())
            .accessibilityIdentifier(AccessibilityID.Focus.endButton)
        } else {
            Button(action: onStart) {
                Label {
                    if let minutes {
                        Text("focus.start.minutes \(minutes)")
                    } else {
                        Text("focus.start")
                    }
                } icon: {
                    MarkImage(.timer)
                }
            }
            .buttonStyle(NotebookPrimaryButtonStyle())
            .accessibilityIdentifier(AccessibilityID.Scene.startFocusButton)
        }
    }
}

#if DEBUG
/// 预览：空闲（with the minutes, and during a workout）与会话中；浅色与深色各一份。
private struct FocusToggleButtonPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FocusToggleButton(isSessionActive: false, minutes: 40, onStart: {}, onEnd: {})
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
