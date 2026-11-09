import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// 锁屏 accessoryCircular：小人（精神头可读）+ 天气符号（规格 10.6 家族表），单色，整块深链。
/// 锁定时线稿底部压一把锁（`SceneWidgetPlaceholder.symbol`，阶段 6 Task 11）：圆形放不下锁定句，旁白读那句话。
struct AccessoryCircularView: View {
    let entry: SceneWidgetEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            LayeredSceneView(parameters: entry.parameters, canvas: .accessoryCircular, date: entry.date)
            if let placeholder = entry.placeholder, let symbol = placeholder.symbol {
                Image(systemName: symbol)
                    .font(.caption2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 6)
                    .accessibilityLabel(placeholder.message(language: WidgetLanguage.current))
            }
        }
    }
}
