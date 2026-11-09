import SceneRendering
import SwiftUI
import WidgetCore

/// 锁屏 accessoryRectangular：坡 + 小人姿态快照 + 天气符号，单色 vibrant（规格 10.6 家族表）。整块深链，没有按钮
///（锁屏组件点了先解锁再进 app）。占位时在线稿的右上角压一行「打开 Longroad」：占位线稿的天空总是空的
///（`SceneWidgetPlaceholder.parameters` 带 `.emptySky`），放在底部会与虚线坡面交叠、单色锁屏上读不清（T14 核验截图）。
/// 锁定时同一位置是带锁的锁定句（「Unlock in Longroad」，阶段 6 Task 11）。
struct AccessoryRectangularView: View {
    let entry: SceneWidgetEntry

    var body: some View {
        ZStack(alignment: .topTrailing) {
            LayeredSceneView(
                parameters: entry.parameters, canvas: .accessoryRectangular, focusTimer: entry.focusTimer, date: entry.date
            )
            if let placeholder = entry.placeholder {
                HStack(spacing: 2) {
                    if let symbol = placeholder.symbol {
                        Image(systemName: symbol)
                            .accessibilityHidden(true)
                    }
                    Text(placeholder.message(language: WidgetLanguage.current))
                }
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            }
        }
    }
}
