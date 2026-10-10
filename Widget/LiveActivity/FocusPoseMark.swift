import SceneRendering
import SwiftUI
import WidgetCore

/// Live Activity 与灵动岛的姿势小人（样稿 focus-and-feeling p9、p10：`pose-read`、`pose-walk`、`pose-run`、`pose-stand`）。
/// 生成器出的模板记号，颜色是墨：锁屏按系统外观取，灵动岛按深色外观取（黑底上是粉笔色，`focusIslandEnvironment()`）。
/// 取代原来经 `SceneView` 画的小人层：小人是资产，画师的人设出来后只换资产、名字不变（A3）。锁屏与灵动岛同一个姿势。
/// 读屏读「小人坐着读书」这类说法（`SceneVocabulary.figureLabel`，与原来的姿态快照同一句）；尺寸由调用方给。
struct FocusPoseMark: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        MarkImage(Self.mark(for: presentation.pose))
            .foregroundStyle(NotebookColor.ink.color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(SceneVocabulary.figureLabel(presentation.posture, language: WidgetLanguage.current))
            .accessibilityAddTraits(.isImage)
    }

    /// 姿势 → 记号。
    static func mark(for pose: FocusActivityPose) -> NotebookMark {
        switch pose {
        case .reading: .figurePoseRead
        case .walking: .figurePoseWalk
        case .running: .figurePoseRun
        case .standing: .figurePoseStand
        }
    }
}
