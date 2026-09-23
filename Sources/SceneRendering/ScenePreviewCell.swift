#if DEBUG
import SceneEngine
import SwiftUI

/// #Preview 用的一格：按尺寸族的参考尺寸放一个 `SceneView`，下面一行小字标注（只在预览里出现）。
struct ScenePreviewCell: View {
    let title: String
    let parameters: SceneParameters
    let context: SceneRenderContext

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SceneView(parameters: parameters, context: context)
                .frame(width: context.canvas.referenceSize.width, height: context.canvas.referenceSize.height)
                .clipShape(.rect(cornerRadius: context.canvas.isAccessory ? 10 : 22))
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: context.canvas.referenceSize.width, alignment: .leading)
        }
    }
}
#endif
