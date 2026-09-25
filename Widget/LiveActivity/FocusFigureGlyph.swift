import SceneRendering
import SwiftUI
import WidgetCore

/// Live Activity 与灵动岛上的姿态快照：只画小人层、圆形构图（小人居中、没有坡）。经 `SceneView` 画，真美术替换渲染实现后自动跟上
///（规格 10.6「锁屏与灵动岛显示同一姿态快照」）。
struct FocusFigureGlyph: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        SceneView(parameters: presentation.figureParameters, context: .widget(.accessoryCircular, layers: .figure))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(SceneVocabulary.figureLabel(presentation.posture, language: WidgetLanguage.current))
    }
}
