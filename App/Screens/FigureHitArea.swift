import AppCore
import SwiftUI

/// 小人所在矩形上的点击区（`sceneFigureOverlay` 给出矩形）：单击出年龄行、双击开运动——与场景同一套仲裁，只是 `onFigure = true`。
/// 年龄行浮在小人头顶（`AgeLineOverlay`）。
struct FigureHitArea: View {
    let showsAgeLine: Bool
    let ageLine: String
    let onTap: (TapKind) -> Void

    var body: some View {
        Color.clear
            .contentShape(.rect)
            .onTapGesture(count: 2) { onTap(.double) }
            .onTapGesture { onTap(.single) }
            .overlay(alignment: .top) {
                if showsAgeLine {
                    AgeLineOverlay(text: ageLine)
                        .fixedSize()
                        .alignmentGuide(.top) { dimensions in dimensions[.bottom] + 8 }
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
            .animation(.easeOut(duration: 0.2), value: showsAgeLine)
            .accessibilityHidden(true)
    }
}
