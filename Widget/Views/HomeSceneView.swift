import SceneRendering
import SwiftUI
import WidgetCore

/// 主屏 systemSmall / systemMedium（StandBy 沿用 systemSmall）：整个场景 + 底部一行字 + 一个按钮（规格 10.6 家族表）。
///
/// - 天空画在场景里、铺满整个组件（`contentMarginsDisabled`）：StandBy 与着色模式会移除容器背景，天空不能靠它承载。
/// - 小人身上叠一块透明的 `Button(intent: ShowAgeLineIntent())`（位置由渲染实现经 `.sceneFigureOverlay` 给出）：点小人出年龄行。
///   占位线稿与没有年龄行文案时不叠。
/// - 其余区域是 `widgetURL` 深链到 app 屏（在 `SceneWidget` 上挂）。
struct HomeSceneView: View {
    let entry: SceneWidgetEntry
    let canvas: SceneCanvas
    let maxSubtitleCharacters: Int
    /// 小号：按钮只放图标。
    let compactButton: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            LayeredSceneView(parameters: entry.parameters, canvas: canvas, focusTimer: entry.focusTimer)
                .sceneFigureOverlay { _ in
                    if entry.allowsAgeLineTap {
                        Button(intent: ShowAgeLineIntent()) {
                            Color.clear.contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(WidgetCopy.figure.text(WidgetLanguage.current))
                        .accessibilityHint(WidgetCopy.showAgeLineHint.text(WidgetLanguage.current))
                    }
                }
            HStack(alignment: .bottom, spacing: 6) {
                if let caption = entry.caption(maxSubtitleCharacters: maxSubtitleCharacters, language: WidgetLanguage.current) {
                    SceneCaptionView(caption: caption)
                }
                Spacer(minLength: 0)
                if entry.showsFocusButton {
                    FocusButton(focusActive: entry.focusActive, compact: compactButton)
                }
            }
            .padding(8)
        }
    }
}
