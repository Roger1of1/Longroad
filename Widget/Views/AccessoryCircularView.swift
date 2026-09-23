import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// 锁屏 accessoryCircular：小人（精神头可读）+ 天气符号（规格 10.6 家族表），单色，整块深链。
struct AccessoryCircularView: View {
    let entry: SceneWidgetEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            LayeredSceneView(parameters: entry.parameters, canvas: .accessoryCircular)
        }
    }
}
