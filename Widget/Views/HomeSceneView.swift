import SceneRendering
import SwiftUI
import WidgetCore

/// 主屏 systemSmall / systemMedium（StandBy 沿用 systemSmall）：整个场景 + 底部一行字 + 一个按钮（规格 10.6 家族表）。
///
/// - 天空画在场景里、铺满整个组件（`contentMarginsDisabled`）：StandBy 与着色模式会移除容器背景，天空不能靠它承载。
/// - 小人身上叠一块透明的 `Button(intent: ShowAgeLineIntent())`（位置由渲染实现经 `.sceneFigureOverlay` 给出）：点小人出年龄行。
///   占位线稿（含锁定）与没有年龄行文案时不叠。
/// - 锁定（`SceneWidgetPlaceholder.locked`，阶段 6 Task 11）：线稿 + 带锁的锁定句，没有专注按钮、不叠小人点击区——整块都是深链，
///   进 app 落锁定叠层。判定全在 `SceneWidgetEntry`（`showsFocusButton`、`allowsAgeLineTap`、`caption`），这里只排版。
/// - 其余区域是 `widgetURL` 深链到 app 屏（在 `SceneWidget` 上挂）。
/// - Without the mark of where the day is heading, the dashes and the dot ahead of him (25 December 2026, D-UI-25, plan 3.10 (e)):
///   nothing on a widget says what they are, and nobody who saw them for the first time knew. The Steps page keeps them.
/// - Since 28 December 2026 (D-UI-34) no build puts this widget on the Home Screen: there it is the drawn widget's picture where he
///   cannot be drawn (`DrawnFigureEntryView`), without a caption, a focus button or an age line; with them only where there is no table
///   of his clips at all.
struct HomeSceneView: View {
    let entry: SceneWidgetEntry
    let canvas: SceneCanvas
    let maxSubtitleCharacters: Int
    /// 小号：按钮只放图标。
    let compactButton: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            LayeredSceneView(
                parameters: entry.parameters.withoutProjectedPosition, canvas: canvas, focusTimer: entry.focusTimer, date: entry.date
            )
                .sceneFigureOverlay { _ in
                    if entry.allowsAgeLineTap {
                        Button(intent: ShowAgeLineIntent()) {
                            SceneTouchArea()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(WidgetCopy.figure.text(WidgetLanguage.current))
                        .accessibilityHint(WidgetCopy.showAgeLineHint.text(WidgetLanguage.current))
                    }
                }
            HStack(alignment: .bottom, spacing: 6) {
                if let caption = entry.caption(maxSubtitleCharacters: maxSubtitleCharacters, language: WidgetLanguage.current) {
                    SceneCaptionView(caption: caption, symbol: entry.placeholder?.symbol)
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
