import AppCore
import SwiftUI

/// 小人所在矩形上的点击区（`sceneFigureOverlay` 给出矩形）：单击出年龄行、双击开运动——与场景同一套仲裁，只是 `onFigure = true`。
/// 年龄行浮在小人头顶（`AgeLineOverlay`）。
///
/// 无障碍：小人是一个读屏元素（「Figure」），带「Show Age」动作——触发后出年龄行并用无障碍公告读出它（`AgeLineSpeech`），
/// 读屏用户不必在 3 秒里摸到叠层。年龄行叠层本身也是读屏元素（出现的 3 秒里可读）。减弱动态效果时年龄行直接出现、不淡入。
struct FigureHitArea: View {
    let showsAgeLine: Bool
    let ageLine: String
    let onTap: (TapKind) -> Void
    let onShowAge: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Color.clear
            .contentShape(.rect)
            .onTapGesture(count: 2) { onTap(.double) }
            .onTapGesture { onTap(.single) }
            .accessibilityElement()
            .accessibilityLabel("scene.figure")
            .accessibilityAction(named: "scene.action.showAge") { onShowAge() }
            .overlay(alignment: .top) {
                if showsAgeLine {
                    AgeLineOverlay(text: ageLine)
                        .fixedSize()
                        .alignmentGuide(.top) { dimensions in dimensions[.bottom] + 8 }
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: showsAgeLine)
    }
}
