import SceneRendering
import SwiftUI

/// 组件的容器背景：纸色（`SceneTheme.paper`）。场景本身铺满并自带天空，这块只在渲染实现留白处露出；
/// StandBy 与着色模式移除它时画面不缺任何信息（规格 10.6「天空必须画在场景内而不是当容器背景」）。
struct SceneContainerBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        SceneTheme.resolve(colorScheme).paper.color
    }
}
